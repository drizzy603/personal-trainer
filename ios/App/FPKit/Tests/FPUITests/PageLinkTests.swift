#if os(iOS)
import Foundation
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// PageLink (plan task C5) against a real WKWebView whose page stands in for index.html's `window.FPScreens`: intents go
/// one at a time and in order, each with its timeout; answers are classified as the breaker counts them; whatever was
/// asked for under a document that went ends as gone and is never sent again; with no document linked nothing is sent.
@MainActor
final class PageLinkTests: XCTestCase {
    private var webView: WKWebView!
    private var link: PageLink!

    /// The stand-in page. Each intent name does one thing: ping answers, coach.keep answers after `id` ms, coach.stop
    /// never answers, coach.retry refuses, coach.back throws, coach.openSettings answers with no object, coach.model
    /// answers a failure code, log.read's fill answers when `window.__fill()` says so. `window.__got` lists what reached the page, `window.__busy`/`__peak` how many were in it.
    static let page = """
        <!doctype html><meta charset="utf-8"><title>fp</title><script>
        window.__got = []; window.__busy = 0; window.__peak = 0; window.__pending = [];
        window.FPScreens = { v: 1, call: function (name, args) {
          window.__got.push(name + (args && (args.nonce || args.id) ? ':' + (args.nonce || args.id) : ''));
          window.__busy++; window.__peak = Math.max(window.__peak, window.__busy);
          var done = function (v) { window.__busy--; return v; };
          if (name === 'ping') return Promise.resolve(done({ ok: true, v: 1 }));
          if (name === 'coach.keep') return new Promise(function (r) { setTimeout(function () { r(done({ ok: true, id: args.id })); }, Number(args.id)); });
          if (name === 'coach.stop') { var never = new Promise(function () {}); window.__pending.push(never); return never; }
          if (name === 'coach.retry') return Promise.resolve(done({ ok: false, error: 'stale' }));
          if (name === 'coach.back') { window.__busy--; throw new Error('boom'); }
          if (name === 'coach.openSettings') return Promise.resolve(done(42));
          if (name === 'coach.model') return Promise.resolve(done({ ok: false, error: 'bad-args' }));
          if (name === 'log.read' && args.what === 'fill') return new Promise(function (r) { window.__fill = function () { r(done({ ok: true, fields: {} })); }; });
          return Promise.resolve(done({ ok: true }));
        } };
        </script>
        """

    override func setUp() async throws {
        try await WebKitWarmUp.ensure()
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        try await load()
        link = PageLink(webView: webView)
        link.documentGrace = 0.05
        link.setBoot("b1")
    }

    override func tearDown() async throws {
        link = nil
        webView = nil
    }

    /// How long the stand-in page gets to load (ShellBridgeTests' loadWait: 10 s ran out on a loaded Mac and on a
    /// GitHub runner). The wait ends when the page is up, so the length costs a passing run nothing.
    private static let loadWait: TimeInterval = 60

