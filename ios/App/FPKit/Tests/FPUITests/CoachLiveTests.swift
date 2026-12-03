#if os(iOS)
import Combine
import Foundation
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// What the live tests share: a streaming turn on the Heavyweight fixture and the page's live entries for it.
@MainActor
enum LiveFixtures {
    /// The reply id the page reserved for the turn.
    static let reply = "m13.g"

    /// The Heavyweight fixture as a turn in flight: it ends with the owner's question (m11.g), a reply is loading and,
    /// with `liveId`, the page streams it under that id.
    static func turn(boot: String = "b1", rev: Int, liveId: String? = reply, loading: Bool = true, running: [Pill] = []) throws -> CoachModel {
        var m = try CoachFixtures.model("heavyweight-chat")
        m.messages.removeLast()   // the error note: the conversation ends with the owner's "and my squat?"
        m.boot = boot
        m.rev = rev
        m.loading = loading
        m.liveId = loading ? liveId : nil
        m.running = running
        return m
    }

    /// The same conversation once the reply has landed under its reserved id.
    static func landed(boot: String = "b1", rev: Int, id: String = reply, _ text: String, after: [Message] = []) throws -> CoachModel {
        var m = try turn(boot: boot, rev: rev, loading: false)
        m.messages.append(entry(id, text))
        m.messages.append(contentsOf: after)
        return m
    }

    /// The reply's entry as the page builds it over `text` (a paragraph per line; no text: the empty body of a
    /// retraction), by the finished message's own builder.
    static func entry(_ text: String, day: String? = nil) -> Message { entry(reply, text, day: day) }

    static func entry(_ id: String, _ text: String, day: String? = nil) -> Message {
        let lines = text.split(separator: "\n").map(String.init)
        let blocks: [[String: Any]] = lines.map { ["k": "p", "r": [$0]] }
        var o: [String: Any] = ["id": id, "role": "assistant", "at": 1_791_600_000_000 as Double, "local": false, "error": false,
                                "stopped": false, "pills": [], "body": lines.isEmpty ? "" as Any : ["k": "md", "blocks": blocks] as Any]
        if let day { o["day"] = day }
        return Message(json: (try? JSONValue(foundation: o)) ?? .object([:]))
    }

    /// The app's own note after a Stop.
    static func note(_ id: String, _ text: String) -> Message {
        Message(json: (try? JSONValue(foundation: ["id": id, "role": "assistant", "local": true, "stopped": true, "body": text] as [String: Any])) ?? .object([:]))
    }
}

/// The reply being written in the native chat (build 63, DESIGN section 3): CoachStore's live entry (by rev within the
/// drawn model's boot, shown only while the model names its id, `lastLiveID`, the Stop freeze and its lift, published
/// apart from the store), the column's parts (the live reply under the id it lands under), where a live reply lands, and
/// the growth rule.
@MainActor
final class CoachLiveTests: XCTestCase {
    private var store: CoachStore!
    private var asked: [Intent] = []
    private var pending: [(intent: Intent, done: (PageLink.Outcome) -> Void)] = []
    private var bag: Set<AnyCancellable> = []

    override func setUp() async throws {
        store = CoachStore(draft: CoachComposerDraft(defaults: nil))
        asked = []
        pending = []
        bag = []
        store.hooks.ask = { [unowned self] intent, done in
            self.asked.append(intent)
            self.pending.append((intent, done))
        }
    }

    private func answer(_ name: String, _ outcome: PageLink.Outcome, file: StaticString = #filePath, line: UInt = #line) {
        guard let i = pending.firstIndex(where: { $0.intent.name == name }) else { return XCTFail("no \(name) to answer", file: file, line: line) }
        pending.remove(at: i).done(outcome)
    }

    private var done: PageLink.Outcome { .answered(.done(IntentReply(json: ["ok": true]))) }

    private var words: String? { store.live.shown?.body.plainText }

    // MARK: The store

