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
        // the reply that lands is the one that was being written: nothing moves, wherever the reader is
        XCTAssertEqual(land(atEnd: true, pinned: false, landed, lastLive: LiveFixtures.reply), .stay, "following the end")
        XCTAssertEqual(land(atEnd: false, pinned: false, landed, lastLive: LiveFixtures.reply), .stay, "its start pinned, or scrolled away")
        XCTAssertEqual(land(atEnd: false, pinned: true, landed, lastLive: LiveFixtures.reply), .stay, "even inside an owner's action's window")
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
}
#endif
