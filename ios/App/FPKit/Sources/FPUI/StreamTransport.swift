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
/// - A background task per attempt (`beginBackgroundTask`): its expiry cancels the attempt with `background`, whether or
///   not a response began (DESIGN section 8, F-B). An attempt that fails after the app was in the background during it,
///   with no response or byte since the app came back (a connection dropped while the app was suspended, a task that
///   was never granted, the total timer run out meanwhile), also ends `background`, never `network`, `incomplete`,
///   `idle` or `timeout` (round C, C-N2): the page never counts it toward its latch, so leaving the app during a reply
///   never turns typing replies off. Bytes that arrive while the app is still in the background do not clear it (C-N1):
///   only a response or a byte after the return does. A total bound reached with the app active throughout stays
///   `timeout`. A stream that reached `message_stop` is never failed (build 64, S1): a background expiry, a failure
///   (whatever ended the connection, after time in the background too) or the total timer after it hands the message on
///   as a 200 `done` (never D3's re-issue), its log line saying what ended it.
/// - While the app is not active, live answers are held (N-R5): none goes into a web view that may be suspended; the
///   newest text goes at the return to active, or just before a reassembled message's final answer.
/// - The phone is kept awake (KeepAwake, UIKit's isIdleTimerDisabled) while any attempt is open and the app is active:
///   set only when it reads off, given back when no attempt is open, the app is not active or the page's link goes
///   (ShellBridge cancels every attempt then), and only while it still reads what this set; the workout screen's wake
///   lock is WebKit's own, apart from it (S5-EXPERIMENT, 2026-12-02).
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

    /// Where the app stands (tests set their own): its state now, and the center its state changes are posted on
    /// (UIKit's four application notifications).
    public struct Presence {
        public var state: @MainActor () -> UIApplication.State
        public var center: NotificationCenter

        public init(state: @escaping @MainActor () -> UIApplication.State, center: NotificationCenter) {
            self.state = state
            self.center = center
        }

        /// UIKit's.
        public static var system: Presence {
            Presence(state: { UIApplication.shared.applicationState }, center: .default)
        }
    }

    /// Whether the phone may lock by itself (build 64, S5; tests set their own): the idle timer's switch, read and set.
    public struct KeepAwake {
        public var isOn: @MainActor () -> Bool
        public var set: @MainActor (Bool) -> Void

        public init(isOn: @escaping @MainActor () -> Bool, set: @escaping @MainActor (Bool) -> Void) {
            self.isOn = isOn
            self.set = set
        }

        /// UIKit's idle timer, shared with the native workout (`Awake`): each lets go of its own hold alone.
        public static var system: KeepAwake {
            KeepAwake(isOn: { Awake.shared.holds("stream") }, set: { Awake.shared.hold("stream", $0) })
        }
    }

    /// The application notifications the transport reads the app's state again at.
    static let presenceNotes: [Notification.Name] = [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification,
                                                     UIApplication.willEnterForegroundNotification, UIApplication.didBecomeActiveNotification]

    nonisolated static let log = Logger(subsystem: "app.kt.trainer", category: "stream")

    let configuration: URLSessionConfiguration
    let logger: (String) -> Void
    let background: Background
    let presence: Presence
    let liveEvery: TimeInterval
    let keepAwake: KeepAwake
    private var attempts: [String: StreamAttempt] = [:]
    private let observers: PresenceObservers
    /// The app's state as last read (at init and at each of `presenceNotes`).
    private(set) var appState: UIApplication.State
    /// Whether this transport turned the idle timer off (S5): only then does it give it back.
    private(set) var keptAwake = false

    /// `configuration`: the session's (a copy per attempt, made ephemeral); `logger`: the one line per attempt;
    /// `liveEvery`: the live answers' least spacing; `presence`: the app's state (UIKit's unless a test sets its own);
    /// `keepAwake`: the idle timer's switch (UIKit's unless a test sets its own).
    public init(configuration: URLSessionConfiguration = .ephemeral, logger: ((String) -> Void)? = nil, background: Background? = nil,
                presence: Presence? = nil, liveEvery: TimeInterval = 0.05, keepAwake: KeepAwake? = nil) {
        self.configuration = configuration
        self.logger = logger ?? { URLStreamTransport.log.notice("\($0, privacy: .public)") }
        self.background = background ?? .system
        let presence = presence ?? .system
        self.presence = presence
        self.liveEvery = liveEvery
        self.keepAwake = keepAwake ?? .system
        appState = presence.state()
        observers = PresenceObservers(center: presence.center)
        for name in Self.presenceNotes {
            // read where it is posted (UIKit posts these on the main thread), so the change is known before the post
            // returns: a live answer held while the app was away goes at once at its return
            observers.tokens.append(presence.center.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
                if Thread.isMainThread {
                    MainActor.assumeIsolated { self?.presenceChanged() }
                } else {
                    DispatchQueue.main.async { MainActor.assumeIsolated { self?.presenceChanged() } }
                }
            })
        }
    }

    /// Whether live answers go now: only while the app is active.
    var isActive: Bool { appState == .active }

    /// The app's state changed (one of `presenceNotes`): each open attempt hears where the app is now.
    func presenceChanged() {
        appState = presence.state()
        for a in attempts.values { a.presence(appState) }
        keepAwakeFollows()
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
        keepAwakeFollows()
    }

    @discardableResult
    public func cancel(_ key: String) -> Bool {
        guard let a = attempts.removeValue(forKey: key) else { return false }
        a.cancelNow(why: "cancelled")
        keepAwakeFollows()
        return true
    }

    /// An attempt ended on its own (its final answer went).
    func ended(_ key: String, _ a: StreamAttempt) {
        if attempts[key] === a { attempts[key] = nil }
        keepAwakeFollows()
    }

    /// S5: the phone kept awake (the idle timer off) while any attempt is open and the app is active. `keepAwake` is set
    /// only when it reads off (one already on is someone else's: left alone), and given back only when this set it and
    /// only while it still reads on. No cap of its own: an attempt ends by its total timer.
    func keepAwakeFollows() {
        let want = !attempts.isEmpty && appState == .active
        if want, !keptAwake {
            if !keepAwake.isOn() {
                keepAwake.set(true)
                keptAwake = true
            }
        } else if !want, keptAwake {
            if keepAwake.isOn() { keepAwake.set(false) }
            keptAwake = false
        }
    }

    /// The transport's application observers, removed with it.
    final class PresenceObservers: @unchecked Sendable {
        let center: NotificationCenter
        var tokens: [NSObjectProtocol] = []

        init(center: NotificationCenter) { self.center = center }

        deinit { for t in tokens { center.removeObserver(t) } }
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
    /// F-B: the app was in the background during this attempt and no response or byte has come since it came back (one
    /// read while the app is still in the background does not count, C-N1). A failure then ends the attempt `background`,
    /// whatever ended it (C-N2: the total timer too).
    private var away = false
    /// N-R5: a live answer is waiting for the app to be active again (the newest text is read when it goes).
    private var liveHeld = false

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
        if transport.appState == .background { away = true }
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
            progressed()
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
        if !data.isEmpty { progressed() }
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
            let reason: CoachFetchAnswer.Reason = code == .timedOut ? .idle : (responseBegan ? .incomplete : .network)
            let why = "\(code.map { "\($0.rawValue)" } ?? "error")"
            if let m = stoppedMessage() { return decide(m, after: reason.rawValue + ": " + why) }
            return fail(reason, why)
        }
        guard reader != nil else { return fail(.network, "no response") }
        var outcome: StreamOutcome?
        mark { outcome = self.reader?.finish() }
        decide(outcome ?? .incomplete("no reader"))
    }

    // MARK: Where the app is (F-B, N-R5)

    /// The app's state changed while this attempt is open: in the background the attempt is away until something comes
    /// after the return; back to active, a held live answer goes.
    func presence(_ state: UIApplication.State) {
        guard answer != nil else { return }
        if state == .background { away = true }
        if state == .active, liveHeld { sendLive() }
    }

    /// A response or a byte came: one that comes after the app came back clears `away` (a failure after it is the
    /// network's, not the background's).
    private func progressed() {
        if transport?.appState != .background { away = false }
    }

    // MARK: Live text

    /// A live answer when the text changed: at once at a text block's stop or `liveEvery` after the last one, else once
    /// that much has passed (one timer at a time: later changes ride on it).
    private func liveCheck() {
        guard let r = reader, r.kind == .stream, answer != nil else { return }
        let stopped = r.textStops != seenStops
        guard r.liveVersion != seenVersion || stopped else { return }
        guard transport?.isActive ?? true else {
            liveHeld = true   // N-R5: nothing goes while the app is not active; the newest text goes when it is
            return
        }
        let now = Date()
        if stopped || lastLive.map({ now.timeIntervalSince($0) >= liveEvery }) ?? true {
            return sendLive()
        }
        guard liveTimer == nil, let last = lastLive else { return }
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.sendLive() } }
        liveTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, liveEvery - now.timeIntervalSince(last)), execute: work)
    }

    /// `evenAway`: the held live answer that goes just before a reassembled message's final answer, whatever the app's
    /// state.
    private func sendLive(evenAway: Bool = false) {
        liveTimer?.cancel()
        liveTimer = nil
        guard let r = reader, answer != nil else { return }
        guard evenAway || transport?.isActive ?? true else {
            liveHeld = true
            return
        }
        liveHeld = false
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
        liveHeld = false
        guard !shown.isEmpty, answer != nil else { return }
        shown = []
        seq += 1
        answer?(.live(id: call.id, seq: seq, texts: []))
    }

    // MARK: The end

    /// `after`: what ended the connection after message_stop (`stoppedMessage`), for the log line.
    private func decide(_ o: StreamOutcome, after: String? = nil) {
        switch o {
        case .asIs(let status, let body):
            done(status, handed, body, o)
        case .message(let body):
            // a live answer held while the app was not active goes first: the page's last live text is the reply's
            if liveHeld { sendLive(evenAway: true) }
            var h = ["content-type": "application/json"]
            h["request-id"] = handed["request-id"]
            let a = reader?.assembler
            let notes = [a.map(\.repaired).flatMap { $0 > 0 ? "repaired \($0)" : nil }, a.map(\.closed).flatMap { $0 > 0 ? "closed \($0)" : nil },
                         after.map { "after " + $0 }]
                .compactMap { $0 }
            done(200, h, body, o, notes.isEmpty ? nil : notes.joined(separator: ", "))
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

    /// `note`: what the log line adds (tool inputs repaired, blocks message_stop closed: G9, F-A).
    private func done(_ status: Int, _ headers: [String: String], _ body: [UInt8], _ o: StreamOutcome, _ note: String? = nil) {
        var text = ""
        mark { text = String(decoding: body, as: UTF8.self) }
        finish(.done(id: call.id, status: status, headers: headers, body: text), o.word + (note.map { " (" + $0 + ")" } ?? ""))
    }

    /// F-B: a failure the network, the stream, the idle bound or the total timer would name (C-N2: `timeout` joined
    /// them), after time in the background with nothing since the return, is the background's.
    private func fail(_ reason: CoachFetchAnswer.Reason, _ why: String) {
        var reason = reason, why = why
        if away, Self.awayReasons.contains(reason) {
            why = reason.rawValue + " after time in the background: " + why
            reason = .background
        }
        retract()
        finish(.fail(id: call.id, reason: reason, code: nil), "fail \(reason.rawValue) (\(why))")
    }

    /// The reasons that read `background` after time in the background with nothing since the return (F-B, C-N2): every
    /// failure an attempt can come to by itself (`cancelled` answers nothing, `refused` comes before any request).
    static let awayReasons: Set<CoachFetchAnswer.Reason> = [.network, .incomplete, .idle, .timeout]

    /// Build 64 (S1): the stream's message when what was read reached message_stop (the reader's end is a message), for an
    /// error, the total timer or the background task's expiry to hand on instead of failing. Nil for D3's re-issue (handed
    /// as it comes), for no response, and for any end but a message (a re-issue, an error event, a body handed as it is,
    /// an incomplete stream): the caller fails as before.
    private func stoppedMessage() -> StreamOutcome? {
        guard !whole, reader != nil else { return nil }
        var outcome: StreamOutcome?
        mark { outcome = self.reader?.finish() }
        guard case .message = outcome else { return nil }
        return outcome
    }

    private func totalRanOut() {
        guard answer != nil else { return }
        let t = task
        task = nil
        t?.cancel()
        let why = "total \(call.totalMs) ms"
        if let m = stoppedMessage() { return decide(m, after: CoachFetchAnswer.Reason.timeout.rawValue + ": " + why) }
        fail(.timeout, why)
    }

    /// F-B: the background task ran out, before or after a response began: `background` (build 64, S1: unless the stream
    /// reached message_stop, then its message).
    private func backgroundExpired() {
        guard answer != nil else { return }
        let t = task
        task = nil
        t?.cancel()
        let why = "background time ran out" + (responseBegan ? " after the response began" : " before any response")
        if let m = stoppedMessage() { return decide(m, after: CoachFetchAnswer.Reason.background.rawValue + ": " + why) }
        fail(.background, why)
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
