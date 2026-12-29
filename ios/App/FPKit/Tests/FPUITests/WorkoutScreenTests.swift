#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// All of the full workout (build 68), on the workout's own store, a page of the test's and a glass with the strips of a real
/// iPhone: what stands on it in every state, what its presses and its keys do, and where everything lies. Which presses count
/// is WorkoutDeskTests'; its sheets are WorkoutSheetTests'; where the screen itself stands is ShellBridgeWorkoutTests'.
@MainActor
final class WorkoutScreenTests: XCTestCase {
    nonisolated override class func setUp() {
        super.setUp()
        ProgressViewTests.axOn()
    }

    nonisolated override class func tearDown() {
        ProgressViewTests.axOff()
        super.tearDown()
    }

    override func setUp() async throws {
        try await super.setUp()
        FPFonts.register()
        UIView.setAnimationsEnabled(false)
    }

    private var rigs: [Glass] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    /// An iPhone's glass and what its clock and its home bar take of it.
    struct Phone {
        let name: String, size: CGSize, top: CGFloat, bottom: CGFloat
        static let pro = Phone(name: "pro", size: CGSize(width: 402, height: 874), top: 62, bottom: 34)
        static let max = Phone(name: "max", size: CGSize(width: 440, height: 956), top: 62, bottom: 34)
        static let mini = Phone(name: "mini", size: CGSize(width: 375, height: 812), top: 50, bottom: 34)
        /// With a home button.
        static let button = Phone(name: "button", size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
        /// The narrowest: an iPhone whose display is set to larger.
        static let zoomed = Phone(name: "zoomed", size: CGSize(width: 320, height: 693), top: 47, bottom: 34)
        static let least = Phone(name: "least", size: CGSize(width: 320, height: 568), top: 20, bottom: 0)
    }

    @MainActor
    final class Glass: GlassRig {
        let page: WorkoutStoreTests.Rig
        private let told: Told
        private final class Told { var reached: CGFloat = 0, sunk: [Bool] = [], floor: CGFloat = 0 }
        var reached: CGFloat { told.reached }
        /// What SwiftUI keeps free at the bottom for any view: the strip there, or the keys. iOS 26.5's simulator brings up real
        /// ones, 291 high; the later ones none.
        var floor: CGFloat { told.floor }
        var sunk: [Bool] { told.sunk }
        var store: WorkoutStore { page.store }

        init(_ model: WorkoutModel, _ phone: Phone, size: DynamicTypeSize, whole: Bool, before: (WorkoutStoreTests.Rig) -> Void) {
            let page = WorkoutStoreTests.Rig(), told = Told()
            (self.page, self.told) = (page, told)
            page.now = Date()
            page.up(model)
            before(page)
            let floor = GeometryReader { p in Color.clear.onChange(of: p.safeAreaInsets.bottom, initial: true) { told.floor = $1 } }
            super.init(WorkoutScreen(store: page.store, reached: { told.reached = $0 }, sunk: { told.sunk.append($0) }).environment(\.dynamicTypeSize, size).environment(\.workoutUnscrolled, whole).background { floor }, phone.size)
            // whatever this simulator has of its own is taken off again
            let own = window.safeAreaInsets
            host.additionalSafeAreaInsets = UIEdgeInsets(top: phone.top - own.top, left: 0, bottom: phone.bottom - own.bottom, right: 0)
            settle()
            XCTAssertEqual(host.view.safeAreaInsets, UIEdgeInsets(top: phone.top, left: 0, bottom: phone.bottom, right: 0), phone.name)
        }

        /// What the page was asked, and the workout's own words for what came of it.
        func asked() -> [String] {
            defer { page.asked = [] }
            return page.asked.map { i in
                switch i {
                case .workoutSet(let id, let lift, let set, _, let load, let count, let value, _): return "\(id) \(lift) \(set) \([load, count, value].map { $0 ?? "-" }.joined(separator: " "))"
                case .workoutAct(let id, let value): return "act \(id)" + (value.map { _ in " with its mark" } ?? "")
                case .workoutOpen(let id, _): return "open \(id)"
                default: return i.name
                }
            }
        }

        /// Presses it, a second after whatever came before.
        func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            page.pass(1)
            press(label, file: file, line: line)
        }
    }

    /// A state of the page's as it is now: its rest, if it has one, with this many seconds to go.
    static func model(_ name: String, rev: Int = 1, left: TimeInterval = 108.5, lime: Bool = false, changing more: [String: Any?] = [:]) throws -> WorkoutModel {
        let look = WorkoutFixtures.object(lime ? "lime" : "first"), now = Date().timeIntervalSince1970
        var change: [String: Any?] = ["room": look["room"], "paper": look["paper"], "tokens": look["tokens"], "started": (now - 18.4 * 60) * 1000]
        if var rest = WorkoutFixtures.object(name)["rest"] as? [String: Any] {
            rest["ends"] = (now + left) * 1000
            change["rest"] = rest
        }
        return try WorkoutStoreTests.model(name, rev: rev, changing: change.merging(more) { $1 })
    }

