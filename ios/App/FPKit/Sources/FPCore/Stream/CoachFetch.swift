import Foundation

// Build 63's three TrovoShell methods of typing replies (DESIGN section 2; shell contract v1, capability-tested, no
// version change): the page's calls as Swift reads them, and the answers coachFetch's callback gets.
//
// - `coachFetch {id, boot, url, headers, body, idleMs, totalMs}` (a callback method, never rejected): read leniently,
//   every field optional, and validated by the handler, which answers a final refusal for what does not hold.
// - `coachCancel {id}` -> `{ok:true, known}`; the attempt's callback then gets a final `{t:'fail', reason:'cancelled'}`.
// - `coachLive {boot, rev, json}` -> `{ok:true}`: json = `_nativeJSON({live})`, `live` the reply's message entry built
//   over the text so far (the finished message's own builder), decoded with `Message(json:)`.
//
// The headers carry the owner's API key: they live in `CoachHeaders`, whose every printed form is `•••`, and no printed
// form of a request carries its body (the conversation) either.

/// A request's headers, never printed.
public struct CoachHeaders: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Name to value, names lowercased.
    public let values: [String: String]

    public init(_ values: [String: String]) {
        var v: [String: String] = [:]
        for (k, x) in values { v[k.lowercased()] = x }
        self.values = v
    }

    /// The header the page sends for the browser's CORS opt-in, never sent natively (no Origin goes from URLSession).
    public static let browserOnly = "anthropic-dangerous-direct-browser-access"

    /// What the native request sends: the page's headers less the browser's opt-in.
    public var forNativeRequest: [String: String] { values.filter { $0.key != Self.browserOnly } }

    public var description: String { "•••" }
    public var debugDescription: String { "CoachHeaders(•••)" }
    public var customMirror: Mirror { Mirror(self, children: ["values": "•••"], displayStyle: .struct) }

    /// A header name the request may carry: a token of letters, digits and `-`, as the page's are.
    static func isName(_ s: String) -> Bool {
        !s.isEmpty && s.utf8.count <= 64 && s.unicodeScalars.allSatisfy { u in
            switch u.value {
            case 0x30...0x39, 0x41...0x5A, 0x61...0x7A, 0x2D: return true
            default: return false
            }
        }
    }

    /// A header value with no line break or NUL (nothing can be smuggled into the request's head).
    static func isValue(_ s: String) -> Bool {
        s.utf8.count <= 16 * 1024 && !s.unicodeScalars.contains { $0.value == 0x0A || $0.value == 0x0D || $0.value == 0 }
    }
}

/// Why a coachFetch was refused before any request went (`{t:'fail', reason:'refused', code}`): the page then sends that
/// attempt through its own fetch, and for every code stops asking for the rest of the document.
public enum CoachFetchCode: String, Error, Equatable, Sendable, CaseIterable {
    /// Streaming is off: the policy file, a stream verdict, no transport, a binary or host without it.
    case off
    /// The URL is not the one the transport sends to.
    case url
    /// The call's boot is not the linked document's (or nothing is linked).
    case stale
    /// A Debug launch with `-fpOffline` asked for the real API.
    case offline
    /// The call does not read: a field missing or of the wrong type, a body the transport cannot add `stream` to, an id
    /// already in flight.
    case bad
}

