#if os(iOS)
import Foundation
import UIKit
import os.log
import FPCore

/// The native stream transport's seat (build 63, typing replies; DESIGN section 3): what ShellBridge hands a coachFetch
/// that passed its checks. `ShellBridge.environment.coachTransport` holds one; its default sends nothing (fail closed: no
/// test and no host reaches a network unless it installs a transport), and the App installs the live one
/// (`URLStreamTransport`) beside the policy closures.
///
/// Every answer goes to `answer` on the main thread, the last one final; nothing goes after a final or after `cancel`
/// returned. `mark` runs the transport's synchronous work (a chunk's decode and assembly, D3's decision, an answer's
/// build) inside the `stream` short section (ShellBridge's marker): never a network wait.
@MainActor
public protocol CoachTransport: AnyObject {
    /// Whether this transport sends anything. False for the default: the flag carries no `features`, the status says
    /// `unavailable`, and every coachFetch is refused `off`.
    var sends: Bool { get }

    /// Starts one attempt under `key` (unique among the open attempts: the document's boot and the attempt's id).
    func start(_ call: CoachFetchCall, key: String, mark: @escaping (() -> Void) -> Void,
               answer: @escaping (CoachFetchAnswer) -> Void)

    /// Ends the attempt now: its request cancelled, no answer after this returns. True when it was open.
    @discardableResult
    func cancel(_ key: String) -> Bool
}

/// The default transport: it sends nothing and refuses every attempt `off` (the shell refuses before it is asked; this
/// answers anyone who asks anyway).
@MainActor
public final class NoTransport: CoachTransport {
    nonisolated public init() {}

    public var sends: Bool { false }

    public func start(_ call: CoachFetchCall, key: String, mark: @escaping (() -> Void) -> Void,
                      answer: @escaping (CoachFetchAnswer) -> Void) {
        answer(.refused(.off, id: call.id))
    }

    @discardableResult
    public func cancel(_ key: String) -> Bool { false }
}

/// The live transport (build 63; DESIGN D2, D3, D6, D7, D9, section 3): one URLSession data task per attempt on an
/// ephemeral session (no URL cache, no cookie store, no credential store) made from the configuration it was given (the
/// tests' stubs come in through its `protocolClasses`, never `URLProtocol.registerClass`).
///
/// - The request: POST to the call's URL (ShellBridge checked it against the allowlist), the page's headers less the
///   browser's opt-in (`CoachHeaders.forNativeRequest`), the page's body with `"stream":true,` after its `{`. Redirects
///   are declined: the 3xx is the answer, handed as it came, and the key never follows one.
/// - The answer: FPCore's `StreamReader` reads the response as it arrives (as-is, a stream, or incomplete); a stream's
///   live text goes to the page as `{t:'live'}` at most once every `liveEvery` (50 ms) and at each text block's stop,
///   `texts: []` retracting it (D3, an error event, a failure); then one final `done` or `fail`.
/// - D3: a fallback block after output (decided as it starts: the stream is cancelled at once) or a refusal after output
///   sends the page's body again without `stream`, once, and hands that answer through as it comes.
/// - D6: one total timer per attempt (`totalMs`, from the start, never restarted by the re-issue): `timeout`. The idle
///   bound is URLSession's own (`timeoutInterval` on each request and `timeoutIntervalForRequest` on the session, both
///   `idleMs`; the resource bound past the total): `URLError.timedOut` is `idle`.
/// - A background task per attempt (`beginBackgroundTask`): its expiry cancels the attempt, `network` or `incomplete` by
///   whether a response began.
/// - Synchronous work runs inside the caller's `mark` (ShellBridge's `stream` short section): each chunk's decode and
///   assembly, the end's decision, each answer's build. Never a network wait.
/// - One log line per attempt (its id, status, bytes, time and outcome) through `logger`, and nothing else: never a
///   header, the key or a body.
@MainActor
public final class URLStreamTransport: CoachTransport {
    /// The process's transport (the App installs it in every scene's ShellBridge environment).
    public static let shared = URLStreamTransport()