    func testLiveEntriesGoByRevWithinTheDrawnModelsBoot() throws {
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add"), rev: 2, boot: "b1"), .otherBoot, "no model is drawn")
        XCTAssertNil(store.live.shown)
        store.apply(try LiveFixtures.turn(rev: 5))
        XCTAssertNil(store.live.shown, "the entry that came with no model was dropped, not kept")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add"), rev: 6, boot: "b1"), .shown)
        XCTAssertEqual(store.live.shown?.id, LiveFixtures.reply)
        XCTAssertEqual(words, "Add")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("stale"), rev: 6, boot: "b1"), .stale, "the same rev again")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("stale"), rev: 4, boot: "b1"), .stale, "an older rev")
        XCTAssertEqual(words, "Add")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb"), rev: 7, boot: "b1"), .shown)
        XCTAssertEqual(words, "Add 5 lb")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("another document's"), rev: 99, boot: "b0"), .otherBoot)
        XCTAssertEqual(words, "Add 5 lb", "an entry of another boot than the drawn model's changes nothing")
        // the page's models share the boot's rev counter and come between the entries (a tool's pill)
        XCTAssertTrue(store.apply(try LiveFixtures.turn(rev: 8, running: [Pill(label: "Checked your squat", ok: true)])))
        XCTAssertEqual(words, "Add 5 lb", "a model of the same turn keeps the live reply")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb to"), rev: 9, boot: "b1"), .shown)
        // another document's model: nothing of the document before is live, and its revs start again
        XCTAssertTrue(store.apply(try LiveFixtures.turn(boot: "b2", rev: 1, liveId: "m3.h")))
        XCTAssertNil(store.live.shown, "cleared on a new boot")
        XCTAssertNil(store.lastLiveID)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("late"), rev: 10, boot: "b1"), .otherBoot, "the document that went")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("m3.h", "New"), rev: 2, boot: "b2"), .shown, "revs are compared within a boot")
        XCTAssertEqual(words, "New")
    }

    func testTheLiveReplyShowsOnlyWhileTheModelNamesItsId() throws {
        // an entry that comes before the model that names it is kept, and shows once that model is drawn
        store.apply(try LiveFixtures.turn(rev: 3, liveId: nil))
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add"), rev: 4, boot: "b1"), .hidden, "a loading model with no liveId")
        XCTAssertNil(store.live.shown)
        XCTAssertNil(store.lastLiveID, "never shown")
        store.apply(try LiveFixtures.turn(rev: 5))
        XCTAssertEqual(words, "Add")
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        // an entry under another id than the model's liveId
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("m77.g", "Other"), rev: 6, boot: "b1"), .hidden)
        XCTAssertNil(store.live.shown)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5"), rev: 7, boot: "b1"), .shown)
        // a model that names another reply id
        store.apply(try LiveFixtures.turn(rev: 8, liveId: "m99.g"))
        XCTAssertNil(store.live.shown)
        store.apply(try LiveFixtures.turn(rev: 9))
        XCTAssertEqual(words, "Add 5", "named again, the entry shows again")
        // the page takes the words back (D3's re-issue, an error's retry): the same id with an empty body
        XCTAssertEqual(store.applyLive(LiveFixtures.entry(""), rev: 10, boot: "b1"), .hidden)
        XCTAssertNil(store.live.shown)
        XCTAssertNil(store.lastLiveID, "taken back: the reply that lands was not written in view")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb"), rev: 11, boot: "b1"), .shown)
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        // the reply lands: the model holds a message with the id, is not loading and names no liveId
        store.apply(try LiveFixtures.landed(rev: 12, "Add 5 lb to the bar."))
        XCTAssertNil(store.live.shown, "the landed message is the model's own")
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply, "kept for the landing")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("late"), rev: 13, boot: "b1"), .hidden, "nothing live after the landing")
        XCTAssertNil(store.live.shown)
        // a loading model that already holds a message with the reserved id never shows it twice
        var both = try LiveFixtures.landed(rev: 14, "Add 5 lb to the bar.")
        both.loading = true
        both.liveId = LiveFixtures.reply
        store.apply(both)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("twice"), rev: 15, boot: "b1"), .hidden)
        XCTAssertNil(store.live.shown)
    }

    /// The page's live entry exactly as `_fpLiveEntry` builds it (`_coachMsgModel`'s fields), over a body and eyebrow
    /// that the page's own `_coachBodyV1` gives for a prefix of the reply.
    private func pageEntry(eyebrow: String?, body: String) throws -> Message {
        let json = """
        {"id":"\(LiveFixtures.reply)","role":"assistant","at":1791600000000,"day":null,"seed":null,"local":false,"error":false,\
        "stopped":false,"errKind":null,"image":null,"eyebrow":\(eyebrow.map { "\"\($0)\"" } ?? "null"),"body":\(body),\
        "chip":null,"pills":[],"ledger":null}
        """
        return Message(json: try JSONValue(foundation: JSONSerialization.jsonObject(with: Data(json.utf8))))
    }

    /// A %% reply's head (chatui-1): from its `%%type: …` line until its first body line the page's builder gives an
    /// eyebrow and no sections. That is the head of the card that will land, not the page taking the words back: the row
    /// stays, keeps its id and Thinking does not come back. Only a body with nothing to draw (the page's real retraction:
    /// an empty markdown body under the plain eyebrow) takes the words back.
    func testACoachBlocksHeadIsContentAndOnlyAnEmptyBodyIsARetraction() throws {
        let model = try LiveFixtures.turn(rev: 5)
        store.apply(model)
        func row() -> [String] { ChatPart.tail(model, live: store.live.shown).map(\.id) }
        func thinkingAlone() -> Bool {
            let t = ChatPart.tail(model, live: store.live.shown)
            if t.count == 1, case .thinking(_, let bare) = t[0].kind { return !bare }
            return false
        }
        XCTAssertTrue(thinkingAlone(), "no words yet: Thinking")
        // the page's entries for the prefixes of "%%type: Run analysis\nYour pace held.\n%%metric: Pace | 8:07 | ..."
        // (review/final/scratch/chatui/partial.js cmb): the type line whole, then its first body line, then a card
        let head = try pageEntry(eyebrow: "COACH \u{00B7} Run analysis", body: #"{"k":"cmb","sections":[],"actions":[]}"#)
        XCTAssertEqual(store.applyLive(head, rev: 6, boot: "b1"), .shown, "the card's head is content")
        XCTAssertEqual(store.live.shown?.eyebrow, "COACH \u{00B7} Run analysis")
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply, "the row's id is kept from the head on")
        XCTAssertEqual(row(), ["reply-" + LiveFixtures.reply, "thinking"], "the row stands with the dots under it")
        let line = try pageEntry(eyebrow: "COACH \u{00B7} Run analysis",
                                 body: #"{"k":"cmb","sections":[{"k":"md","blocks":[{"k":"p","r":["Your pace held."]}]}],"actions":[]}"#)
        XCTAssertEqual(store.applyLive(line, rev: 7, boot: "b1"), .shown)
        XCTAssertEqual(words, "Your pace held.")
        let card = try pageEntry(eyebrow: "COACH \u{00B7} Run analysis", body: #"{"k":"cmb","sections":[{"k":"md","blocks":[{"k":"p","r":["Your pace held."]}]},"#
                                 + #"{"k":"metrics","rows":[{"label":"PACE","value":"8:07","ref":"vs 8:15 goal","delta":"","tone":"plain"}]}],"actions":[]}"#)
        XCTAssertEqual(store.applyLive(card, rev: 8, boot: "b1"), .shown)
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        XCTAssertFalse(store.events.contains { $0.contains("taken back") }, "never taken back: \(store.events)")
        XCTAssertEqual(store.events.filter { $0.contains("is being written") }.count, 1, "shown once, never hidden and shown again")
        // the page's real retraction (D3's re-issue, an error's retry): the same id, the plain eyebrow, an empty body
        let back = try pageEntry(eyebrow: "COACH", body: #"{"k":"md","blocks":[]}"#)
        XCTAssertEqual(store.applyLive(back, rev: 9, boot: "b1"), .hidden, "an empty body is the page taking the words back")
        XCTAssertNil(store.live.shown)
        XCTAssertNil(store.lastLiveID)
        XCTAssertTrue(thinkingAlone(), "Thinking comes back")
        XCTAssertTrue(store.events.contains { $0.contains("taken back") })
        // a coach block with neither an eyebrow nor a section has nothing to draw either
        XCTAssertEqual(store.applyLive(head, rev: 10, boot: "b1"), .shown)
        let bare = try pageEntry(eyebrow: nil, body: #"{"k":"cmb","sections":[],"actions":[]}"#)
        XCTAssertEqual(store.applyLive(bare, rev: 11, boot: "b1"), .hidden)
        XCTAssertNil(store.lastLiveID)
    }

    func testLastLiveIDIsKeptUntilTheNextTurnStartsOrAnotherDocumentComes() throws {
        store.apply(try LiveFixtures.turn(rev: 1))
        XCTAssertNil(store.lastLiveID, "a streaming turn with no words yet")
        store.applyLive(LiveFixtures.entry("Add"), rev: 2, boot: "b1")
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        store.apply(try LiveFixtures.landed(rev: 3, "Add 5 lb."))
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        store.apply(try LiveFixtures.landed(rev: 4, "Add 5 lb."))   // the idle chat's later models (a photo, the room)
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        // the next turn starts: streaming under its own id, or not streaming at all
        var next = try LiveFixtures.landed(rev: 5, "Add 5 lb.")
        next.loading = true
        next.liveId = "m15.g"
        store.apply(next)
        XCTAssertNil(store.lastLiveID, "the next turn's start")
        store.applyLive(LiveFixtures.entry("m15.g", "Yes"), rev: 6, boot: "b1")
        XCTAssertEqual(store.lastLiveID, "m15.g")
        next.rev = 7
        next.liveId = nil   // a turn the page does not stream (the page fell back to its own fetch)
        store.apply(next)
        XCTAssertNil(store.lastLiveID)
        // another document's model
        store.apply(try LiveFixtures.turn(rev: 8))
        store.applyLive(LiveFixtures.entry("Add"), rev: 9, boot: "b1")
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply)
        store.apply(try LiveFixtures.landed(boot: "b2", rev: 1, "Add 5 lb."))
        XCTAssertNil(store.lastLiveID, "a new boot")
        // the chat down when its document goes: nothing is drawn, the reply being written goes with its model
        store.apply(try LiveFixtures.turn(boot: "b2", rev: 2))
        store.applyLive(LiveFixtures.entry("Add"), rev: 3, boot: "b2")
        XCTAssertNotNil(store.live.shown)
        store.documentGone(chatUp: true)
        XCTAssertNotNil(store.live.shown, "up across a reload: the old document's model stays drawn, its live reply with it")
        store.documentGone(chatUp: false)
        XCTAssertNil(store.live.shown)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5"), rev: 4, boot: "b2"), .otherBoot, "no model is drawn")
    }

    func testStopFreezesTheLiveRowAtOnceAndARefusedStopLiftsIt() throws {
        store.apply(try LiveFixtures.turn(rev: 1))
        store.applyLive(LiveFixtures.entry("Add"), rev: 2, boot: "b1")
        store.handle(.coachStop)
        XCTAssertEqual(asked.map(\.name), ["coach.stop"], "Stop is still the page's to decide")
        XCTAssertTrue(store.live.frozen)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5"), rev: 3, boot: "b1"), .frozen)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb"), rev: 4, boot: "b1"), .frozen)
        XCTAssertEqual(words, "Add", "frozen at once: later pushes of the turn are not drawn")
        // inside the turn's first half second the page refuses (`just-sent`): the reply goes on from the newest entry
        answer("coach.stop", .answered(.refused("just-sent")))
        XCTAssertFalse(store.live.frozen)
        XCTAssertEqual(words, "Add 5 lb", "lifted: the newest entry that came meanwhile shows")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb to"), rev: 5, boot: "b1"), .shown)
        // a Stop the page takes: the row stays frozen until the page's model ends the turn
        store.handle(.coachStop)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb to the"), rev: 6, boot: "b1"), .frozen)
        answer("coach.stop", done)
        XCTAssertTrue(store.live.frozen)
        XCTAssertEqual(words, "Add 5 lb to")
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add 5 lb to the bar"), rev: 7, boot: "b1"), .frozen)
        store.apply(try LiveFixtures.landed(rev: 8, "Add 5 lb to the", after: [LiveFixtures.note("m14.g", "Stopped.")]))
        XCTAssertFalse(store.live.frozen, "the turn is over")
        XCTAssertNil(store.live.shown)
        XCTAssertEqual(store.lastLiveID, LiveFixtures.reply, "what was written stays as the reply (D5)")
    }

    func testAStopBeforeAnyWordsShowsNoneAndEveryEndButThePagesOkLiftsIt() throws {
        // no words yet: the freeze keeps them from ever appearing
        store.apply(try LiveFixtures.turn(rev: 1))
        store.handle(.coachStop)
        XCTAssertTrue(store.live.frozen)
        XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add"), rev: 2, boot: "b1"), .frozen)
        XCTAssertNil(store.live.shown)
        XCTAssertNil(store.lastLiveID)
        answer("coach.stop", .answered(.failed(.timeout)))
        XCTAssertEqual(words, "Add", "a page that did not answer: the reply goes on")
        for (rev, outcome) in [(3, PageLink.Outcome.documentGone), (5, .notLinked), (7, .answered(.refused("idle")))] {
            store.handle(.coachStop)
            XCTAssertEqual(store.applyLive(LiveFixtures.entry("Add \(rev)"), rev: rev, boot: "b1"), .frozen)
            answer("coach.stop", outcome)
            XCTAssertFalse(store.live.frozen, outcome.word)
            XCTAssertEqual(words, "Add \(rev)", outcome.word)
        }
        // a second press while frozen asks again and changes nothing; one refusal lifts the turn's freeze
        store.handle(.coachStop)
        store.handle(.coachStop)
        XCTAssertEqual(pending.count, 2)
        answer("coach.stop", .answered(.refused("just-sent")))
        XCTAssertFalse(store.live.frozen)
        answer("coach.stop", done)
        XCTAssertFalse(store.live.frozen, "the first press's ok after the lift freezes nothing again")
        // a turn the page does not stream: Stop goes to the page and nothing freezes
        store.apply(try LiveFixtures.turn(rev: 20, liveId: nil))
        store.handle(.coachStop)
        XCTAssertFalse(store.live.frozen)
        answer("coach.stop", done)
        // a late refusal of the turn before never lifts the next turn's freeze
        store.apply(try LiveFixtures.turn(rev: 21))
        store.handle(.coachStop)
        store.apply(try LiveFixtures.landed(rev: 22, "Add.", after: [LiveFixtures.note("m14.g", "Stopped.")]))
        var next = try LiveFixtures.landed(rev: 23, "Add.", after: [LiveFixtures.note("m14.g", "Stopped.")])
        next.loading = true
        next.liveId = "m16.g"
        store.apply(next)
        XCTAssertFalse(store.live.frozen, "a new turn starts unfrozen")
        store.handle(.coachStop)
        XCTAssertTrue(store.live.frozen)
        answer("coach.stop", .answered(.refused("idle")))   // the first turn's Stop, answered late
        XCTAssertTrue(store.live.frozen, "the turn before's answer is not this turn's")
        answer("coach.stop", .answered(.refused("just-sent")))
        XCTAssertFalse(store.live.frozen)
    }

    /// DESIGN section 3: the live entry is in its own ObservableObject, so only its row is drawn again as the words come.
    func testOnlyTheLiveObjectPublishesAsTheWordsCome() throws {
        store.apply(try LiveFixtures.turn(rev: 1))
        var storeChanges = 0, liveChanges = 0
        store.objectWillChange.sink { storeChanges += 1 }.store(in: &bag)
        store.live.objectWillChange.sink { liveChanges += 1 }.store(in: &bag)
        for i in 2 ... 40 { store.applyLive(LiveFixtures.entry(String(repeating: "word ", count: i)), rev: i, boot: "b1") }
        XCTAssertEqual(storeChanges, 0, "the store (the conversation) never publishes for a live entry")
        XCTAssertEqual(liveChanges, 39)
        store.applyLive(LiveFixtures.entry(String(repeating: "word ", count: 40)), rev: 41, boot: "b1")
        XCTAssertEqual(liveChanges, 39, "the same entry under a newer rev draws nothing again")
        store.handle(.coachStop)
        store.applyLive(LiveFixtures.entry("frozen"), rev: 42, boot: "b1")
        XCTAssertEqual(liveChanges, 39, "a frozen row is not drawn again")
        XCTAssertEqual(storeChanges, 0)
    }

    func testDescribeCarriesTheLiveFieldsAndNeverTheWords() throws {
        let canary = "zebracanary"
        store.apply(try LiveFixtures.turn(rev: 1))
        var live = try XCTUnwrap(store.describe()["live"] as? [String: Any])
        XCTAssertTrue(live["id"] is NSNull)
        XCTAssertEqual(live["liveId"] as? String, LiveFixtures.reply, "a streaming turn is loading")
        XCTAssertEqual(live["chars"] as? Int, 0)
        XCTAssertTrue(live["rev"] is NSNull)
        store.applyLive(LiveFixtures.entry("Add \(canary)"), rev: 2, boot: "b1")
        store.handle(.coachStop)
        live = try XCTUnwrap(store.describe()["live"] as? [String: Any])
        XCTAssertEqual(live["id"] as? String, LiveFixtures.reply)
        XCTAssertEqual(live["chars"] as? Int, 15)
        XCTAssertEqual(live["rev"] as? Int, 2)
        XCTAssertEqual(live["frozen"] as? Bool, true)
        XCTAssertEqual(live["lastLiveID"] as? String, LiveFixtures.reply)
        XCTAssertFalse(String(describing: live).contains(canary), "the live fields never carry the words")
        XCTAssertFalse(store.events.joined(separator: "\n").contains(canary), "nor the store's events")
        XCTAssertLessThan(store.events.count, 8, "one line per change of state, never one per entry: \(store.events)")
    }

    // MARK: The column's parts

    func testTheLiveReplyStandsUnderTheIdItWillLandUnder() throws {
        let turn = try LiveFixtures.turn(rev: 1, running: [Pill(label: "Checked your squat", ok: true)])
        let plain = ChatPart.parts(turn)
        XCTAssertEqual(plain.suffix(2).map(\.id), ["turn-m11.g", "thinking"])
        guard case .thinking(let running, let bare)? = plain.last?.kind else { return XCTFail("no thinking part") }
        XCTAssertFalse(bare, "no words yet: COACH, the tools, Thinking…")
        XCTAssertEqual(running.map(\.label), ["Checked your squat"])
        // with words: the reply as it will land, then the tools and the dots without a second eyebrow
        let entry = LiveFixtures.entry("Add 5 lb.")
        let live = ChatPart.parts(turn, live: entry)
        XCTAssertEqual(live.suffix(3).map(\.id), ["turn-m11.g", "reply-m13.g", "thinking"])
        let row = live[live.count - 2]
        XCTAssertTrue(row.live)
        guard case .reply(let drawn) = row.kind else { return XCTFail("the live row is not the reply's own view") }
        XCTAssertEqual(drawn, entry, "drawn by the finished reply's own view, from the page's entry")
        guard case .thinking(_, let bareNow)? = live.last?.kind else { return XCTFail("no dots") }
        XCTAssertTrue(bareNow)
        XCTAssertEqual(Array(live.dropLast(2)).map(\.id), ChatPart.messageParts(turn).map(\.id), "the messages' own parts are untouched")
        // the landed conversation has the same part at the same place, with the same gap over it
        let landed = ChatPart.parts(try LiveFixtures.landed(rev: 2, "Add 5 lb."))
        XCTAssertEqual(landed.last?.id, "reply-m13.g")
        XCTAssertEqual(landed.count - 1, live.count - 2, "the same index")
        XCTAssertEqual(ChatPart.extraTop(landed, landed.count - 1), ChatPart.extraTop(live, live.count - 2))
        XCTAssertEqual(ChatPart.extraTop(live, live.count - 2), 12, "20 px under the owner's turn, as a landed reply")
        // a reply that opens a day carries its divider, as its message will
        let dated = ChatPart.parts(turn, live: LiveFixtures.entry(LiveFixtures.reply, "Add", day: "Today"))
        XCTAssertEqual(dated.suffix(4).map(\.id), ["turn-m11.g", "day-m13.g", "reply-m13.g", "thinking"])
        // never under an id the model does not name, and never once the turn is over
        XCTAssertEqual(ChatPart.parts(turn, live: LiveFixtures.entry("m77.g", "Other")).map(\.id), plain.map(\.id))
        let over = try LiveFixtures.landed(rev: 3, "Add 5 lb.")
        XCTAssertEqual(ChatPart.parts(over, live: entry).map(\.id), ChatPart.parts(over).map(\.id))
    }

    // MARK: Landing

    func testAReplyThatWasWrittenInViewStaysWhereTheReaderHasIt() throws {
        let landed = try LiveFixtures.landed(rev: 2, "Add 5 lb.")
        let from = "m11.g+thinking"
        func land(atEnd: Bool, pinned: Bool, _ m: CoachModel, lastLive: String?, unscrolled: Bool = false) -> CoachChatView.Landing {
            CoachChatView.landing(atEnd: atEnd, pinned: pinned, from: from, model: m, unscrolled: unscrolled, lastLive: lastLive)
        }
        // the reply that lands is the one that was being written: it stays where it stood on screen, wherever the reader
        // is (F3: its own mark is what stays, not the offset, so rows above it that change with it move nothing under them)
        let hold = CoachChatView.Landing.hold("mark-reply-" + LiveFixtures.reply)
        XCTAssertEqual(land(atEnd: true, pinned: false, landed, lastLive: LiveFixtures.reply), hold, "following the end")
        XCTAssertEqual(land(atEnd: false, pinned: false, landed, lastLive: LiveFixtures.reply), hold, "its start pinned, or scrolled away")
        XCTAssertEqual(land(atEnd: false, pinned: true, landed, lastLive: LiveFixtures.reply), hold, "even inside an owner's action's window")
        // its words were taken back, or none were shown: it lands as a reply always has
        XCTAssertEqual(land(atEnd: true, pinned: false, landed, lastLive: nil), .turn("mark-turn-m11.g"))
        XCTAssertEqual(land(atEnd: false, pinned: false, landed, lastLive: nil), .stay)
        XCTAssertEqual(land(atEnd: true, pinned: false, landed, lastLive: ""), .turn("mark-turn-m11.g"))
        XCTAssertEqual(land(atEnd: true, pinned: false, landed, lastLive: "m9.g"), .turn("mark-turn-m11.g"), "another reply's id")
        // a Stop: the partial reply (the live id) and then the note, which brings the end as before
        let stopped = try LiveFixtures.landed(rev: 3, "Add 5", after: [LiveFixtures.note("m14.g", "Stopped.")])
        XCTAssertEqual(land(atEnd: false, pinned: true, stopped, lastLive: LiveFixtures.reply), .end)
        XCTAssertEqual(land(atEnd: true, pinned: false, stopped, lastLive: LiveFixtures.reply), .end)
        XCTAssertEqual(land(atEnd: false, pinned: false, stopped, lastLive: LiveFixtures.reply), .stay)
        XCTAssertEqual(land(atEnd: true, pinned: true, landed, lastLive: nil, unscrolled: true), .stay)
        // build 62's rule, with no live reply named, is unchanged
        XCTAssertEqual(CoachChatView.landing(atEnd: true, pinned: false, from: from, model: landed, unscrolled: false), .turn("mark-turn-m11.g"))
    }

    func testTheConversationHoldsItsHeightOnlyUnderTheReplyThatWasWritten() throws {
        let landed = try LiveFixtures.landed(rev: 2, "Add 5 lb.")
        XCTAssertTrue(CoachChatView.holds(model: landed, lastLive: LiveFixtures.reply))
        XCTAssertFalse(CoachChatView.holds(model: landed, lastLive: nil), "a reply that was not written in view")
        XCTAssertFalse(CoachChatView.holds(model: landed, lastLive: "m9.g"))
        XCTAssertFalse(CoachChatView.holds(model: try LiveFixtures.turn(rev: 3), lastLive: LiveFixtures.reply), "while it is being written")
        let stopped = try LiveFixtures.landed(rev: 4, "Add 5", after: [LiveFixtures.note("m14.g", "Stopped.")])
        XCTAssertFalse(CoachChatView.holds(model: stopped, lastLive: LiveFixtures.reply), "a note came after it: the end is brought into view")
        // F-H: the growth rule runs while a reply is in flight and while the landed one is held, not otherwise
        XCTAssertTrue(CoachChatView.grows(model: try LiveFixtures.turn(rev: 5), lastLive: nil), "in flight")
        XCTAssertTrue(CoachChatView.grows(model: landed, lastLive: LiveFixtures.reply), "held")
        XCTAssertFalse(CoachChatView.grows(model: landed, lastLive: nil), "a reply that was not written in view")
        XCTAssertFalse(CoachChatView.grows(model: stopped, lastLive: LiveFixtures.reply))
    }

    // MARK: Growth

    /// A scroll view as UIKit keeps one: a conversation `height` tall whose top is `offset` above the viewport's, the
    /// live reply's mark `markTop` from the conversation's top (nil: no words show).
    private struct Scroller {
        var height: CGFloat
        var offset: CGFloat
        var viewport: CGFloat
        var markTop: CGFloat?

        var measure: ChatScroll {
            ChatScroll(end: height - offset, height: height, mark: markTop.map { $0 - offset }, viewport: viewport)
        }

        /// `scrollTo(id, anchor:)` as the scroll view makes it: clamped to what the conversation allows.
        mutating func make(_ move: CoachChatView.Growth) {
            let most = max(0, height - viewport)
            switch move {
            case .stay: break
            case .end: offset = most
            case .reply: offset = min(max(0, markTop ?? most), most)
            }
        }
    }

    func testTheGrowthRuleFollowsTheEndThenPinsTheReplysStartAndNeverMovesAReaderWhoScrolled() {
        func grow(_ s: inout Scroller, by d: CGFloat, loading: Bool = true) -> CoachChatView.Growth {
            let before = s.measure
            s.height += d
            let move = CoachChatView.growth(loading: loading, unscrolled: false, before: before, now: s.measure)
            let said = CoachChatView.after(move, now: s.measure)
            s.make(move)
            XCTAssertEqual(said, s.measure, "where the rule says the scroll view stands after \(move) is where it stands")
            return move
        }
        // Thinking, at the end, a tool's pill arrives: the end stays in view
        var s = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: nil)
        XCTAssertEqual(grow(&s, by: 30), .end)
        XCTAssertEqual(s.offset, 1430)
        // the first words: the reply's mark is 1900 from the top, 470 under the header, and the reply fits: the end follows
        s.markTop = 1900
        for _ in 0 ..< 8 {
            XCTAssertEqual(grow(&s, by: 40), .reply)
            XCTAssertEqual(s.height - s.offset, s.viewport, accuracy: 0.01, "the end stays in view while the reply's top is below the header")
        }
        XCTAssertEqual(s.offset, 1750)
        // the reply's top would pass the header: its start is pinned and the words grow below
        XCTAssertEqual(grow(&s, by: 160), .reply)
        XCTAssertEqual(s.offset, 1900, "pinned: the mark at the top")
        XCTAssertEqual(s.measure.mark ?? -1, 0, accuracy: 0.01)
        let pinned = s.offset
        for _ in 0 ..< 20 {
            XCTAssertEqual(grow(&s, by: 40), .stay, "pinned: nothing more moves")
            XCTAssertEqual(s.offset, pinned)
        }
        // the reader scrolls to the end of the long reply and reads on: left alone
        s.offset = s.height - s.viewport
        XCTAssertEqual(grow(&s, by: 40), .stay, "a reader at the end of a reply longer than the screen is not thrown back to its start")
        XCTAssertEqual(s.offset, s.height - 40 - s.viewport)

        // a reader who scrolled up a little while the end was being followed is never moved
        var up = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: 1900)
        up.offset -= 30
        XCTAssertEqual(grow(&up, by: 40), .stay)
        XCTAssertEqual(up.offset, 1370)
        // back at the very end, the end is followed again
        up.offset = up.height - up.viewport
        XCTAssertEqual(grow(&up, by: 40), .reply)
        XCTAssertEqual(up.height - up.offset, up.viewport, accuracy: 0.01)

        // the words are taken back (the reply's row goes): a reader at the end stays at the end
        var back = Scroller(height: 2200, offset: 1600, viewport: 600, markTop: 1900)
        back.markTop = nil
        XCTAssertEqual(grow(&back, by: -250), .end)
        XCTAssertEqual(back.offset, 1350)

        // not while idle, not for a scroll (no change of height), not in the contact sheets' whole conversation
        var idle = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: nil)
        XCTAssertEqual(grow(&idle, by: 40, loading: false), .stay)
        let m = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: 1900).measure
        var scrolled = m
        scrolled.end = (m.end ?? 0) + 50
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: m, now: scrolled), .stay)
        var taller = m
        taller.height = 2040
        taller.end = (m.end ?? 0) + 40
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: true, before: m, now: taller), .stay)
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: ChatScroll(), now: taller), .stay, "nothing measured yet")
    }

    /// Two changes can come before the scroll view has reported the first move: the second is judged against where the
    /// first move leaves it (`after`), never against the stale measure, which would read as a reader who scrolled.
    func testASecondChangeIsJudgedAgainstWhereTheFirstMoveLeavesTheScrollView() {
        let before = ChatScroll(end: 600, height: 2000, mark: 500, viewport: 600)
        let first = ChatScroll(end: 640, height: 2040, mark: 500, viewport: 600)   // 40 pt of words, not yet scrolled
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: before, now: first), .reply)
        let left = CoachChatView.after(.reply, now: first)
        XCTAssertEqual(left, ChatScroll(end: 600, height: 2040, mark: 460, viewport: 600))
        let second = ChatScroll(end: 680, height: 2080, mark: 500, viewport: 600)   // 40 more, the first move still to be made
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: left, now: second), .reply)
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: first, now: second), .stay,
                       "against the stale measure the reader would look scrolled away (why `after` is kept)")
    }

    /// F3 (DESIGN section 8, round D): the model that lands the reply written in view can change the rows above it (the
    /// page's cap drops the oldest message, the earlier reply's PLAN CHANGES card goes, a day's divider comes). `keep`
    /// reads what they gained or lost from the reply's place in the conversation (no scroll changes it), puts the reply's
    /// mark back where it stood on screen and hands the growth rule the conversation before the change as it would have
    /// stood with those rows already changed, so the rule judges only what came under the reply.
    func testTheLandingKeepsTheReplysTopWhateverTheRowsAboveItDid() throws {
        // the reply's mark 1900 from the conversation's top, the conversation 2000 tall, the reader at its end
        let live = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: 1900).measure
        XCTAssertEqual(live.markInContent ?? -1, 1900, accuracy: 0.01)
        func landed(above: CGFloat, below: CGFloat) -> ChatScroll {
            // the offset as UIKit kept it; the room under the reply held, plus what came under it
            Scroller(height: 2000 + above + below, offset: 1400, viewport: 600, markTop: 1900 + above).measure
        }
        // the oldest message (318 pt) dropped as the reply lands, nothing under it: the mark is put back 318 pt lower
        let drop = try XCTUnwrap(CoachChatView.keep(before: live, now: landed(above: -318, below: 0)))
        XCTAssertEqual(drop.above, -318, accuracy: 0.01)
        XCTAssertEqual(drop.by, -318, accuracy: 0.01, "kept, it would stand 318 pt higher")
        XCTAssertEqual(drop.kept, ChatScroll(end: 600, height: 1682, mark: 500, viewport: 600), "the reply's top and the end where they stood")
        XCTAssertEqual(drop.judged.height, 1682)
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: drop.judged, now: drop.kept), .stay,
                       "nothing came under the reply: nothing more moves")
        // ... with PLAN CHANGES (260 pt) under it: judged by those 260 pt alone, the card is brought into view (F-H)
        let card = try XCTUnwrap(CoachChatView.keep(before: live, now: landed(above: -318, below: 260)))
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: card.judged, now: card.kept), .reply)
        XCTAssertEqual(CoachChatView.after(.reply, now: card.kept).mark ?? -1, 500 - 260, accuracy: 0.01,
                       "the reply's start goes up by what came under it, not by what went above it")
        // the earlier reply's card retired (-260) as the same card comes under the reply (+260): the conversation's height
        // is what it was, and still the card under the reply is brought into view
        let swap = try XCTUnwrap(CoachChatView.keep(before: live, now: landed(above: -260, below: 260)))
        XCTAssertEqual(swap.kept.height, live.height)
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: live, now: swap.kept), .stay,
                       "judged on the whole height, the card would stay below the screen")
        XCTAssertEqual(CoachChatView.growth(loading: true, unscrolled: false, before: swap.judged, now: swap.kept), .reply)
        // a row added above (a day's divider, 30 pt): put back 30 pt higher
        let added = try XCTUnwrap(CoachChatView.keep(before: live, now: landed(above: 30, below: 0)))
        XCTAssertEqual(added.by, 30, accuracy: 0.01)
        XCTAssertEqual(added.kept.mark ?? -1, 500, accuracy: 0.01)
        // the chat's own scroll already made (the offset moved by what went above): nothing to put back
        var made = Scroller(height: 1682, offset: 1082, viewport: 600, markTop: 1582)
        let done = try XCTUnwrap(CoachChatView.keep(before: live, now: made.measure))
        XCTAssertEqual(done.by, 0, accuracy: 0.01)
        XCTAssertEqual(done.above, -318, accuracy: 0.01)
        // a scroll alone changes nothing above the reply
        made.offset -= 120
        XCTAssertEqual(try XCTUnwrap(CoachChatView.keep(before: done.kept, now: made.measure)).above, 0, accuracy: 0.01)
        // no mark measured on either side: nothing to keep
        XCTAssertNil(CoachChatView.keep(before: Scroller(height: 2000, offset: 1400, viewport: 600, markTop: nil).measure, now: live))
        XCTAssertNil(CoachChatView.keep(before: live, now: Scroller(height: 2000, offset: 1400, viewport: 600, markTop: nil).measure))
        // the scroll that puts a mark's top y from the scroll view's top aligns the same fraction of the mark and the view
        XCTAssertEqual(CoachChatView.keepAnchor(y: 0, viewport: 600, height: 12), UnitPoint(x: 0, y: 0))
        XCTAssertEqual(CoachChatView.keepAnchor(y: 294, viewport: 600, height: 12), UnitPoint(x: 0, y: 0.5))
        XCTAssertEqual(CoachChatView.keepAnchor(y: -588, viewport: 600, height: 12), UnitPoint(x: 0, y: -1), "above the screen too")
        XCTAssertNil(CoachChatView.keepAnchor(y: 10, viewport: 12, height: 12), "no room to align in")
    }

    /// Round E (F3's hold): the hold is the landing's own measure's and nothing after it (`landingHold`). The landing's own
    /// measure is the first that carries the landed model's key; every later one carries the same key (a scroll, the
    /// earlier reply's card retired) and is the scroll view's. A landing's own measure in which nothing above the reply
    /// changed holds nothing, a scroll that came in that measure included (the reader's finger as the reply lands).
    func testTheHoldIsTheLandingsOwnMeasuresAndNothingAfterIt() throws {
        let landed = try LiveFixtures.landed(rev: 2, "Add 5 lb.")
        let reply = LiveFixtures.reply, thinking = "m11.g+thinking"
        let live = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: 1900).measure
        func hold(old: String?, key: String = reply, now: ChatScroll, model: CoachModel? = nil, lastLive: String? = reply,
                  unscrolled: Bool = false) -> (id: String, kept: ChatScroll, judged: ChatScroll, by: CGFloat)? {
            CoachChatView.landingHold(old: old, key: key, before: live, now: now, model: model ?? landed, unscrolled: unscrolled, lastLive: lastLive)
        }
        // the oldest message (318 pt) dropped as the reply lands, the offset as UIKit kept it: the landing's own measure
        // holds the reply's top where it stood
        let drop = Scroller(height: 1682, offset: 1400, viewport: 600, markTop: 1582).measure
        let h = try XCTUnwrap(hold(old: thinking, now: drop))
        XCTAssertEqual(h.id, "mark-reply-" + reply)
        XCTAssertEqual(h.by, -318, accuracy: 0.01)
        XCTAssertEqual(h.kept.mark ?? -1, 500, accuracy: 0.01)
        XCTAssertEqual(h.judged.height ?? -1, 1682, accuracy: 0.01)
        // the same change measured under the key the measure before already carried: after the landing, the scroll view's
        XCTAssertNil(hold(old: reply, now: drop), "a change above the reply after its landing")
        XCTAssertNil(hold(old: nil, now: drop), "no measure before it")
        // a quiet landing: its own measure holds nothing ...
        XCTAssertNil(hold(old: thinking, now: live), "nothing changed above the reply")
        // ... and a scroll that comes in that same measure is the reader's: the reply is not put back
        let scrolled = Scroller(height: 2000, offset: 1200, viewport: 600, markTop: 1900).measure
        XCTAssertEqual(try XCTUnwrap(CoachChatView.keep(before: live, now: scrolled)).by, 200, accuracy: 0.01, "the reader scrolled 200 pt")
        XCTAssertNil(hold(old: thinking, now: scrolled), "a scroll that came with the landing")
        // not the landing of the reply written in view
        XCTAssertNil(hold(old: thinking, now: drop, lastLive: nil), "a reply that was not written in view")
        XCTAssertNil(hold(old: thinking, now: drop, unscrolled: true), "the contact sheets")
        XCTAssertNil(hold(old: "m10.g", key: "m11.g+thinking", now: drop, model: try LiveFixtures.turn(rev: 3)), "a new turn")
    }

    /// Round F (check E's F-A): the scroll view's own height comes first. `carried` takes the reader's place into a new
    /// height once (a reader at the end: the end at the new bottom edge, its scroll still to be made; anyone else: the top
    /// where it was), and `judge` reads a measure laid out with the new height and the old offset against that place:
    /// a quiet landing leaves the reader at the end, the cap's drop keeps the reply where the keys put it, what came
    /// under it comes into view as far as its start stays in the new height, and a row's jump the keep undoes is no
    /// reason to think a pinned reader is at the end.
    func testTheScrollViewsNewHeightCarriesTheReadersPlaceFirst() throws {
        let landed = try LiveFixtures.landed(rev: 2, "Add 5 lb.")
        let reply = LiveFixtures.reply, thinking = "m11.g+thinking", mark = "mark-reply-" + LiveFixtures.reply
        func judge(_ before: ChatScroll, _ now: ChatScroll, brings: Bool) -> CoachChatView.Judgement {
            CoachChatView.judge(before: before, now: now, bringsEnd: brings, old: thinking, key: reply, model: landed, unscrolled: false,
                                lastLive: reply)
        }
        // the reader at the end, the reply's top 450 under the header; the keys take 300 pt
        let live = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: 1850).measure
        let up = try XCTUnwrap(CoachChatView.carried(live, to: 300, atEnd: true))
        XCTAssertTrue(up.bringsEnd)
        XCTAssertEqual(up.place, ChatScroll(end: 300, height: 2000, mark: 150, viewport: 300), "the end at the new bottom edge")
        XCTAssertNil(CoachChatView.carried(up.place, to: 300, atEnd: true), "carried once: the other handler finds it done")
        XCTAssertNil(CoachChatView.carried(live, to: 600.3, atEnd: true), "the same height")
        let keptTop = try XCTUnwrap(CoachChatView.carried(live, to: 300, atEnd: false))
        XCTAssertFalse(keptTop.bringsEnd)
        XCTAssertEqual(keptTop.place, ChatScroll(end: 600, height: 2000, mark: 450, viewport: 300), "anyone else: the top kept")
        let down = try XCTUnwrap(CoachChatView.carried(up.place, to: 600, atEnd: true))
        XCTAssertEqual(down.place, ChatScroll(end: 600, height: 2000, mark: 450, viewport: 600), "the keys go: the end follows down")

        // F-A: a quiet landing laid out with the new height, the old offset still in it
        let quiet = Scroller(height: 2000, offset: 1400, viewport: 300, markTop: 1850).measure
        let fa = judge(up.place, quiet, brings: true)
        XCTAssertEqual(fa.scroll, .none, "the carry's own scroll brings the end")
        XCTAssertEqual(fa.last, up.place)
        XCTAssertTrue(fa.atEnd, "the reader is still at the end")
        XCTAssertFalse(judge(up.place, quiet, brings: false).atEnd, "read on the old offset, the reader looked scrolled away (F-A)")
        XCTAssertFalse(judge(live, quiet, brings: false).atEnd, "and judged without the carry")

        // the cap's drop (318 pt) in the same update: the reply where the keys put it, not 318 pt higher; no keep scroll
        let drop = Scroller(height: 1682, offset: 1400, viewport: 300, markTop: 1532).measure
        let cap = judge(up.place, drop, brings: true)
        XCTAssertEqual(cap.scroll, .none, "the end the carry brings already puts the reply there")
        XCTAssertEqual(cap.last, ChatScroll(end: 300, height: 1682, mark: 150, viewport: 300))
        XCTAssertTrue(cap.atEnd)
        // judged against the place under the old height, the keep would put the reply back below the new bottom edge
        let stale = judge(live, drop, brings: false)
        XCTAssertEqual(stale.scroll, .keep(mark))
        XCTAssertEqual(stale.last.mark ?? -1, 450, accuracy: 0.01, "450 pt down a scroll view 300 tall: under the keys")

        // PLAN CHANGES (200 pt) under the reply in the same update: brought into view as far as its start stays (F-H in the
        // new height), so the reply's start stops at the header
        let card = Scroller(height: 2200, offset: 1400, viewport: 300, markTop: 1850).measure
        let fh = judge(up.place, card, brings: true)
        XCTAssertEqual(fh.scroll, .reply(mark))
        XCTAssertEqual(fh.last, ChatScroll(end: 350, height: 2200, mark: 0, viewport: 300))
        // ... and under a reader at the end of a reply longer than the screen (its start 100 above the header): the carry
        // keeps what stood at the bottom edge there (the reply's mark 300 higher), not the new end, and F-H leaves a reader
        // who reads on alone: the card waits below
        let readsOn = Scroller(height: 2000, offset: 1400, viewport: 600, markTop: 1300).measure
        let onUp = try XCTUnwrap(CoachChatView.carried(readsOn, to: 300, atEnd: true))
        let under = Scroller(height: 2200, offset: 1400, viewport: 300, markTop: 1300).measure
        XCTAssertEqual(CoachChatView.brought(under, to: onUp.place), ChatScroll(end: 500, height: 2200, mark: -400, viewport: 300),
                       "the reply's mark where the carry put it, the card 200 pt under the new bottom edge")
        let left = judge(onUp.place, under, brings: true)
        XCTAssertEqual(left.scroll, .none)
        XCTAssertEqual(left.last, ChatScroll(end: 500, height: 2200, mark: -400, viewport: 300))
        XCTAssertFalse(left.atEnd)
        XCTAssertEqual(CoachChatView.brought(under, to: nil), CoachChatView.after(.end, now: under), "no mark: the end")

        // a reader whose reply's start is pinned, the conversation's end 330 pt below; the composer gains a line (22 pt) as
        // the cap drops 341 pt above: the end jumped up to 11 pt under the new bottom edge, which the keep undoes
        let pinned = Scroller(height: 3000, offset: 2070, viewport: 600, markTop: 2070).measure
        let line = try XCTUnwrap(CoachChatView.carried(pinned, to: 578, atEnd: false))
        let jumped = Scroller(height: 2659, offset: 2070, viewport: 578, markTop: 1729).measure
        XCTAssertLessThan((jumped.end ?? 0) - 578, 80, "read raw, the jumped end looked like the end")
        let kept = judge(line.place, jumped, brings: false)
        XCTAssertEqual(kept.scroll, .keep(mark))
        XCTAssertEqual(kept.last.mark ?? -1, 0, accuracy: 0.01)
        XCTAssertFalse(kept.atEnd, "where the keep leaves it, the end is 352 pt below: not at the end")
    }
}
#endif