/// `coachFetch`'s options as the page sent them, every field optional.
public struct CoachFetchRequest: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var id: String?
    public var boot: String?
    public var url: String?
    /// Nil when absent, or when any header value was not a string (the handler refuses `bad`).
    public var headers: CoachHeaders?
    public var body: String?
    public var idleMs: Int?
    public var totalMs: Int?

    public init(id: String?, boot: String?, url: String?, headers: CoachHeaders?, body: String?, idleMs: Int?, totalMs: Int?) {
        self.id = id
        self.boot = boot
        self.url = url
        self.headers = headers
        self.body = body
        self.idleMs = idleMs
        self.totalMs = totalMs
    }

    /// Lenient, as HelloRequest is: what is there and of its type.
    public init(json o: JSONValue) {
        id = o["id"]?.string.flatMap { $0.isEmpty ? nil : $0 }
        boot = o["boot"]?.string.flatMap { $0.isEmpty ? nil : $0 }
        url = o["url"]?.string
        if let h = o["headers"]?.object {
            var v: [String: String] = [:]
            var ok = true
            for (k, x) in h {
                guard let s = x.string else { ok = false; break }
                v[k] = s
            }
            headers = ok ? CoachHeaders(v) : nil
        } else {
            headers = nil
        }
        body = o["body"]?.string
        idleMs = o["idleMs"]?.int
        totalMs = o["totalMs"]?.int
    }

    /// The bounds a timer may take (1 ms to an hour).
    public static let timerRange = 1 ... 3_600_000

    /// The call, every field there and sound, or `bad`: an id and a boot, a URL, headers whose names and values are
    /// clean, a body the transport can add `stream` to (`CoachStream.streamingBody`), both timers in range.
    public func validated() -> Result<CoachFetchCall, CoachFetchCode> {
        guard let id, id.utf8.count <= 200, let boot, let url, let headers, let body,
              let idleMs, Self.timerRange.contains(idleMs), let totalMs, Self.timerRange.contains(totalMs),
              headers.values.count <= 32,
              headers.values.allSatisfy({ CoachHeaders.isName($0.key) && CoachHeaders.isValue($0.value) }),
              let streamBody = CoachStream.streamingBody(body) else { return .failure(.bad) }
        return .success(CoachFetchCall(id: id, boot: boot, url: url, headers: headers, body: body, streamBody: streamBody,
                                       idleMs: idleMs, totalMs: totalMs))
    }

    public var description: String {
        "coachFetch \(id ?? "-") boot \(boot ?? "-") body \(body?.utf8.count ?? 0) B idle \(idleMs ?? 0) ms total \(totalMs ?? 0) ms"
    }

    public var debugDescription: String { "CoachFetchRequest(" + description + ")" }

    public var customMirror: Mirror {
        Mirror(self, children: ["id": id ?? "-", "boot": boot ?? "-", "headers": "•••", "body": "\(body?.utf8.count ?? 0) bytes"],
               displayStyle: .struct)
    }
}

/// A coachFetch that reads: what the transport sends.
public struct CoachFetchCall: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var id: String
    public var boot: String
    public var url: String
    public var headers: CoachHeaders
    /// The page's body as it sent it: D3's re-issue sends it so.
    public var body: String
    /// The body with `"stream":true,` after its first `{`: what the stream request sends.
    public var streamBody: String
    public var idleMs: Int
    public var totalMs: Int

    /// The one URL a Release build sends to.
    public static let apiURL = "https://api.anthropic.com/v1/messages"

    /// Nil when the URL may be sent to, else the refusal (DESIGN section 3): the API's own URL, and in a Debug build also
    /// `http://127.0.0.1:<port>/v1/messages` or `http://localhost:<port>/v1/messages` (the test tools' stand-in);
    /// `offline` for the API's URL in a Debug launch with `-fpOffline` (the page then sends the attempt down its own
    /// fetch, where a tool's page stub or `-fpApiBase` answers it, as before). The loopback rule is compiled into Debug
    /// builds only (N-R7: a Release binary holds no loopback address, whatever `debug` a caller passes;
    /// tests/tools/release-strings.sh checks it).
    public static func urlRefusal(_ url: String, debug: Bool, offline: Bool) -> CoachFetchCode? {
        if url == apiURL { return debug && offline ? .offline : nil }
        guard debug else { return .url }
        #if DEBUG
        for host in ["http://127.0.0.1:", "http://localhost:"] where url.hasPrefix(host) {
            let rest = url.dropFirst(host.count)
            guard let slash = rest.firstIndex(of: "/") else { return .url }
            let port = rest[..<slash]
            guard !port.isEmpty, port.count <= 5, port.allSatisfy({ $0.isASCII && $0.isNumber }), let p = Int(port), (1 ... 65535).contains(p),
                  rest[slash...] == "/v1/messages" else { return .url }
            return nil
        }
        #endif
        return .url
    }

    public var description: String { "coachFetch \(id) boot \(boot) body \(body.utf8.count) B" }
    public var debugDescription: String { "CoachFetchCall(" + description + ")" }
    public var customMirror: Mirror {
        Mirror(self, children: ["id": id, "boot": boot, "headers": "•••", "body": "\(body.utf8.count) bytes"], displayStyle: .struct)
    }
}