    /// What a background task is (tests set their own).
    public struct Background {
        public var begin: @MainActor (_ name: String, _ expired: @escaping @MainActor () -> Void) -> Int?
        public var end: @MainActor (Int) -> Void

        public init(begin: @escaping @MainActor (String, @escaping @MainActor () -> Void) -> Int?, end: @escaping @MainActor (Int) -> Void) {
            self.begin = begin
            self.end = end
        }

        /// UIKit's: about 30 s once the app is in the background, not guaranteed.
        public static var system: Background {
            Background(begin: { name, expired in
                let id = UIApplication.shared.beginBackgroundTask(withName: name) { MainActor.assumeIsolated { expired() } }
                return id == .invalid ? nil : id.rawValue
            }, end: { UIApplication.shared.endBackgroundTask(UIBackgroundTaskIdentifier(rawValue: $0)) })
        }
    }

    nonisolated static let log = Logger(subsystem: "app.kt.trainer", category: "stream")

    let configuration: URLSessionConfiguration
    let logger: (String) -> Void
    let background: Background
    let liveEvery: TimeInterval
    private var attempts: [String: StreamAttempt] = [:]

    /// `configuration`: the session's (a copy per attempt, made ephemeral); `logger`: the one line per attempt;
    /// `liveEvery`: the live answers' least spacing.
    public init(configuration: URLSessionConfiguration = .ephemeral, logger: ((String) -> Void)? = nil, background: Background? = nil,
                liveEvery: TimeInterval = 0.05) {
        self.configuration = configuration
        self.logger = logger ?? { URLStreamTransport.log.notice("\($0, privacy: .public)") }
        self.background = background ?? .system
        self.liveEvery = liveEvery
    }

    public var sends: Bool { true }

    /// Attempts open now (tests).
    var openKeys: [String] { attempts.keys.sorted() }

    public func start(_ call: CoachFetchCall, key: String, mark: @escaping (() -> Void) -> Void,
                      answer: @escaping (CoachFetchAnswer) -> Void) {
        if let old = attempts[key] { old.cancelNow(why: "replaced") }
        let a = StreamAttempt(key: key, call: call, transport: self, mark: mark, answer: answer)
        attempts[key] = a
        a.begin()
    }

    @discardableResult
    public func cancel(_ key: String) -> Bool {
        guard let a = attempts.removeValue(forKey: key) else { return false }
        a.cancelNow(why: "cancelled")
        return true
    }

    /// An attempt ended on its own (its final answer went).
    func ended(_ key: String, _ a: StreamAttempt) {
        if attempts[key] === a { attempts[key] = nil }
    }

    /// The session configuration of one attempt: the given one's copy, ephemeral (nothing kept between requests), with
    /// D6's bounds.
    func sessionConfiguration(idle: TimeInterval, total: TimeInterval) -> URLSessionConfiguration {
        let c = (configuration.copy() as? URLSessionConfiguration) ?? .ephemeral
        c.urlCache = nil
        c.httpCookieStorage = nil
        c.urlCredentialStorage = nil
        c.httpShouldSetCookies = false
        c.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        c.waitsForConnectivity = false
        c.timeoutIntervalForRequest = idle
        c.timeoutIntervalForResource = max(total + 60, idle)
        return c
    }
}

/// One attempt of URLStreamTransport: its session, its task (the stream, then perhaps D3's re-issue), its reader, its
/// timers and its background task. Every delegate call comes on the main queue (the session's delegate queue).
@MainActor
final class StreamAttempt: NSObject, URLSessionDataDelegate {
    let key: String
    let call: CoachFetchCall
    weak var transport: URLStreamTransport?
    let mark: (() -> Void) -> Void
    /// Nil once the final answer went or the attempt was cancelled: nothing more goes.
    private var answer: ((CoachFetchAnswer) -> Void)?
    private let logger: (String) -> Void
    private let background: URLStreamTransport.Background
    private let liveEvery: TimeInterval

    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var reader: StreamReader?
    private var whole = false
    private var reissue: StreamAssembler.Reissue?
    private var responseBegan = false
    private var status = 0
    private var handed: [String: String] = [:]
    private var bytes = 0
    private let started = Date()
    private var totalTimer: DispatchWorkItem?
    private var liveTimer: DispatchWorkItem?
    private var lastLive: Date?
    private var seenVersion = 0
    private var seenStops = 0
    private var shown: [String] = []
    private var seq = 0
    private var backgroundID: Int?