#if os(iOS)
/// The reply being written in the real chat (build 63, DESIGN section 3): the store's chat hosted in a window as
/// ScreenHost hosts it, its scroll view read both through the chat's own measure and from UIKit. The growth rule (the
/// end followed while the reply's top is below the header, then its start pinned; a reader who scrolled never moved),
/// the landing of a reply that was written in view (its words do not move for the dots that go; a PLAN CHANGES card
/// that comes is brought into view for a reader at the end as far as the reply's start stays under the header, F-H),
/// and the words taken back.
@MainActor
final class ChatLiveScrollTests: XCTestCase {
    private var window: UIWindow!
    private var store: CoachStore!
    private var rev = 0

    override func setUp() async throws {
        store = CoachStore(draft: CoachComposerDraft(defaults: nil))
        store.hooks.ask = { _, done in done(.answered(.done(IntentReply(json: ["ok": true])))) }
        rev = 0
        let root = CoachScreenRoot(store: store, overlay: ShellOverlay(), headerBottom: { _ in })
            .environment(\.dynamicTypeSize, .large)
        let host = UIHostingController(rootView: root)
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        window.rootViewController = host
        window.makeKeyAndVisible()
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        store = nil
    }

    // MARK: Helpers

    private func next() -> Int {
        rev += 1
        return rev
    }

