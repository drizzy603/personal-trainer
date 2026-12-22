#if os(iOS)
import Foundation
import XCTest
import FPCore
@testable import FPUI

/// The URL loading the stream transport's tests stand in for (build 63; DESIGN section 3): it reaches the session only
/// through its configuration's `protocolClasses` (never `URLProtocol.registerClass`), answers the requests it was
/// scripted for in order, and records every request; a request it was not scripted for is recorded as such (the cases
/// fail on any) and fails at once. Its state is shared by the loading thread and the case: every touch takes the lock.
final class StreamStub: URLProtocol {
    struct Reply {
        var status = 200
        var headers: [String: String] = ["content-type": "text/event-stream; charset=utf-8", "request-id": "req_stub"]
        /// Body chunks, each after its delay from the one before.
        var chunks: [(after: TimeInterval, data: Data)] = []
        var end: End = .finish
        /// A redirect instead of an answer: to this URL.
        var redirect: String?
        /// A failure before any response (the connection lost before the headers): nothing else is sent.
        var failBefore: URLError.Code?
        /// No response at all until the request is stopped (a server still thinking).
        var noResponse = false
        /// The chunks (by index; `chunks.count` is the end) that wait until the case calls `StreamStub.open()`, once for
        /// each: a case that needs something to have happened before the next bytes or the end come says so here, never
        /// by a delay. A loss that must come after the reply was read waits too: while the session's delegate has not
        /// answered the response (the main thread busy), URLSession holds the body back, and an error that comes
        /// meanwhile makes it drop those bytes, so the attempt sees the response, then the loss, and no reply.
        var holdBefore: Set<Int> = []

        enum End { case finish, fail(URLError.Code), hang }

        static func sse(_ text: String, chunk: Int = 0, every: TimeInterval = 0, headers: [String: String]? = nil, end: End = .finish,
                        holdEnd: Bool = false) -> Reply {
            var r = Reply()
            if let headers { r.headers = headers }
            let bytes = Array(text.utf8)
            let size = chunk > 0 ? chunk : max(bytes.count, 1)
            var at = 0
            while at < bytes.count {
                r.chunks.append((every, Data(bytes[at ..< min(bytes.count, at + size)])))
                at += size
            }
            r.end = end
            if holdEnd { r.holdBefore = [r.chunks.count] }
            return r
        }
    }

    struct Seen {
        let url: String
        let method: String
        let headers: [String: String]
        let body: Data
        /// When the stub saw it (transport-1: D3's stream is stopped before its re-issue goes).
        let at: Date
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var script: [Reply] = []
    nonisolated(unsafe) private static var seen: [Seen] = []
    nonisolated(unsafe) private static var unscripted: [String] = []
    nonisolated(unsafe) private static var stops: [Date] = []
    /// What a held reply waits on (`holdBefore`); a new one at each reset, the old one let go.
    nonisolated(unsafe) private static var gate = DispatchSemaphore(value: 0)

    static func reset(_ replies: [Reply]) {
        let old: DispatchSemaphore = lock.withLock {
            script = replies
            seen = []
            unscripted = []
            stops = []
            let g = gate
            gate = DispatchSemaphore(value: 0)
            return g
        }
        old.signal()   // a held reply of a case that ended without opening it goes (and finds itself halted)
    }

    /// A held reply goes on to its next hold or its end (`holdBefore`).
    static func open() {
        let g = lock.withLock { gate }
        g.signal()
    }

    static var requests: [Seen] { lock.withLock { seen } }
    static var notScripted: [String] { lock.withLock { unscripted } }
    static var stopped: [Date] { lock.withLock { stops } }

    /// An ephemeral configuration whose only protocol is this stub.
    static func configuration() -> URLSessionConfiguration {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [StreamStub.self]
        return c
    }

    private let queue = DispatchQueue(label: "stream-stub")
    private var halted = false

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if body.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 64 * 1024)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                body.append(buffer, count: n)
            }
            stream.close()
        }
        let url = request.url?.absoluteString ?? ""
        let reply: Reply? = Self.lock.withLock {
            Self.seen.append(Seen(url: url, method: request.httpMethod ?? "", headers: request.allHTTPHeaderFields ?? [:], body: body, at: Date()))
            if Self.script.isEmpty {
                Self.unscripted.append(url)
                return nil
            }
            return Self.script.removeFirst()
        }
        guard let reply, let u = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        if let code = reply.failBefore {
            queue.asyncAfter(deadline: .now() + 0.02) { [weak self] in
                guard let self, !self.isHalted else { return }
                self.client?.urlProtocol(self, didFailWithError: URLError(code))
            }
            return
        }
        if reply.noResponse { return }
        if let to = reply.redirect, let target = URL(string: to),
           let r = HTTPURLResponse(url: u, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: ["Location": to]) {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: r)
            return
        }
        guard let response = HTTPURLResponse(url: u, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: reply.headers) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if !reply.holdBefore.isEmpty { return sendHeld(reply) }
        var delay: TimeInterval = 0
        for c in reply.chunks {
            delay += c.after
            queue.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, !self.isHalted else { return }
                self.client?.urlProtocol(self, didLoad: c.data)
            }
        }
        queue.asyncAfter(deadline: .now() + delay + 0.001) { [weak self] in
            guard let self, !self.isHalted else { return }
            switch reply.end {
            case .finish: self.client?.urlProtocolDidFinishLoading(self)
            case .fail(let code): self.client?.urlProtocol(self, didFailWithError: URLError(code))
            case .hang: break
            }
        }
    }

    /// A held reply, on the stub's queue: each chunk after its delay, then the end; one named in `holdBefore` waits for an
    /// `open()` first.
    private func sendHeld(_ reply: Reply) {
        let gate = Self.lock.withLock { Self.gate }
        queue.async { [weak self] in
            for (i, c) in reply.chunks.enumerated() {
                if reply.holdBefore.contains(i) { gate.wait() }
                if c.after > 0 { Thread.sleep(forTimeInterval: c.after) }
                guard let self, !self.isHalted else { return }
                self.client?.urlProtocol(self, didLoad: c.data)
            }
            if reply.holdBefore.contains(reply.chunks.count) { gate.wait() }
            guard let self, !self.isHalted else { return }
            switch reply.end {
            case .finish: self.client?.urlProtocolDidFinishLoading(self)
            case .fail(let code): self.client?.urlProtocol(self, didFailWithError: URLError(code))
            case .hang: break
            }
        }
    }

    private var isHalted: Bool { Self.lock.withLock { halted } }

    override func stopLoading() {
        Self.lock.withLock {
            halted = true
            Self.stops.append(Date())
        }
    }
}

/// A small HTTP server on the loopback, for what a URLProtocol stand-in cannot show: what the real loader does with a
/// redirect its delegate declined, with a stream's first bytes, with a cancel. One thread, one connection at a time: the
/// request is read to its Content-Length and recorded, then `serve` writes what it likes to the connection (and may wait
/// on it), and the connection closes. Nothing here leaves the Mac: it listens on 127.0.0.1 only, on a port of its own.
final class LoopbackServer: @unchecked Sendable {
    struct Request: Sendable {
        let head: String
        let body: Data