    init(key: String, call: CoachFetchCall, transport: URLStreamTransport, mark: @escaping (() -> Void) -> Void,
         answer: @escaping (CoachFetchAnswer) -> Void) {
        self.key = key
        self.call = call
        self.transport = transport
        self.mark = mark
        self.answer = answer
        logger = transport.logger
        background = transport.background
        liveEvery = transport.liveEvery
    }

    func begin() {
        guard let transport else { return }
        let idle = Double(call.idleMs) / 1000, total = Double(call.totalMs) / 1000
        let timer = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.totalRanOut() } }
        totalTimer = timer
        DispatchQueue.main.asyncAfter(deadline: .now() + total, execute: timer)
        backgroundID = background.begin("Coach reply") { [weak self] in self?.backgroundExpired() }
        session = URLSession(configuration: transport.sessionConfiguration(idle: idle, total: total), delegate: self, delegateQueue: .main)
        send(call.streamBody, whole: false)
    }

    /// One request of this attempt: the stream, or D3's re-issue (`whole`: the page's body as it is, its answer handed as
    /// it comes).
    private func send(_ body: String, whole: Bool) {
        guard let session, let url = URL(string: call.url) else { return fail(.network, "no URL") }
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: Double(call.idleMs) / 1000)
        r.httpMethod = "POST"
        r.httpShouldHandleCookies = false
        r.httpBody = Data(body.utf8)
        for (name, value) in call.headers.forNativeRequest { r.setValue(value, forHTTPHeaderField: name) }
        self.whole = whole
        responseBegan = false
        reader = nil
        let t = session.dataTask(with: r)
        task = t
        t.resume()
    }

    // MARK: URLSession (on the main queue)

    nonisolated func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                                completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        MainActor.assumeIsolated {
            guard dataTask === task, answer != nil else { return completionHandler(.cancel) }
            let http = response as? HTTPURLResponse
            status = http?.statusCode ?? 0
            handed = [:]
            for name in CoachFetchAnswer.handedHeaders {
                if let v = http?.value(forHTTPHeaderField: name) { handed[name] = v }
            }
            responseBegan = true
            reader = whole ? StreamReader(wholeBody: status) : StreamReader(status: status, contentType: handed["content-type"])
            completionHandler(.allow)
        }
    }

    nonisolated func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        MainActor.assumeIsolated { received(data, dataTask) }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        MainActor.assumeIsolated { completed(task, error) }
    }

    /// Redirects are declined: the 3xx is the response (DESIGN section 2), and the key goes nowhere else.
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                                newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    private func received(_ data: Data, _ from: URLSessionDataTask) {
        guard from === task, answer != nil, reader != nil else { return }
        bytes += data.count
        var early: StreamOutcome?
        mark {
            self.reader?.feed(data)
            early = self.reader?.early
        }
        if let early { return decide(early) }
        liveCheck()
    }

    private func completed(_ t: URLSessionTask, _ error: Error?) {
        guard t === task, answer != nil else { return }   // a task this attempt let go (D3's stream, a cancel)
        task = nil
        if let error {
            let code = (error as? URLError)?.code
            return fail(code == .timedOut ? .idle : (responseBegan ? .incomplete : .network), "\(code.map { "\($0.rawValue)" } ?? "error")")
        }
        guard reader != nil else { return fail(.network, "no response") }
        var outcome: StreamOutcome?
        mark { outcome = self.reader?.finish() }
        decide(outcome ?? .incomplete("no reader"))
    }

    // MARK: Live text

    /// A live answer when the text changed: at once at a text block's stop or `liveEvery` after the last one, else once
    /// that much has passed (one timer at a time: later changes ride on it).
    private func liveCheck() {
        guard let r = reader, r.kind == .stream, answer != nil else { return }
        let stopped = r.textStops != seenStops
        guard r.liveVersion != seenVersion || stopped else { return }
        let now = Date()
        if stopped || lastLive.map({ now.timeIntervalSince($0) >= liveEvery }) ?? true {
            return sendLive()
        }
        guard liveTimer == nil, let last = lastLive else { return }
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.sendLive() } }
        liveTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, liveEvery - now.timeIntervalSince(last)), execute: work)
    }

    private func sendLive() {
        liveTimer?.cancel()
        liveTimer = nil
        guard let r = reader, answer != nil else { return }
        var texts: [String] = []
        mark { texts = r.texts }
        seenVersion = r.liveVersion
        seenStops = r.textStops
        lastLive = Date()
        guard texts != shown else { return }
        shown = texts
        seq += 1
        answer?(.live(id: call.id, seq: seq, texts: texts))
    }

    /// The live text goes (D11): `texts: []`, when any was shown.
    private func retract() {
        liveTimer?.cancel()
        liveTimer = nil
        guard !shown.isEmpty, answer != nil else { return }
        shown = []
        seq += 1
        answer?(.live(id: call.id, seq: seq, texts: []))
    }

    // MARK: The end

    private func decide(_ o: StreamOutcome) {
        switch o {
        case .asIs(let status, let body):
            done(status, handed, body, o)
        case .message(let body):
            var h = ["content-type": "application/json"]
            h["request-id"] = handed["request-id"]
            done(200, h, body, o)
        case .apiError(let status, let body):
            retract()
            var h = ["content-type": "application/json"]
            h["request-id"] = handed["request-id"]
            done(status, h, body, o)
        case .reissue(let why):
            // D3: the stream goes at once, its live text with it, and the page's body goes again without `stream`
            retract()
            reissue = why
            let stream = task
            task = nil
            stream?.cancel()
            send(call.body, whole: true)
        case .incomplete(let why):
            retract()
            fail(.incomplete, why)
        }
    }

    private func done(_ status: Int, _ headers: [String: String], _ body: [UInt8], _ o: StreamOutcome) {
        var text = ""
        mark { text = String(decoding: body, as: UTF8.self) }
        finish(.done(id: call.id, status: status, headers: headers, body: text), o.word)
    }

    private func fail(_ reason: CoachFetchAnswer.Reason, _ why: String) {
        retract()
        finish(.fail(id: call.id, reason: reason, code: nil), "fail \(reason.rawValue) (\(why))")
    }

    private func totalRanOut() {
        guard answer != nil else { return }
        let t = task
        task = nil
        t?.cancel()
        fail(.timeout, "total \(call.totalMs) ms")
    }

    private func backgroundExpired() {
        guard answer != nil else { return }
        let t = task
        task = nil
        t?.cancel()
        fail(responseBegan ? .incomplete : .network, "background time ran out")
    }

    private func finish(_ a: CoachFetchAnswer, _ word: String) {
        guard let answer else { return }
        self.answer = nil
        letGo()
        transport?.ended(key, self)
        line(word)
        answer(a)
    }

    /// Stop (coachCancel, a document gone, a detach): nothing more goes.
    func cancelNow(why: String) {
        guard answer != nil else { return }
        answer = nil
        let t = task
        task = nil
        t?.cancel()
        letGo()
        line(why)
    }

    private func letGo() {
        totalTimer?.cancel()
        totalTimer = nil
        liveTimer?.cancel()
        liveTimer = nil
        session?.invalidateAndCancel()
        session = nil
        if let id = backgroundID {
            backgroundID = nil
            background.end(id)
        }
    }

    private func line(_ outcome: String) {
        let ms = Int(Date().timeIntervalSince(started) * 1000)
        logger("stream: \(call.id) status \(status) bytes \(bytes) ms \(ms) outcome \(outcome)" + (reissue.map { " after re-issue (\($0.rawValue))" } ?? ""))
    }
}
#endif