    /// `n` paragraphs of a reply (each one line at this width).
    private func lines(_ n: Int) -> String {
        (1 ... max(1, n)).map { "Line \($0) of the reply the coach is writing." }.joined(separator: "\n")
    }

    /// The conversation's scroll view (the tallest vertical one that is no text view).
    private func scrollView() -> UIScrollView? {
        var best: UIScrollView?
        func walk(_ v: UIView) {
            if let s = v as? UIScrollView, !(s is UITextView), s.contentSize.width <= s.bounds.width + 1,
               s.bounds.height > (best?.bounds.height ?? 0) { best = s }
            v.subviews.forEach(walk)
        }
        if let v = window.rootViewController?.view { walk(v) }
        return best
    }

    private struct Place: CustomStringConvertible {
        /// The chat's own measure: the conversation's end below the scroll view's bottom edge, the live (or landed)
        /// reply's mark from its top edge, the conversation's height.
        var endGap: CGFloat
        var mark: CGFloat?
        var height: CGFloat
        var viewport: CGFloat
        /// UIKit's: the scroll view's offset and how far it is from its last one.
        var offset: CGFloat
        var fromEnd: CGFloat

        var description: String {
            "endGap \(Int(endGap)) mark \(mark.map { "\(Int($0))" } ?? "-") height \(Int(height)) viewport \(Int(viewport)) offset \(Int(offset)) fromEnd \(Int(fromEnd))"
        }
    }

    private func place(file: StaticString = #filePath, line: UInt = #line) throws -> Place {
        let m = try XCTUnwrap(store.live.scroll, "the chat has measured its scroll view", file: file, line: line)
        let s = try XCTUnwrap(scrollView(), "the conversation's scroll view", file: file, line: line)
        let inset = s.adjustedContentInset
        let most = max(-inset.top, s.contentSize.height + inset.bottom - s.bounds.height)
        return Place(endGap: try XCTUnwrap(m.end) - (try XCTUnwrap(m.viewport)), mark: m.mark, height: try XCTUnwrap(m.height),
                     viewport: try XCTUnwrap(m.viewport), offset: s.contentOffset.y, fromEnd: most - s.contentOffset.y)
    }

    /// The reader scrolls the conversation to `y`, as a finger's drag reaches its scroll view: the move between the drag's
    /// own callbacks (ShellProbe's `scroll` step does the same; an offset set behind the scroll view's back is not a
    /// scroll SwiftUI knows of).
    private func drag(to y: CGFloat) throws {
        let s = try XCTUnwrap(scrollView())
        let d = s.delegate
        d?.scrollViewWillBeginDragging?(s)
        s.setContentOffset(CGPoint(x: s.contentOffset.x, y: y), animated: false)
        d?.scrollViewDidScroll?(s)
        var target = s.contentOffset
        withUnsafeMutablePointer(to: &target) { d?.scrollViewWillEndDragging?(s, withVelocity: .zero, targetContentOffset: $0) }
        d?.scrollViewDidEndDragging?(s, willDecelerate: false)
    }

    /// Lets SwiftUI lay out, measure and scroll: until the chat's measure and the scroll view's offset have stood still
    /// for five turns of 20 ms (at most 3 s).
    private func settle() async throws {
        var last: (ChatScroll?, CGFloat?) = (nil, nil)
        var still = 0
        for _ in 0 ..< 150 {
            try await Task.sleep(nanoseconds: 20_000_000)
            let now = (store.live.scroll, scrollView()?.contentOffset.y)
            still = now.0 == last.0 && now.1 == last.1 && now.0 != nil ? still + 1 : 0
            last = now
            if still >= 5 { return }
        }
    }

    /// A streaming turn opens: the conversation at its end, Thinking under the owner's question.
    private func open(running: [Pill] = []) async throws {
        XCTAssertTrue(store.apply(try LiveFixtures.turn(rev: next(), running: running)))
        try await settle()
        let p = try place()
        XCTAssertEqual(p.endGap, 0, accuracy: 1, "the chat opens at its end: \(p)")
        XCTAssertEqual(p.fromEnd, 0, accuracy: 1, "\(p)")
        XCTAssertNil(p.mark, "no words yet")
        XCTAssertGreaterThan(p.height, p.viewport + 200, "the fixture's conversation is longer than the screen")
    }

    private func write(_ text: String) async throws -> Place {
        store.applyLive(LiveFixtures.entry(text), rev: next(), boot: "b1")
        try await settle()
        return try place()
    }

    /// A store's chat hosted in a window of its own, as `setUp` hosts it, at the system text size `size`.
    private func hosted(_ s: CoachStore, at size: DynamicTypeSize) -> UIWindow {
        let root = CoachScreenRoot(store: s, overlay: ShellOverlay(), headerBottom: { _ in })
            .environment(\.dynamicTypeSize, size)
        let host = UIHostingController(rootView: root)
        let w = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { w.windowScene = scene }
        w.rootViewController = host
        w.makeKeyAndVisible()
        return w
    }

    /// A new store and window as `setUp` makes them, at the system text size `size`.
    private func restart(at size: DynamicTypeSize) {
        window?.isHidden = true
        store = CoachStore(draft: CoachComposerDraft(defaults: nil))
        store.hooks.ask = { _, done in done(.answered(.done(IntentReply(json: ["ok": true])))) }
        window = hosted(store, at: size)
    }

    /// The conversation's height with `m` laid out fresh: a second store, which never streamed and so holds nothing, in
    /// a window of its own at `size`, read once its height has stood still for five turns of 20 ms (at most 3 s).
    private func freshHeight(_ m: CoachModel, at size: DynamicTypeSize, file: StaticString = #filePath, line: UInt = #line) async throws -> CGFloat {
        window.isHidden = true
        let other = CoachStore(draft: CoachComposerDraft(defaults: nil))
        other.hooks.ask = { _, done in done(.answered(.done(IntentReply(json: ["ok": true])))) }
        let w = hosted(other, at: size)
        defer {
            w.isHidden = true
            window.makeKeyAndVisible()
        }
        XCTAssertTrue(other.apply(m), file: file, line: line)
        var last: CGFloat?
        var still = 0
        for _ in 0 ..< 150 {
            try await Task.sleep(nanoseconds: 20_000_000)
            let now = other.live.scroll?.height
            still = now == last && now != nil ? still + 1 : 0
            last = now
            if still >= 5 { break }
        }
        return try XCTUnwrap(last, "the fresh chat has measured its conversation", file: file, line: line)
    }

    /// chatui-3 (build 64, S4): a reply that typed out lands with the reader at the end, then the look changes (`to`)
    /// and changes back. Under either look the conversation is as tall as that model laid out fresh: no blank under the
    /// reply from the other look's held room.
    private func checkNoBlankAfterARestyle(at size: DynamicTypeSize, from: (inout CoachModel) -> Void, to: (inout CoachModel) -> Void,
                                           file: StaticString = #filePath, line: UInt = #line) async throws {
        restart(at: size)
        var turn = try LiveFixtures.turn(rev: next())
        from(&turn)
        XCTAssertTrue(store.apply(turn), file: file, line: line)
        try await settle()
        _ = try await write(lines(40))
        var landed = try LiveFixtures.landed(rev: next(), lines(40))
        from(&landed)
        XCTAssertTrue(store.apply(landed), file: file, line: line)
        try await settle()
        // the reader goes to the end
        let s = try XCTUnwrap(scrollView(), file: file, line: line)
        let inset = s.adjustedContentInset
        try drag(to: max(-inset.top, s.contentSize.height + inset.bottom - s.bounds.height))
        try await settle()
        let atEnd = try place(file: file, line: line)
        XCTAssertEqual(atEnd.endGap, 0, accuracy: 1, "the reader at the end: \(atEnd)", file: file, line: line)
        // the look changes
        var styled = landed
        styled.rev = next()
        to(&styled)
        XCTAssertTrue(store.apply(styled), file: file, line: line)
        try await settle()
        let p = try place(file: file, line: line)
        let styledFresh = try await freshHeight(styled, at: size, file: file, line: line)
        XCTAssertEqual(p.height, styledFresh, accuracy: 1, "no blank under the reply: \(p)", file: file, line: line)
        if p.height < atEnd.height {
            XCTAssertEqual(p.endGap, 0, accuracy: 1, "a reader at the end is still there: \(p)", file: file, line: line)
        }
        // and back
        var back = landed
        back.rev = next()
        XCTAssertTrue(store.apply(back), file: file, line: line)
        try await settle()
        let b = try place(file: file, line: line)
        let backFresh = try await freshHeight(back, at: size, file: file, line: line)
        XCTAssertEqual(b.height, backFresh, accuracy: 1, "no blank under the reply once back: \(b)", file: file, line: line)
        if b.height < p.height {
            XCTAssertEqual(b.endGap, 0, accuracy: 1, "a reader at the end is still there once back: \(b)", file: file, line: line)
        }
    }

    // MARK: Cases

    func testTheEndIsFollowedWhileTheReplyFitsThenItsStartIsPinnedAndTheLandingMovesNothing() async throws {
        try await open()
        var followed = 0, pinned = 0
        var last = try place()
        for n in 1 ... 40 {
            let p = try await write(lines(n))
            let mark = try XCTUnwrap(p.mark, "the reply's mark reports its place: \(p)")
            XCTAssertGreaterThan(p.height, last.height, "line \(n) made the conversation taller")
            if pinned == 0, mark > 1 {
                XCTAssertEqual(p.endGap, 0, accuracy: 1, "line \(n): the end is followed while the reply's top is below the header: \(p)")
                XCTAssertEqual(p.fromEnd, 0, accuracy: 1, "line \(n): \(p)")
                followed += 1
            } else {
                XCTAssertEqual(mark, 0, accuracy: 1, "line \(n): the reply's start is pinned under the header: \(p)")
                XCTAssertGreaterThanOrEqual(p.endGap, -1, "line \(n): \(p)")
                if pinned > 0 { XCTAssertEqual(p.offset, last.offset, accuracy: 0.5, "line \(n): pinned, nothing moves as the words grow below: \(p)") }
                pinned += 1
            }
            last = p
        }
        XCTAssertGreaterThan(followed, 3, "the reply was followed while it fitted")
        XCTAssertGreaterThan(pinned, 3, "and pinned once it did not")
        XCTAssertGreaterThan(last.endGap, 200, "its end is below the screen now: \(last)")
        // it lands: the reply that was written in view stays where the reader has it
        XCTAssertTrue(store.apply(try LiveFixtures.landed(rev: next(), lines(40))))
        try await settle()
        let landed = try place()
        XCTAssertEqual(landed.offset, last.offset, accuracy: 0.5, "nothing moves when it lands: \(landed)")
        XCTAssertEqual(try XCTUnwrap(landed.mark), 0, accuracy: 1, "the landed reply stands where the live one stood: \(landed)")
        XCTAssertNil(store.live.shown)
    }

    func testTheDotsThatGoAtLandingDoNotMoveTheReplysText() async throws {
        try await open()
        let live = try await write(lines(3))
        XCTAssertEqual(live.endGap, 0, accuracy: 1, "a short reply: the end in view, the dots under it: \(live)")
        let mark = try XCTUnwrap(live.mark)
        XCTAssertGreaterThan(mark, 100, "its top is well below the header: \(live)")
        XCTAssertTrue(store.apply(try LiveFixtures.landed(rev: next(), lines(3))))
        try await settle()
        let landed = try place()
        XCTAssertEqual(try XCTUnwrap(landed.mark), mark, accuracy: 0.5, "the reply's top did not move when the dots went: \(landed) after \(live)")
        XCTAssertEqual(landed.offset, live.offset, accuracy: 0.5, "\(landed)")
        XCTAssertGreaterThanOrEqual(landed.height, live.height - 0.5, "the conversation kept its height (the dots' room stays empty under the reply)")
        // the conversation's next change lets the held room go: a new question brings the end, as ever
        var asked = try LiveFixtures.landed(rev: next(), lines(3))
        asked.messages.append(Message(id: "m15.g", role: .user, at: Date(), body: .text("And my deadlift?")))
        asked.loading = true
        XCTAssertTrue(store.apply(asked))
        try await settle()
        let after = try place()
        XCTAssertEqual(after.endGap, 0, accuracy: 1, "a new question: the end in view: \(after)")
        XCTAssertNil(after.mark, "the turn before's reply reports nothing more")
    }