    /// Loads the stand-in page as a new document (the one before it, if any, is marked, so its FPScreens is not taken for
    /// the new one's). `started` runs once the load is asked for, before it ends: the new document's start, which
    /// ShellBridge's document-start script reports, comes long before the page is up.
    private func load(started: (() -> Void)? = nil) async throws {
        _ = try? await webView.evaluateJavaScript("window.__fpOld = true; 0")
        webView.loadHTMLString(Self.page, baseURL: URL(string: "https://fp.test/"))
        started?()
        let deadline = Date().addingTimeInterval(Self.loadWait)
        while Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
            let ready = "typeof window.FPScreens === 'object' && typeof window.__fpOld === 'undefined'"
            if !webView.isLoading, (try? await webView.evaluateJavaScript(ready)) as? Bool == true { return }
        }
        XCTFail("the stand-in page did not load")
    }

    /// Sends and waits for the outcome.
    private func send(_ intent: Intent, timeout: TimeInterval = 5) async -> PageLink.Outcome? {
        await withCheckedContinuation { (c: CheckedContinuation<PageLink.Outcome?, Never>) in
            var once = false
            link.send(intent) { o in
                guard !once else { return }
                once = true
                c.resume(returning: o)
            }
        }
    }

    private func got() async -> [String] {
        ((try? await webView.evaluateJavaScript("window.__got")) as? [String]) ?? []
    }

    func testIntentsGoOneAtATimeInOrderAndAreAnswered() async throws {
        var outcomes: [String] = []
        let all = expectation(description: "three answers")
        all.expectedFulfillmentCount = 3
        link.send(.coachKeep(id: "300")) { outcomes.append("keep " + $0.word); all.fulfill() }
        link.send(.ping) { outcomes.append("ping " + $0.word); all.fulfill() }
        link.send(.coachSend(text: "hi", image: nil, usePending: nil, nonce: "n1")) { outcomes.append("send " + $0.word); all.fulfill() }
        XCTAssertEqual(link.pending, 3)
        await fulfillment(of: [all], timeout: 5)
        XCTAssertEqual(outcomes, ["keep done", "ping done", "send done"], "answered first in, first out")
        let order = await got()
        XCTAssertEqual(order, ["coach.keep:300", "ping", "coach.send:n1"])
        let peak = (try? await webView.evaluateJavaScript("window.__peak")) as? Int
        XCTAssertEqual(peak, 1, "one intent in the page at a time: the ping waited for the slow keep")
        XCTAssertEqual(link.records.map(\.boot), ["b1", "b1", "b1"])
        XCTAssertEqual(link.records.map(\.key), ["300", nil, "n1"])
    }

    /// Contract 5 K3: the connect screen's key travels as `secret`, which a record never keeps (records keep `nonce`, `id`
    /// or `key`), so neither the record nor the probe's view of it (every field ShellProbe writes) holds any of it.
    func testASetKeyRecordCarriesNoKey() async throws {
        let letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
        let secret = String((0..<24).map { _ in letters.randomElement()! })
        let canary = "sk-ant-test-" + secret
        var seen: [PageLink.Record] = []
        link.onRecord = { seen.append($0) }
        let outcome = await send(.coachHomeSetKey(secret: canary))
        XCTAssertEqual(outcome?.word, "done", "the page received it")
        let record = try XCTUnwrap(link.records.last)
        XCTAssertEqual(record.name, "coachHome.setKey")
        XCTAssertNil(record.key, "no nonce, id or key: nothing kept")
        XCTAssertNil(PageLink.key(.coachHomeSetKey(secret: canary)))
        XCTAssertFalse(seen.isEmpty)
        let c = Array(secret)
        let pieces = (0...(c.count - 6)).map { String(c[$0..<$0 + 6]) }
        for r in seen + link.records {
            var text = ""
            dump(r, to: &text)
            // what ShellProbe.intentRecord writes for it
            let probe: [String: Any] = ["seq": r.seq, "name": r.name, "boot": r.boot, "key": r.key ?? NSNull(), "sent": r.sent,
                                        "outcome": r.outcome ?? NSNull(), "ms": r.ms ?? NSNull()]
            text += String(decoding: try JSONSerialization.data(withJSONObject: probe), as: UTF8.self)
            XCTAssertEqual(pieces.filter { text.contains($0) }, [], text)
        }
    }

    /// Progress' keys and ids carry the owner's own words after their first colon (a lift's name): a record, which the
    /// probe writes out, holds what stands before it.
    func testARecordOfAProgressIntentHoldsNoneOfTheOwnersWords() async throws {
        _ = await send(.progressRead(what: "page", key: "lift:Bench Press"))
        XCTAssertEqual(link.records.last?.key, "lift")
        XCTAssertEqual(PageLink.key(.progressOpen(id: "edit:session:17:2026-12-17", args: nil)), "edit")
        XCTAssertEqual(PageLink.key(.progressAct(id: "week", value: "3")), "week")
        XCTAssertEqual(PageLink.key(.settingsAct(id: "theme:x", value: nil)), "theme:x", "no other intent's changes")
        // the Log's by the same rule; a save keeps the nonce a resend would repeat
        XCTAssertEqual(PageLink.key(.logRead(what: "page", key: "lift:Bench Press", fields: nil, text: nil)), "lift")
        XCTAssertEqual(PageLink.key(.logOpen(id: "build:Chest + Back", args: nil)), "build")
        XCTAssertEqual(PageLink.key(.logSave(key: "activity:Padel", fields: ["notes": "x"], nonce: "n7")), "n7")
        XCTAssertNil(PageLink.key(.logAt(place: "sport:Padel", day: nil, path: nil, form: nil)))
        // the programme's keys name a week, a day and an exercise, with no colon between them
        XCTAssertEqual(PageLink.key(.programmeRead(what: "lift", key: "5/Push/Bench Press", fields: nil, text: nil)), "lift")
        XCTAssertEqual(PageLink.key(.programmeAt(key: "pg:log:17:2026-12-17")), "pg")
        XCTAssertEqual(PageLink.key(.programmeAct(id: "save:5/Push/Bench Press", value: nil, fields: ["load": "185"], nonce: "n8")), "n8")
        XCTAssertEqual(PageLink.key(.programmeOpen(id: "coach:Push")), "coach")
    }

    /// The Coach takes up to 35 s to read a described activity: that intent goes beside the queue, so what is asked for
    /// after it is answered meanwhile; it still ends with its document.
    func testAnIntentThatWaitsHoldsNothingBack() async throws {
        let fill = Intent.logRead(what: "fill", key: "activity:Padel", fields: nil, text: "x")
        var order: [String] = []
        func ends(_ n: Int) async throws {
            let deadline = Date().addingTimeInterval(20)
            while order.count < n, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
        }
        link.send(fill) { order.append("fill " + $0.word) }
        link.send(.coachKeep(id: "50")) { _ in order.append("keep") }
        XCTAssertEqual(link.pending, 1, "the queue is the keep's")
        try await ends(1)
        XCTAssertEqual(order, ["keep"])
        XCTAssertEqual(link.records.map(\.sent), [true, true])
        _ = try await webView.evaluateJavaScript("window.__fill(); 0")
        try await ends(2)
        XCTAssertEqual(order, ["keep", "fill done"])
        // its document gone, it is over, and an answer that still comes is dropped
        order = []
        link.send(fill) { order.append("fill " + $0.word) }
        link.setBoot("b2")
        XCTAssertEqual(order, ["fill gone"])
        _ = await send(.ping)
        _ = try await webView.evaluateJavaScript("window.__fill(); 0")
        _ = await send(.ping)
        XCTAssertEqual(order, ["fill gone"])
        // and it has a time of its own
        order = []
        link.timeoutScale = 0.01   // 40 s -> 0.4 s
        link.send(fill) { order.append("fill " + $0.word) }
        try await ends(1)
        XCTAssertEqual(order, ["fill failed timeout"])
    }

    func testAnswersAreClassifiedAsTheBreakerCountsThem() async throws {
        let refused = await send(.coachRetry)
        XCTAssertEqual(refused, .answered(.refused("stale")), "the page's own refusal is an answer")
        // the clock scaled down for the one the page never answers alone: the answers around it keep their 2 s (at 0.2 s
        // a loaded machine lets an answer run out too)
        link.timeoutScale = 0.1   // 2 s -> 0.2 s
        let timedOut = await send(.coachStop)
        link.timeoutScale = 1
        XCTAssertEqual(timedOut, .answered(.failed(.timeout)))
        let threw = await send(.coachBack)
        guard case .answered(.failed(.javascript))? = threw else { return XCTFail("a script error: \(String(describing: threw))") }
        let malformed = await send(.coachOpenSettings)
        guard case .answered(.failed(.malformedReply))? = malformed else { return XCTFail("no object: \(String(describing: malformed))") }
        let code = await send(.coachModel(model: "x"))
        XCTAssertEqual(code, .answered(.failed(.page("bad-args"))))
        let ping = await send(.ping)
        guard case .answered(.done(let reply))? = ping else { return XCTFail("ping") }
        XCTAssertEqual(reply.value["v"]?.int, 1)
        XCTAssertEqual(link.pending, 0)
    }

    func testAnAnswerAfterItsTimeoutIsDropped() async throws {
        link.timeoutScale = 0.1
        var outcomes: [PageLink.Outcome] = []
        link.send(.coachKeep(id: "600")) { outcomes.append($0) }   // its timeout: 0.2 s
        try await Task.sleep(nanoseconds: 1_200_000_000)
        XCTAssertEqual(outcomes, [.answered(.failed(.timeout))], "one outcome: the timeout; the answer at 600 ms is dropped")
    }

    func testNothingIsSentWithNoDocumentLinked() async throws {
        link.setBoot(nil)
        let o = await send(.coachSend(text: "x", image: nil, usePending: nil, nonce: "n9"))
        XCTAssertEqual(o, .notLinked)
        try await Task.sleep(nanoseconds: 200_000_000)
        let order = await got()
        XCTAssertEqual(order, [], "nothing reached the page")
    }

    /// A new document: what was queued or in the page for the old one ends as gone and is never sent again, to the new
    /// document or anyone; the new document's intents go as usual.
    func testADocumentThatGoesTakesItsIntentsWithItAndNothingIsResent() async throws {
        var outcomes: [String] = []
        link.send(.coachKeep(id: "800")) { outcomes.append("keep " + $0.word) }                                       // in the page
        link.send(.coachSend(text: "x", image: nil, usePending: nil, nonce: "old")) { outcomes.append("send " + $0.word) }   // queued
        // in the turn of the sends (no sleep between: after one of 100 ms, a case stalled for 0.7 s found the keep
        // answered at its 800 ms and the queued send gone into the page): the keep is sent, as the read below shows
        link.setBoot(nil)   // the document started over (its hello is awaited)
        XCTAssertEqual(outcomes, ["keep gone", "send gone"])
        link.setBoot("b2")
        let o = await send(.coachSend(text: "y", image: nil, usePending: nil, nonce: "new"))
        XCTAssertEqual(o, .answered(.done(IntentReply(json: ["ok": true]))))
        try await Task.sleep(nanoseconds: 1_000_000_000)   // the old keep's answer comes and is dropped
        let order = await got()
        XCTAssertEqual(order, ["coach.keep:800", "coach.send:new"], "the queued send never reached any page")
        XCTAssertEqual(outcomes, ["keep gone", "send gone"], "each ends once")
        XCTAssertEqual(link.records.filter { $0.key == "old" }.map(\.sent), [false])
    }

    /// A new document (a reload) with an intent in the page: the new document's start (which ShellBridge sees through its
    /// document-start script, here `setBoot(nil)` as the reload is asked for) ends it as gone, no failure of the bridge;
    /// the navigation that follows adds no second outcome (the old timer is cancelled, a late answer dropped) and the new
    /// document never gets it. What this case does not reach: PageLink's own reading of a navigation under an intent
    /// (`answered`'s failure branch and the suspects' grace: the simulator's wckill scenario; `timedOut`'s isLoading
    /// branch: ShellBridgeTests.testALostPingLetsTheNextHoldAskAgain).
    func testANewDocumentWithAnIntentInThePageEndsItAsGone() async throws {
        var outcomes: [PageLink.Outcome] = []
        link.send(.coachStop) { outcomes.append($0) }   // never answers
        // read at once, with no sleep first (the page runs the intent before a read asked for after it; a sleep of 150 ms
        // that the machine stretched was time off the intent's 2 s, which must not run out before the reload is asked
        // for), and again for at most a second only if the page did not have it yet
        var before = await got()
        let inPage = Date().addingTimeInterval(1)
        while before.isEmpty, Date() < inPage {
            try await Task.sleep(nanoseconds: 20_000_000)
            before = await got()
        }
        XCTAssertEqual(before, ["coach.stop"], "it is in the page")
        // the new document's start ends it, as ShellBridge's document-start script does, before the page is up: told only
        // once the whole load had ended, a GitHub runner's slow load let the intent's 2 s timeout run first (15 Nov)
        try await load { self.link.setBoot(nil) }   // the new document started (its hello is awaited)
        XCTAssertEqual(outcomes, [.documentGone], "a reload is no failure of the bridge")
        link.setBoot("b2")
        try await Task.sleep(nanoseconds: 2_500_000_000)   // past the old intent's timeout
        XCTAssertEqual(outcomes, [.documentGone], "it ends once")
        let order = await got()
        XCTAssertEqual(order, [], "the new document never got it")
    }

    /// A caller told of an outcome may ask again at once: still one intent in the page at a time, in order.
    func testAnIntentAskedForFromAnOutcomeStillWaitsItsTurn() async throws {
        var order: [String] = []
        let all = expectation(description: "the two asked again")
        all.expectedFulfillmentCount = 2
        link.send(.coachKeep(id: "300")) { [weak self] o in
            order.append("A " + o.word)
            self?.link.send(.coachKeep(id: "200")) { order.append("C " + $0.word); all.fulfill() }
        }
        link.send(.ping) { [weak self] o in
            order.append("B " + o.word)
            self?.link.send(.coachKeep(id: "100")) { order.append("D " + $0.word); all.fulfill() }
        }
        // in the turn of the sends (no sleep between: after one of 50 ms, a case stalled for a quarter second found A
        // answered at its 300 ms and B in the page): A is sent, as the read at the end shows
        link.setBoot("b2")   // A (in the page) and B (queued) go with their document
        await fulfillment(of: [all], timeout: 5)
        // D answers in 100 ms and C in 200: D after C means D went into the page only once C had answered
        XCTAssertEqual(order, ["A gone", "B gone", "C done", "D done"], "one at a time, in order")
        let got = await got()
        XCTAssertEqual(got, ["coach.keep:300", "coach.keep:200", "coach.keep:100"], "B never reached the page")
    }

    func testDocumentWentAwayReadsWebKitsCodes() {
        XCTAssertTrue(PageLink.documentWentAway(NSError(domain: WKError.errorDomain, code: WKError.webContentProcessTerminated.rawValue)))
        XCTAssertTrue(PageLink.documentWentAway(NSError(domain: WKError.errorDomain, code: WKError.webViewInvalidated.rawValue)))
        XCTAssertTrue(PageLink.documentWentAway(NSError(domain: WKError.errorDomain, code: WKError.javaScriptInvalidFrameTarget.rawValue)))
        XCTAssertFalse(PageLink.documentWentAway(NSError(domain: WKError.errorDomain, code: WKError.javaScriptExceptionOccurred.rawValue,
                                                         userInfo: [NSLocalizedDescriptionKey: "A JavaScript exception occurred"])))
    }
}
#endif