/// coachFetch's answers (DESIGN section 2), each one resolve of its callback. They carry the reply's words (which quote
/// the owner's training and body data): every printed form is `summary`'s sizes (privacy-2, as the request types').
public enum CoachFetchAnswer: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// The attempt's text blocks so far, in block order; `[]` retracts. `seq` rises by one per live answer.
    case live(id: String, seq: Int, texts: [String])
    /// Final: the response for the page's `new Response(body, {status, headers})`.
    case done(id: String, status: Int, headers: [String: String], body: String)
    /// Final: the attempt ended without a response for the page.
    case fail(id: String?, reason: Reason, code: CoachFetchCode?)

    public enum Reason: String, Equatable, Sendable, CaseIterable {
        /// No response yet (no connection, the network gone before the headers).
        case network
        /// A response began and did not complete, or a connection was lost after the headers.
        case incomplete
        /// The attempt's total timer.
        case timeout
        /// No byte within the idle bound (URLSession's own timer).
        case idle
        /// coachCancel.
        case cancelled
        /// Before any request: `code` says why.
        case refused
        /// The app's time in the background ended the attempt (DESIGN section 8, F-B): its background task ran out,
        /// whether or not a response had begun, or the attempt failed (as `network`, `incomplete`, `idle` or, round C's
        /// C-N2, `timeout` would say: whatever ended it) after the app was in the background during it, with no
        /// response or byte since it came back (a connection dropped while the app was suspended; a byte read while the
        /// app is still in the background does not count, C-N1). The page reads it as its network failure and never
        /// counts it toward the two-incomplete latch: leaving the app during a reply never turns typing replies off.
        case background
    }

    /// The headers a done carries: content-type, retry-after and request-id, lowercased.
    public static let handedHeaders = ["content-type", "retry-after", "request-id"]

    public static func refused(_ code: CoachFetchCode, id: String? = nil) -> CoachFetchAnswer { .fail(id: id, reason: .refused, code: code) }

    public var isFinal: Bool {
        if case .live = self { return false }
        return true
    }

    public var json: JSONValue {
        switch self {
        case .live(let id, let seq, let texts):
            return ["t": "live", "id": .string(id), "seq": .number(Double(seq)), "texts": .array(texts.map(JSONValue.string))]
        case .done(let id, let status, let headers, let body):
            return ["t": "done", "id": .string(id), "status": .number(Double(status)),
                    "headers": .object(headers.mapValues(JSONValue.string)), "body": .string(body)]
        case .fail(let id, let reason, let code):
            var o: [String: JSONValue] = ["t": "fail", "reason": .string(reason.rawValue)]
            if let id { o["id"] = .string(id) }
            if let code { o["code"] = .string(code.rawValue) }
            return .object(o)
        }
    }

    /// For the plugin's resolve.
    public var foundation: [String: Any] { (json.foundation as? [String: Any]) ?? [:] }

    /// A short form for logs and the probe: never the body or the texts.
    public var summary: String {
        switch self {
        case .live(_, let seq, let texts): return "live \(seq) (\(texts.count) blocks, \(texts.reduce(0) { $0 + $1.utf16.count }) chars)"
        case .done(_, let status, _, let body): return "done \(status) (\(body.utf8.count) B)"
        case .fail(_, let reason, let code): return "fail \(reason.rawValue)" + (code.map { " " + $0.rawValue } ?? "")
        }
    }

    public var description: String { summary }
    public var debugDescription: String { "CoachFetchAnswer(" + summary + ")" }
    public var customMirror: Mirror { Mirror(self, children: ["summary": summary], displayStyle: .enum) }
}