    func testALandedReplyLeavesNoBlankWhenTheRoomTurnsLime() async throws {
        let lime = try CoachFixtures.model("lime-chat")
        try await checkNoBlankAfterARestyle(at: .large, from: { _ in }, to: { $0.tokens = lime.tokens; $0.paper = lime.paper })
    }

    func testALandedReplyLeavesNoBlankWhenTheRoomTurnsHeavyweight() async throws {
        let lime = try CoachFixtures.model("lime-chat")
        let heavy = try CoachFixtures.model("heavyweight-chat")
        try await checkNoBlankAfterARestyle(at: .large, from: { $0.tokens = lime.tokens; $0.paper = lime.paper },
                                            to: { $0.tokens = heavy.tokens; $0.paper = heavy.paper })
    }

    func testALandedReplyLeavesNoBlankWhenLargerTextGoesOff() async throws {
        try await checkNoBlankAfterARestyle(at: .xxLarge, from: { $0.dynTypeOn = true }, to: { $0.dynTypeOn = false })
    }

    func testALandedReplyLeavesNoBlankWhenLargerTextComesOn() async throws {
        try await checkNoBlankAfterARestyle(at: .xxLarge, from: { $0.dynTypeOn = false }, to: { $0.dynTypeOn = true })
    }

    /// The reply of `n` lines lands with its pills, its chip and PLAN CHANGES (the fixture's own card).
    private func landWithCard(_ n: Int) throws -> Place {
        let card = try XCTUnwrap(try CoachFixtures.model("heavyweight-chat").messages.first { $0.ledger != nil })
        var landed = try LiveFixtures.landed(rev: next(), lines(n))
        landed.messages[landed.messages.count - 1].pills = card.pills
        landed.messages[landed.messages.count - 1].ledger = card.ledger
        XCTAssertTrue(store.apply(landed))
        return try place()
    }

    /// F-H (DESIGN section 8, N-R3): what lands under a reply that was written in view, for a reader at the end, scrolls
    /// the reply's mark toward the header by min(mark, what grew): the card shows as far as the reply's start stays at or
    /// under the header. `live` is where the chat stood with the reply in flight, `landed` after the card came.
    private func checkTheCardComesIntoView(live: Place, landed p: Place, file: StaticString = #filePath, line: UInt = #line) throws {
        let mark = try XCTUnwrap(live.mark, file: file, line: line)
        let grew = p.height - live.height
        XCTAssertGreaterThan(grew, 60, "the card is taller than the dots: \(p) after \(live)", file: file, line: line)
        let up = min(mark, grew)
        XCTAssertEqual(p.offset, live.offset + up, accuracy: 1, "scrolled up by min(mark \(Int(mark)), grew \(Int(grew))): \(p) after \(live)",
                       file: file, line: line)
        XCTAssertEqual(try XCTUnwrap(p.mark, file: file, line: line), mark - up, accuracy: 1, "the reply's start: \(p)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(p.mark, file: file, line: line), -1, "never above the header: \(p)", file: file, line: line)
        XCTAssertEqual(p.endGap, grew - up, accuracy: 1, "what is still below the screen: \(p)", file: file, line: line)
    }

    func testPlanChangesThatLandUnderAShortTypedReplyComeIntoViewWhole() async throws {
        try await open(running: [Pill(label: "Updated your programme", ok: true)])
        let live = try await write(lines(3))
        XCTAssertEqual(live.endGap, 0, accuracy: 1, "\(live)")
        _ = try landWithCard(3)
        try await settle()
        let p = try place()
        try checkTheCardComesIntoView(live: live, landed: p)
        XCTAssertEqual(p.endGap, 0, accuracy: 1, "a short reply: the whole card, its Undo and Keep with it, above the composer: \(p)")
        XCTAssertGreaterThan(try XCTUnwrap(p.mark), 1, "and the reply's start still below the header: \(p)")
    }

    func testPlanChangesThatLandUnderALongerTypedReplyComeIntoViewAsFarAsItsStartStays() async throws {
        try await open(running: [Pill(label: "Updated your programme", ok: true)])
        // the reply grows, followed at the end, until its start is close under the header
        var live = try await write(lines(3))
        var n = 3
        while try XCTUnwrap(live.mark) > 90, n < 40 {
            n += 1
            live = try await write(lines(n))
        }
        XCTAssertEqual(live.endGap, 0, accuracy: 1, "followed at the end: \(live)")
        XCTAssertGreaterThan(try XCTUnwrap(live.mark), 1, "not pinned yet: \(live)")
        _ = try landWithCard(n)
        try await settle()
        let p = try place()
        try checkTheCardComesIntoView(live: live, landed: p)
        XCTAssertEqual(try XCTUnwrap(p.mark), 0, accuracy: 1, "the reply's start stops at the header: \(p)")
        XCTAssertGreaterThan(p.endGap, 1, "the rest of the card below the screen, the reply's start kept: \(p)")
    }

    func testPlanChangesThatLandUnderAPinnedTypedReplyMoveNothing() async throws {
        try await open(running: [Pill(label: "Updated your programme", ok: true)])
        var live = try await write(lines(3))
        var n = 3
        while live.endGap < 200, n < 60 {
            n += 4
            live = try await write(lines(n))
        }
        XCTAssertEqual(try XCTUnwrap(live.mark), 0, accuracy: 1, "a reply longer than the screen: its start pinned: \(live)")
        _ = try landWithCard(n)
        try await settle()
        let p = try place()
        XCTAssertGreaterThan(p.height, live.height + 60, "\(p)")
        XCTAssertEqual(p.offset, live.offset, accuracy: 0.5, "pinned: nothing moves: \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), 0, accuracy: 1, "\(p)")
    }

    func testPlanChangesThatLandUnderATypedReplyNeverMoveAReaderWhoScrolled() async throws {
        try await open(running: [Pill(label: "Updated your programme", ok: true)])
        let live = try await write(lines(3))
        try drag(to: live.offset - 200)
        try await settle()
        let up = try place()
        XCTAssertEqual(up.endGap, 200, accuracy: 1, "\(up)")
        _ = try landWithCard(3)
        try await settle()
        let p = try place()
        XCTAssertGreaterThan(p.height, up.height + 60, "\(p)")
        XCTAssertEqual(p.offset, up.offset, accuracy: 0.5, "a reader who scrolled keeps their place: \(p) after \(up)")
    }

    func testAReaderWhoScrolledIsNeverMoved() async throws {
        try await open()
        let live = try await write(lines(3))
        XCTAssertEqual(live.endGap, 0, accuracy: 1)
        // the reader scrolls up to read the conversation
        try drag(to: live.offset - 240)
        try await settle()
        let up = try place()
        XCTAssertEqual(up.endGap, 240, accuracy: 1, "\(up)")
        for n in [6, 12, 30] {
            let p = try await write(lines(n))
            XCTAssertEqual(p.offset, up.offset, accuracy: 0.5, "\(n) lines: a reader who scrolled keeps their place: \(p)")
        }
        XCTAssertTrue(store.apply(try LiveFixtures.landed(rev: next(), lines(30))))
        try await settle()
        XCTAssertEqual(try place().offset, up.offset, accuracy: 0.5, "and when it lands")
    }

    /// Build 62's behaviour, kept: while the chat is idle a change of the conversation's height under a reader at its end
    /// keeps the end in view (the scroll view's own bottom anchor), and a reader elsewhere keeps their place. Only a reply
    /// in flight, or one that was written in view and has just landed, is the chat's own to place.
    func testAnIdleConversationThatGrowsUnderAReaderAtItsEndKeepsTheEndInView() async throws {
        var idle = try LiveFixtures.landed(rev: next(), lines(2))
        XCTAssertTrue(store.apply(idle))
        try await settle()
        let before = try place()
        XCTAssertEqual(before.endGap, 0, accuracy: 1, "the chat opens at its end: \(before)")
        // the newest reply gains a PLAN CHANGES card (the same newest message: no landing)
        let card = try XCTUnwrap(try CoachFixtures.model("heavyweight-chat").messages.first { $0.ledger != nil })
        idle.rev = next()
        idle.messages[idle.messages.count - 1].pills = card.pills
        idle.messages[idle.messages.count - 1].ledger = card.ledger
        XCTAssertTrue(store.apply(idle))
        try await settle()
        let grown = try place()
        XCTAssertGreaterThan(grown.height, before.height + 60, "\(grown)")
        XCTAssertEqual(grown.endGap, 0, accuracy: 1, "the end stays in view, as before build 63: \(grown)")
        XCTAssertEqual(grown.fromEnd, 0, accuracy: 1, "\(grown)")
        // the card goes again (Undo, Got it): still the end
        idle.rev = next()
        idle.messages[idle.messages.count - 1].pills = []
        idle.messages[idle.messages.count - 1].ledger = nil
        XCTAssertTrue(store.apply(idle))
        try await settle()
        let shrunk = try place()
        XCTAssertEqual(shrunk.height, before.height, accuracy: 1, "\(shrunk)")
        XCTAssertEqual(shrunk.endGap, 0, accuracy: 1, "\(shrunk)")
        // and comes back under a reader who scrolled up: their place is kept
        try drag(to: shrunk.offset - 300)
        try await settle()
        idle.rev = next()
        idle.messages[idle.messages.count - 1].pills = card.pills
        idle.messages[idle.messages.count - 1].ledger = card.ledger
        XCTAssertTrue(store.apply(idle))
        try await settle()
        XCTAssertEqual(try place().offset, shrunk.offset - 300, accuracy: 0.5, "a reader who scrolled keeps their place")
    }

    func testWordsTakenBackLeaveTheReaderAtTheEnd() async throws {
        try await open()
        let live = try await write(lines(8))
        XCTAssertEqual(live.endGap, 0, accuracy: 1, "\(live)")
        // the page takes the words back (D3's re-issue, an error's retry): Thinking again, the end still in view
        let back = try await write("")
        XCTAssertNil(store.live.shown)
        XCTAssertNil(back.mark, "no reply shows: \(back)")
        XCTAssertLessThan(back.height, live.height - 100, "the words went: \(back)")
        XCTAssertEqual(back.endGap, 0, accuracy: 1, "the end stays in view: \(back)")
        XCTAssertEqual(back.fromEnd, 0, accuracy: 1, "\(back)")
        // the non-streamed answer lands: as a reply always has, at its question or the end
        XCTAssertNil(store.lastLiveID)
        XCTAssertTrue(store.apply(try LiveFixtures.landed(rev: next(), lines(2))))
        try await settle()
        XCTAssertEqual(try place().endGap, 0, accuracy: 1, "a short reply that was not written in view ends above the composer")
    }

    // MARK: F3: the rows above the reply change in the model that lands it

    /// Every frame the screen drew from `start()` to `stop()` (a display link's): where the chat last measured the reply's
    /// mark, so a landing that showed the reply out of its place for one frame before the chat put it back is seen.
    @MainActor
    private final class Frames: NSObject {
        private var link: CADisplayLink?
        private let read: @MainActor () -> CGFloat?
        private(set) var marks: [CGFloat] = []

        init(_ read: @escaping @MainActor () -> CGFloat?) { self.read = read }

        func start() {
            let l = CADisplayLink(target: self, selector: #selector(tick))
            l.add(to: .main, forMode: .common)
            link = l
        }

        func stop() {
            link?.invalidate()
            link = nil
        }

        @objc private func tick() {
            if let m = read() { marks.append(m) }
        }
    }

    /// The Heavyweight turn with a long coach reply at its head, opening the conversation's first day: the oldest message,
    /// which a chat at the page's cap of 60 drops in the model that lands the reply (saveCoachHistory keeps the newest 60).
    private func turnAtTheCap(running: [Pill] = []) throws -> CoachModel {
        var m = try LiveFixtures.turn(rev: next(), running: running)
        let oldest = LiveFixtures.entry("m0.g", lines(10), day: m.messages.first?.day)
        m.messages[0].day = nil
        m.messages.insert(oldest, at: 0)
        return m
    }

    /// The page's model as it drops the oldest message: the next one opens the conversation, and its day with it.
    private static func dropTheOldest(_ m: inout CoachModel) {
        let day = m.messages.first?.day
        m.messages.removeFirst()
        m.messages[0].day = day
    }

    /// The fixture's PLAN CHANGES card (m8.g's pills and ledger).
    private func card() throws -> Message {
        try XCTUnwrap(try CoachFixtures.model("heavyweight-chat").messages.first { $0.ledger != nil })
    }

    /// The model that lands the reply of `n` lines written in view over `turn` (with PLAN CHANGES under it when `card`), the
    /// rows above it changed by `change` in the same model.
    private func landing(over turn: CoachModel, _ n: Int, card: Bool = false, _ change: (inout CoachModel) -> Void) throws -> CoachModel {
        var m = turn
        m.rev = next()
        m.loading = false
        m.liveId = nil
        m.running = []
        var reply = LiveFixtures.entry(lines(n))
        if card {
            let c = try self.card()
            reply.pills = c.pills
            reply.ledger = c.ledger
        }
        m.messages.append(reply)
        change(&m)
        return m
    }

    /// Where the reply's top and the conversation's end stand, the reader `how` (short: at the end with the reply's top
    /// below the header; pinned: a reply longer than the screen, its start under the header; readsOn: at the end of such a
    /// reply, its start above the screen; scrolledUp: reading the conversation above the reply, which is below the screen).
    private enum Reader { case short, pinned, readsOn, scrolledUp }

    /// A turn opens over `turn` and its reply is written in view until the reader stands `how`. Returns the place and the
    /// reply's lines.
    private func written(over turn: CoachModel, _ how: Reader) async throws -> (Place, Int) {
        XCTAssertTrue(store.apply(turn))
        try await settle()
        let opened = try place()
        XCTAssertEqual(opened.endGap, 0, accuracy: 1, "the chat opens at its end: \(opened)")
        var n = 3
        var p = try await write(lines(n))
        switch how {
        case .short:
            XCTAssertEqual(p.endGap, 0, accuracy: 1, "\(p)")
            XCTAssertGreaterThan(try XCTUnwrap(p.mark), 100, "the reply's top well below the header: \(p)")
        case .scrolledUp:
            try drag(to: p.offset - 700)
            try await settle()
            p = try place()
            XCTAssertGreaterThan(try XCTUnwrap(p.mark), p.viewport, "the reply below the screen: \(p)")
        case .pinned, .readsOn:
            while p.endGap < 200, n < 60 {
                n += 4
                p = try await write(lines(n))
            }
            XCTAssertEqual(try XCTUnwrap(p.mark), 0, accuracy: 1, "its start pinned under the header: \(p)")
            XCTAssertGreaterThan(p.endGap, 200, "\(p)")
            if how == .readsOn {
                try drag(to: p.offset + p.endGap)
                try await settle()
                p = try place()
                XCTAssertEqual(p.endGap, 0, accuracy: 1, "\(p)")
                XCTAssertLessThan(try XCTUnwrap(p.mark), -200, "its start above the screen: \(p)")
            }
        }
        return (p, n)
    }

    /// Lands `landed` and returns where the chat stands once settled, and every mark a frame showed meanwhile. `also` is
    /// made in the same turn as the landing, before SwiftUI has drawn either (round F: the keys, the composer).
    private func land(_ landed: CoachModel, also: () throws -> Void = {}) async throws -> (Place, [CGFloat]) {
        let frames = Frames { [weak store] in store?.live.scroll?.mark }
        frames.start()
        XCTAssertTrue(store.apply(landed))
        try also()
        try await settle()
        frames.stop()
        return (try place(), frames.marks)
    }

    /// The reply's top stands where it stood before its landing, within 1 pt (the scroll view's offset and the mark's frame
    /// are each rounded to the screen's pixels, a third of a point at 3x, and the scroll that puts it back is aligned by a
    /// fraction of the mark), in the settled chat and in every frame drawn on the way; the conversation's end stands where it
    /// stood (nothing came under the reply, whose room is held); and the offset moved by exactly what the rows above it
    /// gained or lost, which is the conversation's change of height (`moved`, more than a few points, so the case
    /// changed something).
    private func checkTheReplyStood(live: Place, landed p: Place, frames: [CGFloat], moved: ClosedRange<CGFloat>,
                                    file: StaticString = #filePath, line: UInt = #line) throws {
        let mark = try XCTUnwrap(live.mark, file: file, line: line)
        XCTAssertEqual(try XCTUnwrap(p.mark, file: file, line: line), mark, accuracy: 1, "the reply's top did not move: \(p) after \(live)",
                       file: file, line: line)
        XCTAssertEqual(p.endGap, live.endGap, accuracy: 1, "nor the conversation's end: \(p) after \(live)", file: file, line: line)
        let above = p.height - live.height
        XCTAssertTrue(moved.contains(above), "the rows above the reply changed by \(above) pt: \(p) after \(live)", file: file, line: line)
        XCTAssertEqual(p.offset - live.offset, above, accuracy: 1, "the scroll view moved by what they gained or lost: \(p) after \(live)",
                       file: file, line: line)
        let off = frames.filter { abs($0 - mark) > 1 }
        XCTAssertTrue(off.isEmpty, "every frame drawn showed the reply's top at \(mark): \(off.prefix(6)) of \(frames.count) frames",
                      file: file, line: line)
    }

    /// F-H once the reply's top is kept (F3): what came under the reply is brought into view for a reader who was at the
    /// end by min(mark, what came under it), whatever the rows above it gained or lost, and no frame shows the reply's top
    /// outside the way from where it stood to where it goes.
    private func checkTheCardCameUnderTheReply(live: Place, landed p: Place, frames: [CGFloat], file: StaticString = #filePath, line: UInt = #line) throws {
        let mark = try XCTUnwrap(live.mark, file: file, line: line)
        let now = try XCTUnwrap(p.mark, file: file, line: line)
        // what lies under the reply's top, read where no scroll changes it (end less mark)
        let came = (p.endGap - now) - (live.endGap - mark)
        XCTAssertGreaterThan(came, 60, "the card is taller than the dots: \(p) after \(live)", file: file, line: line)
        let up = min(mark, came)
        XCTAssertEqual(now, mark - up, accuracy: 1, "scrolled up by min(mark \(Int(mark)), came \(Int(came))): \(p) after \(live)",
                       file: file, line: line)
        XCTAssertGreaterThanOrEqual(now, -1, "never above the header: \(p)", file: file, line: line)
        XCTAssertEqual(p.endGap, came - up, accuracy: 1, "what is still below the screen: \(p)", file: file, line: line)
        let off = frames.filter { $0 < now - 1 || $0 > mark + 1 }
        XCTAssertTrue(off.isEmpty, "every frame showed the reply's top between \(now) and \(mark): \(off.prefix(6)) of \(frames.count) frames",
                      file: file, line: line)
    }

    /// With PLAN CHANGES under the reply nothing needs holding (the card is taller than the dots were): the landed
    /// conversation is as tall as the same model drawn by another document, which holds nothing (a new boot: the store
    /// forgets the reply written in view). A hold of the rows above the reply too would leave the room they lost as blank
    /// space under the card, and that room would read as what came under the reply.
    private func checkNothingIsHeldUnderTheCard(_ p: Place, _ landed: CoachModel, file: StaticString = #filePath, line: UInt = #line) async throws {
        var other = landed
        other.boot = "b2"
        other.rev = next()
        XCTAssertTrue(store.apply(other), file: file, line: line)
        try await settle()
        XCTAssertNil(store.lastLiveID, file: file, line: line)
        let unheld = try place(file: file, line: line)
        XCTAssertEqual(p.height, unheld.height, accuracy: 1, "no blank room under the card: \(p); with nothing held \(unheld)", file: file, line: line)
    }

    /// (a) The case lane T found on the simulator (318 pt there): at the page's cap the oldest message goes in the model that
    /// lands the reply. The reply's top below the header, the end in view.
    func testAReplyThatLandsAsTheOldestMessageGoesStaysWhereItStood() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .short)
        let (p, frames) = try await land(try landing(over: turn, n, Self.dropTheOldest))
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: -600 ... -150)
    }