        func header(_ name: String) -> String? {
            for line in head.components(separatedBy: "\r\n").dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                if line[..<colon].lowercased() == name.lowercased() {
                    return line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                }
            }
            return nil
        }
    }

    final class Connection: @unchecked Sendable {
        private let fd: Int32

        fileprivate init(fd: Int32) { self.fd = fd }

        @discardableResult
        func write(_ text: String) -> Bool {
            let bytes = Array(text.utf8)
            var sent = 0
            while sent < bytes.count {
                let n = bytes.withUnsafeBytes { raw -> Int in
                    guard let base = raw.baseAddress else { return -1 }
                    return Darwin.send(fd, base.advanced(by: sent), bytes.count - sent, 0)
                }
                if n <= 0 { return false }
                sent += n
            }
            return true
        }

        /// Waits for the other side to close the connection: when it did, or nil after `seconds`.
        func waitForClose(_ seconds: TimeInterval) -> Date? {
            let deadline = Date().addingTimeInterval(seconds)
            var buffer = [UInt8](repeating: 0, count: 1024)
            while Date() < deadline {
                var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                let r = poll(&p, 1, 10)
                if r > 0 {
                    let n = recv(fd, &buffer, buffer.count, 0)
                    if n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR) { return Date() }
                } else if r < 0, errno != EINTR {
                    return Date()
                }
            }
            return nil
        }
    }

    let port: UInt16
    private let listener: Int32
    private let lock = NSLock()
    private var seen: [Request] = []
    private var stopped = false
    private let serve: @Sendable (Request, Connection) -> Void

    init?(serve: @escaping @Sendable (Request, Connection) -> Void) {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        var one: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let size = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(fd, $0, size) } }
        var len = size
        let named = withUnsafeMutablePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &len) } }
        guard bound == 0, named == 0, listen(fd, 4) == 0 else {
            close(fd)
            return nil
        }
        listener = fd
        port = UInt16(bigEndian: addr.sin_port)
        self.serve = serve
        Thread.detachNewThread { [self] in run() }
    }

    var requests: [Request] { lock.withLock { seen } }

    /// The address a call sends to.
    var url: String { "http://127.0.0.1:\(port)/v1/messages" }

    func stop() { lock.withLock { stopped = true } }

    private func run() {
        while !lock.withLock({ stopped }) {
            var p = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            guard poll(&p, 1, 50) > 0 else { continue }
            let fd = accept(listener, nil, nil)
            guard fd >= 0 else { continue }
            var one: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
            if let request = Self.read(fd) {
                lock.withLock { seen.append(request) }
                serve(request, Connection(fd: fd))
            }
            close(fd)
        }
        close(listener)
    }

    private static func read(_ fd: Int32) -> Request? {
        var tv = timeval(tv_sec: Int(5 * StreamTransportTests.slack), tv_usec: 0)   // the loader's request bytes: 5 s, times CI's slack
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        let terminator = Data("\r\n\r\n".utf8)
        var end: Int?
        while end == nil {
            let n = recv(fd, &buffer, buffer.count, 0)
            if n <= 0 { return nil }
            data.append(buffer, count: n)
            end = data.range(of: terminator)?.upperBound
        }
        guard let end else { return nil }
        let head = String(decoding: data.prefix(end), as: UTF8.self)
        var length = 0
        for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("content-length:") {
            length = Int(line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) ?? 0
        }
        while data.count - end < length {
            let n = recv(fd, &buffer, buffer.count, 0)
            if n <= 0 { break }
            data.append(buffer, count: n)
        }
        return Request(head: head, body: Data(data.dropFirst(end)))
    }
}

/// When a loopback server's side of a connection saw what (its thread writes, the case reads).
final class ServerTimes: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Date] = [:]

    func set(_ name: String, _ at: Date?) { lock.withLock { values[name] = at } }
    subscript(_ name: String) -> Date? { lock.withLock { values[name] } }
}

/// The live transport on the stub (DESIGN section 3's FPUI cases): the request's bytes, the answers for every kind of
/// response, live text coalesced, D3's re-issue, the timers, a cancel, the background task, and no key in any log line.
@MainActor
final class StreamTransportTests: XCTestCase {
    /// How much longer a bound on time is on CI (contract 12: timing bounds take CI's 10x slack): GitHub's shared
    /// runners are several times slower and stall at random, and xcodebuild hands TEST_RUNNER_CI to the simulator's test
    /// process as CI. It multiplies every wait's deadline and every upper bound on a time taken in this file (the
    /// loopback server's too), and every scripted delay or timer under a second that a case races: one the case's next
    /// step must come before, or one the stub's bytes must (the two 5 s chunks, the cancel case's and D3's, stay as
    /// written). A fixed wait a case measures against such a delay is multiplied with it (the 400 ms before the held
    /// block, the 300 ms of words while the app is not active); any other fixed wait before a check that nothing came
    /// stays as it is. Without CI every value is the one written, but that is a run by hand only: tests/tools/fpkit-gate.sh
    /// sets TEST_RUNNER_CI as GitHub's workflow does, so no gate holds the written bounds (after a change to the
    /// transport's cancel or timers, run this class once without it). Nonisolated (a Double, set once): the loopback
    /// server reads it on its own thread.
    nonisolated fileprivate static let slack: Double = ProcessInfo.processInfo.environment["CI"] == nil ? 1 : 10

    private let canary = "sk-test-canary-63"
    private var lines: [String] = []
    private var answers: [CoachFetchAnswer] = []
    /// When each answer came (transport-1: the live answers' spacing).
    private var answerTimes: [Date] = []
    private var marks = 0
    private var expired: (@MainActor () -> Void)?
    private var backgroundEnded: [Int] = []
    /// The app's state the transport reads (UIKit's own in the test host is whatever the host is), and the center its
    /// changes are posted on: the cases move the app with `app(_:)`.
    private var state: UIApplication.State = .active
    private var center = NotificationCenter()
    /// The idle timer the transport reads and sets (build 64, S5), and every value it set.
    private var awake = false
    private var awakeSets: [Bool] = []

    override func setUp() async throws {
        lines = []
        answers = []
        answerTimes = []
        marks = 0
        expired = nil
        backgroundEnded = []
        state = .active
        center = NotificationCenter()
        awake = false
        awakeSets = []
    }

    /// The app goes where UIKit would take it, posting the notification UIKit posts on the way.
    private func app(_ to: UIApplication.State) {
        state = to
        switch to {
        case .active: center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        case .inactive: center.post(name: UIApplication.willResignActiveNotification, object: nil)
        case .background: center.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        @unknown default: break
        }
    }

    /// The app leaves (inactive, then the background) and comes back (inactive, then active), as a switch to another app
    /// and back does.
    private func leaveAndComeBack() {
        app(.inactive)
        app(.background)
        state = .inactive
        center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        app(.active)
    }

    override func tearDown() async throws {
        StreamStub.reset([])
    }

    /// The transport on the stub; `real`: on the loader itself (an ephemeral configuration with no stand-in), for the cases
    /// that send to a LoopbackServer.
    private func transport(liveEvery: TimeInterval = 0.05, real: Bool = false) -> URLStreamTransport {
        URLStreamTransport(configuration: real ? .ephemeral : StreamStub.configuration(), logger: { [weak self] in self?.lines.append($0) },
                           background: .init(begin: { [weak self] _, onExpiry in
                               self?.expired = onExpiry
                               return 7
                           }, end: { [weak self] in self?.backgroundEnded.append($0) }),
                           presence: .init(state: { [weak self] in self?.state ?? .active }, center: center), liveEvery: liveEvery,
                           keepAwake: .init(isOn: { [weak self] in self?.awake ?? false }, set: { [weak self] v in
                               self?.awake = v
                               self?.awakeSets.append(v)
                           }))
    }

    private func call(body: String = #"{"model":"claude-sonnet-5-5","messages":[{"role":"user","content":"Bench?"}]}"#,
                      idleMs: Int = 30_000, totalMs: Int = 60_000, url: String = CoachFetchCall.apiURL) throws -> CoachFetchCall {
        try CoachFetchRequest(id: "a1", boot: "b1", url: url,
                              headers: CoachHeaders(["content-type": "application/json", "x-api-key": canary, "anthropic-version": "2023-06-01",
                                                     "anthropic-dangerous-direct-browser-access": "true"]),
                              body: body, idleMs: idleMs, totalMs: totalMs).validated().get()
    }

    private func start(_ t: URLStreamTransport, _ c: CoachFetchCall) {
        t.start(c, key: "b1/a1", mark: { [weak self] body in
            self?.marks += 1
            body()
        }, answer: { [weak self] a in
            self?.answers.append(a)
            self?.answerTimes.append(Date())
        })
    }

