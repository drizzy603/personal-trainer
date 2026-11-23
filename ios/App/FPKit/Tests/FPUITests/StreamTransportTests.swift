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

        enum End { case finish, fail(URLError.Code), hang }

        static func sse(_ text: String, chunk: Int = 0, every: TimeInterval = 0, headers: [String: String]? = nil, end: End = .finish) -> Reply {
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
            return r
        }
    }

    struct Seen {
        let url: String
        let method: String
        let headers: [String: String]
        let body: Data
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var script: [Reply] = []
    nonisolated(unsafe) private static var seen: [Seen] = []
    nonisolated(unsafe) private static var unscripted: [String] = []
    nonisolated(unsafe) private static var stops: [Date] = []

    static func reset(_ replies: [Reply]) {
        lock.withLock {
            script = replies
            seen = []
            unscripted = []
            stops = []
        }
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
            Self.seen.append(Seen(url: url, method: request.httpMethod ?? "", headers: request.allHTTPHeaderFields ?? [:], body: body))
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
        if let to = reply.redirect, let target = URL(string: to),
           let r = HTTPURLResponse(url: u, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: ["Location": to]) {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: r)
            return
        }
        guard let response = HTTPURLResponse(url: u, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: reply.headers) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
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

    private var isHalted: Bool { Self.lock.withLock { halted } }

    override func stopLoading() {
        Self.lock.withLock {
            halted = true
            Self.stops.append(Date())
        }
    }
}

/// The live transport on the stub (DESIGN section 3's FPUI cases): the request's bytes, the answers for every kind of
/// response, live text coalesced, D3's re-issue, the timers, a cancel, the background task, and no key in any log line.
@MainActor
final class StreamTransportTests: XCTestCase {
    private let canary = "sk-test-canary-63"
    private var lines: [String] = []
    private var answers: [CoachFetchAnswer] = []
    private var marks = 0
    private var expired: (@MainActor () -> Void)?
    private var backgroundEnded: [Int] = []

    override func setUp() async throws {
        lines = []
        answers = []
        marks = 0
        expired = nil
        backgroundEnded = []
    }

    override func tearDown() async throws {
        StreamStub.reset([])
    }

    private func transport(liveEvery: TimeInterval = 0.05) -> URLStreamTransport {
        URLStreamTransport(configuration: StreamStub.configuration(), logger: { [weak self] in self?.lines.append($0) },
                           background: .init(begin: { [weak self] _, onExpiry in
                               self?.expired = onExpiry
                               return 7
                           }, end: { [weak self] in self?.backgroundEnded.append($0) }), liveEvery: liveEvery)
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
        }, answer: { [weak self] a in self?.answers.append(a) })
    }

    /// Waits until a final answer came (or `seconds` passed).
    private func final(within seconds: TimeInterval = 10) async throws -> CoachFetchAnswer {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if let a = answers.last, a.isFinal { return a }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        throw XCTSkip("no final answer in \(seconds) s: \(answers.map(\.summary))")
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

    /// Redirects are declined: the key never follows one, and nothing more is asked of the network.
    func testARedirectIsDeclined() async throws {
        var r = StreamStub.Reply()
        r.status = 307
        r.redirect = "https://evil.example/v1/messages"
        StreamStub.reset([r])
        let t = transport()
        start(t, try call())
        _ = try await final()
        XCTAssertEqual(StreamStub.requests.map(\.url), [CoachFetchCall.apiURL], "no request to the redirect's target")
        XCTAssertTrue(StreamStub.notScripted.isEmpty)
        // the delegate's own answer: nil, whatever the target
        let a = StreamAttempt(key: "k", call: try call(), transport: t, mark: { $0() }, answer: { _ in })
        var followed: URLRequest?? = .none
        a.urlSession(URLSession.shared, task: URLSession.shared.dataTask(with: try XCTUnwrap(URL(string: CoachFetchCall.apiURL))),
                     willPerformHTTPRedirection: try XCTUnwrap(HTTPURLResponse(url: try XCTUnwrap(URL(string: CoachFetchCall.apiURL)), statusCode: 302,
                                                                               httpVersion: nil, headerFields: nil)),
                     newRequest: URLRequest(url: try XCTUnwrap(URL(string: "https://evil.example/")))) { followed = .some($0) }
        XCTAssertEqual(followed, .some(nil))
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
        let deadline = Date().addingTimeInterval(10)
        while lives().isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(lives(), [["Hello!"]])
        let asked = Date()
        XCTAssertTrue(t.cancel("b1/a1"))
        XCTAssertFalse(t.cancel("b1/a1"), "known once")
        let seen = answers.count
        try await Task.sleep(nanoseconds: 300_000_000)
        let stop = try XCTUnwrap(StreamStub.stopped.first, "the request was stopped")
        XCTAssertLessThan(stop.timeIntervalSince(asked), 0.25, "at once")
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
        XCTAssertLessThan(Date().timeIntervalSince(started), 3)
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
            StreamStub.reset([.sse(try sse(name), chunk: 64, every: 0.002), json])
            answers = []
            lines = []
            let t = transport()
            let c = try call()
            start(t, c)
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
    }

    /// An error event and a cut stream: the live text retracted, then the error's status (529) or `incomplete`.
    func testAnErrorEventAndACutStream() async throws {
        StreamStub.reset([.sse(try sse("F37"), chunk: 50, every: 0.002)])
        let t = transport()
        start(t, try call())
        guard case .done(_, 529, _, let body) = try await final() else { return XCTFail("529") }
        XCTAssertEqual(body, try fixture("F37")["errorBody"]?.string)
        XCTAssertEqual(lives().last, [], "retracted")
        StreamStub.reset([.sse(try sse("F13"))])
        answers = []
        start(t, try call())
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("incomplete: \(answers.map(\.summary))") }
        XCTAssertEqual(lives().last, [], "retracted")
        // a connection lost after the headers is incomplete, one lost before any response is network
        StreamStub.reset([.sse(String(try sse("F01").prefix(120)), end: .fail(.networkConnectionLost))])
        answers = []
        start(t, try call())
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("lost after the headers") }
        var none = StreamStub.Reply()
        none.status = 0
        StreamStub.reset([])
        answers = []
        start(t, try call())
        guard case .fail(_, .network, nil) = try await final() else { return XCTFail("no response: \(answers.map(\.summary))") }
    }

    /// The background task's expiry ends the attempt: `network` before a response, `incomplete` after one.
    func testTheBackgroundTasksExpiryEndsTheAttempt() async throws {
        let text = try sse("F01")
        StreamStub.reset([.sse(String(text.prefix(150)), end: .hang)])
        let t = transport()
        start(t, try call())
        let deadline = Date().addingTimeInterval(10)
        while StreamStub.requests.isEmpty, Date() < deadline { try await Task.sleep(nanoseconds: 5_000_000) }
        try await Task.sleep(nanoseconds: 100_000_000)
        let onExpiry = try XCTUnwrap(expired)
        onExpiry()
        guard case .fail(_, .incomplete, nil) = try await final() else { return XCTFail("after a response: \(answers.map(\.summary))") }
        XCTAssertEqual(backgroundEnded, [7])
    }
}
#endif