    /// (a) The same with the reply's start pinned under the header (lane T's own state: markY 0, the end 74 pt below).
    func testAPinnedReplyThatLandsAsTheOldestMessageGoesStaysWhereItStood() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .pinned)
        let (p, frames) = try await land(try landing(over: turn, n, Self.dropTheOldest))
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: -600 ... -150)
    }

    /// (a) The reader reads on at the end of a reply longer than the screen, its start above the screen: what they read
    /// stays where they have it.
    func testAReaderAtTheEndOfALongReplyKeepsTheirPlaceAsTheOldestMessageGoes() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .readsOn)
        let (p, frames) = try await land(try landing(over: turn, n, Self.dropTheOldest))
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: -600 ... -150)
    }

    /// (a) The reader reads the conversation above the reply, the reply below the screen: the rows they read, under the
    /// message that goes, stay where they have them.
    func testAReaderWhoScrolledUpKeepsTheirPlaceAsTheOldestMessageGoes() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .scrolledUp)
        let (p, frames) = try await land(try landing(over: turn, n, Self.dropTheOldest))
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: -600 ... -150)
    }

    /// (a) With PLAN CHANGES under the reply in the same model: the card comes into view as F-H wants.
    func testPlanChangesThatLandAsTheOldestMessageGoesComeIntoViewAsFarAsTheRepliesStartStays() async throws {
        let turn = try turnAtTheCap(running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .short)
        let landed = try landing(over: turn, n, card: true, Self.dropTheOldest)
        let (p, frames) = try await land(landed)
        try checkTheCardCameUnderTheReply(live: live, landed: p, frames: frames)
        try await checkNothingIsHeldUnderTheCard(p, landed)
    }

    /// (b) An earlier row gets shorter: the reply changed the programme, so PLAN CHANGES leaves the earlier reply (m8.g)
    /// for this one (the page's _lastPlanMsg). Under a reply whose start is pinned, nothing came into view to move it.
    func testAPinnedReplyStaysWhereItStoodWhenTheEarlierRepliesCardGoes() async throws {
        let turn = try LiveFixtures.turn(rev: next(), running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .pinned)
        let (p, frames) = try await land(try landing(over: turn, n) { m in
            m.messages[m.messages.firstIndex { $0.id == "m8.g" }!].ledger = nil
        })
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: -600 ... -60)
    }

    /// (b) The card moves from the earlier reply to the one that lands, under a reply whose top is below the header: the
    /// conversation keeps about its height, and the card under the reply still comes into view.
    func testPlanChangesThatMoveToTheReplyThatLandsComeIntoView() async throws {
        let turn = try LiveFixtures.turn(rev: next(), running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .short)
        let landed = try landing(over: turn, n, card: true) { m in m.messages[m.messages.firstIndex { $0.id == "m8.g" }!].ledger = nil }
        let (p, frames) = try await land(landed)
        try checkTheCardCameUnderTheReply(live: live, landed: p, frames: frames)
        try await checkNothingIsHeldUnderTheCard(p, landed)
    }

    /// (c) A row is added above the reply (a day's divider over the owner's question) in the model that lands it.
    func testAReplyStaysWhereItStoodWhenARowIsAddedAboveIt() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        let (p, frames) = try await land(try landing(over: turn, n) { m in m.messages[m.messages.count - 2].day = "Today" })
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: 10 ... 80)
    }

    /// (c) The same under a pinned reply.
    func testAPinnedReplyStaysWhereItStoodWhenARowIsAddedAboveIt() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .pinned)
        let (p, frames) = try await land(try landing(over: turn, n) { m in m.messages[m.messages.count - 2].day = "Today" })
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: 10 ... 80)
    }

    /// (c) The same with PLAN CHANGES under the reply.
    func testPlanChangesThatLandUnderAReplyWithARowAddedAboveItComeIntoView() async throws {
        let turn = try LiveFixtures.turn(rev: next(), running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .short)
        let landed = try landing(over: turn, n, card: true) { m in m.messages[m.messages.count - 2].day = "Today" }
        let (p, frames) = try await land(landed)
        try checkTheCardCameUnderTheReply(live: live, landed: p, frames: frames)
        try await checkNothingIsHeldUnderTheCard(p, landed)
    }

    // MARK: F3, round E: the hold is the landing's own change's, and nothing after it

    /// The earlier reply's PLAN CHANGES card (m8.g) goes after the landing, as the owner's Keep, Undo or Got it takes it
    /// away: a change above the reply that is not the landing's is the scroll view's, so the offset stays (the rows the
    /// reader looks at, the card they tapped included, stay where they are; only what was under the card moves up).
    private func checkALaterChangeAboveIsTheScrollViews(_ landed: CoachModel, after q: Place, file: StaticString = #filePath, line: UInt = #line) async throws {
        var retired = landed
        retired.rev = next()
        retired.messages[try XCTUnwrap(retired.messages.firstIndex { $0.id == "m8.g" }, file: file, line: line)].ledger = nil
        XCTAssertTrue(store.apply(retired), file: file, line: line)
        try await settle()
        let r = try place(file: file, line: line)
        XCTAssertLessThan(r.height, q.height - 60, "the card above the reply went: \(r) after \(q)", file: file, line: line)
        XCTAssertEqual(r.offset, q.offset, accuracy: 0.5, "a change above the reply after its landing leaves the offset: \(r) after \(q)",
                       file: file, line: line)
    }

    /// A reply written in view lands with nothing changed above it, its dots' room held and nothing under it (a plain reply
    /// below the page's cap): nothing the chat measures changes at that landing. The reader scrolled up into the
    /// conversation; then the earlier reply's card goes.
    func testALaterChangeAboveTheReplyAfterAQuietLandingIsLeftToTheScrollView() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .scrolledUp)
        let landed = try landing(over: turn, n) { _ in }
        let (p, _) = try await land(landed)
        XCTAssertEqual(p.offset, live.offset, accuracy: 0.5, "nothing moved at the landing: \(p) after \(live)")
        XCTAssertEqual(p.height, live.height, accuracy: 0.5, "nor changed height: \(p) after \(live)")
        try await checkALaterChangeAboveIsTheScrollViews(landed, after: p)
    }

    /// The same with a drag of 1 pt between the quiet landing and the change (a measure under the landed reply first).
    func testALaterChangeAboveTheReplyAfterAQuietLandingAndADragIsLeftToTheScrollView() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .scrolledUp)
        let landed = try landing(over: turn, n) { _ in }
        let (p, _) = try await land(landed)
        XCTAssertEqual(p.offset, live.offset, accuracy: 0.5, "nothing moved at the landing: \(p) after \(live)")
        try drag(to: p.offset - 1)
        try await settle()
        let q = try place()
        XCTAssertEqual(q.offset, p.offset - 1, accuracy: 0.5, "the drag stands: \(q) after \(p)")
        try await checkALaterChangeAboveIsTheScrollViews(landed, after: q)
    }

    /// The same after a landing that did change the rows above the reply (the page's cap dropped the oldest message): the
    /// reply was kept at its landing, and the card's going later is the scroll view's.
    func testALaterChangeAboveTheReplyAfterALandingAtTheCapIsLeftToTheScrollView() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .scrolledUp)
        let landed = try landing(over: turn, n, Self.dropTheOldest)
        let (p, frames) = try await land(landed)
        try checkTheReplyStood(live: live, landed: p, frames: frames, moved: -600 ... -150)
        try await checkALaterChangeAboveIsTheScrollViews(landed, after: p)
    }

    /// The reader's first scroll after a quiet landing is theirs: the chat does not put the reply back where the landing had
    /// it (a scroll changes nothing above the reply).
    func testTheReadersFirstScrollAfterAQuietLandingIsTheirs() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        let (p, _) = try await land(try landing(over: turn, n) { _ in })
        XCTAssertEqual(p.offset, live.offset, accuracy: 0.5, "nothing moved at the landing: \(p) after \(live)")
        try drag(to: p.offset - 200)
        try await settle()
        let q = try place()
        XCTAssertEqual(q.offset, p.offset - 200, accuracy: 0.5, "the reader's scroll stands: \(q) after \(p)")
        XCTAssertEqual(try XCTUnwrap(q.mark), try XCTUnwrap(p.mark) + 200, accuracy: 1, "\(q) after \(p)")
    }

    /// The reader's scroll that comes in the same turn as a quiet landing (the finger moves as the reply lands) is the
    /// reader's: the reply is not put back where it stood before the drag. (SwiftUI reaches the drag's offset after the
    /// landing's layout: with the landing's key in the measure the two are measured apart, the drag under the landed key;
    /// on round D's code they came in one measure, judged as the landing, and the `above` guard kept the drag. The guard
    /// itself is held by `testTheHoldIsTheLandingsOwnMeasuresAndNothingAfterIt`.)
    func testTheReadersScrollThatComesWithAQuietLandingIsTheirs() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        XCTAssertTrue(store.apply(try landing(over: turn, n) { _ in }))
        try drag(to: live.offset - 200)   // the same turn: SwiftUI has drawn neither yet
        try await settle()
        let q = try place()
        XCTAssertEqual(q.height, live.height, accuracy: 0.5, "a quiet landing: \(q) after \(live)")
        XCTAssertEqual(q.offset, live.offset - 200, accuracy: 0.5, "the reader's scroll stands: \(q) after \(live)")
        XCTAssertEqual(try XCTUnwrap(q.mark), try XCTUnwrap(live.mark) + 200, accuracy: 1, "\(q) after \(live)")
    }

    /// A reply that lands while the chat is not laid out (out of its window, as a Coach stack under another tab is), at the
    /// page's cap, its start pinned under the header: the owner comes back to the reply where they left it, the
    /// conversation's end where it stood, and a change above it after their return is the scroll view's.
    func testAReplyThatLandsWhileTheChatIsOutOfItsWindowStandsWhereTheReaderLeftIt() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .pinned)
        let host = try XCTUnwrap(window.rootViewController)
        window.rootViewController = UIViewController()
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertNil(host.view.window, "the chat is out of its window")
        let away = store.live.scroll
        let landed = try landing(over: turn, n, Self.dropTheOldest)
        XCTAssertTrue(store.apply(landed))
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let measuredAway = store.live.scroll != away
        print("F3 round E, out of the window: measured while away \(measuredAway): \(String(describing: store.live.scroll)) after \(String(describing: away))")
        window.rootViewController = host
        try await settle()
        let p = try place()
        print("F3 round E, out of the window: back \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark), accuracy: 1, "the reply where the reader left it: \(p) after \(live)")
        XCTAssertEqual(p.endGap, live.endGap, accuracy: 1, "the end where it stood: \(p) after \(live)")
        XCTAssertLessThan(p.height, live.height - 150, "the oldest message went: \(p) after \(live)")
        try await checkALaterChangeAboveIsTheScrollViews(landed, after: p)
    }

    // MARK: Round F: the scroll view's height changes in the landing's update

    /// The keys come up: the screen's bottom safe area grows by `by` pt, as the keyboard's does (the composer rides on
    /// it, the conversation's scroll view loses that much at its bottom edge).
    private func keys(_ by: CGFloat) throws {
        try XCTUnwrap(window.rootViewController).additionalSafeAreaInsets.bottom = by
    }

    /// A reader at the conversation's end stays there when the scroll view's height changes (the keys, the composer):
    /// the end where it stood above the composer, the reply's top moved by exactly what the scroll view's height did.
    private func checkTheEndStayed(live: Place, landed p: Place, file: StaticString = #filePath, line: UInt = #line) throws {
        let shrank = live.viewport - p.viewport
        XCTAssertGreaterThan(abs(shrank), 20, "the scroll view's height changed: \(p) after \(live)", file: file, line: line)
        XCTAssertEqual(p.endGap, 0, accuracy: 1, "the end still above the composer: \(p) after \(live)", file: file, line: line)
        XCTAssertEqual(p.fromEnd, 0, accuracy: 1, "\(p)", file: file, line: line)
        XCTAssertEqual(try XCTUnwrap(p.mark, file: file, line: line), try XCTUnwrap(live.mark, file: file, line: line) - shrank, accuracy: 1,
                       "the reply moved with the end: \(p) after \(live)", file: file, line: line)
    }

    /// Check E's F-A: the keys come up in the same update as a quiet landing (a plain reply below the page's cap, nothing
    /// changed above it), the reader at the end. That landing's own measure (round E) comes with the new height and the
    /// old offset: it must not take the reader for one who scrolled away before the keys' own rule has placed them.
    func testAReaderAtTheEndStaysThereWhenTheKeysComeUpAsAQuietReplyLands() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        let (p, _) = try await land(try landing(over: turn, n) { _ in }) { try keys(300) }
        XCTAssertEqual(p.height, live.height, accuracy: 0.5, "a quiet landing: \(p) after \(live)")
        try checkTheEndStayed(live: live, landed: p)
    }

    /// A chat shorter than the screen and taller than the room the keys leave (the owner's question and a reply written in
    /// view, about three quarters of the screen): F-A there was older than round E (the column's frame lost its slack in
    /// the keys' update, a measure came even with nothing else changed) and left the end 150 pt under the composer.
    func testAShortChatKeepsItsEndInViewWhenTheKeysComeUpAsAQuietReplyLands() async throws {
        var turn = try LiveFixtures.turn(rev: next())
        var question = try XCTUnwrap(turn.messages.last)
        question.day = "Today"
        turn.messages = [question]
        XCTAssertTrue(store.apply(turn))
        try await settle()
        var n = 3
        var live = try await write(lines(n))
        while live.height < live.viewport * 0.75, n < 40 {
            n += 1
            live = try await write(lines(n))
        }
        XCTAssertLessThan(live.height, live.viewport, "shorter than the screen: \(live)")
        XCTAssertGreaterThan(live.height, live.viewport - 300 + 80, "taller than the room the keys leave: \(live)")
        XCTAssertEqual(live.endGap, 0, accuracy: 1, "\(live)")
        let (p, _) = try await land(try landing(over: turn, n) { _ in }) { try keys(300) }
        try checkTheEndStayed(live: live, landed: p)
    }

    /// The keys go down (the bottom safe area back to none) as a quiet reply lands, the reader at the end: the end follows
    /// the composer down.
    func testAReaderAtTheEndStaysThereWhenTheKeysGoAsAQuietReplyLands() async throws {
        try keys(300)
        try await settle()
        let turn = try LiveFixtures.turn(rev: next())
        XCTAssertTrue(store.apply(turn))
        try await settle()
        let live = try await write(lines(3))
        XCTAssertEqual(live.endGap, 0, accuracy: 1, "\(live)")
        let (p, _) = try await land(try landing(over: turn, 3) { _ in }) { try keys(0) }
        try checkTheEndStayed(live: live, landed: p)
    }

    /// The keys come up as a reply lands at the page's cap (the oldest message goes above it), the reader at the end with
    /// the reply's top below the header. The two rules cannot both hold: the reply's top where it stood on screen (F3) is
    /// under the keys now. The keys' rule wins for a reader at the end, who has just tapped the composer to answer: the
    /// end stays above the composer, and the reply moves by exactly the keys' height (as the keys alone would move it),
    /// never by the row that went above it (F3 still holds that much), in the settled chat and in every frame drawn.
    func testAReplyThatLandsAtTheCapAsTheKeysComeUpGoesWithTheEndForAReaderAtIt() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .short)
        let (p, frames) = try await land(try landing(over: turn, n, Self.dropTheOldest)) { try keys(300) }
        try checkTheEndStayed(live: live, landed: p)
        let above = p.height - live.height
        XCTAssertLessThan(above, -150, "the oldest message went: \(p) after \(live)")
        XCTAssertEqual(p.offset - live.offset, (live.viewport - p.viewport) + above, accuracy: 1, "\(p) after \(live)")
        let mark = try XCTUnwrap(p.mark)
        let off = frames.filter { abs($0 - mark) > 1 && abs($0 - (live.mark ?? 0)) > 1 }
        XCTAssertTrue(off.isEmpty, "no frame showed the reply's top anywhere but where it stood or where it goes: \(off.prefix(6)) of \(frames.count)")
    }

    /// A reader whose reply's start is pinned under the header, at the page's cap: the composer gains a line in the same
    /// update. Round D's keep puts the reply's top back where it stood; before round F the keys' handler, judging the end
    /// the drop had pulled up, took the reader for one at the end and threw them to it (the reply's start 351 pt above the
    /// header on iOS 27.0, e53645d and 575146d alike).
    func testAPinnedReplyThatLandsAtTheCapAsTheComposerGainsALineStaysWhereItStood() async throws {
        let turn = try turnAtTheCap()
        let (live, n) = try await written(over: turn, .pinned)
        let (p, frames) = try await land(try landing(over: turn, n, Self.dropTheOldest)) { store.draft.text = "A first line\nand a second" }
        XCTAssertGreaterThan(live.viewport - p.viewport, 10, "the composer grew: \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark), accuracy: 1, "the reply's start where it stood: \(p) after \(live)")
        XCTAssertEqual(p.endGap, live.endGap + (live.viewport - p.viewport), accuracy: 1, "the end where it stood, the composer over more of it: \(p)")
        let off = frames.filter { abs($0 - (live.mark ?? 0)) > 1 }
        XCTAssertTrue(off.isEmpty, "every frame showed the reply's start where it stood: \(off.prefix(6)) of \(frames.count)")
    }

    /// A day's divider comes above the owner's question in the model that lands the reply, as the keys come up, the reader
    /// at the end: the row pushes the end 19 pt further down in that measure, which before round F read as a reader 319 pt
    /// from the end (e53645d too); the end stays above the composer and the reply moves by the keys' height alone.
    func testAReaderAtTheEndStaysThereWhenTheKeysComeUpAsARowIsAddedAboveTheReply() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        let (p, _) = try await land(try landing(over: turn, n) { m in m.messages[m.messages.count - 2].day = "Today" }) { try keys(300) }
        XCTAssertGreaterThan(p.height - live.height, 10, "the divider came: \(p) after \(live)")
        try checkTheEndStayed(live: live, landed: p)
    }

    /// A reader at the end of a reply longer than the screen (its start above the header) as the keys come up and PLAN
    /// CHANGES lands under it: the keys' rule keeps what they read above the composer; the card under the reply is F-H's,
    /// which leaves a reader who reads on alone, so it waits below (before round F the end was left 300 pt lower too).
    func testAReaderAtTheEndOfALongReplyKeepsItAboveTheComposerWhenTheKeysComeUpAsPlanChangesLand() async throws {
        let turn = try LiveFixtures.turn(rev: next(), running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .readsOn)
        let (p, _) = try await land(try landing(over: turn, n, card: true) { _ in }) { try keys(300) }
        let shrank = live.viewport - p.viewport
        XCTAssertEqual(shrank, 300, accuracy: 1, "\(p) after \(live)")
        let came = (p.endGap + p.viewport - (p.mark ?? 0)) - (live.endGap + live.viewport - (live.mark ?? 0))
        XCTAssertGreaterThan(came, 60, "the card came under the reply: \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark) - shrank, accuracy: 1, "the reply's end above the composer: \(p) after \(live)")
        XCTAssertEqual(p.endGap, came, accuracy: 1, "the card under it, below: \(p)")
    }

    /// The composer gains a line as a quiet reply lands, the reader at the end: the end stays above the composer.
    func testAReaderAtTheEndStaysThereWhenTheComposerGainsALineAsAQuietReplyLands() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        let (p, _) = try await land(try landing(over: turn, n) { _ in }) { store.draft.text = "A first line\nand a second" }
        try checkTheEndStayed(live: live, landed: p)
    }

    /// A photo comes into the composer (its preview row over the composer) as a quiet reply lands, the reader at the end:
    /// F-A's fault on 575146d too (the row takes 166 pt).
    func testAReaderAtTheEndStaysThereWhenAPhotoComesIntoTheComposerAsAQuietReplyLands() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        let (p, _) = try await land(try landing(over: turn, n) { _ in }) { store.draft.picked = pick() }
        try checkTheEndStayed(live: live, landed: p)
    }

    /// A photo the composer can show (64 px, a JPEG as the picker hands one over).
    private func pick() -> PickedPhoto {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let ui = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: format).image { c in
            UIColor.systemBlue.setFill()
            c.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        return PickedPhoto(prepared: CoachPhoto.Prepared(data: ui.jpegData(compressionQuality: 0.8) ?? Data(), mediaType: "image/jpeg",
                                                         width: 64, height: 64), preview: ui)
    }

    /// PLAN CHANGES lands under the reply as the keys come up, the reader at the end: the keys' rule first (the end at the
    /// new bottom edge), then F-H in the height that is left: the card comes into view as far as the reply's start stays
    /// under the header, so the start stops there and the card's foot waits under the composer.
    func testPlanChangesThatLandAsTheKeysComeUpComeIntoViewAsFarAsTheRepliesStartStays() async throws {
        let turn = try LiveFixtures.turn(rev: next(), running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .short)
        let (p, frames) = try await land(try landing(over: turn, n, card: true) { _ in }) { try keys(300) }
        let shrank = live.viewport - p.viewport
        XCTAssertEqual(shrank, 300, accuracy: 1, "\(p) after \(live)")
        // where the keys alone would have left the reply's top, and what came under it (end less mark: no scroll changes it)
        let carried = try XCTUnwrap(live.mark) - shrank
        let came = (p.endGap + p.viewport - (p.mark ?? 0)) - (live.endGap + live.viewport - (live.mark ?? 0))
        XCTAssertGreaterThan(came, 60, "the card is taller than the dots: \(p) after \(live)")
        XCTAssertGreaterThan(came, carried, "the card does not fit under the reply's start in the height left (the case)")
        XCTAssertEqual(try XCTUnwrap(p.mark), 0, accuracy: 1, "the reply's start stops under the header: \(p) after \(live)")
        XCTAssertEqual(p.endGap, came - carried, accuracy: 1, "the rest of the card under the composer: \(p)")
        let off = frames.filter { $0 < -1 }
        XCTAssertTrue(off.isEmpty, "no frame showed the reply's start above the header: \(off.prefix(6)) of \(frames.count)")
    }

    /// The keys go down as a reply lands at the cap under a reader who scrolled up to read (the conversation's end 700 pt
    /// below): the rows they read stay where they are. Before round F the keys' handler judged the end the drop had pulled
    /// up and the room the keys gave back, took the reader for one at the end and threw them to it (400 pt, iOS 27.0).
    func testAReaderWhoScrolledUpKeepsTheirPlaceWhenTheKeysGoAsAReplyLandsAtTheCap() async throws {
        try keys(300)
        try await settle()
        let turn = try turnAtTheCap()
        XCTAssertTrue(store.apply(turn))
        try await settle()
        var live = try await write(lines(3))
        try drag(to: live.offset - 700)
        try await settle()
        live = try place()
        XCTAssertEqual(live.endGap, 700, accuracy: 1, "\(live)")
        let (p, frames) = try await land(try landing(over: turn, 3, Self.dropTheOldest)) { try keys(0) }
        XCTAssertEqual(p.viewport - live.viewport, 300, accuracy: 1, "\(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark), accuracy: 1, "the reply where it stood: \(p) after \(live)")
        XCTAssertEqual(p.endGap, 400, accuracy: 1, "the end where it stood, the keys' room given back: \(p)")
        let off = frames.filter { abs($0 - (live.mark ?? 0)) > 1 }
        XCTAssertTrue(off.isEmpty, "every frame showed the reply where it stood: \(off.prefix(6)) of \(frames.count)")
    }

    /// The keys alone, after a quiet landing (nothing else in their update, so no measure comes with them): the height's
    /// own handler carries the reader, at the end, to the end (build 62's rule, kept).
    func testTheKeysAloneKeepAReaderAtTheEndThere() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .short)
        _ = try await land(try landing(over: turn, n) { _ in })
        try keys(300)
        try await settle()
        try checkTheEndStayed(live: live, landed: try place())
    }

    /// A reader who scrolled up keeps what they read where it is when the keys come up as a quiet reply lands (the
    /// scroll view's top edge did not move): the keys' rule moves only a reader at the end.
    func testAReaderWhoScrolledUpKeepsTheirPlaceWhenTheKeysComeUpAsAQuietReplyLands() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .scrolledUp)
        let (p, _) = try await land(try landing(over: turn, n) { _ in }) { try keys(300) }
        XCTAssertEqual(p.offset, live.offset, accuracy: 0.5, "the offset kept: \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark), accuracy: 1, "\(p) after \(live)")
        XCTAssertEqual(p.fromEnd, live.fromEnd + 300, accuracy: 1, "\(p) after \(live)")
    }

    /// A reply that was not written in view (no words showed while it was on its way: an answer that came whole) lands as
    /// the keys come up, the reader at the end under Thinking: it lands as a reply always has (`.turn`, at its question).
    /// Round F's guard (it passed at e53645d and 575146d alike, and without `land`'s own carry too: every update traced ran
    /// the landing's measure, which carries, before `land`) with the reply made longer than the screen (chatui-2, L2: a
    /// two-line reply ended above the composer whether the landing was .turn, .end or .stay, so nothing could fail it);
    /// the two-line form is the case after it.
    func testAReplyThatWasNotWrittenInViewLandsAsAlwaysWhenTheKeysComeUp() async throws {
        let y = try await replyMarkInContent()
        try await open()
        let live = try place()
        XCTAssertNil(store.lastLiveID, "no words showed")
        // a reply longer than the screen (chatui-2, L2): it opens at its question, its end below the composer (a short one
        // ends above the composer whatever the landing decides, so it could not tell .turn, .end and .stay apart)
        let (p, _) = try await land(try LiveFixtures.landed(rev: next(), lines(40))) { try keys(300) }
        XCTAssertEqual(live.viewport - p.viewport, 300, accuracy: 1, "\(p) after \(live)")
        XCTAssertGreaterThan(p.height - live.height, p.viewport + 200, "the reply is longer than the screen: \(p) after \(live)")
        try checkItOpensAtItsQuestion(p, after: live, replyAt: y)
    }

    /// The same as a short reply: it ends above the composer (the case before chatui-2 lengthened it).
    func testAShortReplyThatWasNotWrittenInViewEndsAboveTheComposerWhenTheKeysComeUp() async throws {
        try await open()
        let live = try place()
        XCTAssertNil(store.lastLiveID, "no words showed")
        let (p, _) = try await land(try LiveFixtures.landed(rev: next(), lines(2))) { try keys(300) }
        XCTAssertEqual(live.viewport - p.viewport, 300, accuracy: 1, "\(p) after \(live)")
        XCTAssertEqual(p.endGap, 0, accuracy: 1, "a short reply that was not written in view ends above the composer: \(p) after \(live)")
        XCTAssertEqual(p.fromEnd, 0, accuracy: 1, "\(p)")
    }

    /// chatui-2 (with L2, L6): a reply longer than the screen that was not written in view (typing replies off, D3's
    /// re-issue, words taken back: no words showed this turn) lands for a reader at the end under Thinking, nothing else in
    /// its update. During the turn the chat owns the scroll (no bottom size-change anchor); the landing model gives the
    /// anchor back in the same update that adds the reply's rows, so the landing's own measure may see the end a whole
    /// reply below the screen before `land` reads where the reader stands. The reply must open at its question, as it did
    /// before build 63: the owner's question 12 pt under the header, the answer below it.
    func testALongReplyThatWasNotWrittenInViewOpensAtItsQuestion() async throws {
        let y = try await replyMarkInContent()
        try await open()
        let live = try place()
        XCTAssertNil(store.lastLiveID, "no words showed")
        let (p, _) = try await land(try LiveFixtures.landed(rev: next(), lines(40)))
        XCTAssertEqual(p.viewport, live.viewport, accuracy: 0.5, "nothing else changed: \(p) after \(live)")
        XCTAssertGreaterThan(p.height - live.height, p.viewport + 200, "the reply is longer than the screen: \(p) after \(live)")
        try checkItOpensAtItsQuestion(p, after: live, replyAt: y)
    }

    /// Where the reply's mark (12 pt over its top) stands in the conversation once the reply lands under the fixture's
    /// question: read in a second chat of its own window, where the reply's first line is written live and reports its
    /// mark (the live reply stands where it lands, under the same rows: "same view, same id, same mark"). The landed reply
    /// of a case that wrote nothing in view reports no mark, so its place is read against this.
    private func replyMarkInContent() async throws -> CGFloat {
        let other = CoachStore(draft: CoachComposerDraft(defaults: nil))
        other.hooks.ask = { _, done in done(.answered(.done(IntentReply(json: ["ok": true])))) }
        let host = UIHostingController(rootView: CoachScreenRoot(store: other, overlay: ShellOverlay(), headerBottom: { _ in })
            .environment(\.dynamicTypeSize, .large))
        let w = UIWindow(frame: window.frame)
        w.windowScene = window.windowScene
        w.rootViewController = host
        w.isHidden = false
        defer {
            w.isHidden = true
            window.makeKeyAndVisible()
        }
        XCTAssertTrue(other.apply(try LiveFixtures.turn(rev: 1)))
        other.applyLive(LiveFixtures.entry(lines(1)), rev: 2, boot: "b1")
        var at: CGFloat?
        for _ in 0 ..< 150 {
            try await Task.sleep(nanoseconds: 20_000_000)
            if let s = other.live.scroll, s.mark != nil, let y = s.markInContent { at = y; break }
        }
        return try XCTUnwrap(at, "the live reply reported its mark")
    }

    /// The reply opens at its question (`.turn`, as before build 63): the question's scroll mark at the scroll view's top
    /// edge, so the reply's own mark stands a bubble and a gap under it (well under 120 pt), never above the header; the
    /// conversation's end is far below. A reply left where Thinking stood (`.stay`) would open near the screen's foot, one
    /// followed to its end (`.end`, or UIKit's bottom anchor) far above the header.
    private func checkItOpensAtItsQuestion(_ p: Place, after live: Place, replyAt y: CGFloat, file: StaticString = #filePath, line: UInt = #line) throws {
        let s = try XCTUnwrap(scrollView(), file: file, line: line)
        let onScreen = y - (s.contentOffset.y + s.adjustedContentInset.top)
        XCTAssertGreaterThanOrEqual(onScreen, 24, "the question above the reply, 12 pt under the header: the reply's mark at \(onScreen) (\(p) after \(live))",
                                    file: file, line: line)
        XCTAssertLessThanOrEqual(onScreen, 120, "the reply opens at its question: its mark at \(onScreen) (\(p) after \(live))", file: file, line: line)
        XCTAssertGreaterThan(p.fromEnd, 200, "the reply's end below the composer: \(p)", file: file, line: line)
    }

    /// F-A on a reply longer than the screen: the keys come up as it lands quietly, the reader at its end (its start above
    /// the header): the end stays above the composer (575146d left it 300 pt under, as on a short reply).
    func testAReaderAtTheEndOfALongReplyStaysThereWhenTheKeysComeUpAsItLandsQuietly() async throws {
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .readsOn)
        let (p, _) = try await land(try landing(over: turn, n) { _ in }) { try keys(300) }
        XCTAssertEqual(p.height, live.height, accuracy: 0.5, "a quiet landing: \(p) after \(live)")
        try checkTheEndStayed(live: live, landed: p)
    }

    /// The keys come up as a reply lands at the page's cap where the oldest message is short (two lines): its drop pulls
    /// the end up too little to read as near it in the new height, so before round F (e53645d and 575146d alike, check E)
    /// the reader at the end was taken for one who had scrolled away and the end left 300 pt under the composer.
    func testAReplyThatLandsAsAShortOldestMessageGoesAsTheKeysComeUpKeepsTheEndInView() async throws {
        var turn = try LiveFixtures.turn(rev: next())
        let oldest = LiveFixtures.entry("m0.g", lines(2), day: turn.messages.first?.day)
        turn.messages[0].day = nil
        turn.messages.insert(oldest, at: 0)
        let (live, n) = try await written(over: turn, .short)
        let (p, _) = try await land(try landing(over: turn, n, Self.dropTheOldest)) { try keys(300) }
        let above = p.height - live.height
        XCTAssertLessThan(above, -40, "the oldest message went: \(p) after \(live)")
        XCTAssertGreaterThan(above, -(300 - 80), "too short a drop to bring the end within reach in the new height (the case)")
        try checkTheEndStayed(live: live, landed: p)
    }

    /// The photo leaves the composer (its preview row goes) as a quiet reply lands under a reader whose reply's start is
    /// pinned under the header: the room the row gives back comes at the bottom, and the reader stays where they read. On
    /// 575146d the landing's own measure, laid out with the taller scroll view, found the end within reach and the height's
    /// handler took that for a reader at the end and threw them there (the reply's start 69 pt above the header). Read on
    /// UIKit's numbers: e53645d made no measure for a quiet landing, so the chat's own was the one before the row went.
    func testAPinnedReaderKeepsTheirPlaceWhenThePhotoLeavesTheComposerAsAQuietReplyLands() async throws {
        store.draft.picked = pick()
        try await settle()
        let turn = try LiveFixtures.turn(rev: next())
        let (live, n) = try await written(over: turn, .pinned)
        let tall = try XCTUnwrap(scrollView()).bounds.height
        let (p, frames) = try await land(try landing(over: turn, n) { _ in }) { store.draft.picked = nil }
        let grew = try XCTUnwrap(scrollView()).bounds.height - tall
        XCTAssertGreaterThan(grew, 100, "the photo's row went, the scroll view grew: \(p) after \(live)")
        XCTAssertGreaterThan(live.fromEnd, grew, "the end further below than the row gives back (the case): \(live)")
        XCTAssertLessThan(live.fromEnd - grew, 80, "and within reach once it has (the case): \(live)")
        XCTAssertEqual(p.offset, live.offset, accuracy: 0.5, "the offset kept, what they read where it was: \(p) after \(live)")
        XCTAssertEqual(p.fromEnd, live.fromEnd - grew, accuracy: 1, "the end nearer by the row's room: \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark), accuracy: 1, "the reply's start where it stood: \(p) after \(live)")
        let off = frames.filter { abs($0 - (live.mark ?? 0)) > 1 }
        XCTAssertTrue(off.isEmpty, "every frame showed the reply's start where it stood: \(off.prefix(6)) of \(frames.count)")
    }

    /// The keys go down as a reply lands and PLAN CHANGES moves to it (the earlier reply's card goes, above it), the reader
    /// pinned at the reply's start: the start stays under the header and the card waits below, in the room the keys gave
    /// back. Before round F (e53645d and 575146d alike) the card that went above pulled the end up in that measure, the
    /// room the keys gave back made it look near, and the reader was thrown to the end (the start 171 pt above the header).
    func testAPinnedReaderKeepsTheirPlaceWhenTheKeysGoAsPlanChangesMoveToTheReply() async throws {
        try keys(300)
        try await settle()
        let turn = try LiveFixtures.turn(rev: next(), running: [Pill(label: "Updated your programme", ok: true)])
        let (live, n) = try await written(over: turn, .pinned)
        XCTAssertNotNil(turn.messages.first { $0.id == "m8.g" }?.ledger, "the earlier reply holds the card (the case)")
        let landed = try landing(over: turn, n, card: true) { m in
            if let i = m.messages.firstIndex(where: { $0.id == "m8.g" }) { m.messages[i].ledger = nil }
        }
        XCTAssertNil(landed.messages.first { $0.id == "m8.g" }?.ledger, "the card goes from above the reply")
        XCTAssertNotNil(landed.messages.last?.ledger, "and comes under it")
        let (p, frames) = try await land(landed) { try keys(0) }
        XCTAssertEqual(p.viewport - live.viewport, 300, accuracy: 1, "the keys went: \(p) after \(live)")
        XCTAssertEqual(try XCTUnwrap(p.mark), try XCTUnwrap(live.mark), accuracy: 1, "the reply's start where it stood: \(p) after \(live)")
        XCTAssertLessThan(p.offset - live.offset, -50, "the offset went with the card above, the start kept: \(p) after \(live)")
        XCTAssertGreaterThan(p.endGap, 80, "the card waits below, the reader not taken to the end: \(p)")
        let off = frames.filter { abs($0 - (live.mark ?? 0)) > 1 }
        XCTAssertTrue(off.isEmpty, "every frame showed the reply's start where it stood: \(off.prefix(6)) of \(frames.count)")
    }
}
#endif

