#if os(iOS)
import Foundation
import XCTest
import FPCore
@testable import FPUI

/// The native workout's store (build 68): it carries out what `WorkoutDesk` orders, on a clock and a page of the test's own.
/// Which presses count and what each asks is FPCore's to hold (WorkoutDeskTests); here is where every order goes.
@MainActor
final class WorkoutStoreTests: XCTestCase {
    /// One of the page's models (`Fixtures/workout`), with other values in it.
    nonisolated static func json(_ name: String = "first", rev: Int = 1, boot: String = "b1", changing changes: [String: Any?] = [:]) -> String {
        var o = WorkoutFixtures.object(name)
        o["rev"] = rev
        o["boot"] = boot
        for (k, v) in changes { o[k] = v }
        return String(decoding: try! JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]), as: UTF8.self)
    }

    static func model(_ name: String = "first", rev: Int = 1, boot: String = "b1", changing changes: [String: Any?] = [:]) throws -> WorkoutModel {
        try WorkoutModel.decode(json: json(name, rev: rev, boot: boot, changing: changes))
    }

    /// The store, its hooks written down, a clock that only the test moves.
    @MainActor
    final class Rig {
        let store = WorkoutStore()
        var now = Date(timeIntervalSince1970: 1_797_874_925)
        var asked: [Intent] = []
        private var answers: [(PageLink.Outcome, IntentReply?) -> Void] = []
        private var waits: [(at: Date, run: () -> Void)] = []
        var heard: [String] = []
        var shared: [(Data, String)] = []
        var awake: [Bool] = []

        init() {
            store.clock = { [unowned self] in now }
            store.wait = { [unowned self] s, run in waits.append((now.addingTimeInterval(s), run)) }
            var n = 0
            store.nonce = { n += 1; return "n\(n)" }
            store.hooks.ask = { [unowned self] i, done in asked.append(i); answers.append(done) }
            store.hooks.toast = { [unowned self] t in heard.append("toast \(t.text)") }
            store.hooks.size = { [unowned self] s, owner in heard.append("size \(s.rawValue)\(owner ? " owner" : "")"); store.placed(s) }
            store.hooks.go = { [unowned self] t in heard.append("go \(t)") }
            store.hooks.feel = { [unowned self] f in heard.append("feel \(f.rawValue)") }
            store.hooks.say = { [unowned self] t in heard.append("say \(t)") }
            store.hooks.share = { [unowned self] png, name in shared.append((png, name)) }
            store.hooks.awake = { [unowned self] on in awake.append(on) }
        }

        /// The clock moves on, and what waited for that comes in its order.
        func pass(_ s: TimeInterval) {
            let end = now.addingTimeInterval(s)
            while let i = waits.indices.filter({ waits[$0].at <= end }).min(by: { waits[$0].at < waits[$1].at }) {
                let w = waits.remove(at: i)
                now = max(now, w.at)
                w.run()
            }
            now = end
        }

        /// The page answers what it was asked first.
        func answer(_ o: PageLink.Outcome = .done(), _ said: IntentReply? = nil) { answers.removeFirst()(o, said) }

        /// The workout stands there, nothing written down and no press resting.
        func up(_ m: WorkoutModel, _ size: WorkoutModel.Size = .full) {
            XCTAssertTrue(store.apply(m))
            store.placed(size)
            pass(2)
            (asked, answers, heard) = ([], [], [])
        }
    }

    private var ids: (Rig) -> [String] = { r in
        r.asked.map { i in
            guard case .workoutSet(let id, let lift, let set, _, let load, let count, _, let nonce) = i else {
                if case .workoutAct(let id, let value) = i { return "act \(id)\(value.map { " \($0)" } ?? "")" }
                return i.name
            }
            return "set \(id) \(lift) \(set) \(load ?? "-") \(count ?? "-") \(nonce ?? "-")"
        }
    }

    /// The page's wish for a size.
    private static func show(_ size: String, _ n: Int) -> [String: Any?] { ["show": ["size": size, "n": n] as [String: Any]] }

    // MARK: Models

    func testAModelInItsOrder() throws {
        let r = Rig()
        XCTAssertTrue(r.store.apply(try Self.model(rev: 4)))
        XCTAssertFalse(r.store.apply(try Self.model(rev: 4)), "the same again")
        XCTAssertFalse(r.store.apply(try Self.model(rev: 3)), "an older one")
        XCTAssertTrue(r.store.apply(try Self.model(rev: 5)))
        XCTAssertTrue(r.store.apply(try Self.model(rev: 1, boot: "b2")), "another document counts anew")
        XCTAssertEqual(r.store.desk.model?.boot, "b2")
    }

    /// The first size is the page's wish or the small one, and a wish that came before the workout stood there is followed
    /// as it is presented. Each once.
    func testThePresentTakesTheWishThatCameBeforeIt() throws {
        let r = Rig()
        r.store.apply(try Self.model(changing: Self.show("full", 1)))
        XCTAssertEqual(r.heard, [], "nothing stands there yet")
        XCTAssertEqual(r.store.present(), .full)
        r.store.placed(.full)
        r.store.placed(nil)
        XCTAssertEqual(r.store.present(), .small, "it was followed")
        r.store.placed(.small)
        r.store.apply(try Self.model(rev: 2, changing: Self.show("full", 1)))
        XCTAssertEqual(r.heard, [], "the same wish")
        r.store.apply(try Self.model(rev: 3, changing: Self.show("full", 2)))
        XCTAssertEqual(r.heard, ["size full"])
        XCTAssertEqual(r.store.size, .full)
    }

    /// Nothing is said, felt or asked for a workout that is the page's own.
    func testAWorkoutThatDoesNotStandThereIsStill() throws {
        let r = Rig()
        r.store.apply(try resting(r, 5, ["say": ["text": "Set 2 logged.", "n": 3] as [String: Any]]))
        r.pass(20)
        r.store.press(.button)
        r.store.step(.load, 1)
        XCTAssertEqual(r.heard, [])
        XCTAssertEqual(ids(r), [])
    }

    // MARK: The button

    func testTheButtonLogsAndTheAnswerComesBack() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.press(.button)
        XCTAssertEqual(ids(r), ["set log Bench Press 0 - - n1"])
        XCTAssertEqual(r.heard, ["feel set"], "in the hand at once")
        XCTAssertTrue(r.store.desk.buttonRests(r.now))
        r.store.press(.button)
        XCTAssertEqual(r.asked.count, 1, "the second of two quick taps")
        r.answer(.answered(.refused("invalid")), IntentReply(json: .object(["ok": .bool(false), "error": .string("invalid"), "field": .string("count"), "text": .string("Say how many reps you did.")])))
        XCTAssertEqual(r.store.desk.refusal(.count), "Say how many reps you did.")
        XCTAssertEqual(r.heard, ["feel set", "say Say how many reps you did."])
    }

    /// Every way an answer can end, for the button: what the desk is told of it.
    func testWhatAnAnswerMeans() {
        func reply(_ o: [String: JSONValue]) -> IntentReply { IntentReply(json: .object(o)) }
        let cases: [(PageLink.Outcome, IntentReply?, WorkoutDesk.Answer)] = [
            (.done(), nil, .ok),
            (.answered(.refused("stale")), reply(["error": .string("stale")]), .refused),
            (.answered(.refused("busy")), nil, .refused),
            (.answered(.refused("off")), nil, .refused),
            (.answered(.refused("failed")), nil, .refused),   // the page has said why in a toast of its own
            (.answered(.refused("invalid")), reply(["field": .string("load"), "text": .string("Type it.")]), .invalid(field: "load", words: "Type it.")),
            (.answered(.refused("invalid")), nil, .failed),
            (.answered(.failed(.page("bad-args"))), nil, .failed),
            (.answered(.failed(.timeout)), nil, .failed),
            (.documentGone, nil, .refused),
            (.notLinked, nil, .failed),
        ]
        for (o, said, want) in cases { XCTAssertEqual(WorkoutStore.answer(o, said), want, o.word) }
    }

    func testALateAnswerIsGivenUpWithAToast() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.press(.button)
        r.pass(1.9)
        XCTAssertEqual(r.heard, ["feel set"])
        r.pass(0.2)
        XCTAssertEqual(r.heard, ["feel set", "toast \(WorkoutStore.notThrough)"])
        XCTAssertFalse(r.store.desk.buttonRests(r.now))
        r.store.press(.button)
        XCTAssertEqual(ids(r), ["set log Bench Press 0 - - n1", "set log Bench Press 0 - - n1"], "the same press, sent again")
    }

    func testTheNumbersAreToldOnceTheyStand() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.step(.load, 1)
        r.pass(0.3)
        r.store.step(.load, 1)
        r.pass(0.39)
        XCTAssertEqual(ids(r), [])
        r.pass(0.02)
        XCTAssertEqual(r.asked.count, 1)
        XCTAssertTrue(ids(r)[0].hasPrefix("set numbers Bench Press 0 "), ids(r)[0])
    }

    // MARK: The rest

    /// A workout whose rest ends in `s` seconds.
    private func resting(_ r: Rig, _ s: TimeInterval, rev: Int = 1, _ more: [String: Any?] = [:]) throws -> WorkoutModel {
        var rest = try XCTUnwrap(WorkoutFixtures.object("answered")["rest"] as? [String: Any])
        rest["ends"] = (r.now.timeIntervalSince1970 + s) * 1000
        return try Self.model("answered", rev: rev, changing: more.merging(["rest": rest]) { a, _ in a })
    }

    func testTheEndOfARestIsFeltAndTold() throws {
        let r = Rig()
        r.up(try resting(r, 90))
        r.pass(87.9)
        XCTAssertEqual(r.heard, [])
        r.pass(0.2)
        XCTAssertEqual(r.heard, ["feel done"])
        XCTAssertEqual(r.asked.count, 1)
        XCTAssertTrue(ids(r)[0].hasPrefix("act rest.over "), ids(r)[0])
        r.pass(60)
        XCTAssertEqual(r.asked.count, 1, "once")
    }

    /// "Go" stands where the clock stood for a second from the end, whether the page has answered or not, and a rest that was
    /// skipped, moved on or slept through has none.
    func testGoStandsForASecond() throws {
        let r = Rig()
        r.up(try resting(r, 60))
        r.pass(57.9)
        XCTAssertFalse(r.store.over)
        r.pass(0.2)
        XCTAssertTrue(r.store.over)
        r.store.apply(try Self.model(rev: 3))
        XCTAssertTrue(r.store.over, "the page's answer takes nothing of its second")
        r.pass(0.8)
        XCTAssertTrue(r.store.over)
        r.pass(0.2)
        XCTAssertFalse(r.store.over)
        // the same end again is no other one
        r.store.apply(try resting(r, -1.1, rev: 4))
        XCTAssertFalse(r.store.over)
        // skipped
        r.store.apply(try resting(r, 60, rev: 5))
        r.store.apply(try Self.model(rev: 6))
        r.pass(61)
        XCTAssertFalse(r.store.over)
        // it ended a while ago, and the app comes back now
        r.store.apply(try resting(r, 60, rev: 7))
        r.store.active(false)
        r.now += 90
        r.store.active(true)
        XCTAssertFalse(r.store.over)
        // another rest takes its place at once
        r.store.apply(try resting(r, 10, rev: 8))
        r.pass(10.1)
        XCTAssertTrue(r.store.over)
        r.store.apply(try resting(r, 120, rev: 9))
        XCTAssertFalse(r.store.over)
    }

    /// The page's own clock came to the end first, and its next model with it: "Go" stands on the model that rested.
    func testGoByThePagesWord() throws {
        let r = Rig()
        r.up(try resting(r, 60))
        r.store.apply(try resting(r, 56, rev: 2))
        r.now += 56.02
        r.store.apply(try Self.model(rev: 3))
        XCTAssertEqual([r.store.ended?.rev, r.store.model?.rev], [2, 3])
        r.pass(0.9)
        XCTAssertTrue(r.store.over)
        r.pass(0.2)
        XCTAssertFalse(r.store.over)
        XCTAssertEqual(r.heard.filter { $0 == "feel done" }.count, 1)
        // skipped a moment before its end
        r.store.apply(try resting(r, 60, rev: 4))
        r.now += 59.9
        r.store.apply(try Self.model(rev: 5))
        XCTAssertFalse(r.store.over)
    }

    /// Another end of the same rest (− 15 s, + 30 s): the clock that ran for the first one says nothing.
    func testAMovedEndIsTheOneThatCounts() throws {
        let r = Rig()
        r.up(try resting(r, 60))
        r.store.apply(try resting(r, 88, rev: 2))
        r.pass(80)
        XCTAssertEqual(r.heard, [])
        r.pass(9)
        XCTAssertEqual(r.heard, ["feel done"])
        r.store.apply(try Self.model(rev: 3))
        r.pass(300)
        XCTAssertEqual(r.asked.count, 1)
    }

    /// The app was away as the rest ended: told as it is in use again, and nothing is felt long after.
    func testARestThatEndedWhileAway() throws {
        let r = Rig()
        r.up(try resting(r, 60))
        r.store.active(false)
        r.now += 300
        r.store.active(true)
        XCTAssertEqual(r.heard, [])
        XCTAssertEqual(r.asked.count, 1)
    }

    // MARK: Sizes

    func testTheOwnersTwoWays() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.smaller()
        XCTAssertEqual(r.heard, ["size small owner"])
        XCTAssertEqual(r.store.size, .small)
        r.store.press(.button)
        XCTAssertEqual(ids(r), [], "another button came up under the finger")
        r.pass(1)
        r.store.larger()
        XCTAssertEqual(r.heard, ["size small owner", "size full owner"])
        r.pass(1)
        r.store.larger()
        XCTAssertEqual(r.heard.count, 2, "it stands there already")
    }

    /// The summary's arrow is Done: it has no small size.
    func testTheSummarysArrowIsDone() throws {
        let r = Rig()
        r.up(try Self.model("end"))
        r.store.smaller()
        XCTAssertEqual(r.heard, [])
        XCTAssertEqual(ids(r), ["act done"])
    }

    // MARK: Elsewhere

    func testAPressThatIsNotThePages() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.press(.tap(.tab("coach")))
        XCTAssertEqual(r.heard, ["go \(ProgressTap.tab("coach"))"])
        XCTAssertEqual(ids(r), [])
    }

    // MARK: The picture

    private func ending(rev: Int, _ state: String?) throws -> WorkoutModel {
        try Self.model("end", rev: rev, changing: ["picture": state.map { ["what": "workout", "key": "77", "state": $0] as [String: Any] }])
    }

    private var png: IntentReply { IntentReply(json: .object(["ok": .bool(true), "png": .string(Data("PNG".utf8).base64EncodedString()), "name": .string("Push day.png")])) }

    private func share(_ r: Rig) throws {
        r.up(try ending(rev: 1, nil))
        r.store.press(.tap(.share(what: .workout, key: "77")))
        XCTAssertEqual(r.asked, [.workoutShare(what: "workout", key: "77")])
        r.answer()
    }

    func testAPictureIsReadOnceItIsReady() throws {
        let r = Rig()
        try share(r)
        r.store.apply(try ending(rev: 2, nil))
        XCTAssertEqual(r.asked.count, 1, "it is being drawn")
        r.store.apply(try ending(rev: 3, "ready"))
        XCTAssertEqual(r.asked.last, .workoutRead(what: "picture", key: "workout:77"))
        r.store.apply(try ending(rev: 4, "ready"))
        XCTAssertEqual(r.asked.count, 2, "read once")
        r.answer(.answered(.done(png)), png)
        XCTAssertEqual(r.shared.map(\.1), ["Push day.png"])
        XCTAssertEqual(r.shared.map(\.0), [Data("PNG".utf8)])
        r.store.apply(try ending(rev: 5, "ready"))
        XCTAssertEqual(r.asked.count, 2)
    }

    /// Nobody asked for this one: another document's, or one that was given up.
    func testAPictureNobodyWaitsForIsLeft() throws {
        let r = Rig()
        r.up(try ending(rev: 1, "ready"))
        XCTAssertEqual(r.asked, [])
        try share2(r)
        r.pass(16)
        r.store.apply(try ending(rev: 9, "ready"))
        XCTAssertEqual(r.asked.count, 1, "given up after a while")
    }

    private func share2(_ r: Rig) throws {
        r.store.press(.tap(.share(what: .workout, key: "77")))
        r.answer()
    }

    func testAPictureThatFailedOrIsGone() throws {
        let r = Rig()
        try share(r)
        r.store.apply(try ending(rev: 2, "failed"))
        XCTAssertEqual(r.asked.count, 1)
        XCTAssertEqual(r.heard, [], "the page has said why")
        r.pass(1)
        try share2(r)
        r.store.apply(try ending(rev: 3, "ready"))
        r.answer(.answered(.refused("stale")))
        XCTAssertEqual(r.shared.count, 0)
        XCTAssertEqual(r.heard, [], "it is still waited for")
        let n = r.asked.count
        r.store.apply(try ending(rev: 4, "ready"))
        XCTAssertEqual(Array(r.asked[n...]), [.workoutRead(what: "picture", key: "workout:77")], "the next that is ready")
        r.answer(.answered(.failed(.timeout)))
        XCTAssertEqual(r.heard, ["toast \(ProgressStore.noPicture)"])
    }

    /// The share sheet waits until the owner is back: a picture that is ready meanwhile is fetched then, one that was on its
    /// way is kept.
    func testAPictureWaitsForTheOwner() throws {
        for how in ["away", "a sheet of the page's"] {
            for onItsWay in [false, true] {
                let r = Rig(), what = "\(how), on its way \(onItsWay)"
                func gone(_ on: Bool) { if how == "away" { r.store.active(!on) } else { r.store.visit(on) } }
                try share(r)
                if onItsWay { r.store.apply(try ending(rev: 2, "ready")) }
                gone(true)
                if onItsWay { r.answer(.answered(.done(png)), png) } else {
                    r.store.apply(try ending(rev: 2, "ready"))
                    XCTAssertEqual(r.asked.count, 1, what)
                    r.pass(60)
                }
                XCTAssertEqual(r.shared.count, 0, what)
                gone(false)
                if !onItsWay { r.answer(.answered(.done(png)), png) }
                XCTAssertEqual(r.shared.count, 1, what)
                gone(true)
                gone(false)
                XCTAssertEqual(r.shared.count, 1, what)
                XCTAssertEqual(r.asked.count, 2, what)
            }
        }
    }

    func testAPictureGoesWithItsSummary() throws {
        let r = Rig()
        try share(r)
        r.store.placed(nil)
        r.store.placed(.full)
        r.store.apply(try ending(rev: 2, "ready"))
        XCTAssertEqual(r.asked.count, 1)
    }

    // MARK: The screen stays on

    func testTheScreenStaysOnWhileSomebodyIsThere() throws {
        let r = Rig()
        r.up(try Self.model())
        XCTAssertEqual(r.awake, [true])
        r.pass(14 * 60)
        r.store.touched()
        r.pass(14 * 60)
        XCTAssertEqual(r.awake, [true], "a touch counts from then on")
        r.pass(61)
        XCTAssertEqual(r.awake, [true, false], "15 minutes after the last one")
        r.store.touched()
        XCTAssertEqual(r.awake, [true, false, true])
        r.store.active(false)
        XCTAssertEqual(r.awake, [true, false, true, false])
        r.pass(3600)
        r.store.active(true)
        XCTAssertEqual(r.awake, [true, false, true, false, true], "whoever is back is there")
        r.store.smaller()
        XCTAssertEqual(r.awake, [true, false, true, false, true, false])
        r.pass(1)
        r.store.larger()
        r.store.apply(try Self.model("end", rev: 2))
        XCTAssertEqual(r.awake, [true, false, true, false, true, false, true, false], "a filed workout locks as any screen does")
    }

    /// Any finger on the full workout is a touch, wherever it comes down, and it goes on to what it was meant for.
    func testAFingerAnywhereCounts() throws {
        let r = Rig(), full = WorkoutFullController(store: r.store)
        r.up(try Self.model())
        r.pass(15 * 60)
        XCTAssertEqual(r.awake, [true, false])
        full.loadViewIfNeeded()
        let ear = try XCTUnwrap(full.view.gestureRecognizers?.compactMap { $0 as? TouchEar }.first)
        ear.touchesBegan([], with: UIEvent())
        XCTAssertEqual(r.awake, [true, false, true])
        XCTAssertFalse(ear.cancelsTouchesInView)
        XCTAssertFalse(ear.delaysTouchesEnded)
    }

    /// So is whatever counts without one: VoiceOver's press passes the full view by, and so does a finger on one of its sheets.
    func testWhatCountsIsATouchToo() throws {
        let acts: [(String, (WorkoutStore) -> Void)] = [("a press", { $0.press(.list) }), ("a step", { $0.step(.load, 1) }), ("a key", { $0.type("200", into: .load) })]
        for (what, act) in acts {
            let r = Rig()
            r.up(try Self.model())
            r.pass(14 * 60)
            act(r.store)
            r.pass(2 * 60)
            XCTAssertEqual(r.awake, [true], what)
            r.pass(14 * 60)
            XCTAssertEqual(r.awake, [true, false], what)
        }
    }

    func testTheScreenIsLetGoWithTheScene() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.tearDown()
        XCTAssertEqual(r.awake, [true, false])
        r.pass(3600)
        XCTAssertEqual(r.awake, [true, false])
    }

    // MARK: Documents

    /// The page starts again under it: what stood there stays, still, until the next one's model.
    func testAPageThatStartsAgain() throws {
        let r = Rig()
        r.up(try Self.model(rev: 7))
        r.store.documentGone(keep: true)
        XCTAssertNotNil(r.store.desk.model)
        r.store.press(.button)
        XCTAssertEqual(ids(r), [])
        r.store.apply(try Self.model(rev: 1, boot: "b2"))
        r.pass(1)
        r.store.press(.button)
        XCTAssertEqual(r.asked.count, 1)
        r.store.documentGone(keep: false)
        XCTAssertNil(r.store.desk.model, "it was the page's own: nothing is kept")
    }

    func testAnAnswerAfterTheStoreWasTornDownIsIgnored() throws {
        let r = Rig()
        r.up(try resting(r, 60))
        r.store.press(.tap(.act("rest.more", value: "r1")))
        r.store.tearDown()
        r.answer(.answered(.failed(.timeout)))
        r.pass(90)
        XCTAssertEqual(r.heard, [])
        XCTAssertEqual(r.asked.count, 1)
    }

    // MARK: Its report

    /// Ids, counts and states; no name of an exercise, no number of the owner's.
    func testTheReportHoldsNoWordOfTheOwners() throws {
        let r = Rig()
        r.up(try Self.model())
        r.store.step(.load, 1)
        r.store.press(.button)
        r.store.press(.tap(.act("skip:Bench Press", value: nil)))
        let text = String(describing: r.store.describe()) + r.store.events.joined(separator: "\n")
        for l in r.store.desk.model!.lifts { XCTAssertFalse(text.contains(l.name), l.name) }
        XCTAssertFalse(text.contains(r.store.desk.text(.load)), text)
        XCTAssertTrue(JSONSerialization.isValidJSONObject(r.store.describe()))
    }
}

private extension PageLink.Outcome {
    static func done() -> PageLink.Outcome { .answered(.done(IntentReply(json: .object(["ok": .bool(true)])))) }
}
#endif