    private func rig(_ name: String = "first", _ phone: Phone = .pro, left: TimeInterval = 108.5, lime: Bool = false, size: DynamicTypeSize = .large, whole: Bool = true, changing: [String: Any?] = [:],
                     before: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws -> Glass {
        let g = Glass(try Self.model(name, left: left, lime: lime, changing: changing), phone, size: size, whole: whole, before: before)
        rigs.append(g)
        return g
    }

    // MARK: What stands there

    private static let top = ["Make the workout small", "Workout options"]

    /// What VoiceOver meets, but for the row at the top and the minutes in it; a rest's seconds go on, and are "the time".
    private func read(_ g: Glass) -> [String] {
        g.labels.filter { !Self.top.contains($0) && !$0.hasPrefix("18 minutes, ") }.map { $0.hasSuffix(" left") && !$0.hasPrefix("You had") ? "the time" : $0 }
    }

    func testTheNextSet() throws {
        let g = try rig()
        XCTAssertEqual(g.labels.prefix(3), ["Make the workout small", "18 minutes, 0 of 16 sets", "Workout options"])
        XCTAssertEqual(read(g), ["Push day, 0 of 16 sets. Next: Overhead Press. All exercises", "Bench Press", "Bench Press, more", "Set 1 of 4", "Last time 185 lb × 5",
                                 "Warm up first: 45 lb times 10, 80 lb times 5, 115 lb times 3, 155 lb times 1", "5 lb less", "Weight, lb", "5 lb more", "45, 25 and 5 on each side",
                                 "1 rep less", "Reps", "1 rep more", "Set 1, 195 lb, 4 reps, next", "Set 2, 195 lb, 4 reps", "Set 3, 195 lb, 4 reps", "Set 4, 195 lb, 4 reps", "Log set 1"])
        XCTAssertEqual([g.value("Weight, lb"), g.value("Reps")], ["195", "4"])
        XCTAssertTrue(g.element("Bench Press")?.traits.contains(.header) == true)
    }

    /// The clock, over it the sets of the exercise it follows, under it what comes next and the question about the last set.
    func testARest() throws {
        let g = try rig("next-lift")
        let effort = ["How many more could you have done?", "None", "1", "2", "3", "4 or more"]
        XCTAssertEqual(read(g), ["Push day, 4 of 16 sets. All exercises", "Bench Press", "Set 1, 195 lb, 4 reps, done, a record", "Set 2, 195 lb, 4 reps, done", "Set 3, 195 lb, 4 reps, done",
                                 "Set 4, 195 lb, 4 reps, done", "the time", "15 seconds less", "30 seconds more", "Next: Overhead Press, set 1 of 3", "Overhead Press, more", "5 lb less", "115 lb, 6 reps",
                                 "5 lb more", "35 on each side"] + effort + ["Skip rest"])
        // the same exercise goes on: its name stands in what is next alone, and an answer is folded
        let same = try rig("answered")
        XCTAssertEqual(read(same).prefix(6), ["Push day, 2 of 16 sets. All exercises", "Set 1, 195 lb, 4 reps, done, a record", "Set 2, 195 lb, 4 reps, done", "Set 3, 195 lb, 4 reps, next",
                                              "Set 4, 195 lb, 4 reps", "the time"])
        XCTAssertEqual(read(same).suffix(3), ["45, 25 and 5 on each side", "You had 1 left", "Skip rest"])
        // a record takes the place of the sets, and the first rest has something to offer
        let record = try rig("record")
        XCTAssertEqual(read(record).prefix(3), ["Push day, 1 of 16 sets. All exercises", "Record, 195 lb × 4. Your best was 190 lb.", "the time"])
        XCTAssertEqual(read(record).suffix(4), ["A buzz when your rest is over, even with the screen off?", "Allow", "Not now", "Skip rest"])
        // nobody asks after a set that was held
        XCTAssertEqual(read(try rig("odd-held")).suffix(4), ["5 seconds less", "45 seconds", "5 seconds more", "Skip rest"])
    }

    /// One of a superset names its partner, and its button itself.
    func testAPair() throws {
        let g = try rig("pair-a")
        XCTAssertEqual(read(g).prefix(6), ["Push day, 13 of 16 sets. All exercises", "Triceps Pushdown", "Triceps Pushdown, more", "Superset with Cable Fly", "Set 2 of 3", "Last time 50 lb × 12"])
        XCTAssertEqual(read(g).last, "Log Triceps Pushdown, set 2")
        XCTAssertTrue(read(try rig("pair-b")).contains("Cable Fly. How many more could you have done?"))
    }

    /// An exercise that is only looked at says how it went, has the one thing that can be done with it, and a way back.
    func testAnExerciseThatIsLookedAt() throws {
        let done = try rig("next-lift") { $0.store.press(.pick("Bench Press")) }
        XCTAssertEqual(read(done), ["Push day, 4 of 16 sets. All exercises", "Bench Press", "Bench Press, more", "4 sets done", "Last time 185 lb × 5", "4 sets of 4, 195 lb", "Up 10 lb", "One more set",
                                    "Set 1, 195 lb, 4 reps, done, a record", "Set 2, 195 lb, 4 reps, done", "Set 3, 195 lb, 4 reps, done", "Set 4, 195 lb, 4 reps, done", "Back to your rest"])
        let out = try rig("skipped") { $0.store.press(.pick("Incline Dumbbell Press")) }
        XCTAssertEqual(read(out), ["Push day, 5 of 13 sets. All exercises", "Incline Dumbbell Press", "Incline Dumbbell Press, more", "Skipped", "Last time 55 lb × 10", "3 sets of 10, 60 lb",
                                   "Take it up again", "Set 1, 60 lb, 10 reps", "Set 2, 60 lb, 10 reps", "Set 3, 60 lb, 10 reps", "Next: Overhead Press"])
    }

    func testNothingLeftToDo() throws {
        let g = try rig("done")
        XCTAssertEqual(read(g).prefix(4), ["Push day, 16 of 16 sets. All exercises", "All done", "Nothing left to do.", "Cable Fly. How many more could you have done?"])
        XCTAssertEqual(read(g).dropFirst(9).map { $0.prefix { $0 != "," } }, ["Bench Press", "Overhead Press", "Incline Dumbbell Press", "Superset", "Triceps Pushdown", "Finish workout"])
        // the last set of all can be a record: there is no rest to say it in
        let record: [String: Any] = ["title": "Record, Triceps Pushdown", "text": "65 lb × 12. Your best was 60 lb."]
        for phone in [Phone.pro, .least] {
            let r = try rig("done", phone, changing: ["record": record])
            XCTAssertEqual(read(r).prefix(5), ["Push day, 16 of 16 sets. All exercises", "All done", "Nothing left to do.", "Record, Triceps Pushdown, 65 lb × 12. Your best was 60 lb.", "Cable Fly. How many more could you have done?"])
            XCTAssertNotNil(r.element("Finish workout"))
        }
    }

    /// The watch logs it: the line over the button says so, and is not there otherwise.
    func testTheWatch() throws {
        XCTAssertEqual(read(try rig("watch")).suffix(2), ["Your watch is logging this workout.", "Take over from your watch"])
        XCTAssertFalse(read(try rig()).contains(""), "the empty line over the button is nothing to VoiceOver")
    }

    /// A workout that waits is there to be seen: its button alone takes a press, and the row at the top.
    func testAWorkoutThatWaits() throws {
        let g = try rig("waiting")
        XCTAssertEqual(g.store.desk.text(.load), "60")
        for label in ["2.5 lb more", "1 rep less", "Push day, 7 of 16 sets. Next: Cable Fly. All exercises"] {
            XCTAssertTrue(g.element(label)?.traits.contains(.notEnabled) == true, label)
            g.tap(label)
        }
        XCTAssertEqual([g.store.desk.text(.load), g.store.desk.text(.count)], ["60", "10"])
        XCTAssertNil(g.store.desk.sheet)
        XCTAssertEqual(g.views(UITextField.self).map(\.isEnabled), [false, false])
        XCTAssertEqual(try menu(g, "Incline Dumbbell Press, more").button.isEnabled, false)
        XCTAssertEqual(try menu(g, "Workout options").rows.map(\.title), ["Discard workout"])
        XCTAssertEqual(try menu(g, "Workout options").button.isEnabled, true)
        g.tap("Resume")
        XCTAssertEqual(g.asked(), ["act resume"])
    }

    // MARK: Its presses

    private func menu(_ g: Glass, _ spoken: String) throws -> (button: UIButton, rows: [UIAction]) {
        let all = g.views(UIButton.self).filter { $0.accessibilityLabel == spoken }
        XCTAssertEqual(all.count, 1, spoken)
        let b = try XCTUnwrap(all.first, spoken)
        return (b, (b.menu?.children ?? []).compactMap { $0 as? UIAction })
    }

    func testThePressesOfTheNextSet() throws {
        let g = try rig("easy")
        g.tap("Push day, 0 of 16 sets. Next: Overhead Press. All exercises")
        XCTAssertEqual(g.store.desk.sheet, .list)
        g.store.sheetGone()
        g.tap("Try 200 lb")
        XCTAssertEqual(g.asked(), ["act try:Bench Press"])
        g.tap("5 lb more")
        g.tap("1 rep less")
        XCTAssertEqual([g.store.desk.text(.load), g.store.desk.text(.count)], ["200", "3"])
        XCTAssertEqual([g.value("Weight, lb"), g.value("Reps")], ["200", "3"])
        XCTAssertNotNil(g.element("Set 1, 200 lb, 3 reps, next"), "in its row too: \(g.labels)")
        let at = try XCTUnwrap(g.store.model?.at), row = WorkoutSets(lift: try XCTUnwrap(g.store.model?.lift), next: .init(at, g.store.desk)) { _ in }
        XCTAssertEqual([row.lines(0), row.lines(1)], [["200 lb", "3 reps"], ["195 lb", "4 reps"]])
        g.tap("Log set 1")
        XCTAssertEqual(g.asked(), ["numbers Bench Press 0 200 - -", "numbers Bench Press 0 200 3 -", "log Bench Press 0 200 3 -"])
        // the arrow makes it small
        let small = try rig()
        small.tap("Make the workout small")
        XCTAssertEqual(small.page.heard, ["size small owner"])
    }

    func testThePressesOfARest() throws {
        let g = try rig("record")
        g.tap("15 seconds less")
        g.tap("30 seconds more")
        XCTAssertEqual(g.asked(), ["act rest.less with its mark", "act rest.more with its mark"])
        g.tap("5 lb more")
        XCTAssertEqual(g.store.desk.text(.load), "200")
        g.tap("200 lb, 4 reps")
        XCTAssertEqual(g.store.desk.sheet, .next)
        g.store.sheetGone()
        _ = g.asked()
        g.tap("4 or more")
        g.tap("Allow")
        XCTAssertEqual(g.asked(), ["effort Bench Press 0 - - 6", "act alerts with its mark"])
        g.tap("Skip rest")
        XCTAssertEqual(g.asked(), ["act rest.skip with its mark"])
        let said = try rig("answered")
        said.tap("Set 2, 195 lb, 4 reps, done")
        XCTAssertEqual(said.store.desk.fix?.set, 1)
        said.store.sheetGone()
        said.tap("You had 1 left")
        XCTAssertNotNil(said.element("How many more could you have done?"))
        XCTAssertNil(said.element("You had 1 left"))
        XCTAssertEqual(said.asked(), [])
    }

    func testThePressesOfAnExerciseThatIsLookedAt() throws {
        let g = try rig("next-lift") { $0.store.press(.pick("Bench Press")) }
        g.tap("One more set")
        XCTAssertEqual(g.asked(), ["act more:Bench Press"])
        g.tap("Set 2, 195 lb, 4 reps, done")
        XCTAssertEqual(g.store.desk.fix?.set, 1)
        g.store.sheetGone()
        g.tap("Back to your rest")
        XCTAssertEqual(g.asked(), [])
        XCTAssertTrue(read(g).contains("the time"))
        let out = try rig("skipped") { $0.store.press(.pick("Incline Dumbbell Press")) }
        out.tap("Take it up again")
        XCTAssertEqual(out.asked(), ["act take:Incline Dumbbell Press"])
        out.tap("Next: Overhead Press")
        XCTAssertNotNil(out.element("Set 2 of 3"))
    }

    func testThePressesOfTheEnd() throws {
        let g = try rig("done")
        g.tap(try XCTUnwrap(g.labels.first { $0.hasPrefix("Overhead Press, ") }))
        XCTAssertEqual(g.store.desk.lift?.key, "Overhead Press")
        g.tap("Back")
        XCTAssertNotNil(g.element("All done"))
        g.tap("Finish workout")
        XCTAssertEqual(g.asked(), ["act finish"])
    }

    /// The dots open the iPhone's own menu with the page's rows; one that is open is not made anew by the next model.
    func testTheMenus() throws {
        let g = try rig("answered")
        var chosen = 0
        g.store.hooks.chosen = { chosen += 1 }
        var m = try menu(g, "Workout options")
        XCTAssertEqual(m.rows.map(\.title), ["Add an exercise", "Finish now", "Discard workout"])
        XCTAssertEqual(m.rows.map { $0.attributes.contains(.destructive) }, [false, false, true])
        XCTAssertTrue(m.button.showsMenuAsPrimaryAction)
        g.page.pass(1)
        m.rows[0].performWithSender(nil, target: nil)
        XCTAssertEqual(g.asked(), ["open add"])
        XCTAssertEqual(chosen, 1, "what lay under the menu is to rest")
        m = try menu(g, "Bench Press, more")
        XCTAssertEqual(m.rows.map(\.title), ["Cues and your note", "Sets, reps and weight", "Swap for another exercise", "Skip this exercise"])
        g.page.pass(1)
        m.rows[3].performWithSender(nil, target: nil)
        XCTAssertEqual(g.asked(), ["act skip:Bench Press"])
        XCTAssertEqual(chosen, 2)
        g.page.pass(1)
        g.tap("30 seconds more")
        XCTAssertEqual(chosen, 2, "a button is no menu")
        let was = m.button.menu
        XCTAssertTrue(g.store.apply(try Self.model("answered", rev: 2)))
        g.settle()
        XCTAssertTrue(try menu(g, "Bench Press, more").button.menu === was)
        XCTAssertTrue(g.store.apply(try Self.model("next-lift", rev: 3)))
        g.settle()
        XCTAssertEqual(try menu(g, "Overhead Press, more").rows.first?.title, "Cues and your note", "the menu of what comes next")
        // and beside the name, while no rest runs
        let f = try rig("easy")
        f.store.hooks.chosen = { chosen += 1 }
        f.page.pass(1)
        try menu(f, "Bench Press, more").rows[0].performWithSender(nil, target: nil)
        XCTAssertEqual(f.asked(), ["open cues:Bench Press"])
        XCTAssertEqual(chosen, 3)
    }

    /// To the side lies the exercise before or after this one, as the strokes at the top show them.
    func testToTheSide() throws {
        let m = try Self.model("skipped"), keys = m.lifts.map(\.key)
        XCTAssertEqual(WorkoutLive.beside(1, of: keys[1], in: m), keys[2])
        XCTAssertEqual(WorkoutLive.beside(-1, of: keys[1], in: m), keys[0])
        XCTAssertNil(WorkoutLive.beside(-1, of: keys[0], in: m))
        XCTAssertNil(WorkoutLive.beside(1, of: keys[4], in: m))
        XCTAssertNil(WorkoutLive.beside(1, of: nil, in: m), "over a rest there is none")
        XCTAssertEqual([(2, 1), (0, 4), (3, 3)].map { WorkoutLive.side(of: $0.0, after: $0.1) }, [1, -1, 0])
        XCTAssertEqual([(nil, 1), (1, nil), (nil, nil)].map { WorkoutLive.side(of: $0.0, after: $0.1) }, [0, 0, 0], "out of a rest it is just there")
    }

    /// Wherever on the exercise the finger comes down, on its name, a number, a button or where nothing stands: up to build 68 it
    /// was only on some of the words. While the keys are up it is the text's, and once a − or + has begun to count, that one's.
    func testToTheSideFromAnywhere() throws {
        let g = try rig(whole: false), finger = GoingFinger()
        func swipe() throws -> ProgressMonthSwipe {
            let all = g.views(UIScrollView.self).flatMap { $0.gestureRecognizers ?? [] }.compactMap { $0.delegate as? ProgressMonthSwipe }
            XCTAssertEqual(all.count, 1)
            return try XCTUnwrap(all.first)
        }
        let s = try swipe(), face = try XCTUnwrap(s.over).convert(try XCTUnwrap(s.over).bounds, to: nil)
        XCTAssertEqual([face.minX, face.maxX], [0, 402])
        XCTAssertEqual(face.minY, 150, accuracy: 2, "from the name")
        XCTAssertGreaterThan(face.maxY, 690, "to the sets")
        for (x, y) in [(60, 180), (340, 180), (200, 390), (355, 390), (200, 480)] as [(CGFloat, CGFloat)] {
            XCTAssertTrue(finger.begins(s, at: CGPoint(x: x, y: y), by: -14), "\(x) \(y)")
        }
        XCTAssertFalse(finger.begins(s, at: CGPoint(x: 200, y: 80), by: -14), "the row at the top")
        let plus = StepHold.Key()
        g.store.steps.press(plus, true, now: ProcessInfo.processInfo.systemUptime - 1)
        XCTAssertFalse(finger.begins(s, by: -14), "a + counts")
        g.store.steps.press(plus, false)
        XCTAssertTrue(finger.begins(s, by: -14))
        g.page.pass(1)
        s.go(1)
        XCTAssertEqual(g.asked(), ["act go:Overhead Press"])

        g.type("205", into: "Weight, lb")
        XCTAssertFalse(finger.begins(try swipe(), by: -14), "the keys are up")
    }

    /// A − or + counts while it is held, from a third of a second on. Whoever goes to the side before that has not pressed it.
    func testAStepThatCounts() {
        let hold = StepHold(), plus = StepHold.Key(), less = StepHold.Key()
        XCTAssertFalse(hold.counts)
        hold.press(plus, true, now: 100)
        XCTAssertEqual([100.1, 100.29, 100.31, 103].map { hold.counts(now: $0) }, [false, false, true, true])
        // another finger on another one, and gone from it: the first is held still
        hold.press(less, true, now: 103)
        hold.press(less, false, now: 103.1)
        XCTAssertTrue(hold.counts(now: 103.2))
        hold.press(plus, false, now: 103.3)
        XCTAssertFalse(hold.counts(now: 104))
    }

    /// A row with more sets than fit goes to the side itself: a finger on it is not on its way to the next exercise.
    func testTheRowOfSetsKeepsItsFinger() {
        let swipe: any UIGestureRecognizerDelegate = ProgressMonthSwipe(), mine = UIPanGestureRecognizer(), list = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 50))
        func waits(_ other: UIGestureRecognizer) -> Bool { swipe.gestureRecognizer?(mine, shouldRequireFailureOf: other) ?? false }
        list.contentSize = CGSize(width: 420, height: 50)
        XCTAssertTrue(waits(list.panGestureRecognizer))
        list.contentSize = CGSize(width: 300, height: 900)
        XCTAssertFalse(waits(list.panGestureRecognizer), "one that goes up and down")
        XCTAssertFalse(waits(UITapGestureRecognizer()))
    }

    // MARK: Typing

    private static let around = ["Push day, 0 of 16 sets. Next: Overhead Press. All exercises", "Warm up first: 45 lb times 10, 80 lb times 5, 115 lb times 3, 155 lb times 1", "Set 2, 195 lb, 4 reps"]

    /// While the keys are up the numbers have the room to themselves, and everything is back once they go.
    func testTyping() throws {
        let g = try rig()
        XCTAssertEqual(Self.around.filter { g.element($0) == nil }, [])
        g.empty("Weight, lb")
        g.type("205", into: "Weight, lb")
        XCTAssertEqual(g.editing, "Weight, lb")
        XCTAssertEqual(g.store.desk.text(.load), "205")
        XCTAssertEqual(Self.around.filter { g.element($0) != nil }, [])
        XCTAssertGreaterThanOrEqual(g.floor, 34)
        XCTAssertEqual(g.reached, g.floor + 60 + 8, accuracy: 1, "a little air to the keys")
        // from one field into the other nothing comes back in between
        g.field("Reps")?.becomeFirstResponder()
        for _ in 0..<4 {
            g.settle(1)
            XCTAssertNil(g.element(Self.around[0]))
        }
        XCTAssertEqual(g.editing, "Reps")
        g.leave()
        XCTAssertNil(g.editing)
        XCTAssertEqual(Self.around.filter { g.element($0) == nil }, [])
        g.tap("Log set 1")
        XCTAssertEqual(g.asked().last, "log Bench Press 0 205 - -", "what was not touched is the plan's")
        // the strip over the button is theirs too
        let w = try rig("watch")
        w.type("5", into: "Reps")
        XCTAssertNil(w.element("Your watch is logging this workout."))
        w.leave()
        XCTAssertNotNil(w.element("Your watch is logging this workout."))
    }

    /// The set is logged with the keys still up: they go with it, and the next one's numbers stand there.
    func testTheKeysGoWithTheSet() throws {
        for (next, row) in [("skipped", "Set 2, 115 lb, 6 reps, next"), ("more", "Set 5, 195 lb, 4 reps, next")] {
            let g = try rig()
            g.empty("Reps")
            g.type("6", into: "Reps")
            g.tap("Log set 1")
            XCTAssertEqual(g.asked().last, "log Bench Press 0 - 6 -")
            XCTAssertTrue(g.store.apply(try Self.model(next, rev: 2)))
            g.settle(10)
            XCTAssertNil(g.editing, next)
            XCTAssertNotNil(g.element(row), "\(g.labels)")
        }
    }

    /// The page did not take a number: its words stand between the two, and its field has the keys.
    func testARefusalGivesTheFieldTheKeys() throws {
        let g = try rig()
        g.tap("Log set 1")
        g.page.answer(.answered(.refused("invalid")), try IntentReply(json: JSONText.parse(#"{"ok":false,"error":"invalid","field":"count","text":"Reps go from 1 to 100."}"#)))
        g.settle(8)
        XCTAssertEqual(g.editing, "Reps")
        XCTAssertNotNil(g.element("Reps go from 1 to 100."))
        XCTAssertNil(g.element("45, 25 and 5 on each side"))
        g.empty("Reps")
        g.type("8", into: "Reps")
        XCTAssertNil(g.element("Reps go from 1 to 100."))
    }

    private static func no(_ g: Glass) throws {
        g.page.answer(.answered(.refused("invalid")), try IntentReply(json: JSONText.parse(#"{"ok":false,"error":"invalid","field":"count","text":"Reps go from 1 to 100."}"#)))
        g.settle(8)
    }

    /// A wish for the keys is met once: the fields that stand there after another exercise or a rest are new ones, and nobody
    /// has touched them.
    func testTheKeysComeOnce() throws {
        for typed in [false, true] {
            let g = try rig()
            if typed { g.type("0", into: "Reps") }   // the field has them already when it is refused
            g.tap("Log set 1")
            try Self.no(g)
            XCTAssertEqual(g.editing, "Reps")
            g.leave()
            XCTAssertNil(g.editing)
            g.page.pass(1)
            g.store.press(.look("Overhead Press"))
            g.settle(8)
            XCTAssertFalse(g.fields.contains("Reps"))
            g.page.pass(1)
            g.store.press(.button)
            g.settle(8)
            XCTAssertTrue(g.fields.contains("Reps"))
            XCTAssertNil(g.editing, "another exercise was looked at; typed \(typed)")
            XCTAssertTrue(g.store.apply(try Self.model("answered", rev: 2)))
            g.settle(8)
            XCTAssertFalse(g.fields.contains("Reps"))
            XCTAssertTrue(g.store.apply(try Self.model("watch", rev: 3)))
            g.settle(8)
            XCTAssertTrue(g.fields.contains("Reps"))
            XCTAssertNil(g.editing, "a rest was between; typed \(typed)")
        }
    }

    /// While it is small the full workout lies hidden behind the Log, and nothing of it takes the keys.
    func testNoKeysWhereNobodySeesIt() throws {
        let g = try rig()
        g.store.placed(.small)
        g.store.hooks.size = { _, _ in }   // as long as it cannot be full
        g.page.pass(1)
        g.store.press(.button)
        try Self.no(g)
        XCTAssertNil(g.editing)
        // on its way to the full size they come as ever; the root draws it once before it is there
        let h = try rig()
        h.store.placed(.small)
        h.store.hooks.size = { [unowned h] to, _ in
            h.host.view.setNeedsLayout()
            h.host.view.layoutIfNeeded()
            h.store.placed(to)
        }
        h.page.pass(1)
        h.store.press(.button)
        try Self.no(h)
        XCTAssertEqual(h.store.size, .full)
        XCTAssertEqual(h.editing, "Reps")
    }

    /// What stands beside − and + while a rest runs: the page's words, until a number was put in the place of one.
    func testTheNumbersInARest() throws {
        let r = WorkoutStoreTests.Rig(), m = try Self.model("answered")
        r.up(m)
        func says() throws -> String { WorkoutRestFace.numbers(try XCTUnwrap(m.rest), try XCTUnwrap(m.at), r.store.desk) }
        XCTAssertEqual(try says(), "195 lb × 4")
        r.store.begin(.load)
        r.store.type("", into: .load)
        XCTAssertEqual(try says(), "195 lb × 4", "emptied, and nothing typed yet")
        r.store.type("180", into: .load)
        r.store.leave(.load)
        XCTAssertEqual(try says(), "180 lb × 4")
    }

    // MARK: What only an eye sees

    private static let lime = [183, 240, 0]

    /// How far each stroke of the way is filled, and which one has the ring.
    private func strokes(_ g: Glass, line: UInt = #line) throws -> (filled: [Double], ringed: [Bool]) {
        let way = try XCTUnwrap(g.elements.first { $0.label.hasSuffix("All exercises") }, line: line).frame, m = try XCTUnwrap(g.store.model), p = Pixels(shot: g.shot())
        var x = way.minX + 20, filled: [Double] = [], ringed: [Bool] = []
        for w in WorkoutWay.widths(m.lifts.map(\.sets.count), in: way.width - 40) {
            filled.append(p.share(Self.lime, CGRect(x: x, y: way.minY + 12, width: w, height: 2)))
            ringed.append(p.share(Self.blue, CGRect(x: x + w / 4, y: way.minY + 9 - 3.5, width: w / 2, height: 1)) > 0.9)
            x += w + WorkoutWay.gap
        }
        return (filled, ringed)
    }

    /// The way says how far each exercise is and rings the one on the glass; the next set has a line round it and a set that
    /// is done its tick.
    func testTheSigns() throws {
        let g = try rig("skipped"), way = try strokes(g), p = Pixels(shot: g.shot())
        for (part, want) in zip(way.filled, [1, 1.0 / 3, 0, 0, 0]) { XCTAssertEqual(part, want, accuracy: 0.06, "\(way.filled)") }
        XCTAssertEqual(way.ringed, [false, true, false, false, false])
        let sets = g.elements.filter { $0.label.hasPrefix("Set ") && $0.label.contains(" lb, ") }
        XCTAssertEqual(sets.count, 3)
        XCTAssertEqual(sets.map { p.share(Self.blue, CGRect(x: $0.frame.minX + 0.5, y: $0.frame.midY - 6, width: 1.5, height: 12)) > 0.9 }, [false, true, false], "the line round the next one")
        XCTAssertEqual(sets.map { p.share(Self.lime, $0.frame) > 0.02 }, [true, false, false], "the tick")
        // while a rest runs the ring is on the exercise it follows
        XCTAssertEqual(try strokes(try rig("next-lift", left: 15)).ringed, [true, false, false, false, false])
        // and on one that is only looked at
        XCTAssertEqual(try strokes(try rig("skipped") { $0.store.press(.pick("Incline Dumbbell Press")) }).ringed, [false, false, true, false, false])
    }

    /// One that is done and looked at has a large tick; one that was left out has none, and its stroke is faint.
    func testTheTickOfOneThatIsLookedAt() throws {
        for (name, key, said, ticked) in [("next-lift", "Bench Press", "4 sets of 4, 195 lb", true), ("skipped", "Incline Dumbbell Press", "3 sets of 10, 60 lb", false)] {
            let g = try rig(name) { $0.store.press(.pick(key)) }, words = try XCTUnwrap(g.element(said)).frame
            let share = Pixels(shot: g.shot()).share(Self.lime, CGRect(x: words.midX - 28, y: words.minY - 70, width: 56, height: 56))
            XCTAssertEqual(share > 0.5, ticked, "\(key) \(share)")
        }
        let g = try rig("skipped"), way = try XCTUnwrap(g.elements.first { $0.label.hasSuffix("All exercises") }).frame, p = Pixels(shot: g.shot())
        let w = WorkoutWay.widths(try XCTUnwrap(g.store.model).lifts.map(\.sets.count), in: way.width - 40), y = way.minY + 13
        func ink(_ i: Int) -> Int { p.at(way.minX + 20 + w[..<i].reduce(0, +) + WorkoutWay.gap * CGFloat(i) + w[i] / 2, y).reduce(0, +) }
        XCTAssertGreaterThan(ink(2), ink(3) + 30, "left out: fainter than one that is to come")
    }

    /// What is wrong is said in red.
    func testWhatIsWrongIsRed() throws {
        let g = try rig(), red = ProgressPaint(RoomTheme.defaults(.heavyweight)).red
        func share(_ label: String) throws -> Double { Pixels(shot: g.shot()).share(Self.numbers(red), try XCTUnwrap(g.element(label)).frame) }
        XCTAssertEqual(try share("45, 25 and 5 on each side"), 0)
        g.tap("Log set 1")
        g.page.answer(.answered(.refused("invalid")), try IntentReply(json: JSONText.parse(#"{"ok":false,"error":"invalid","field":"count","text":"Reps go from 1 to 100."}"#)))
        g.settle(8)
        XCTAssertGreaterThan(try share("Reps go from 1 to 100."), 0.04)
    }

    private static func numbers(_ c: Color) -> [Int] {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].map { Int(($0 * 255).rounded()) }
    }

    /// The big button is dim for as long as it takes no press because it has just become another one.
    func testTheBigButtonIsDimWhileItRests() throws {
        UIView.setAnimationsEnabled(true)
        let g = try rig()
        func colour() throws -> [Int] {
            let b = try XCTUnwrap(g.elements.last).frame
            return Pixels(shot: g.shot()).at(b.minX + 40, b.midY)
        }
        g.settle(40)
        XCTAssertEqual(try colour(), Self.blue)
        XCTAssertTrue(g.store.apply(try Self.model("skipped", rev: 2)))
        g.settle(3)
        let dim = try colour()
        XCTAssertGreaterThan(dim[0], 100, "another set of another exercise: \(dim)")
        g.settle(40)
        XCTAssertEqual(try colour(), Self.blue)
        XCTAssertTrue(g.store.apply(try Self.model("skipped", rev: 3)))
        g.settle(3)
        XCTAssertEqual(try colour(), Self.blue, "the same button")
    }

    // MARK: The water

    private struct Pixels {
        let shot: GlassRig.Shot
        func at(_ x: CGFloat, _ y: CGFloat) -> [Int] {
            let i = (min(shot.high - 1, Int(y * shot.scale)) * shot.wide + min(shot.wide - 1, Int(x * shot.scale))) * 4
            return (0..<3).map { Int(shot.bytes[i + $0]) }
        }
        func near(_ a: [Int], _ b: [Int]) -> Bool { zip(a, b).allSatisfy { abs($0 - $1) < 12 } }
        /// How much of a place has that colour, from 0 to 1.
        func share(_ c: [Int], _ r: CGRect) -> Double {
            var all = 0, some = 0
            for y in stride(from: r.minY + 0.25, to: r.maxY, by: 0.5) {
                for x in stride(from: r.minX + 0.25, to: r.maxX, by: 0.5) {
                    all += 1
                    if near(at(x, y), c) { some += 1 }
                }
            }
            return Double(some) / Double(max(1, all))
        }
    }

    private static let blue = [10, 67, 245], paper = [247, 245, 239]

    /// What is left of the rest stands as water from the glass' edges up, and falls with the time.
    func testTheWater() throws {
        let g = try rig("answered", left: 75), rest = try XCTUnwrap(g.store.model?.rest)
        func edge() -> CGFloat { 874 * (1 - rest.ends.timeIntervalSinceNow / rest.total) }
        XCTAssertEqual(rest.total, 150)
        for _ in 0..<2 {
            g.settle(4)
            let before = edge(), p = Pixels(shot: g.shot()), after = edge()
            let found = CGFloat(try XCTUnwrap((0..<1748).first { p.near(p.at(3, CGFloat($0) / 2), Self.blue) })) / 2
            XCTAssertGreaterThan(found, before - 3)
            XCTAssertLessThan(found, after + 3)
            for x in [0, 200, 401.5] as [CGFloat] {
                XCTAssertTrue(p.near(p.at(x, 873.5), Self.blue), "\(x) \(p.at(x, 873.5))")
                XCTAssertTrue(p.near(p.at(x, 1), Self.paper), "\(x) \(p.at(x, 1))")
            }
        }
        // full, it stands under the iPhone's own clock too
        let full = try rig("answered", left: 150), p = Pixels(shot: full.shot())
        XCTAssertTrue(p.near(p.at(200, 20), Self.blue), "\(p.at(200, 20))")
    }

    /// The screen is drawn twice, and the one drawing lies on the other to the pixel: moved by one it fits worse.
    func testBothDrawingsLieOnEachOther() throws {
        func ink(_ total: Double, _ ground: [Int]) throws -> (Pixels, [Bool]) {
            var rest = try XCTUnwrap(WorkoutFixtures.object("answered")["rest"] as? [String: Any])
            rest["total"] = total
            rest["ends"] = (Date().timeIntervalSince1970 + 12.9) * 1000
            let g = try rig("answered", changing: ["rest": rest]), p = Pixels(shot: g.shot())
            var out: [Bool] = []
            out.reserveCapacity(p.shot.wide * p.shot.high)
            for i in 0..<(p.shot.wide * p.shot.high) { out.append((0..<3).reduce(0) { $0 + abs(Int(p.shot.bytes[i * 4 + $1]) - ground[$1]) } > 260) }
            return (p, out)
        }
        let dry = try ink(599, Self.paper), wet = try ink(12.9, Self.blue), wide = dry.0.shot.wide, high = 1600
        func apart(_ dx: Int, _ dy: Int) -> Int {
            var n = 0
            for y in 130..<high { for x in 10..<(wide - 10) where dry.1[y * wide + x] != wet.1[(y + dy) * wide + x + dx] { n += 1 } }
            return n
        }
        let there = apart(0, 0)
        XCTAssertGreaterThan(dry.1.count { $0 }, 20_000, "there is ink")
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { XCTAssertGreaterThan(apart(dx, dy), there + 1000, "\(dx) \(dy) \(there)") }
    }

    /// More sets than fit side by side: a finger moves the row, and both drawings of it go along.
    func testBothDrawingsOfARowThatMoves() throws {
        var lifts = try XCTUnwrap(WorkoutFixtures.object("answered")["lifts"] as? [[String: Any]])
        lifts[0]["sets"] = (1...8).map { n in
            ["n": n, "state": n < 3 ? "done" : n == 3 ? "now" : "todo", "text": "\(100 + 15 * n) lb × \(n)", "lines": ["\(100 + 15 * n) lb", "\(n) reps"], "spoken": "Set \(n)"] as [String: Any]
        }
        func ink(_ total: Double, _ ground: [Int], at x: CGFloat) throws -> [Bool] {
            var rest = try XCTUnwrap(WorkoutFixtures.object("answered")["rest"] as? [String: Any])
            (rest["total"], rest["ends"]) = (total, (Date().timeIntervalSince1970 + 12.9) * 1000)
            let g = try rig("answered", changing: ["rest": rest, "lifts": lifts])
            try slide(g, to: x)
            return try self.ink(g, ground)
        }
        let dry = try ink(599, Self.paper, at: 110), wet = try ink(12.9, Self.blue, at: 110), other = try ink(599, Self.paper, at: 30)
        XCTAssertGreaterThan(dry.count { $0 }, 1000, "there is ink")
        XCTAssertGreaterThan(Self.apart(dry, other), 1000)
        XCTAssertLessThan(Self.apart(dry, wet), Self.apart(dry, other) / 3)
    }

    /// The row that comes with a rest stands at its own place, wherever the one of the set's screen was moved to: in the water too.
    func testARowThatComesAnew() throws {
        func eight(_ name: String, _ now: Int) throws -> [[String: Any]] {
            var lifts = try XCTUnwrap(WorkoutFixtures.object(name)["lifts"] as? [[String: Any]])
            lifts[0]["sets"] = (1...8).map { n in
                ["n": n, "state": n < now ? "done" : n == now ? "now" : "todo", "text": "\(100 + 15 * n) lb × \(n)", "lines": ["\(100 + 15 * n) lb", "\(n) reps"], "spoken": "Set \(n)"] as [String: Any]
            }
            return lifts
        }
        var rest = try XCTUnwrap(WorkoutFixtures.object("answered")["rest"] as? [String: Any])
        // a long one: the row stays in the water however long the three pictures take
        (rest["total"], rest["ends"]) = (600, (Date().timeIntervalSince1970 + 600) * 1000)
        let change: [String: Any?] = ["rest": rest, "lifts": try eight("answered", 3)]
        let own = try ink(rig("answered", changing: change), Self.blue), moved = try rig("answered", changing: change), g = try rig(changing: ["lifts": eight("first", 1)])
        try slide(moved, to: 110)
        try slide(g, to: 110)
        XCTAssertTrue(g.store.apply(try Self.model("answered", rev: 2, changing: change)))
        g.settle()
        let anew = try Self.apart(own, ink(g, Self.blue)), apart = try Self.apart(own, ink(moved, Self.blue))
        XCTAssertGreaterThan(own.count { $0 }, 1000, "there is ink")
        XCTAssertGreaterThan(apart, 1000)
        XCTAssertLessThan(anew, apart / 3)
    }

    private static func apart(_ a: [Bool], _ b: [Bool]) -> Int { zip(a, b).count { $0 != $1 } }

    /// The row of sets there is no room for.
    private func row(_ g: Glass) throws -> UIScrollView { try XCTUnwrap(g.views(UIScrollView.self).first { $0.contentSize.width > $0.bounds.width + 1 }) }

    private func slide(_ g: Glass, to x: CGFloat) throws {
        try row(g).setContentOffset(CGPoint(x: x, y: 0), animated: false)
        g.settle()
    }

    /// Where something is drawn on that row's `ground`.
    private func ink(_ g: Glass, _ ground: [Int]) throws -> [Bool] {
        let row = try row(g), place = row.convert(row.bounds, to: nil), p = Pixels(shot: g.shot())
        var out: [Bool] = []
        for y in stride(from: place.minY, to: place.maxY, by: 0.5) {
            for dx in stride(from: 0, to: 400, by: 0.5) as StrideTo<CGFloat> { out.append(zip(p.at(dx, y), ground).reduce(0) { $0 + abs($1.0 - $1.1) } > 260) }
        }
        return out
    }

    /// Behind the small bar nobody sees the water fall, and it is not drawn anew 15 times a second.
    func testTheWaterStandsStillWhereNobodySeesIt() throws {
        func places(_ l: CALayer) -> [CGRect] { [l.frame] + (l.mask.map(places) ?? []) + (l.sublayers ?? []).flatMap(places) }
        let g = try rig("answered", left: 60.4)
        /// How often something moves in half a second in which no second ends.
        func moves() -> Int {
            var was = places(g.host.view.layer), n = 0
            let end = Date().addingTimeInterval(0.5)
            while Date() < end {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                let now = places(g.host.view.layer)
                if now != was { n += 1 }
                was = now
            }
            return n
        }
        XCTAssertGreaterThan(moves(), 3)
        g.store.placed(.small)
        g.settle(4)
        XCTAssertLessThan(moves(), 2, "at most the digits")
        g.store.placed(.full)
        g.settle(4)
        XCTAssertGreaterThan(moves(), 3)
    }

    /// The iPhone's own clock is told when it stands on water: at the beginning of a rest, not on what is left of one, not
    /// once the rest is gone, and not over the summary.
    func testTheClockOnTheWater() throws {
        let g = try rig("answered", left: 150)
        XCTAssertEqual(g.sunk.last, true)
        XCTAssertTrue(g.store.apply(try Self.model("answered", rev: 2, left: 100)))
        g.settle()
        XCTAssertEqual(g.sunk.last, false)
        XCTAssertTrue(g.store.apply(try Self.model("answered", rev: 3, left: 150)))
        g.settle()
        XCTAssertEqual(g.sunk.last, true)
        XCTAssertTrue(g.store.apply(try Self.model("watch", rev: 4)))
        g.settle()
        XCTAssertEqual(g.sunk.last, false, "no rest")
        XCTAssertTrue(g.store.apply(try Self.model("answered", rev: 5, left: 150)))
        g.settle()
        XCTAssertEqual(g.sunk.last, true)
        XCTAssertTrue(g.store.apply(try Self.model("end", rev: 6)))
        g.settle()
        XCTAssertEqual(g.sunk.last, false, "the summary")
        XCTAssertNotEqual(try rig("answered", left: 60).sunk.last, true)
    }

    // MARK: The end of a rest

    /// "Go" for one second, full of water, with nothing to press but the button; the page's next model waits for it.
    func testGo() throws {
        let g = try rig("answered", left: 3)
        let places = Dictionary(g.elements.map { ($0.label, $0.frame) }) { a, _ in a }
        g.page.pass(1.2)
        g.settle()
        XCTAssertEqual(read(g), ["Push day, 2 of 16 sets. All exercises", "Set 1, 195 lb, 4 reps, done, a record", "Set 2, 195 lb, 4 reps, done", "Set 3, 195 lb, 4 reps, next", "Set 4, 195 lb, 4 reps", "Go",
                                 "Next: Bench Press, set 3 of 4", "Bench Press, more", "195 lb, 4 reps", "45, 25 and 5 on each side", "Skip rest"])
        XCTAssertEqual(g.sunk.last, true)
        XCTAssertEqual(g.element("195 lb, 4 reps")?.frame, places["195 lb, 4 reps"], "everything else stands where it stood")
        XCTAssertTrue(g.store.apply(try Self.model("watch", rev: 2)))
        g.settle()
        XCTAssertNotNil(g.element("Go"))
        g.page.pass(1)
        g.settle()
        XCTAssertNil(g.element("Go"))
        XCTAssertNotNil(g.element("Set 3 of 4"))
        XCTAssertEqual(g.sunk.last, false)
    }

    /// What the first rest offers comes after six seconds: an Undo may stand there until then.
    func testTheOfferWaits() throws {
        let g = try rig("record", left: 145.5)
        XCTAssertEqual(g.store.model?.rest?.total, 150)
        XCTAssertNil(g.element("Allow"))
        let line = try XCTUnwrap(g.element("Skip rest")).frame, clock = try XCTUnwrap(g.element("15 seconds less")).frame
        g.settle(70)
        XCTAssertNotNil(g.element("Allow"))
        XCTAssertEqual(g.element("Skip rest")?.frame, line)
        XCTAssertEqual(g.element("15 seconds less")?.frame, clock, "its room was kept")
    }

    /// Every moment the water is drawn anew, and none after the end.
    func testTheMomentsOfTheWater() {
        let now = Date(timeIntervalSince1970: 1000), ends = now.addingTimeInterval(2)
        let moving = Array(WorkoutTide(ends: ends, still: false).entries(from: now, mode: .normal))
        XCTAssertEqual(moving.first, now)
        XCTAssertEqual(moving.dropLast().last, ends)
        XCTAssertEqual(moving.count, 32, accuracy: 1)
        // the last of a timeline's moments is never drawn: one far behind stands after the one that matters
        XCTAssertEqual(Array(WorkoutTide(ends: ends, still: true).entries(from: now, mode: .normal)).map { $0.timeIntervalSince(now) }, [0, 1, 2, 3602])
        XCTAssertEqual(Array(WorkoutTide(ends: ends, still: false).entries(from: now, mode: .lowFrequency)).count, 4)
        XCTAssertEqual(Array(WorkoutTide(ends: ends, still: false).entries(from: ends.addingTimeInterval(5), mode: .normal)).count, 2)
        XCTAssertEqual(Array(WorkoutOnce(at: ends).entries(from: now, mode: .normal)).map { $0.timeIntervalSince(now) }, [0, 2, 3602])
        XCTAssertEqual(Array(WorkoutOnce(at: now).entries(from: ends, mode: .normal)).first, ends)
    }

    // MARK: The big button

    /// Another meaning is another button, whatever it says; it is strong where it goes on with the workout.
    func testTheBigButton() throws {
        func big(_ name: String, back: Bool = false) throws -> WorkoutLive.Big { WorkoutLive.Big(try Self.model(name), leadsBack: back) }
        XCTAssertEqual(try big("first").title, "Log set 1")
        XCTAssertTrue(try big("first").strong)
        XCTAssertEqual(try big("answered").title, "Skip rest")
        XCTAssertFalse(try big("answered").strong)
        XCTAssertEqual(try big("answered", back: true).title, "Back to your rest")
        XCTAssertEqual(try big("skipped", back: true).title, "Next: Overhead Press")
        XCTAssertEqual(try big("done", back: true).title, "Back")
        XCTAssertFalse(try big("done", back: true).strong)
        XCTAssertNotEqual(try big("skipped").what, try big("watch").what)
        XCTAssertNotEqual(try big("first").what, try big("easy", back: true).what)
        XCTAssertEqual(try big("first").what, try big("easy").what, "the same set, whatever else changed")
    }

    /// Larger words are as large as the owner has them wherever a resting workout still has room for all it holds.
    func testLargerWordsOnALowGlass() {
        let t = RoomTheme.defaults(.heavyweight, textSize: .xxLarge)
        for (phone, size) in [(Phone.pro, .xxLarge), (.max, .xxLarge), (.mini, .xxLarge), (.button, .xLarge), (.zoomed, .xLarge), (.least, .large)] as [(Phone, TextSize)] {
            XCTAssertEqual(t.fitting(phone.size.height - phone.top).textSize, size, phone.name)
        }
        XCTAssertEqual(RoomTheme.defaults(.lime, textSize: .xLarge).fitting(812).textSize, .xLarge, "never larger than asked")
        XCTAssertEqual(RoomTheme.defaults(.lime, textSize: .large).fitting(300).textSize, .large)
    }

    /// How far it reaches up from the glass' edge is what the shell's toasts stand over.
    func testWhatItReaches() throws {
        XCTAssertEqual(try rig().reached, 34 + 60, accuracy: 1)
        XCTAssertEqual(try rig("first", .button).reached, 14 + 60, accuracy: 1)
        XCTAssertEqual(try rig("answered").reached, 34 + 60, accuracy: 1)
    }

    /// The two numbers have all the height that is left: under the sets there are their own margin and the strip over the button (52), no more.
    func testTheNumbersTakeWhatIsLeft() throws {
        for phone in [Phone.pro, .max] {
            let g = try rig("first", phone), sets = try XCTUnwrap(g.element("Set 4, 195 lb, 4 reps")).frame, big = try XCTUnwrap(g.element("Log set 1")).frame
            XCTAssertEqual(big.minY - sets.maxY, 60, accuracy: 2, phone.name)
        }
    }

    /// With everything over them the numbers keep the height a finger needs, and all of it scrolls.
    func testWhatIsTooHighScrolls() throws {
        var lifts = try XCTUnwrap(WorkoutFixtures.object("easy")["lifts"] as? [[String: Any]])
        lifts[0]["pair"] = ["with": "Cable Fly", "text": "Superset with Cable Fly", "half": "a"]
        for (phone, scrolls) in [(Phone.least, true), (.pro, false)] {
            let g = try rig("easy", phone, whole: false, changing: ["lifts": lifts])
            let s = try XCTUnwrap(g.views(UIScrollView.self).max { $0.bounds.height < $1.bounds.height })
            XCTAssertEqual(s.contentSize.height > s.bounds.height + 1, scrolls, "\(phone.name): \(s.contentSize) in \(s.bounds.size)")
        }
    }

    /// The clock of a rest of ten minutes and more has a digit more, and room for it from the start.
    func testALongRestsClockIsSmaller() throws {
        var rest = try XCTUnwrap(WorkoutFixtures.object("answered")["rest"] as? [String: Any])
        rest["total"] = 725
        rest["ends"] = (Date().timeIntervalSince1970 + 90) * 1000
        func high(_ g: Glass) throws -> CGFloat { try XCTUnwrap(g.elements.first { $0.label.hasSuffix(" left") }, "\(g.labels)").frame.height }
        XCTAssertGreaterThan(try high(rig("answered", left: 90)), try high(rig("answered", changing: ["rest": rest])) * 1.1)
    }

    // MARK: Sizes

    /// One line for as long as it can be read there, else two; never cut.
    func testNamesFit() {
        let words: [CGFloat] = [3, 4, 5]
        XCTAssertTrue(WorkoutName.fit(words, space: 0.2, size: 46, in: 600) == (46, 1))
        XCTAssertTrue(WorkoutName.fit(words, space: 0.2, size: 46, in: 372) == (30, 1))
        XCTAssertTrue(WorkoutName.fit(words, space: 0.2, size: 46, in: 300) == (41, 2), "\(WorkoutName.fit(words, space: 0.2, size: 46, in: 300))")
        XCTAssertTrue(WorkoutName.fit([2, 9], space: 0.2, size: 46, in: 200) == (22, 2), "a long word stays whole: \(WorkoutName.fit([2, 9], space: 0.2, size: 46, in: 200))")
        XCTAssertTrue(WorkoutName.fit([40], space: 0.2, size: 46, in: 200) == (18, 2))
    }

    /// The numbers take the height there is, between what can be pressed and what is no use any more.
    func testTheNumbersFit() {
        for (zone, paper, low) in [(420, true, false), (420, false, false), (300, true, false), (200, true, true), (134, true, true)] as [(CGFloat, Bool, Bool)] {
            let f = WorkoutNumbers.fit(zone, paper: paper, low: low), at = "\(zone) \(paper) \(low) \(f)"
            XCTAssertGreaterThanOrEqual(f.row, 56, at)
            XCTAssertLessThanOrEqual(2 * f.row + WorkoutNumbers.plates(low: low), max(zone, WorkoutNumbers.least(low: low)) + 0.5, at)
            XCTAssertLessThanOrEqual(f.size, paper ? 138 : 112, at)
            XCTAssertGreaterThanOrEqual(f.size, 40, at)
        }
        XCTAssertEqual(WorkoutNumbers.fit(420, paper: true, low: false).size, 138)
        XCTAssertGreaterThan(WorkoutNumbers.fit(300, paper: true, low: false).size, WorkoutNumbers.fit(260, paper: true, low: false).size)
    }

    /// The clock is as large as its place, in either direction, and gives way for a fourth digit.
    func testTheClockFits() {
        let wide = CGSize(width: 402, height: 400)
        XCTAssertEqual(WorkoutClockZone.size(wide, paper: true, low: false, long: false), 350 / 1.73, accuracy: 0.5)
        XCTAssertLessThan(WorkoutClockZone.size(wide, paper: true, low: false, long: true), WorkoutClockZone.size(wide, paper: true, low: false, long: false))
        for paper in [true, false] {
            for (w, h, low) in [(402, 400, false), (402, 180, false), (320, 200, false), (375, 110, true), (320, 80, true)] as [(CGFloat, CGFloat, Bool)] {
                for long in [true, false] {
                    let size = WorkoutClockZone.size(CGSize(width: w, height: h), paper: paper, low: low, long: long), at = "\(paper) \(w) \(h) \(low) \(long): \(size)"
                    XCTAssertGreaterThanOrEqual(size, 48, at)
                    guard size > 48 else { continue }
                    XCTAssertLessThanOrEqual(size * WorkoutDigits.wide(long ? "88:88" : "8:88", paper: paper), w - (low ? 140 : 52) + 0.5, at)
                    XCTAssertLessThanOrEqual(size * (paper ? 0.9 : 0.76), h - (low ? 0 : 44), at)
                }
            }
        }
    }

    /// A stroke is as long as its sets are many, and all of them with their gaps are as wide as the place.
    func testTheStrokes() {
        let w = WorkoutWay.widths([4, 3, 3, 0], in: 362)
        XCTAssertEqual(w.reduce(0, +) + 3 * WorkoutWay.gap, 362, accuracy: 0.01)
        XCTAssertEqual(w[0] / w[1], 4.0 / 3, accuracy: 0.01)
        XCTAssertEqual(w[3], w[1] / 3, accuracy: 0.01, "one without a set is there too")
        XCTAssertEqual(WorkoutWay.widths([], in: 362), [])
    }

    func testARecordsLines() {
        func parts(_ title: String, _ text: String) -> [String] {
            let p = WorkoutRecordPlate.parts(.init(title: title, text: text))
            return [p.head] + p.lines
        }
        XCTAssertEqual(parts("Record", "195 lb × 4. Your best was 190 lb."), ["Record", "195 lb × 4.", "Your best was 190 lb."])
        XCTAssertEqual(parts("Record", "102.5 kg × 4. Your best was 100 kg."), ["Record", "102.5 kg × 4.", "Your best was 100 kg."])
        XCTAssertEqual(parts("Record", "Never with a load before."), ["Record", "Never with a load before."])
        XCTAssertEqual(parts("Record, Press, Seated", "95 lb × 6. Your best was 90 lb."), ["Record", "Press, Seated", "95 lb × 6. Your best was 90 lb."])
    }

    /// A long name is on the plate to its last letter: with another one at its end the picture is another.
    func testARecordsNameIsWhole() throws {
        func plate(_ name: String, _ phone: Phone, _ size: DynamicTypeSize) throws -> [Int] {
            let text = "102.5 lb × 12. Your best was 100 lb."
            let g = try rig("done", phone, size: size, changing: ["record": ["title": "Record, " + name, "text": text]])
            let place = try XCTUnwrap(g.element("Record, \(name), \(text)")).frame, p = Pixels(shot: g.shot())
            var out: [Int] = []
            for y in stride(from: place.minY, to: place.maxY, by: 0.5) { for x in stride(from: place.minX, to: place.maxX, by: 0.5) { out.append(p.at(x, y).reduce(0, +)) } }
            return out
        }
        for (phone, size) in [(Phone.pro, .large), (.mini, .xLarge), (.least, .xxLarge)] as [(Phone, DynamicTypeSize)] {
            for name in ["Triceps Pushdow", "Single-Arm Dumbbell Romanian Deadlif"] {
                let a = try plate(name + "n", phone, size), b = try plate(name + "u", phone, size)
                XCTAssertEqual(a.count, b.count)
                XCTAssertGreaterThan(zip(a, b).count { abs($0 - $1) > 150 }, 6, "\(phone.name): \(name)")
            }
        }
    }

    /// On every glass and in every state nothing leaves it, whatever is pressed is large enough for a finger, and no two of
    /// those lie on each other.
    func testEverythingFitsAndCanBePressed() throws {
        func look(_ name: String, _ phone: Phone, _ size: DynamicTypeSize, lime: Bool = false, _ before: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws {
            // the last face's list is longer than a glass, and scrolls
            let g = try rig(name, phone, lime: lime, size: size, whole: name != "done", before: before), at = "\(name) \(phone.name) \(size)\(lime ? " lime" : "")"
            var pressed: [(String, CGRect)] = []
            for el in g.elements where !(el.object is UIView) {
                XCTAssertGreaterThanOrEqual(el.frame.minX, -0.5, "\(at): \(el.label) \(el.frame)")
                XCTAssertLessThanOrEqual(el.frame.maxX, phone.size.width + 0.5, "\(at): \(el.label) \(el.frame)")
                if el.traits.contains(.button) { pressed.append((el.label, el.frame)) }
            }
            for v in g.views(UIButton.self) as [UIView] + g.views(UITextField.self) as [UIView] { pressed.append((v.accessibilityLabel ?? "?", v.convert(v.bounds, to: nil))) }
            for (label, r) in pressed {
                XCTAssertGreaterThanOrEqual(min(r.width, r.height), 43.5, "\(at): \(label) \(r)")
                XCTAssertGreaterThanOrEqual(r.minY, phone.top - 0.5, "\(at): \(label) \(r)")
                XCTAssertLessThanOrEqual(r.maxY, phone.size.height - phone.bottom + 0.5, "\(at): \(label) \(r)")
            }
            for i in pressed.indices {
                for j in pressed.indices where j > i {
                    let both = pressed[i].1.intersection(pressed[j].1)
                    if !both.isNull { XCTAssertLessThanOrEqual(min(both.width, both.height), 4, "\(at): \(pressed[i]) on \(pressed[j])") }
                }
            }
            g.close()
        }
        for name in try WorkoutFixtures.names() where !name.hasPrefix("end") && name != "lime" {
            try look(name, .pro, .large)
            try look(name, .least, .large)
            try look(name, .zoomed, .xxLarge)
        }
        for name in ["first", "answered", "pair-a", "next-lift", "record", "skipped"] {
            try look(name, .button, .large, lime: true)
            try look(name, .mini, .xLarge, lime: true)
            try look(name, .max, .large)
        }
        for name in ["first", "answered", "easy", "kg", "pair-a", "record"] { try look(name, .least, .xxLarge) }
        try look("next-lift", .least, .xxLarge) { $0.store.press(.pick("Bench Press")) }
        try look("skipped", .least, .xxLarge) { $0.store.press(.pick("Incline Dumbbell Press")) }
    }

    /// Words and signs against what they stand on, dry and in the water, in either room.
    func testItCanBeRead() throws {
        for lime in [false, true] {
            let m = try Self.model("first", lime: lime), dry = RoomTheme(tokens: m.tokens, paper: m.paper, textSize: .large)
            for (wet, t) in [(false, dry), (true, dry.water)] {
                let p = WorkoutPaint(dry, wet: wet), bg = t.color(.bg)
                for (name, ink, ground, least) in [("words", t.color(.text), bg, 4.5), ("quiet words", t.color(.muted), bg, 4.5), ("small words", t.color(.lite), bg, 4.5), ("the clock", t.color(.accent), bg, 3),
                                                   ("on a quiet button", t.color(.text), p.button, 4.5), ("a set that is done", t.color(.lite), p.field, 4.5), ("a record", t.color(.lite), p.record, 4.5),
                                                   ("chosen", t.color(.onAccent), t.color(.accent), 4.5), ("the big button", dry.color(.onAccent), dry.color(.accent), 4.5),
                                                   ("the plate", ProgressPaint(dry).tagInk, dry.color(.earned), 4.5)] as [(String, Color, Color, CGFloat)] {
                    XCTAssertGreaterThanOrEqual(LogFormViewTests.contrast(ink, on: ground, bg), least, "\(lime ? "lime" : "heavyweight")\(wet ? " wet" : "") \(name)")
                }
            }
        }
    }

    // MARK: Pictures

    /// Every state on every glass, to be looked at beside the drawing (only with FPUI_SHOTS).
    func testPictures() throws {
        guard LogViewTests.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        let few = ["first", "answered", "pair-a", "next-lift", "record", "odd-held", "skipped"]
        for lime in [false, true] {
            func shoot(_ name: String, _ phone: Phone, _ size: DynamicTypeSize = .large, tag: String = "", left: TimeInterval = 108.5, _ before: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws {
                let g = try rig(name, phone, left: left, lime: lime, size: size, whole: false, before: before)
                try LogViewTests.save(g.picture(), "\(lime ? "lime" : "hw")-\(name)\(tag)-\(phone.name)\(size == .large ? "" : "xl")")
                g.close()
            }
            for name in try WorkoutFixtures.names() where !name.hasPrefix("end") && name != "lime" { try shoot(name, .pro) }
            for name in few { for phone in [Phone.button, .zoomed] { try shoot(name, phone) } }
            for name in few { try shoot(name, .pro, .xxLarge) }
            try shoot("next-lift", .pro, tag: "-looked") { $0.store.press(.pick("Bench Press")) }
            try shoot("skipped", .pro, tag: "-looked") { $0.store.press(.pick("Incline Dumbbell Press")) }
        }
    }

    /// What VoiceOver meets in every state, to be read (only with FPUI_SHOTS).
    func testReadings() throws {
        guard let dir = LogViewTests.shots else { throw XCTSkip("no FPUI_SHOTS") }
        var out = ""
        func read(_ name: String, tag: String = "", _ before: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws {
            let g = try rig(name, before: before)
            out += "\n== \(name)\(tag)\n"
            for el in g.elements { out += "\(el.label) | \(g.value(el.label) ?? "-") | \(el.traits.contains(.button) ? "button" : "")\(el.traits.contains(.selected) ? " selected" : "")\(el.traits.contains(.header) ? " header" : "")\(el.traits.contains(.updatesFrequently) ? " often" : "") | \(el.frame.integral)\n" }
            g.close()
        }
        for name in try WorkoutFixtures.names() where !name.hasPrefix("end") && name != "lime" { try read(name) }
        try read("next-lift", tag: " looked") { $0.store.press(.pick("Bench Press")) }
        try read("skipped", tag: " looked") { $0.store.press(.pick("Incline Dumbbell Press")) }
        try out.write(to: dir.appendingPathComponent("readings.txt"), atomically: true, encoding: .utf8)
    }
}
#endif