#if os(iOS)
/// Renders of a live reply (build 63, DESIGN sections 0 and 3: drawn exactly as the finished reply will be, same blocks,
/// same label, same place): in both rooms the whole conversation drawn with the reply being written and drawn with the
/// same reply landed are the same pixels from the top down to the reply's end; only what follows it differs (the dots,
/// the composer's Stop). And on the phone's screen, the chat at its end with the live reply in view. With FPUI_SHOTS set
/// every render is written under native/live/ for the contact sheets.
@MainActor
final class LiveRenderTests: XCTestCase {
    /// The chat unscrolled at the phone's width (the whole conversation), or on the phone's screen, with the phone's safe
    /// areas, as CoachRenderTests draws it.
    struct Chat: View {
        let model: CoachModel
        let host: CoachHost
        var unscrolled = true

        var body: some View {
            CoachChatView(model: model, host: host,
                          options: CoachChatOptions(unscrolledWidth: unscrolled ? CoachRenderTests.screen.width : nil))
                .safeAreaPadding(.top, CoachRenderTests.safeTop)
                .safeAreaPadding(.bottom, CoachRenderTests.safeBottom)
                .environment(\.dynamicTypeSize, .large)
        }
    }

    private func write(_ image: UIImage, _ path: String) throws {
        guard let dir = ProcessInfo.processInfo.environment["FPUI_SHOTS"], !dir.isEmpty else { return }
        let url = URL(fileURLWithPath: dir, isDirectory: true).appendingPathComponent("native/live").appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try XCTUnwrap(image.pngData()).write(to: url)
    }