/// `coachLive {boot, rev, json}` as the page sent it, read leniently. `json` holds the reply so far: every printed form
/// gives its size only (privacy-2).
public struct CoachLivePush: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var boot: String?
    public var rev: Int?
    public var json: String?

    public init(boot: String?, rev: Int?, json: String?) {
        self.boot = boot
        self.rev = rev
        self.json = json
    }

    public init(json o: JSONValue) {
        boot = o["boot"]?.string.flatMap { $0.isEmpty ? nil : $0 }
        rev = o["rev"]?.int
        json = o["json"]?.string
    }

    /// The live message: json's `live` object (DESIGN section 2: never null; a retraction is the same id with an empty
    /// body or the earlier rounds' text), or nil for JSON that does not hold one with an id.
    public func message() -> Message? {
        guard let text = json, let v = try? JSONText.parse(text), let live = v["live"], live.object != nil else { return nil }
        let m = Message(json: live)
        return m.id.isEmpty ? nil : m
    }

    public var description: String { "coachLive boot \(boot ?? "-") rev \(rev.map(String.init) ?? "-") json \(json?.utf8.count ?? 0) B" }
    public var debugDescription: String { "CoachLivePush(" + description + ")" }
    public var customMirror: Mirror {
        Mirror(self, children: ["boot": boot ?? "-", "rev": rev.map(String.init) ?? "-", "json": "\(json?.utf8.count ?? 0) bytes"],
               displayStyle: .struct)
    }
}

/// Typing replies as one of the shell's features (DESIGN D8, section 2): the flag's `features` and the status's entry.
public enum StreamFeature {
    /// The feature's name in the flag's `features`, the status and `reset`.
    public static let name = "stream"

    /// The oldest iOS that streams (DESIGN section 8, F-G): the chat's own placing of a reply being written needs the
    /// scroll view's anchor roles (iOS 18), and no gate runs iOS 17. There replies come in one piece, as before.
    public static let minimumOS = 18

    /// Why streaming is off, in the order the shell names them.
    public enum Off: String, Equatable, Sendable {
        /// The iOS is below `minimumOS` (DESIGN section 8, F-G; round C, C-N3): named first, since no policy, Try again
        /// or transport can turn it on there; no Try again (`canReset` false), and a reset leaves it as it is. The page's
        /// About reads it as "Off: needs iOS 18 or later".
        case os
        /// The policy file's `screens.stream` is "off".
        case policy
        /// A stream crash verdict for this (shell, page) pair (the short section `stream`, contract 10.2's kind).
        case crashes
        /// No transport is installed (a host with no network side: tests, a build without it). The page reads it as a
        /// plain Off.
        case unavailable
    }

    /// Nil when this binary may stream for the page build being served: iOS `minimumOS` or later (`os`, the major
    /// version), a transport installed, the policy's `screens.stream` not "off" (a missing key is on) and no stream
    /// verdict for the pair. The OS is named first (`.os`): nothing else can turn it on there.
    public static func off(transport: Bool, policy: Policy, book: BreakerBook, shell: String, page: String?, os: Int) -> Off? {
        if os < minimumOS { return .os }
        if !policy.screenOn(name) { return .policy }
        if book.disabled(piece: name, shell: shell, page: page) != nil { return .crashes }
        if !transport { return .unavailable }
        return nil
    }

    /// The status's `features` entry: `{name: 'stream', on, why?, canReset}` (`why` left out while on; `canReset` while a
    /// verdict holds, which `reset {screen: 'stream'}` and the Coach's Try again clear).
    public static func status(_ off: Off?) -> JSONValue {
        var o: [String: JSONValue] = ["name": .string(name), "on": .bool(off == nil), "canReset": .bool(off == .crashes)]
        if let off { o["why"] = .string(off.rawValue) }
        return .object(o)
    }
}