    /// Waits until a final answer came (or `seconds` times the slack passed).
    private func final(within seconds: TimeInterval = 10) async throws -> CoachFetchAnswer {
        let deadline = Date().addingTimeInterval(seconds * Self.slack)
        while Date() < deadline {
            if let a = answers.last, a.isFinal { return a }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        throw NoFinalAnswer(seconds: seconds * Self.slack, got: answers.map(\.summary))
    }

    /// A case that got no final answer fails (it once skipped, and a redirect case that proved nothing read as passing).
    struct NoFinalAnswer: Error, CustomStringConvertible {
        let seconds: TimeInterval
        let got: [String]
        var description: String { "no final answer in \(seconds) s: \(got)" }
    }

    private func lives() -> [[String]] {
        answers.compactMap { if case .live(_, _, let texts) = $0 { return texts } else { return nil } }
    }

    private func fixture(_ name: String) throws -> JSONValue {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/stream", isDirectory: true)
        let file = try XCTUnwrap(try FileManager.default.contentsOfDirectory(atPath: dir.path).first { $0.hasPrefix(name + "-") })
        return try JSONText.parse(utf8: Data(contentsOf: dir.appendingPathComponent(file)))
    }

    private func sse(_ name: String) throws -> String { try XCTUnwrap(try fixture(name)["sse"]?.string) }

    private func checkNoKey() {
        XCTAssertEqual(lines.count, 1, "one log line per attempt: \(lines)")
        for l in lines { XCTAssertFalse(l.contains(canary), "a log line carries the key: \(l)") }
        XCTAssertTrue(StreamStub.notScripted.isEmpty, "requests nobody scripted: \(StreamStub.notScripted)")
    }

    /// The request: POST to the call's URL, the page's headers less the browser's opt-in, the page's body with stream
    /// after its brace; the streamed reply's live text in block order, then the non-streamed message as one done.
    func testAStreamedReplyGoesLiveThenLandsAsTheNonStreamedMessage() async throws {
        StreamStub.reset([.sse(try sse("F27"), chunk: 40, every: 0.002)])
        let t = transport()
        let c = try call()
        start(t, c)
        let last = try await final()
        let req = try XCTUnwrap(StreamStub.requests.first)
        XCTAssertEqual(StreamStub.requests.count, 1)
        XCTAssertEqual(req.url, CoachFetchCall.apiURL)
        XCTAssertEqual(req.method, "POST")
        XCTAssertEqual(String(decoding: req.body, as: UTF8.self), c.streamBody, "the page's body with stream after its brace, byte for byte")
        XCTAssertEqual(req.headers["x-api-key"], canary)
        XCTAssertEqual(req.headers["anthropic-version"], "2023-06-01")
        XCTAssertNil(req.headers.first { $0.key.lowercased() == CoachHeaders.browserOnly }, "the browser's opt-in never goes")
        XCTAssertNil(req.headers.first { $0.key.lowercased() == "cookie" })
        guard case .done(let id, let status, let headers, let body) = last else { return XCTFail("\(last.summary)") }
        XCTAssertEqual([id, "\(status)"], ["a1", "200"])
        XCTAssertEqual(headers, ["content-type": "application/json", "request-id": "req_stub"])
        let message = try JSONText.parse(body)
        XCTAssertEqual(message, try fixture("F27")["message"])
        XCTAssertEqual(lives().last, ["Okay, checking."])
        XCTAssertFalse(lives().isEmpty)
        XCTAssertGreaterThan(marks, 3, "the work ran inside the stream section")
        XCTAssertEqual(backgroundEnded, [7], "the background task ends with the attempt")
        XCTAssertEqual(t.openKeys, [])
        checkNoKey()
        XCTAssertTrue(lines[0].hasPrefix("stream: a1 status 200 bytes "), lines[0])
    }

    /// Non-200 and a JSON 200 are handed as they came, with the three headers the page reads.
    func testNon200AndAJSON200AreHandedAsTheyCame() async throws {
        let f41 = try fixture("F41")
        var r429 = StreamStub.Reply()
        r429.status = 429
        r429.headers = ["content-type": "application/json", "retry-after": "7", "request-id": "req_011", "x-other": "dropped"]
        r429.chunks = [(0, Data(try XCTUnwrap(f41["body"]?.string).utf8))]
        StreamStub.reset([r429])
        let t = transport()
        start(t, try call())
        guard case .done(_, let status, let headers, let body) = try await final() else { return XCTFail("429") }
        XCTAssertEqual(status, 429)
        XCTAssertEqual(headers, ["content-type": "application/json", "retry-after": "7", "request-id": "req_011"], "only the three")
        XCTAssertEqual(body, f41["body"]?.string)
        checkNoKey()
        // a JSON 200 (the stand-in, a proxy that ignored stream)
        let whole = try XCTUnwrap(try fixture("F43")["body"]?.string)
        var json = StreamStub.Reply()
        json.headers = ["content-type": "application/json; charset=utf-8"]
        json.chunks = [(0, Data(whole.utf8))]
        StreamStub.reset([json])
        answers = []
        lines = []
        start(t, try call())
        guard case .done(_, 200, _, let b2) = try await final() else { return XCTFail("json 200") }
        XCTAssertEqual(b2, whole)
        XCTAssertTrue(lives().isEmpty, "no live text for a body handed whole")
    }

    /// Redirects are declined (DESIGN section 2), over a real connection: the 3xx is the answer, handed as it came with its
    /// body and the three headers, and nothing is asked of the redirect's target, so the key never follows one. (A
    /// URLProtocol stand-in cannot show it: after its `wasRedirectedTo` nothing more comes whatever the delegate says.)
    func testARedirectIsDeclinedAndHandedThroughAsIts3xx() async throws {
        let target = try XCTUnwrap(LoopbackServer { _, c in c.write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}") })
        defer { target.stop() }
        let to = target.url
        let moved = try XCTUnwrap(LoopbackServer { _, c in
            c.write("HTTP/1.1 307 Temporary Redirect\r\nLocation: \(to)\r\nContent-Type: text/plain\r\nrequest-id: req_moved\r\nX-Other: dropped\r\nContent-Length: 5\r\nConnection: close\r\n\r\nmoved")
        })
        defer { moved.stop() }
        let t = transport(real: true)
        let c = try call(url: moved.url)
        start(t, c)
        guard case .done(let id, let status, let headers, let body) = try await final() else { return XCTFail("\(answers.map(\.summary))") }
        XCTAssertEqual([id, "\(status)", body], ["a1", "307", "moved"], "the 3xx as it came")
        XCTAssertEqual(headers, ["content-type": "text/plain", "request-id": "req_moved"])
        XCTAssertTrue(target.requests.isEmpty, "nothing was asked of the redirect's target")
        let sent = try XCTUnwrap(moved.requests.first)
        XCTAssertEqual(moved.requests.count, 1)
        XCTAssertTrue(sent.head.hasPrefix("POST /v1/messages HTTP/1.1\r\n"), sent.head.prefix(40).description)
        XCTAssertEqual(sent.header("x-api-key"), canary, "the key went to the call's own URL only")
        XCTAssertEqual(String(decoding: sent.body, as: UTF8.self), c.streamBody, "the body as the loader sent it, byte for byte")
        XCTAssertNil(sent.header(CoachHeaders.browserOnly))
        XCTAssertNil(sent.header("cookie"))
        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines[0].contains("status 307") && lines[0].hasSuffix("outcome as-is 307"), lines[0])
        XCTAssertFalse(lines[0].contains(canary))
        // the delegate's own answer: nil, whatever the target
        let a = StreamAttempt(key: "k", call: try call(), transport: t, mark: { $0() }, answer: { _ in })
        var followed: URLRequest?? = .none
        a.urlSession(URLSession.shared, task: URLSession.shared.dataTask(with: try XCTUnwrap(URL(string: moved.url))),
                     willPerformHTTPRedirection: try XCTUnwrap(HTTPURLResponse(url: try XCTUnwrap(URL(string: moved.url)), statusCode: 302,
                                                                               httpVersion: nil, headerFields: nil)),
                     newRequest: URLRequest(url: try XCTUnwrap(URL(string: to)))) { followed = .some($0) }
        XCTAssertEqual(followed, .some(nil))
    }

    /// Over a real connection the reply's first words reach the page while the coach is still writing (the loader hands a
    /// text/event-stream response on as its bytes come, nothing held back for the body's end), and a cancel closes the
    /// connection at once: the server reads the close within a fraction of a second, where the page's own fetch let the
    /// request run on to its end (and be billed).
    func testOverARealConnectionTheWordsComeAsWrittenAndACancelClosesIt() async throws {
        let text = try sse("F01")
        let cut = try XCTUnwrap(text.range(of: "event: content_block_stop"))
        let first = String(text[..<cut.lowerBound])
        let times = ServerTimes()
        let serverWaits = 20 * Self.slack   // for the close: longer than the case's two bounded waits below together
        let server = try XCTUnwrap(LoopbackServer { _, c in
            c.write("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream; charset=utf-8\r\nrequest-id: req_live\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n" + first)
            times.set("sent", Date())
            times.set("closed", c.waitForClose(serverWaits))
        })
        defer { server.stop() }
        let t = transport(real: true)
        start(t, try call(url: server.url))
        let deadline = Date().addingTimeInterval(10 * Self.slack)
        while lives().isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 2_000_000) }
        let shown = Date()
        XCTAssertEqual(lives(), [["Hello!"]], "the words so far, while the response is still open")
        XCTAssertFalse(answers.contains(where: \.isFinal))
        let sent = try XCTUnwrap(times["sent"])
        XCTAssertLessThan(shown.timeIntervalSince(sent), 1 * Self.slack, "handed on as they came: \(shown.timeIntervalSince(sent)) s after the server wrote them")
        XCTAssertNil(times["closed"], "the request is still open")
        let asked = Date()
        XCTAssertTrue(t.cancel("b1/a1"))
        let seen = answers.count
        let closing = Date().addingTimeInterval(5 * Self.slack)
        while times["closed"] == nil, Date() < closing { try await Task.sleep(nanoseconds: 2_000_000) }
        let closed = try XCTUnwrap(times["closed"], "the server never saw the connection close")
        XCTAssertLessThan(closed.timeIntervalSince(asked), 1 * Self.slack, "at once: \(closed.timeIntervalSince(asked)) s")
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(answers.count, seen, "nothing after the cancel")
        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines[0].hasSuffix("outcome cancelled"), lines[0])
        XCTAssertEqual(backgroundEnded, [7])
    }

    /// Stop: the request goes at once (the stub's stopLoading within a few ms) and no answer comes after.
    func testACancelStopsTheRequestAtOnceAndNothingIsAnsweredAfter() async throws {
        let text = try sse("F01")
        let cut = try XCTUnwrap(text.range(of: "event: content_block_stop"))
        var r = StreamStub.Reply.sse(String(text[..<cut.lowerBound]), end: .hang)
        r.chunks.append((5, Data(text[cut.lowerBound...].utf8)))
        StreamStub.reset([r])
        let t = transport()
        start(t, try call())
        let deadline = Date().addingTimeInterval(10 * Self.slack)
        while lives().isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(lives(), [["Hello!"]])
        // A stop already recorded is not this request's (it runs until the cancel): an earlier case's request whose stop
        // came late. Only one recorded from here on counts.
        let earlier = StreamStub.stopped.count
        let asked = Date()
        XCTAssertTrue(t.cancel("b1/a1"))
        XCTAssertFalse(t.cancel("b1/a1"), "known once")
        let seen = answers.count
        // The loader calls the stub's stopLoading on its own thread some time after the cancel, and nothing bounds when.
        // The case polls for the stop well past the bound, so a late stop fails the bound with its time and only a stop
        // that had not come when the poll ended fails the unwrap.
        let patience = 3 * Self.slack
        let stopping = asked.addingTimeInterval(patience)
        while StreamStub.stopped.count == earlier, Date() < stopping { try await Task.sleep(nanoseconds: 5_000_000) }
        let stop = try XCTUnwrap(StreamStub.stopped.dropFirst(earlier).first, "the request was stopped: no stopLoading within \(patience) s of the cancel")
        // Every run says what the stop took, a passing one too: with CI the bound is 2.5 s, and a stop late by less than
        // that passes, with only this line to show it (in the run's log; no failure line, so no annotation).
        let took = stop.timeIntervalSince(asked)
        print("StreamTransportTests: the stub's stopLoading came \(String(format: "%.4f", took)) s after the cancel (the bound: \(0.25 * Self.slack) s)")
        XCTAssertLessThan(took, 0.25 * Self.slack, "at once: the stub's stopLoading came \(took) s after the cancel")
        // An answer that slipped past the cancel would come in this time: none may.
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(answers.count, seen, "nothing after the cancel")
        XCTAssertEqual(backgroundEnded, [7])
        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines[0].hasSuffix("outcome cancelled"), lines[0])
    }

    /// D6: the total timer (from the start) and URLSession's idle bound, on short values: `timeout` and `idle`.
    func testTheTotalAndIdleTimers() async throws {
        let text = try sse("F01")
        StreamStub.reset([.sse(String(text.prefix(200)), end: .hang)])
        let t = transport()
        start(t, try call(idleMs: 60_000, totalMs: 400))
        let started = Date()
        guard case .fail(_, .timeout, nil) = try await final() else { return XCTFail("total: \(answers.map(\.summary))") }
        XCTAssertLessThan(Date().timeIntervalSince(started), 3 * Self.slack)
        // idle: a response, then silence past idleMs
        StreamStub.reset([.sse(String(text.prefix(200)), end: .hang)])
        answers = []
        lines = []
        start(t, try call(idleMs: 500, totalMs: 60_000))
        guard case .fail(_, let reason, nil) = try await final(within: 20) else { return XCTFail("idle") }
        XCTAssertEqual(reason, .idle, "URLSession's own idle bound")
        checkNoKey()
    }

    /// D3: a refusal after output, and a fallback block after output, retract the live text and send the page's body again
    /// without stream; that answer is handed through as it came, the total timer still the attempt's.
    func testD3ReissuesTheBodyWithoutStreamAndHandsThatAnswerThrough() async throws {
        let plain = #"{"id":"msg_2","type":"message","role":"assistant","content":[{"type":"text","text":"Re-issued."}],"model":"claude-sonnet-5","stop_reason":"end_turn","stop_sequence":null,"usage":{"input_tokens":25,"output_tokens":3}}"#
        for name in ["F47", "F48"] {
            var json = StreamStub.Reply()
            json.headers = ["content-type": "application/json", "request-id": "req_2"]
            json.chunks = [(0, Data(plain.utf8))]
            // the stream goes on once its words have reached the page: read whole at once (the main thread late), a stream
            // whose fallback block is in it shows none, and none are taken back
            let text = try sse(name)
            let delta = try XCTUnwrap(text.range(of: "text_delta"))
            let words = try XCTUnwrap(text.range(of: "\n\n", range: delta.upperBound ..< text.endIndex)).upperBound
            var stream = StreamStub.Reply.sse(text, chunk: 64, every: 0.002)
            stream.holdBefore = [text[..<words].utf8.count / 64 + 1]
            StreamStub.reset([stream, json])
            answers = []
            lines = []
            let t = transport()
            let c = try call()
            start(t, c)
            try await firstLive()
            StreamStub.open()
            guard case .done(_, 200, let headers, let body) = try await final() else { return XCTFail(name) }
            XCTAssertEqual(body, plain, "\(name): the re-issue's answer as it came")
            XCTAssertEqual(headers["request-id"], "req_2")
            XCTAssertEqual(StreamStub.requests.count, 2, name)
            XCTAssertEqual(StreamStub.requests.last.map { String(decoding: $0.body, as: UTF8.self) }, c.body, "\(name): the page's body as it was")
            XCTAssertEqual(StreamStub.requests.last?.headers["x-api-key"], canary)
            XCTAssertEqual(lives().last, [], "\(name): the live text retracted")
            XCTAssertTrue(lines.first?.contains("after re-issue") == true, lines.first ?? "")
            checkNoKey()
        }
    }

    /// Live text is coalesced: deltas a millisecond apart reach the page at most once per liveEvery, plus once at each text
    /// block's stop, and the last live answer is the reply's whole text.
    func testLiveAnswersAreCoalesced() async throws {
        var events = #"event: message_start"# + "\n" + #"data: {"type":"message_start","message":{"id":"m","type":"message","role":"assistant","content":[],"model":"x","stop_reason":null,"stop_sequence":null,"usage":{"input_tokens":1,"output_tokens":1}}}"# + "\n\n"
        events += "event: content_block_start\ndata: {\"type\":\"content_block_start\",\"index\":0,\"content_block\":{\"type\":\"text\",\"text\":\"\"}}\n\n"
        for i in 0 ..< 120 {
            events += "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\"w\(i) \"}}\n\n"
        }
        events += "event: content_block_stop\ndata: {\"type\":\"content_block_stop\",\"index\":0}\n\n"
        events += "event: message_delta\ndata: {\"type\":\"message_delta\",\"delta\":{\"stop_reason\":\"end_turn\",\"stop_sequence\":null},\"usage\":{\"output_tokens\":240}}\n\n"
        events += "event: message_stop\ndata: {\"type\":\"message_stop\"}\n\n"
        let perDelta = 128
        StreamStub.reset([.sse(events, chunk: perDelta, every: 0.001)])
        let t = transport(liveEvery: 0.05)
        start(t, try call())
        guard case .done(_, 200, _, _) = try await final() else { return XCTFail("done") }
        let l = lives()
        XCTAssertGreaterThan(l.count, 0)
        XCTAssertLessThan(l.count, 40, "far fewer live answers than deltas: \(l.count)")
        let whole = (0 ..< 120).map { "w\($0) " }.joined()
        XCTAssertEqual(l.last, [whole], "the text block's stop sends its whole text")
        let seqs = answers.compactMap { if case .live(_, let s, _) = $0 { return s } else { return nil } }
        XCTAssertEqual(seqs, Array(1 ... seqs.count), "seq rises by one per live answer")
        // transport-1: at most one live answer every liveEvery; only the block's stop (the last) may come sooner
        let at = zip(answers, answerTimes).compactMap { a, d -> Date? in if case .live = a { return d } else { return nil } }
        XCTAssertEqual(at.count, l.count)
        for i in 1 ..< max(1, at.count - 1) {
            XCTAssertGreaterThanOrEqual(at[i].timeIntervalSince(at[i - 1]), 0.05 - 0.003,
                                        "live answer \(i + 1) of \(at.count) came \(at[i].timeIntervalSince(at[i - 1])) s after the one before")
        }
    }

    /// transport-1: text that changed less than liveEvery after the last live answer, with nothing after it (no block's
    /// stop, no more bytes), goes when liveEvery has passed: the trailing timer alone brings it to the page.
    func testTextThatComesTooSoonAfterALiveAnswerGoesOnItsTimer() async throws {
        var head = #"event: message_start"# + "\n" + #"data: {"type":"message_start","message":{"id":"m","type":"message","role":"assistant","content":[],"model":"x","stop_reason":null,"stop_sequence":null,"usage":{"input_tokens":1,"output_tokens":1}}}"# + "\n\n"
        head += "event: content_block_start\ndata: {\"type\":\"content_block_start\",\"index\":0,\"content_block\":{\"type\":\"text\",\"text\":\"\"}}\n\n"
        head += "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\"Hello\"}}\n\n"
        let more = "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\" world\"}}\n\n"
        var r = StreamStub.Reply()
        r.chunks = [(0, Data(head.utf8)), (0, Data(more.utf8))]
        r.holdBefore = [1]   // the second delta waits until the case has heard the first live answer
        r.end = .hang
        StreamStub.reset([r])
        let every: TimeInterval = 0.3
        let t = transport(liveEvery: every)
        start(t, try call())
        var deadline = Date().addingTimeInterval(10 * Self.slack)
        while lives().isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 2_000_000) }
        XCTAssertEqual(lives(), [["Hello"]], "the first text goes at once")
        StreamStub.open()
        deadline = Date().addingTimeInterval(3 * Self.slack)
        while lives().count < 2, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(lives(), [["Hello"], ["Hello world"]], "the newer text came on the timer: nothing else came after it")
        if answerTimes.count >= 2 {
            let gap = answerTimes[1].timeIntervalSince(answerTimes[0])
            XCTAssertGreaterThanOrEqual(gap, every - 0.003, "not before liveEvery: \(gap) s")
            XCTAssertLessThan(gap, every + 0.5 * Self.slack, "but when it has passed: \(gap) s")
        }
        XCTAssertTrue(answers.allSatisfy { !$0.isFinal }, "the stream is still open")
        XCTAssertTrue(t.cancel("b1/a1"))
    }

    /// privacy-1, D9: whatever configuration the transport is given (here the default one, with the shared URL cache,
    /// cookie store and credential store), each attempt's session keeps nothing: no URL cache, no cookie store, no
    /// credential store, no cookies set or sent, every request read from the network. The key and the conversation never
    /// reach Library/Caches or Library/Cookies.
    func testEachAttemptsSessionKeepsNothing() {
        let given = URLSessionConfiguration.default
        given.urlCache = URLCache(memoryCapacity: 1 << 20, diskCapacity: 1 << 20)
        given.httpCookieStorage = HTTPCookieStorage.shared
        given.urlCredentialStorage = URLCredentialStorage.shared
        given.httpShouldSetCookies = true
        given.requestCachePolicy = .returnCacheDataElseLoad
        let t = URLStreamTransport(configuration: given, logger: { _ in }, background: .init(begin: { _, _ in 1 }, end: { _ in }),
                                   presence: .init(state: { .active }, center: NotificationCenter()))
        let c = t.sessionConfiguration(idle: 30, total: 60)
        XCTAssertNil(c.urlCache, "no URL cache")
        XCTAssertNil(c.httpCookieStorage, "no cookie store")
        XCTAssertNil(c.urlCredentialStorage, "no credential store")
        XCTAssertFalse(c.httpShouldSetCookies, "no cookies set or sent")
        XCTAssertEqual(c.requestCachePolicy, .reloadIgnoringLocalAndRemoteCacheData, "every request from the network")
        XCTAssertEqual(c.timeoutIntervalForRequest, 30, "the idle bound")
        XCTAssertNotNil(given.urlCache, "the given configuration is copied, never changed")
        // a session made from it holds none either (what URLSession itself reads)
        let s = URLSession(configuration: c)
        XCTAssertNil(s.configuration.urlCache)
        XCTAssertNil(s.configuration.httpCookieStorage)
        XCTAssertNil(s.configuration.urlCredentialStorage)
        s.invalidateAndCancel()
    }

    /// F48 cut where its fallback block starts (`holdBefore`: the decision waits for the case), the rest after it.
    private func fallbackHeld(_ name: String = "F48") throws -> StreamStub.Reply {
        let text = try sse(name)
        let cut = try XCTUnwrap(text.range(of: #"event: content_block_start"# + "\n" + #"data: {"type": "content_block_start", "index": 2, "content_block": {"type": "fallback""#))
        var r = StreamStub.Reply()
        r.chunks = [(0, Data(text[..<cut.lowerBound].utf8)), (0, Data(text[cut.lowerBound...].utf8))]
        r.holdBefore = [1]
        return r
    }

    /// transport-1, D6: the attempt has one total timer, from its start; D3's re-issue neither restarts it nor lets it go.
    /// The fallback block comes 400 ms in, the re-issue's server never answers: the attempt ends `timeout` at the total
    /// (700 ms) from the start, not 700 ms after the re-issue (1.1 s), and not at the idle bound. Every time here is in
    /// units of the slack (on CI the block comes 4 s in and the total is 7 s), so a stalled runner's late sleep cannot
    /// reach the total before the re-issue goes.
    func testTheTotalTimerRunsThroughD3sReissue() async throws {
        let unit = Self.slack
        var silent = StreamStub.Reply()
        silent.noResponse = true
        StreamStub.reset([try fallbackHeld(), silent])
        let t = transport()
        let started = Date()
        start(t, try call(idleMs: 30_000, totalMs: Int(700 * unit)))
        try await Task.sleep(nanoseconds: UInt64(400_000_000 * unit))
        StreamStub.open()
        guard case .fail(_, .timeout, nil) = try await final(within: 3) else { return XCTFail("timeout: \(answers.map(\.summary))") }
        let took = Date().timeIntervalSince(started)
        XCTAssertEqual(StreamStub.requests.count, 2, "the re-issue went")
        let reissued = try XCTUnwrap(StreamStub.requests.last).at.timeIntervalSince(started)
        XCTAssertGreaterThan(reissued, 0.35 * unit, "the re-issue went after the held fallback block: \(reissued) s")
        XCTAssertGreaterThanOrEqual(took, 0.69 * unit, "not before the total: \(took) s")
        XCTAssertLessThan(took, 0.98 * unit, "the total counted from the attempt's start, not from the re-issue at \(reissued) s: \(took) s")
        XCTAssertTrue(lines.first?.contains("timeout") == true, lines.first ?? "")
        checkNoKey()
    }

    /// transport-1, D3: at a fallback block the stream is cancelled at once, before its re-issue goes (else it runs on to its
    /// end beside the re-issue, and the owner pays for both). The stream's own server would send more 5 s later and never
    /// end; the re-issue's answer comes 300 ms after its request (times the slack: the stop must be seen before it lands).
    func testD3CancelsTheStreamAtOnce() async throws {
        let plain = #"{"id":"msg_2","type":"message","role":"assistant","content":[{"type":"text","text":"Re-issued."}],"model":"claude-sonnet-5","stop_reason":"end_turn","stop_sequence":null,"usage":{"input_tokens":25,"output_tokens":3}}"#
        var stream = StreamStub.Reply.sse(try sse("F48"), end: .hang)
        stream.chunks.append((5, Data("event: ping\ndata: {\"type\":\"ping\"}\n\n".utf8)))
        var json = StreamStub.Reply()
        json.headers = ["content-type": "application/json", "request-id": "req_2"]
        json.chunks = [(0.3 * Self.slack, Data(plain.utf8))]
        StreamStub.reset([stream, json])
        let t = transport()
        start(t, try call())
        guard case .done(_, 200, _, let body) = try await final() else { return XCTFail("done: \(answers.map(\.summary))") }
        let done = Date()
        XCTAssertEqual(body, plain)
        let requests = StreamStub.requests
        XCTAssertEqual(requests.count, 2, "the re-issue went")
        let stop = try XCTUnwrap(StreamStub.stopped.first, "the stream was stopped")
        XCTAssertLessThan(stop.timeIntervalSince(try XCTUnwrap(requests.last).at), 0.1 * Self.slack,
                          "the stream stopped when its re-issue went, not later: \(stop.timeIntervalSince(requests[1].at)) s after it")
        XCTAssertLessThan(stop, done.addingTimeInterval(-0.15 * Self.slack), "long before the attempt's end")
        checkNoKey()
    }

    /// An error event and a cut stream: live text shown before them is retracted, then the error's status (529) or
    /// `incomplete`. Round D: the error event's case is held for both of the loader's timings. When the text reached
    /// the page before the error came (the stub holds the error until the case has heard the text), it is taken back
    /// with `texts: []` before the 529; when the loader hands the whole stream over in one read (as it does when the
    /// main queue was busy while the chunks came: under load in round C's gate), no text was shown, so nothing is taken
    /// back (D11: only what was shown is retracted), and the 529 is the only answer.
    func testAnErrorEventAndACutStream() async throws {
        let f37 = try sse("F37")
        let cut = try XCTUnwrap(f37.range(of: "event: error"))
        var held = StreamStub.Reply()
        held.chunks = [(0, Data(f37[..<cut.lowerBound].utf8)), (0, Data(f37[cut.lowerBound...].utf8))]
        held.holdBefore = [1]
        StreamStub.reset([held])
        let t = transport()
        start(t, try call())
        try await firstLive()
        XCTAssertEqual(lives(), [["Hello"]], "the text before the error reached the page")
        StreamStub.open()
        guard case .done(_, 529, _, let body) = try await final() else { return XCTFail("529: \(answers.map(\.summary))") }
        XCTAssertEqual(body, try fixture("F37")["errorBody"]?.string)
        XCTAssertEqual(lives(), [["Hello"], []], "retracted, after the text and before the 529")
        XCTAssertEqual(answers.count, 3)
        // the whole stream in one read: no text was shown, none is taken back
        StreamStub.reset([.sse(f37)])
        answers = []
        start(t, try call())
        guard case .done(_, 529, _, let whole) = try await final() else { return XCTFail("529 in one read: \(answers.map(\.summary))") }
        XCTAssertEqual(whole, try fixture("F37")["errorBody"]?.string)
        XCTAssertEqual(lives(), [], "nothing was shown, so nothing is retracted: \(answers.map(\.summary))")
        XCTAssertEqual(answers.count, 1, "the 529 alone")
        StreamStub.reset([.sse(try sse("F13"))])
        answers = []
        start(t, try call())
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("incomplete: \(answers.map(\.summary))") }
        XCTAssertEqual(lives().last, [], "retracted")
        // a connection lost after the headers is incomplete, one lost before any response is network (N-R6: a scripted
        // loss before the headers, not a request nobody scripted)
        StreamStub.reset([.sse(String(try sse("F01").prefix(120)), end: .fail(.networkConnectionLost))])
        answers = []
        start(t, try call())
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("lost after the headers") }
        var lost = StreamStub.Reply()
        lost.failBefore = .networkConnectionLost
        StreamStub.reset([lost])
        answers = []
        lines = []
        start(t, try call())
        guard case .fail(_, .network, nil) = try await final() else { return XCTFail("no response: \(answers.map(\.summary))") }
        XCTAssertTrue(lives().isEmpty)
        checkNoKey()
    }

    /// Waits until the stub has been asked (and its answer had a moment to start).
    private func asked(_ n: Int = 1) async throws {
        let deadline = Date().addingTimeInterval(10 * Self.slack)
        while StreamStub.requests.count < n, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(StreamStub.requests.count, n, "the stub was asked")
        try await Task.sleep(nanoseconds: 100_000_000)
    }

    /// Waits until a live answer came.
    private func firstLive() async throws {
        let deadline = Date().addingTimeInterval(10 * Self.slack)
        while lives().isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertFalse(lives().isEmpty, "a live answer came")
    }

    /// Waits until the open attempt has read every byte of `reply` (its own count, private to it, so read by reflection):
    /// a live answer shows only that some words were read, not message_stop.
    private func readWhole(_ reply: StreamStub.Reply, _ t: URLStreamTransport) async throws {
        let all = reply.chunks.reduce(0) { $0 + $1.data.count }
        func read() -> Int? {
            let open = Mirror(reflecting: t).descendant("attempts") as? [String: StreamAttempt]
            return open?["b1/a1"].flatMap { Mirror(reflecting: $0).descendant("bytes") as? Int }
        }
        let deadline = Date().addingTimeInterval(10 * Self.slack)
        while read() != all, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(read(), all, "the attempt read the whole reply (nil: no attempt open, or its count was renamed)")
    }

    /// F-B (N-R2, N-R6): the background task's expiry ends the attempt `background`, before any response and after one;
    /// the request goes, the live text is taken back and the background task ends.
    func testTheBackgroundTasksExpiryEndsTheAttemptBeforeAndAfterAResponse() async throws {
        // before any response: the server is still thinking
        var thinking = StreamStub.Reply()
        thinking.noResponse = true
        StreamStub.reset([thinking])
        let t = transport()
        start(t, try call())
        try await asked()
        try XCTUnwrap(expired, "a background task was begun")()
        guard case .fail(_, .background, nil) = try await final() else { return XCTFail("before a response: \(answers.map(\.summary))") }
        XCTAssertTrue(lives().isEmpty)
        XCTAssertEqual(backgroundEnded, [7])
        let stopping = Date().addingTimeInterval(2 * Self.slack)
        while StreamStub.stopped.isEmpty, Date() < stopping { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertNotNil(StreamStub.stopped.first, "the request was stopped")
        XCTAssertTrue(lines.first?.hasSuffix("outcome fail background (background time ran out before any response)") == true, lines.first ?? "")
        checkNoKey()
        // after a response began, its words shown
        let f01 = try sse("F01")
        let words = String(f01[..<(try XCTUnwrap(f01.range(of: "event: content_block_stop"))).lowerBound])
        StreamStub.reset([.sse(words, end: .hang)])
        answers = []
        lines = []
        backgroundEnded = []
        expired = nil
        start(t, try call())
        try await firstLive()
        try XCTUnwrap(expired)()
        guard case .fail(_, .background, nil) = try await final() else { return XCTFail("after a response: \(answers.map(\.summary))") }
        XCTAssertEqual(lives().last, [], "the live text taken back")
        XCTAssertEqual(backgroundEnded, [7])
        XCTAssertTrue(lines.first?.hasSuffix("outcome fail background (background time ran out after the response began)") == true, lines.first ?? "")
        checkNoKey()
    }

    /// Build 64 (S1, transport-2): a stream that reached message_stop lands as its message (one done 200, its words never
    /// taken back) whatever ends the connection after it; only the message is taken, never D3's re-issue.
    func testAStreamThatReachedMessageStopLandsWhateverEndsTheConnection() async throws {
        let t = transport()
        // (1) the connection lost after message_stop: the message, not incomplete
        let f01 = try sse("F01")
        let cut = StreamStub.Reply.sse(f01, chunk: 40, end: .fail(.networkConnectionLost), holdEnd: true)
        StreamStub.reset([cut])
        start(t, try call())
        try await readWhole(cut, t)
        StreamStub.open()
        guard case .done(_, 200, _, let body) = try await final() else { return XCTFail("(1): \(answers.map(\.summary))") }
        XCTAssertEqual(try JSONText.parse(body), try fixture("F01")["message"])
        XCTAssertFalse(lives().contains([]), "(1): the words never taken back")
        XCTAssertTrue(lines.first?.contains("outcome message (after incomplete: ") == true, lines.first ?? "")
        XCTAssertEqual(StreamStub.requests.count, 1)
        XCTAssertEqual(backgroundEnded, [7])
        // (1b) lost while the app was away, reported after it came back: the message, not background
        var dropped = StreamStub.Reply()
        dropped.chunks = [(0, Data(f01.utf8))]
        dropped.end = .fail(.networkConnectionLost)
        dropped.holdBefore = [1]   // the loss is reported after the leave and the return
        StreamStub.reset([dropped])
        answers = []
        lines = []
        backgroundEnded = []
        expired = nil
        start(t, try call())
        try await firstLive()
        leaveAndComeBack()
        StreamStub.open()
        guard case .done(_, 200, _, let b1b) = try await final() else { return XCTFail("(1b): \(answers.map(\.summary))") }
        XCTAssertEqual(try JSONText.parse(b1b), try fixture("F01")["message"])
        XCTAssertFalse(lives().contains([]), "(1b): the words never taken back")
        // (2) the total timer after message_stop: the message, not timeout
        StreamStub.reset([.sse(f01, end: .hang)])
        answers = []
        lines = []
        backgroundEnded = []
        expired = nil
        let total = Int(700 * Self.slack)   // times the slack: the reply's bytes have been read when it runs out
        start(t, try call(totalMs: total))
        guard case .done(_, 200, _, let b2) = try await final() else { return XCTFail("(2): \(answers.map(\.summary))") }
        XCTAssertEqual(try JSONText.parse(b2), try fixture("F01")["message"])
        XCTAssertTrue(lines.first?.contains("outcome message (after timeout: total \(total) ms)") == true, lines.first ?? "")
        // (3) the background task's expiry after message_stop: the message, not background
        StreamStub.reset([.sse(f01, end: .hang)])
        answers = []
        lines = []
        backgroundEnded = []
        expired = nil
        start(t, try call())
        try await firstLive()
        try XCTUnwrap(expired)()
        guard case .done(_, 200, _, let b3) = try await final() else { return XCTFail("(3): \(answers.map(\.summary))") }
        XCTAssertEqual(try JSONText.parse(b3), try fixture("F01")["message"])
        XCTAssertTrue(lines.first?.contains("outcome message (after background: background time ran out after the response began)") == true,
                      lines.first ?? "")
        XCTAssertEqual(backgroundEnded, [7])
        // (4) a refusal after output (F47) that reached message_stop, then a lost connection: incomplete, and no re-issue
        let refused = StreamStub.Reply.sse(try sse("F47"), end: .fail(.networkConnectionLost), holdEnd: true)
        StreamStub.reset([refused])
        answers = []
        lines = []
        backgroundEnded = []
        expired = nil
        start(t, try call())
        try await readWhole(refused, t)
        StreamStub.open()
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("(4): \(answers.map(\.summary))") }
        XCTAssertEqual(StreamStub.requests.count, 1, "(4): no re-issue went")
        XCTAssertEqual(lives().last, [], "(4): the live text taken back")
        // (5) message_stop with no blank line after it (F09), then a lost connection: the message
        let unended = StreamStub.Reply.sse(try sse("F09"), end: .fail(.networkConnectionLost), holdEnd: true)
        StreamStub.reset([unended])
        answers = []
        lines = []
        backgroundEnded = []
        expired = nil
        start(t, try call())
        try await readWhole(unended, t)
        StreamStub.open()
        guard case .done(_, 200, _, let b5) = try await final() else { return XCTFail("(5): \(answers.map(\.summary))") }
        XCTAssertEqual(try JSONText.parse(b5), try fixture("F09")["message"])
        checkNoKey()
    }

    /// F-B (N-R2): an attempt that fails after the app was in the background during it, with nothing since the app came
    /// back, ends `background` (never `incomplete`, `network` or `idle`); one whose stream went on after the return fails
    /// as the network says.
    func testAFailureAfterTimeInTheBackgroundIsTheBackgrounds() async throws {
        let text = try sse("F01")
        let cut = try XCTUnwrap(text.range(of: "event: content_block_stop"))
        let head = Data(text[..<cut.lowerBound].utf8)
        let t = transport()
        // a connection lost while the app was away, reported after it came back: background
        var dropped = StreamStub.Reply()
        dropped.chunks = [(0, head)]
        dropped.end = .fail(.networkConnectionLost)
        dropped.holdBefore = [1]   // the loss is reported after the leave and the return
        StreamStub.reset([dropped])
        start(t, try call())
        try await firstLive()
        leaveAndComeBack()
        StreamStub.open()
        guard case .fail(_, .background, nil) = try await final() else { return XCTFail("lost while away: \(answers.map(\.summary))") }
        XCTAssertEqual(lives().last, [], "the live text taken back")
        XCTAssertTrue(lines.first?.contains("fail background (incomplete after time in the background") == true, lines.first ?? "")
        // the stream went on after the return, then the connection was lost: incomplete, as ever
        var resumed = StreamStub.Reply()
        resumed.chunks = [(0, head), (0, Data("event: ping\ndata: {\"type\":\"ping\"}\n\n".utf8))]
        resumed.end = .fail(.networkConnectionLost)
        resumed.holdBefore = [1, 2]   // the ping after the return, the loss once the ping was read
        StreamStub.reset([resumed])
        answers = []
        lines = []
        start(t, try call())
        try await firstLive()
        leaveAndComeBack()
        let before = marks
        StreamStub.open()
        let read = try await readPast(before)
        XCTAssertTrue(read, "the ping was read after the return")
        StreamStub.open()
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("lost after progress: \(answers.map(\.summary))") }
        // started while the app was in the background, lost before any response: background, not network
        app(.inactive)
        app(.background)
        var lost = StreamStub.Reply()
        lost.failBefore = .notConnectedToInternet
        StreamStub.reset([lost])
        answers = []
        start(t, try call())
        guard case .fail(_, .background, nil) = try await final() else { return XCTFail("no response while away: \(answers.map(\.summary))") }
        // the idle bound running out while the app was away: background, not idle (the bound times the slack: it runs out
        // after the leave)
        app(.active)
        StreamStub.reset([.sse(String(text.prefix(200)), end: .hang)])
        answers = []
        start(t, try call(idleMs: Int(600 * Self.slack), totalMs: 60_000))
        try await asked(1)
        app(.inactive)
        app(.background)
        guard case .fail(_, .background, nil) = try await final(within: 20) else { return XCTFail("idle while away: \(answers.map(\.summary))") }
        // the same with the app active throughout: idle
        app(.active)
        StreamStub.reset([.sse(String(text.prefix(200)), end: .hang)])
        answers = []
        start(t, try call(idleMs: 600, totalMs: 60_000))
        guard case .fail(_, .idle, nil) = try await final(within: 20) else { return XCTFail("idle: \(answers.map(\.summary))") }
    }

    /// Waits until the attempt read more than `marks` chunks (each chunk it reads is fed inside its `mark`, and nothing
    /// else marks while the text does not change). False when none came in `seconds` times the slack.
    private func readPast(_ marks: Int, within seconds: TimeInterval = 5) async throws -> Bool {
        let deadline = Date().addingTimeInterval(seconds * Self.slack)
        while self.marks <= marks, Date() < deadline { try await Task.sleep(nanoseconds: 2_000_000) }
        return self.marks > marks
    }

    /// Round C, C-N1: a byte that arrives while the app is still in the background does not clear `away` (only one after
    /// the return does): a ping read while away, then a return with nothing more and the connection lost, is the
    /// background's; and so is the same loss reported while the app is still in the background.
    func testBytesReadWhileTheAppIsStillInTheBackgroundKeepItTheBackgrounds() async throws {
        let text = try sse("F01")
        let head = Data(text[..<(try XCTUnwrap(text.range(of: "event: content_block_stop"))).lowerBound].utf8)
        let ping = Data("event: ping\ndata: {\"type\":\"ping\"}\n\n".utf8)
        let t = transport()
        for back in [true, false] {
            let label = back ? "lost after the return" : "lost while still away"
            var r = StreamStub.Reply()
            r.chunks = [(0, head), (0, ping)]
            r.end = .fail(.networkConnectionLost)
            r.holdBefore = [1, 2]   // the ping once the app has left, the loss once the case has seen the ping read
            StreamStub.reset([r])
            answers = []
            lines = []
            app(.active)
            start(t, try call())
            try await firstLive()
            app(.inactive)
            app(.background)
            let before = marks
            StreamStub.open()
            let read = try await readPast(before)
            XCTAssertTrue(read, "\(label): the ping was read while the app was in the background")
            XCTAssertFalse(answers.contains(where: \.isFinal), "\(label): the loss is still to come")
            if back {
                // back with no further byte: the ping came while the app was away, so it does not count
                state = .inactive
                center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
                app(.active)
            }
            StreamStub.open()
            guard case .fail(_, .background, nil) = try await final() else {
                XCTFail("\(label): \(answers.map(\.summary))")   // each case reports alone
                continue
            }
            XCTAssertEqual(lives().last, [], "\(label): the live text taken back")
            XCTAssertTrue(lines.first?.contains("fail background (incomplete after time in the background") == true, "\(label): \(lines.first ?? "")")
            XCTAssertEqual(lines.count, 1, label)
        }
    }

    /// Round C, C-N2: the total timer that runs out after time in the background, with nothing since the return, ends the
    /// attempt `background` (as the network, the stream and the idle bound do), whether the app came back or not; one
    /// that runs out with the app active throughout stays `timeout`.
    func testTheTotalTimerAfterTimeInTheBackgroundIsTheBackgrounds() async throws {
        let text = try sse("F01")
        let head = String(text[..<(try XCTUnwrap(text.range(of: "event: content_block_stop"))).lowerBound])
        let t = transport()
        let total = Int(700 * Self.slack)   // times the slack: it runs out after the leave
        for back in [false, true] {
            let label = back ? "back before it ran out" : "still away when it ran out"
            StreamStub.reset([.sse(head, end: .hang)])
            answers = []
            lines = []
            app(.active)
            start(t, try call(idleMs: 60_000, totalMs: total))
            try await firstLive()
            if back { leaveAndComeBack() } else {
                app(.inactive)
                app(.background)
            }
            guard case .fail(_, .background, nil) = try await final() else {
                XCTFail("\(label): \(answers.map(\.summary))")   // each case reports alone
                continue
            }
            XCTAssertEqual(lives().last, [], "\(label): the live text taken back")
            XCTAssertTrue(lines.first?.contains("fail background (timeout after time in the background: total \(total) ms)") == true,
                          "\(label): \(lines.first ?? "")")
        }
        // the app active throughout: timeout
        app(.active)
        StreamStub.reset([.sse(head, end: .hang)])
        answers = []
        lines = []
        start(t, try call(idleMs: 60_000, totalMs: total))
        try await firstLive()
        guard case .fail(_, .timeout, nil) = try await final() else { return XCTFail("active throughout: \(answers.map(\.summary))") }
        XCTAssertTrue(lines.first?.hasSuffix("outcome fail timeout (total \(total) ms)") == true, lines.first ?? "")
        checkNoKey()
    }

    /// N-R5: while the app is not active no live answer goes (none into a web view that may be suspended); the newest
    /// text goes once at the return to active, and a reply that lands while the app is away sends its newest text just
    /// before the final answer.
    func testLiveAnswersAreHeldWhileTheAppIsNotActive() async throws {
        func stream(_ words: Int) -> String {
            var e = #"event: message_start"# + "\n" + #"data: {"type":"message_start","message":{"id":"m","type":"message","role":"assistant","content":[],"model":"x","stop_reason":null,"stop_sequence":null,"usage":{"input_tokens":1,"output_tokens":1}}}"# + "\n\n"
            e += "event: content_block_start\ndata: {\"type\":\"content_block_start\",\"index\":0,\"content_block\":{\"type\":\"text\",\"text\":\"\"}}\n\n"
            for i in 0 ..< words {
                e += "event: content_block_delta\ndata: {\"type\":\"content_block_delta\",\"index\":0,\"delta\":{\"type\":\"text_delta\",\"text\":\"w\(i) \"}}\n\n"
            }
            e += "event: content_block_stop\ndata: {\"type\":\"content_block_stop\",\"index\":0}\n\n"
            e += "event: message_delta\ndata: {\"type\":\"message_delta\",\"delta\":{\"stop_reason\":\"end_turn\",\"stop_sequence\":null},\"usage\":{\"output_tokens\":9}}\n\n"
            return e + "event: message_stop\ndata: {\"type\":\"message_stop\"}\n\n"
        }
        let whole = (0 ..< 60).map { "w\($0) " }.joined()
        let events = stream(60)
        // one delta per chunk, 15 ms apart: about a second of words (times the slack: still being written after the case
        // has heard the first words and left)
        let deltas = events.components(separatedBy: "\n\n").filter { !$0.isEmpty }.map { $0 + "\n\n" }
        var r = StreamStub.Reply()
        r.chunks = deltas.map { (0.015 * Self.slack, Data($0.utf8)) }
        StreamStub.reset([r])
        let t = transport(liveEvery: 0.02)
        start(t, try call())
        try await firstLive()
        app(.inactive)
        let before = lives().count
        let shownBefore = lives().last ?? []
        try await Task.sleep(nanoseconds: UInt64(300_000_000 * Self.slack))   // in step with the chunks: newer words come meanwhile
        XCTAssertEqual(lives().count, before, "nothing goes while the app is not active")
        XCTAssertFalse(answers.contains(where: \.isFinal), "the reply is still being written")
        app(.active)
        XCTAssertEqual(lives().count, before + 1, "one live answer at the return, at once")
        let back = try XCTUnwrap(lives().last?.first)
        XCTAssertGreaterThan(back.count, shownBefore.first?.count ?? 0, "the newest text: \(back)")
        XCTAssertTrue(whole.hasPrefix(back), back)
        guard case .done(_, 200, _, _) = try await final() else { return XCTFail("done") }
        XCTAssertEqual(lives().last, [whole])
        // away when the reply lands: nothing after the leave, then the newest text just before the final answer
        StreamStub.reset([r])
        answers = []
        start(t, try call())
        try await firstLive()
        app(.inactive)
        app(.background)
        let held = answers.count
        guard case .done(_, 200, _, let body) = try await final() else { return XCTFail("done while away: \(answers.map(\.summary))") }
        XCTAssertEqual(answers.count, held + 2, "one live answer, then the final: \(answers.dropFirst(held).map(\.summary))")
        guard case .live(_, _, let texts) = answers[held] else { return XCTFail("\(answers[held].summary)") }
        XCTAssertEqual(texts, [whole], "the newest text, just before the final answer")
        XCTAssertTrue(body.contains(whole.trimmingCharacters(in: .whitespaces)))
        let seqs = answers.compactMap { if case .live(_, let s, _) = $0 { return s } else { return nil } }
        XCTAssertEqual(seqs, Array(1 ... seqs.count), "seq still rises by one per live answer")
    }

    /// Build 64 (S5): the idle timer is off while any attempt is open and the app is active; given back when none is
    /// open or the app is not active, and only when this transport turned it off and it still reads so.
    func testThePhoneStaysAwakeWhileAnAttemptIsOpenAndTheAppIsActive() async throws {
        var thinking = StreamStub.Reply()
        thinking.noResponse = true
        let t = transport()
        // (a) two attempts open: turned off once
        StreamStub.reset([thinking, thinking])
        answers = []
        awakeSets = []
        start(t, try call())
        XCTAssertEqual(awakeSets, [true], "(a) the first attempt")
        t.start(try call(), key: "b1/a2", mark: { $0() }, answer: { [weak self] in self?.answers.append($0) })
        XCTAssertEqual(awakeSets, [true], "(a) the second attempt")
        try await asked(2)
        // (b) the app not active gives it back, active takes it again
        app(.inactive)
        app(.active)
        leaveAndComeBack()
        XCTAssertEqual(awakeSets, [true, false, true, false, true], "(b)")
        // (c) one attempt cancelled: still kept; the other ended by the background task's expiry: given back
        t.cancel("b1/a1")
        XCTAssertEqual(awakeSets, [true, false, true, false, true], "(c) one still open")
        try XCTUnwrap(expired)()
        guard case .fail(_, .background, nil) = try await final() else { return XCTFail("(c): \(answers.map(\.summary))") }
        XCTAssertEqual(awakeSets.last, false, "(c)")
        XCTAssertFalse(awake, "(c)")
        XCTAssertEqual(t.openKeys, [], "(c)")
        // (d) a whole reply and a failure: given back once its final came
        answers = []
        awakeSets = []
        StreamStub.reset([.sse(try sse("F01"))])
        start(t, try call())
        guard case .done(_, 200, _, _) = try await final() else { return XCTFail("(d) done: \(answers.map(\.summary))") }
        XCTAssertEqual(awakeSets, [true, false], "(d) done")
        var lost = StreamStub.Reply()
        lost.failBefore = .networkConnectionLost
        answers = []
        awakeSets = []
        StreamStub.reset([lost])
        start(t, try call())
        guard case .fail(_, .network, nil) = try await final() else { return XCTFail("(d) fail: \(answers.map(\.summary))") }
        XCTAssertEqual(awakeSets, [true, false], "(d) fail")
        // (e) begun in the background: not touched until the app is active
        answers = []
        awakeSets = []
        StreamStub.reset([thinking])
        state = .background
        app(.background)
        start(t, try call())
        try await asked()
        XCTAssertEqual(awakeSets, [], "(e) in the background")
        app(.active)
        XCTAssertEqual(awakeSets, [true], "(e) active")
        t.cancel("b1/a1")
        XCTAssertEqual(awakeSets, [true, false], "(e) cancelled")
        // (f) someone else's: already off, left alone
        answers = []
        awakeSets = []
        StreamStub.reset([thinking])
        awake = true
        start(t, try call())
        try await asked()
        t.cancel("b1/a1")
        XCTAssertEqual(awakeSets, [], "(f)")
        XCTAssertTrue(awake, "(f) someone else's value stands")
        // (g) changed under it: nothing written over another's value
        answers = []
        awakeSets = []
        awake = false
        StreamStub.reset([thinking])
        start(t, try call())
        try await asked()
        XCTAssertEqual(awakeSets, [true], "(g)")
        awake = false
        t.cancel("b1/a1")
        XCTAssertEqual(awakeSets, [true], "(g) nothing written over another's value")
    }
}
#endif