    /// The first row (in points from the top) where two renders of one width differ by more than a rasterizer's noise (a
    /// pixel whose channels differ by more than 8 in all); nil when they agree to the shorter's end.
    static func firstDifference(_ a: UIImage, _ b: UIImage) -> CGFloat? {
        guard let ca = a.cgImage, let cb = b.cgImage, ca.width == cb.width else { return 0 }
        let x = CoachRenderTests.bytes(ca), y = CoachRenderTests.bytes(cb)
        let row = ca.width * 4
        for r in 0 ..< min(ca.height, cb.height) {
            let o = r * row
            var i = o
            while i < o + row {
                if abs(Int(x[i]) - Int(y[i])) + abs(Int(x[i + 1]) - Int(y[i + 1])) + abs(Int(x[i + 2]) - Int(y[i + 2])) > 8 {
                    return CGFloat(r) * a.size.height / CGFloat(ca.height)
                }
                i += 4
            }
        }
        return nil
    }

    func testALiveReplyIsDrawnAsTheReplyThatLands() throws {
        FPFonts.register()
        let text = "Add a set of five at 185 lb.\nKeep the rest at two minutes between sets.\nThen move on to the rows."
        for (roomName, room) in CoachRenderTests.rooms {
            let turn = CoachFixtures.model(try LiveFixtures.turn(rev: 2), in: room)
            let landed = CoachFixtures.model(try LiveFixtures.landed(rev: 3, text), in: room)
            let theme = RoomTheme(model: landed, system: .large)
            let live = CoachLiveReply(shown: LiveFixtures.entry(text))
            let liveHost = CoachHost(send: { _ in }, image: { CoachRenderTests.photo($0) }, avatar: "R", live: live)
            // the dots pulse for good: a few passes lay the column out
            let writing = CoachRenderTests.render(Chat(model: turn, host: liveHost), size: nil, phone: .light, passes: 5)
            let done = CoachRenderTests.render(Chat(model: landed, host: CoachRenderTests.host), size: nil, phone: .light, passes: 5)
            let thinking = CoachRenderTests.render(Chat(model: turn, host: CoachRenderTests.host), size: nil, phone: .light, passes: 5)
            try write(writing, "\(roomName)-full-live.png")
            try write(done, "\(roomName)-full-landed.png")
            // the live render and the landed one first differ where the landed render is bare ground (under the reply's
            // last line: the dots begin there), so every row down to the reply's end is the landed reply's
            let differ = try XCTUnwrap(Self.firstDifference(writing, done), "\(roomName): the live render differs somewhere (the dots, Stop)")
            XCTAssertLessThan(CoachRenderTests.inked(done, background: theme.rgba(.bg), from: differ, to: differ + 3), 0.002,
                              "\(roomName): the first difference (\(differ)) lies under the landed reply, not inside it")
            // and the reply is really there: the live render differs from the turn with no words well above that
            let before = try XCTUnwrap(Self.firstDifference(writing, thinking), "\(roomName): the words show")
            XCTAssertLessThan(before, differ - theme.px(60), "\(roomName): the live reply's three lines stand above the dots (\(before) to \(differ))")
            XCTAssertGreaterThan(CoachRenderTests.inked(writing, background: theme.rgba(.bg), from: before, to: differ), 0.01,
                                 "\(roomName): ink where the reply is written")
            // on the phone's screen, at the conversation's end: the live reply and the dots above the composer
            let screen = CoachRenderTests.render(Chat(model: turn, host: liveHost, unscrolled: false), size: CoachRenderTests.screen,
                                                 phone: .light, passes: 5)
            XCTAssertGreaterThan(CoachRenderTests.inked(screen, background: theme.rgba(.bg)), 0.01, "\(roomName): the screen draws")
            try write(screen, "\(roomName)-screen-live.png")
        }
    }
}
#endif
