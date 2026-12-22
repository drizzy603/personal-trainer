import Foundation
import XCTest
import FPCore

/// Build 63's contract additions (DESIGN section 2): the flag's `features`, coachFetch's request and answers, the URL
/// rule, the stream feature's status and its crash marker.
final class CoachFetchTests: XCTestCase {
    private let shell63 = ShellContract(shell: "63", screens: NegotiationTable.build61)
    private let t0 = Date(timeIntervalSince1970: 1_795_000_000)
    private let canary = "sk-test-canary-63"

    private func request(_ change: (inout [String: JSONValue]) -> Void = { _ in }) -> CoachFetchRequest {
        var o: [String: JSONValue] = [
            "id": "a1", "boot": "b1", "url": .string(CoachFetchCall.apiURL),
            "headers": ["content-type": "application/json", "x-api-key": .string(canary), "anthropic-version": "2023-06-01",
                        "anthropic-dangerous-direct-browser-access": "true"],
            "body": #"{"model":"claude-sonnet-5-5","messages":[{"role":"user","content":"Bench?"}]}"#,
            "idleMs": 180_000, "totalMs": 600_000,
        ]
        change(&o)
        return CoachFetchRequest(json: .object(o))
    }

    /// The 63 flag's canonical strings (contract 2.1 plus DESIGN section 2): `features` sorted in beside the rest, and no
    /// key at all without a feature, so every older flag's exact string stays.
    func testThe63FlagsCanonicalStrings() {
        let bar = TabsFlag(selected: "log", h: 83, safe: 34)
        XCTAssertEqual(ShellFlag(contract: shell63, screens: ["coach", "coachHome", "tabs"], tabs: bar, features: ["stream"]).script,
                       #"window.__FP_SHELL = {"binary":["coach","coachHome","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","tabs"],"shell":"63","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1};"#)
        XCTAssertEqual(ShellFlag(contract: shell63, screens: ["coach"], features: ["stream"]).script,
                       #"window.__FP_SHELL = {"binary":["coach","coachHome","tabs"],"features":["stream"],"min":1,"screens":["coach"],"shell":"63","v":1};"#)
        XCTAssertEqual(ShellFlag(contract: shell63, screens: ["coach"]).script,
                       #"window.__FP_SHELL = {"binary":["coach","coachHome","tabs"],"min":1,"screens":["coach"],"shell":"63","v":1};"#,
                       "the 63-off shape: no features key")
        XCTAssertEqual(ShellFlag(contract: shell63, screens: [], devAPI: "http://127.0.0.1:47811", features: ["stream"]).script,
                       #"window.__FP_SHELL = {"binary":["coach","coachHome","tabs"],"dev":{"api":"http://127.0.0.1:47811"},"features":["stream"],"min":1,"screens":[],"shell":"63","v":1};"#)
        XCTAssertEqual(shell63.v, 1, "capability-tested: no version change")
    }

    func testARequestValidatesOrIsBad() throws {
        let call = try request().validated().get()
        XCTAssertEqual(call.body, #"{"model":"claude-sonnet-5-5","messages":[{"role":"user","content":"Bench?"}]}"#, "the page's bytes for D3's re-issue")
        XCTAssertEqual(call.streamBody, #"{"stream":true,"model":"claude-sonnet-5-5","messages":[{"role":"user","content":"Bench?"}]}"#)
        XCTAssertEqual(call.headers.forNativeRequest, ["content-type": "application/json", "x-api-key": canary, "anthropic-version": "2023-06-01"])
        let bad: [(String, (inout [String: JSONValue]) -> Void)] = [
            ("no id", { $0["id"] = nil }), ("an empty id", { $0["id"] = "" }), ("a number id", { $0["id"] = 7 }),
            ("no boot", { $0["boot"] = nil }), ("no url", { $0["url"] = nil }), ("no headers", { $0["headers"] = nil }),
            ("a number header", { $0["headers"] = ["x-api-key": 5] }), ("a header with a line break", { $0["headers"] = ["x-api-key": "a\r\nhost: evil"] }),
            ("a header name with a space", { $0["headers"] = ["x api": "a"] }), ("no body", { $0["body"] = nil }),
            ("a body that is no object", { $0["body"] = "[1]" }), ("an empty object", { $0["body"] = "{}" }),
            ("a body with stream", { $0["body"] = #"{"stream":false,"model":"m"}"# }), ("a body that is not JSON", { $0["body"] = "{" }),
            ("no idleMs", { $0["idleMs"] = nil }), ("idleMs 0", { $0["idleMs"] = 0 }), ("idleMs past an hour", { $0["idleMs"] = 3_600_001 }),
            ("a fractional totalMs", { $0["totalMs"] = 1.5 }), ("no totalMs", { $0["totalMs"] = nil }), ("totalMs -1", { $0["totalMs"] = -1 }),
        ]
        for (why, change) in bad {
            guard case .failure(let code) = request(change).validated() else { XCTFail(why); continue }
            XCTAssertEqual(code, .bad, why)
        }
    }

    /// D9: no printed form of a request, a call or its headers carries the key or the conversation.
    func testNoPrintedFormCarriesTheKeyOrTheBody() throws {
        let r = request()
        let call = try r.validated().get()
        var dumped = ""
        dump(r, to: &dumped)
        dump(call, to: &dumped)
        dump(call.headers, to: &dumped)
        dump(PageMessage.coachFetch(r), to: &dumped)
        let forms = [String(describing: r), String(reflecting: r), "\(r)", String(describing: call), String(reflecting: call),
                     String(describing: call.headers), String(reflecting: call.headers), "\(PageMessage.coachFetch(r))", dumped]
        for f in forms {
            XCTAssertFalse(f.contains(canary), "a printed form carries the key: \(f)")
            XCTAssertFalse(f.contains("Bench?"), "a printed form carries the conversation: \(f)")
        }
        XCTAssertEqual(String(describing: call.headers), "•••")
        // privacy-2: the answers and the live push carry the reply's words (which quote the conversation): their printed
        // forms are the summary's sizes, never the words
        let answers: [CoachFetchAnswer] = [
            .live(id: "a1", seq: 1, texts: ["Bench? Add 5 lb"]),
            .done(id: "a1", status: 200, headers: ["content-type": "application/json"],
                  body: #"{"content":[{"type":"text","text":"Bench? Add 5 lb"}]}"#),
            .fail(id: "a1", reason: .incomplete, code: nil),
        ]
        let push = CoachLivePush(boot: "b1", rev: 3, json: #"{"live":{"id":"m13.g","body":"Bench? Add 5 lb"}}"#)
        var printed = ""
        for a in answers { dump(a, to: &printed) }
        dump(push, to: &printed)
        var replies = [printed, String(describing: push), String(reflecting: push), "\(push)"]
        for a in answers {
            replies += [String(describing: a), String(reflecting: a), "\(a)"]
            XCTAssertEqual(String(describing: a), a.summary, "the summary is the answer's printed form")
        }
        for f in replies {
            XCTAssertFalse(f.contains("Bench?"), "a printed form carries the reply's words: \(f)")
        }
    }

    func testTheURLRule() {
        let rows: [(String, Bool, Bool, CoachFetchCode?)] = [
            (CoachFetchCall.apiURL, false, false, nil), (CoachFetchCall.apiURL, true, false, nil), (CoachFetchCall.apiURL, true, true, .offline),
            (CoachFetchCall.apiURL, false, true, nil),
            ("http://127.0.0.1:47811/v1/messages", true, false, nil), ("http://localhost:9/v1/messages", true, true, nil),
            ("http://127.0.0.1:47811/v1/messages", false, false, .url), ("http://localhost:9/v1/messages", false, false, .url),
            ("https://api.anthropic.com/v1/messages?x=1", true, false, .url), ("https://api.anthropic.com/v1/messages/", false, false, .url),
            ("https://API.anthropic.com/v1/messages", false, false, .url), ("http://api.anthropic.com/v1/messages", false, false, .url),
            ("https://api.anthropic.com:443/v1/messages", false, false, .url), ("https://evil.example/v1/messages", true, false, .url),
            ("http://127.0.0.1/v1/messages", true, false, .url), ("http://127.0.0.1:0/v1/messages", true, false, .url),
            ("http://127.0.0.1:65536/v1/messages", true, false, .url), ("http://127.0.0.1:80/v1/complete", true, false, .url),
            ("http://127.0.0.1:80@evil.example/v1/messages", true, false, .url), ("http://127.0.0.1:+80/v1/messages", true, false, .url),
            ("http://127.0.0.1:８０/v1/messages", true, false, .url), ("", true, false, .url),
        ]
        for (url, debug, offline, want) in rows {
            XCTAssertEqual(CoachFetchCall.urlRefusal(url, debug: debug, offline: offline), want, "\(url) debug \(debug) offline \(offline)")
        }
    }

    func testTheAnswersShapes() {
        XCTAssertEqual(CoachFetchAnswer.live(id: "a1", seq: 2, texts: ["Hi", "there"]).json,
                       ["t": "live", "id": "a1", "seq": 2, "texts": ["Hi", "there"]])
        XCTAssertEqual(CoachFetchAnswer.done(id: "a1", status: 200, headers: ["content-type": "application/json"], body: "{}").json,
                       ["t": "done", "id": "a1", "status": 200, "headers": ["content-type": "application/json"], "body": "{}"])
        XCTAssertEqual(CoachFetchAnswer.refused(.stale).json, ["t": "fail", "reason": "refused", "code": "stale"])
        XCTAssertEqual(CoachFetchAnswer.fail(id: "a1", reason: .cancelled, code: nil).json, ["t": "fail", "id": "a1", "reason": "cancelled"])
        XCTAssertEqual(CoachFetchAnswer.fail(id: "a1", reason: .background, code: nil).json, ["t": "fail", "id": "a1", "reason": "background"],
                       "DESIGN section 8, F-B: the page reads this word by name")
        XCTAssertFalse(CoachFetchAnswer.live(id: "a", seq: 1, texts: []).isFinal)
        XCTAssertTrue(CoachFetchAnswer.refused(.off).isFinal)
        XCTAssertEqual(CoachFetchAnswer.Reason.allCases.map(\.rawValue), ["network", "incomplete", "timeout", "idle", "cancelled", "refused", "background"])
        XCTAssertEqual(CoachFetchCode.allCases.map(\.rawValue), ["off", "url", "stale", "offline", "bad"])
        XCTAssertEqual(CoachFetchAnswer.handedHeaders, ["content-type", "retry-after", "request-id"])
        let summary = CoachFetchAnswer.done(id: "a", status: 200, headers: [:], body: "secret words").summary
        XCTAssertFalse(summary.contains("secret"), "a summary never carries the body")
    }

    func testCoachLiveReadsItsLiveEntry() {
        let entry = #"{"live":{"id":"m3.g","role":"assistant","at":1760000000000,"body":{"k":"md","blocks":[{"k":"p","r":["So far"]}]}}}"#
        let push = CoachLivePush(json: ["boot": "b1", "rev": 4, "json": .string(entry)])
        XCTAssertEqual(push.message()?.id, "m3.g")
        XCTAssertEqual(push.message()?.body, MessageBody(json: ["k": "md", "blocks": [["k": "p", "r": ["So far"]]]]))
        for bad in ["", "null", "{}", #"{"live":null}"#, #"{"live":{"role":"assistant"}}"#, #"{"live":"x"}"#, "{"] {
            XCTAssertNil(CoachLivePush(boot: "b", rev: 1, json: bad).message(), bad)
        }
        XCTAssertNil(CoachLivePush(boot: "b", rev: 1, json: nil).message())
        XCTAssertFalse(push.description.contains("So far"), "its printed form carries no text")
    }

    /// D8: off below iOS 18 first (`os`, F-G and round C), then by the policy, a verdict, no transport (`unavailable`);
    /// the status entry says which and offers Try again only for a verdict.
    func testTheStreamFeaturesRuleAndStatus() throws {
        var book = BreakerBook()
        let off = Policy(screens: ["stream": .off])
        XCTAssertTrue(Policy.defaults.screenOn(StreamFeature.name), "a missing key is on")
        XCTAssertFalse(try Policy.parse(Data(#"{"v":1,"screens":{"stream":"off"}}"#.utf8)).get().screenOn("stream"),
                       "today's parser keeps screens.stream off")
        XCTAssertNil(StreamFeature.off(transport: true, policy: .defaults, book: book, shell: "63", page: "P", os: 27))
        XCTAssertEqual(StreamFeature.off(transport: false, policy: .defaults, book: book, shell: "63", page: "P", os: 27), .unavailable)
        XCTAssertEqual(StreamFeature.off(transport: true, policy: off, book: book, shell: "63", page: "P", os: 27), .policy)
        book.recordStaleMarkers([CrashMarker(piece: .stream, pageBuild: "P", shellBuild: "63")], at: t0)
        XCTAssertEqual(StreamFeature.off(transport: true, policy: .defaults, book: book, shell: "63", page: "P", os: 27), .crashes)
        XCTAssertEqual(StreamFeature.off(transport: true, policy: off, book: book, shell: "63", page: "P", os: 27), .policy, "the policy is named first")
        XCTAssertNil(StreamFeature.off(transport: true, policy: .defaults, book: book, shell: "63", page: "P2", os: 27), "a verdict holds for its pair only")
        XCTAssertNil(StreamFeature.off(transport: true, policy: .defaults, book: book, shell: "64", page: "P", os: 27))
        // F-G: iOS 18 and later only; below it off `os` (round C, C-N3: F-G's own word), named first: no switch, Try again
        // or transport can turn it on there
        XCTAssertEqual(StreamFeature.minimumOS, 18)
        XCTAssertEqual(StreamFeature.off(transport: true, policy: .defaults, book: BreakerBook(), shell: "63", page: "P", os: 17), .os)
        XCTAssertEqual(StreamFeature.off(transport: true, policy: .defaults, book: BreakerBook(), shell: "63", page: "P", os: 16), .os)
        XCTAssertNil(StreamFeature.off(transport: true, policy: .defaults, book: BreakerBook(), shell: "63", page: "P", os: 18))
        XCTAssertEqual(StreamFeature.off(transport: true, policy: off, book: book, shell: "63", page: "P", os: 17), .os, "the OS before the policy")
        XCTAssertEqual(StreamFeature.off(transport: true, policy: .defaults, book: book, shell: "63", page: "P", os: 17), .os,
                       "the OS before a verdict: below iOS 18 a verdict offers no Try again")
        XCTAssertEqual(StreamFeature.off(transport: false, policy: .defaults, book: BreakerBook(), shell: "63", page: "P", os: 17), .os,
                       "the OS before no transport")
        XCTAssertEqual(StreamFeature.off(transport: false, policy: off, book: book, shell: "63", page: "P", os: 17), .os, "the OS before all three")
        XCTAssertEqual(StreamFeature.off(transport: false, policy: .defaults, book: BreakerBook(), shell: "63", page: "P", os: 18), .unavailable,
                       "no transport on iOS 18: unavailable, as before")
        XCTAssertEqual(StreamFeature.Off.os.rawValue, "os", "the wire value the page reads")
        XCTAssertEqual(StreamFeature.status(nil), ["name": "stream", "on": true, "canReset": false])
        XCTAssertEqual(StreamFeature.status(.os), ["name": "stream", "on": false, "why": "os", "canReset": false])
        XCTAssertEqual(StreamFeature.status(.unavailable), ["name": "stream", "on": false, "why": "unavailable", "canReset": false])
        XCTAssertEqual(StreamFeature.status(.crashes), ["name": "stream", "on": false, "why": "crashes", "canReset": true])
        XCTAssertEqual(StreamFeature.status(.policy), ["name": "stream", "on": false, "why": "policy", "canReset": false])
        XCTAssertTrue(book.turnBackOn(screen: "stream"), "reset {screen: 'stream'} clears it")
        XCTAssertNil(StreamFeature.off(transport: true, policy: .defaults, book: book, shell: "63", page: "P", os: 27))
        // the status carries it beside the screens, and nothing without it
        let gate = ScreenGate.evaluate(binary: ShellContract.binaryScreens, deviceOff: [], policy: .defaults, book: book, shellBuild: "63",
                                       pageBuild: "P", os: 27)
        let without = ScreenStatus.json(shell: "63", page: "P", binary: ShellContract.binaryScreens, gate: gate, live: [], book: book,
                                        counters: ShellCounters(), launch: LaunchCounts())
        XCTAssertNil(without["features"])
        let with = ScreenStatus.json(shell: "63", page: "P", binary: ShellContract.binaryScreens, gate: gate, live: [], book: book,
                                     counters: ShellCounters(), launch: LaunchCounts(), features: [StreamFeature.status(.crashes)])
        XCTAssertEqual(with["features"], [["name": "stream", "on": false, "why": "crashes", "canReset": true]])
    }

    /// The short section `stream` (DESIGN D8): its line, read back, and its verdict's words.
    func testTheStreamMarkerLine() {
        let m = CrashMarker(piece: .stream, pageBuild: "20261120-1", shellBuild: "63")
        XCTAssertEqual(m.line, "stream@20261120-1 shell 63")
        XCTAssertEqual(CrashMarker(line: m.line), m)
        XCTAssertEqual(CrashMarker(line: "stream@P", defaultShell: "63"), CrashMarker(piece: .stream, pageBuild: "P", shellBuild: "63"))
        XCTAssertEqual(m.piece.name, "stream")
        for bad in ["presenting stream@P shell 63", "streams@P shell 63", "stream@ shell 63", "Stream@P shell 63", "stream P shell 63"] {
            XCTAssertNotEqual(CrashMarker(line: bad)?.piece, .stream, bad)
        }
        var book = BreakerBook()
        let added = book.recordStaleMarkers([m], at: t0)
        XCTAssertEqual(added.map(\.why), ["crash marker: the app closed while reading a reply as it was typed"])
        XCTAssertEqual(book.disabled(piece: "stream", shell: "63", page: "20261120-1")?.piece, "stream")
        XCTAssertNil(StoreOpMarker.read(Data((m.line + "\n1").utf8)), "the store's reader takes only its own")
    }
}
