#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// A page of the programme on its tab's stack (build 69), on its own store and a page of the test's.
@MainActor
final class ProgrammeScreenTests: XCTestCase {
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

    private var rigs: [GlassRig] = []
    /// The store's own clock: every press here comes long after the one before.
    private var now: TimeInterval = 0

    private func press(_ r: GlassRig, _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        now += 5
        r.press(label, file: file, line: line)
    }

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    /// The screen, its store, and what the store asked of the page.
    @MainActor
    private final class Asked {
        var all: [(intent: Intent, done: (PageLink.Outcome, IntentReply?) -> Void)] = []
        /// The last act's own number.
        var nonce: String { if case .programmeAct(_, _, _, let n)? = all.last?.intent { return n } else { return "" } }
    }

    private func screen(_ key: String, lime: Bool = false, size: DynamicTypeSize = .large, width: CGFloat = 402, height: CGFloat = 1200) throws -> (ProgrammeStore, Asked, GlassRig) {
        let store = try XCTUnwrap(ProgrammeStore(key: key, logs: 1)), asked = Asked()
        store.hooks.ask = { asked.all.append(($0, $1)) }
        store.clock = { [unowned self] in now }
        store.shown()
        let r = GlassRig(ProgrammeScreen(store: store, look: { nil }, room: lime ? .lime : .heavyweight, paper: !lime, unscrolled: true).environment(\.dynamicTypeSize, size), CGSize(width: width, height: height))
        r.host.safeAreaRegions = []
        r.settle()
        rigs.append(r)
        return (store, asked, r)
    }

    private static let log = "pg:log:1791280800000:2026-10-06"

    func testAFiledWorkoutsPage() throws {
        let (store, asked, r) = try screen(Self.log)
        XCTAssertEqual(r.labels, [], "it is on its way")
        asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true, "log": try ProgrammeViewTests.json("log")])))), nil)
        r.settle()
        XCTAssertEqual(r.labels.first, "Tuesday, October 6, 7 sets, 4,345 lb lifted")
        r.press("Set 3, 185 lb, 5 reps, to the limit")
        XCTAssertEqual(store.desk.set?.name, "Bench Press")
    }

    /// A page whose first read came to nothing says so, and can be asked for again; nothing else stands there.
    func testAPageThatCouldNotBeRead() throws {
        for key in [Self.log, "pg:plan"] {
            let (_, asked, r) = try screen(key), was = asked.all.count
            asked.all.last?.done(.answered(.failed(.timeout)), nil)
            r.settle()
            XCTAssertEqual(r.labels, [key == Self.log ? "This workout could not be read." : "Your programme could not be read.", "Try again"])
            r.press("Try again")
            XCTAssertEqual(asked.all.count, was + 1)
        }
    }

    // MARK: The programme

    private func plan(_ file: String = "plan", key: String = "pg:plan", lime: Bool = false, size: DynamicTypeSize = .large, width: CGFloat = 402, height: CGFloat = 1200, change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> (ProgrammeStore, Asked, GlassRig) {
        let (store, asked, r) = try screen(key, lime: lime, size: size, width: width, height: height)
        var p = try XCTUnwrap(ProgrammeViewTests.json(file).object)
        change(&p)
        asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true, "plan": .object(p)])))), nil)
        r.settle()
        return (store, asked, r)
    }

    private static let push = ["Bench Press, Main lift, 185 lb, 4 sets of 6, 225 lb by week 11", "Superset, Cable Fly, 30 lb, 3 sets of 10", "Triceps Pushdown, 50 lb, 3 sets of 10", "Overhead Press, 100 lb, 3 sets of 10, changed by you"]

    /// This week, with the day of today in front: from the weeks down to what floats over the tab bar.
    func testTheProgramme() throws {
        let (store, asked, r) = try plan()
        XCTAssertEqual(r.labels, ["Week", "Push", "Today", "Monday and Thursday", "Push, today", "Pull", "Arms", "Leave two in the tank on every set."] + Self.push
            + ["You changed the order.", "Put it back", "Back to the coach\u{2019}s Push", "Last workout, Tuesday, October 6, 7 sets", "Your next 12 weeks, Round 2 starts Mon, Dec 14", "Add an exercise"])
        XCTAssertEqual(r.element("Week")?.value, "Week 3 of 12, this week, base block")
        XCTAssertEqual(r.element("Push, today")?.traits.contains(.selected), true)

        press(r, Self.push[1])
        XCTAssertEqual(store.desk.lift?.key, "3/Push/Cable Fly")
        store.press(.close)
        press(r, "Add an exercise")
        XCTAssertEqual(store.desk.list?.key, "add:3/Push")
        store.press(.dragged)
        press(r, "Put it back")
        XCTAssertEqual(asked.all.last?.intent, .programmeAct(id: "order:3/Push", value: nil, fields: nil, nonce: asked.nonce))
        asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true])))), nil)
        press(r, "Your next 12 weeks, Round 2 starts Mon, Dec 14")
        XCTAssertEqual(asked.all.last?.intent, .programmeOpen(id: "nextround"))
        var over: [String] = []
        store.hooks.push = { over.append($0) }
        press(r, "Last workout, Tuesday, October 6, 7 sets")
        XCTAssertEqual(over, [Self.log])
    }

    /// What can be pressed looks like it: the way back to the coach's day as well as the one back to its order.
    func testTheWordsThatCanBePressed() throws {
        for lime in [false, true] {
            let (_, _, r) = try plan(lime: lime), ink = try ProgressViewTests.theme(lime).rgba(.accent), shot = r.shot()
            let accent = Int((ink.red * 255).rounded()) << 16 | Int((ink.green * 255).rounded()) << 8 | Int((ink.blue * 255).rounded())
            for word in ["Put it back", "Back to the coach\u{2019}s Push"] {
                XCTAssertTrue(shot.colours(try XCTUnwrap(r.element(word)).frame).contains(accent), "\(word), lime \(lime)")
            }
        }
    }

    private static let noDays = "This programme has no lifting days. Give it one in Settings, under Weekly schedule."
    private static func notBegun(_ p: inout [String: JSONValue]) {
        p["here"] = "Starts Monday"
        p["now"] = 1
        p["today"] = nil
    }
    private static func runsAlone(_ p: inout [String: JSONValue]) {
        p["none"] = .string(noDays)
        p["weeks"] = .array((p["weeks"]?.array ?? []).map { .object(($0.object ?? [:]).merging(["days": .array([])]) { $1 }) })
    }

    /// A programme made on a Thursday, that Thursday: none of its days is today's. And one of runs alone says so.
    func testOneThatHasNotBegunAndOneWithNothingToLift() throws {
        let (_, _, r) = try plan(change: Self.notBegun)
        XCTAssertEqual(r.element("Week")?.value, "Week 1 of 12, starts Monday, base block")
        XCTAssertFalse(r.labels.contains("Today"))
        let (_, asked, bare) = try plan(change: Self.runsAlone)
        XCTAssertEqual(bare.labels, [Self.noDays, "Your next 12 weeks, Round 2 starts Mon, Dec 14"])
        press(bare, "Your next 12 weeks, Round 2 starts Mon, Dec 14")
        XCTAssertEqual(asked.all.last?.intent, .programmeOpen(id: "nextround"))
    }

    /// One that is taken to another place stands there before the page has answered; a move that failed takes it back.
    func testAnExerciseTakenToAnotherPlace() throws {
        let (store, asked, r) = try plan()
        func order() -> [String] { r.elements.filter { e in Self.push.contains { $0 == e.label } }.sorted { $0.frame.minY < $1.frame.minY }.map { String($0.label.prefix(11)) } }
        XCTAssertEqual(order(), ["Bench Press", "Superset, C", "Triceps Pus", "Overhead Pr"])
        let down = try XCTUnwrap(r.element(Self.push[0])?.object.accessibilityCustomActions?.first { $0.name == "Move down" })
        now += 5
        _ = down.actionHandler?(down)
        r.settle()
        XCTAssertEqual(asked.all.last?.intent, .programmeAct(id: "place:3/Push/Bench Press", value: "1", fields: nil, nonce: asked.nonce))
        XCTAssertEqual(order(), ["Superset, C", "Triceps Pus", "Bench Press", "Overhead Pr"])
        let left = r.elements.flatMap { e in (e.object.accessibilityCustomActions ?? []).map { "\(e.label): \($0.name)" } }
        XCTAssertEqual(left, [], "one after the other")
        asked.all.last?.done(.answered(.failed(.timeout)), nil)
        r.settle()
        XCTAssertEqual(order(), ["Bench Press", "Superset, C", "Triceps Pus", "Overhead Pr"])
        XCTAssertTrue(store.desk.movable)
    }

    /// Another day: its own page, and nothing that is said of today alone.
    func testAnotherDay() throws {
        let (store, _, r) = try plan()
        press(r, "Pull")
        XCTAssertEqual(store.desk.shownDay?.id, "Pull")
        XCTAssertEqual(r.labels.prefix(7), ["Week", "Pull", "Tuesday", "Push, today", "Pull", "Arms", "Leave two in the tank on every set."])
        XCTAssertTrue(r.labels.contains("Face Pull, 40 lb, 3 sets of 12, added by you"), "\(r.labels)")
        XCTAssertTrue(r.labels.contains("Pull Up, Main lift, Body weight, 3 sets of 8, changed by you"))
        XCTAssertFalse(r.labels.contains { $0.hasPrefix("Last workout") })
    }

    /// Another week, by VoiceOver's own finger and by one on the bars; a week gone by is read and not added to.
    func testAnotherWeek() throws {
        let (store, _, r) = try plan()
        r.element("Week")?.object.accessibilityIncrement()
        r.settle()
        XCTAssertEqual(store.desk.week, 4)
        XCTAssertEqual(r.element("Week")?.value, "Week 4 of 12, a lighter week")
        XCTAssertFalse(r.labels.contains("Today"), "it is a day of this week")
        XCTAssertTrue(r.labels.contains("Push"), "and no segment of another week says today")
        let finger = try XCTUnwrap(finger(r.host.view))
        finger.parent.at(17 + 368.0 / 12 * 8.5)
        r.settle()
        XCTAssertEqual(store.desk.week, 9)
        XCTAssertTrue(r.labels.contains("Bench Press, Main lift, 215 lb, 4 sets of 4, 185 lb now"), "\(r.labels)")
        XCTAssertGreaterThan(store.over, 48, "the button stands over the tab bar")
        finger.parent.at(20)
        r.settle()
        XCTAssertEqual(r.element("Week")?.value, "Week 1 of 12, over, base block")
        XCTAssertFalse(r.labels.contains("Add an exercise"))
        XCTAssertEqual(store.over, 0)
        r.element("Week")?.object.accessibilityDecrement()
        XCTAssertEqual(store.desk.week, 1, "there is none before it")
    }

    private func finger(_ v: UIView) -> ProgressFinger.Coordinator? {
        for g in v.gestureRecognizers ?? [] { if let c = g.delegate as? ProgressFinger.Coordinator { return c } }
        return v.subviews.lazy.compactMap(finger).first
    }

    /// A day with nothing on it offers what it could start with, all of it on, and the button puts it there.
    func testAnEmptyDaysPage() throws {
        let (_, asked, r) = try plan(key: "pg:plan:3/Arms")
        XCTAssertEqual(r.labels.prefix(5), ["Week", "Arms", "Saturday", "Push, today", "Pull"])
        XCTAssertEqual(r.labels.suffix(3), ["Ask the Coach to build it", "Your next 12 weeks, Round 2 starts Mon, Dec 14", "Put these 5 on Arms"])
        XCTAssertFalse(r.labels.contains("Add an exercise"))
        for name in ["Close Grip Bench Press, Your load, 3 sets of 6", "Barbell Curl, Your load, 3 sets of 10"] { press(r, name) }
        press(r, "Put these 3 on Arms")
        XCTAssertEqual(asked.all.last?.intent, .programmeAct(id: "build:3/Arms", value: "[\"Skull Crushers\",\"Hammer Curl\",\"Cable Crunch\"]", fields: nil, nonce: asked.nonce))
    }

    /// In a week that is over it had nothing, and that is all there is to say; one day alone, and one week alone, need no control.
    func testWhereThereIsLittle() throws {
        XCTAssertEqual(try plan(key: "pg:plan:2/Arms").2.labels, ["Week", "Arms", "Saturday", "Push", "Pull", "Arms", "Nothing on Arms in week 2.", "Your next 12 weeks, Round 2 starts Mon, Dec 14"])
        let (_, _, r) = try plan {
            guard case .array(let weeks)? = $0["weeks"], var w = weeks[2].object, case .array(let days)? = w["days"] else { return XCTFail("a week") }
            w["days"] = .array([days[0]])
            $0["weeks"] = .array([.object(w)])
        }
        XCTAssertEqual(r.labels.prefix(5), ["Push", "Today", "Monday and Thursday", "Leave two in the tank on every set.", Self.push[0]])
    }

    /// Every word stands inside the screen and every control is large enough for a finger, on the narrowest iPhone and with large text.
    func testThePlanFits() throws {
        for (width, size) in [(402, DynamicTypeSize.large), (375, .large), (320, .large), (320, .xxxLarge)] as [(CGFloat, DynamicTypeSize)] {
            for key in ["pg:plan", "pg:plan:4/Pull", "pg:plan:3/Arms"] {
                let (_, _, r) = try plan(key: key, size: size, width: width, height: 1700)
                for e in r.elements where !e.label.isEmpty {
                    XCTAssertGreaterThanOrEqual(e.frame.minX, -0.5, "\(e.label) \(width) \(size)")
                    XCTAssertLessThanOrEqual(e.frame.maxX, width + 0.5, "\(e.label) \(width) \(size)")
                    if e.traits.contains(.button) { XCTAssertGreaterThanOrEqual(e.frame.height, 43.5, "\(e.label) \(width) \(size)") }
                }
            }
        }
    }

    // MARK: To the side

    /// A drag to the side is the day's where there is a day that way; else, and from the screen's edge, it is the way back's.
    func testADragToTheSide() throws {
        let going = GoingFinger(), swipe = ProgressMonthSwipe(may: { $0 > 0 }, edge: 24)
        XCTAssertTrue(going.begins(swipe, by: -14, 1))
        XCTAssertFalse(going.begins(swipe, by: 14, 1), "there is no day before it")
        XCTAssertFalse(going.begins(swipe, by: -10, 9), "up the page")
        XCTAssertFalse(going.begins(swipe, at: CGPoint(x: 23, y: 400), by: -14), "the edge is the way back's")
        XCTAssertTrue(going.begins(swipe, at: CGPoint(x: 24, y: 400), by: -14))

        // iOS 26 takes a drag to the right anywhere as the way back: not before the day has had its say
        guard #available(iOS 26.0, *) else { return }
        let page = UIViewController(), nav = UINavigationController(rootViewController: UIViewController()), window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        nav.pushViewController(page, animated: false)
        window.rootViewController = nav
        window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        window.layoutIfNeeded()
        page.view.addGestureRecognizer(going)
        let back = try XCTUnwrap(nav.interactiveContentPopGestureRecognizer)
        XCTAssertTrue(swipe.gestureRecognizer(going, shouldBeRequiredToFailBy: back))
        XCTAssertFalse(swipe.gestureRecognizer(going, shouldBeRequiredToFailBy: UIPanGestureRecognizer()))
    }

    /// A row is a button as wide as the screen, and SwiftUI's own way for a gesture waits until the button under the finger gives
    /// it up, which that one never does to a finger that rests or goes to the side (seen under a real finger, 29 Dec): both of
    /// a finger's ways with a day hang on the list itself.
    func testWhatAFingerDoesHangsOnTheList() throws {
        let store = try XCTUnwrap(ProgrammeStore(key: "pg:plan", logs: 1)), asked = Asked()
        store.hooks.ask = { asked.all.append(($0, $1)) }
        store.clock = { [unowned self] in now }
        store.shown()
        let r = GlassRig(ProgrammeScreen(store: store, look: { nil }, room: .heavyweight, paper: true), CGSize(width: 402, height: 874))
        rigs.append(r)
        asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true, "plan": try ProgrammeViewTests.json("plan")])))), nil)
        r.settle()
        let list = try XCTUnwrap(r.views(UIScrollView.self).max { $0.bounds.height < $1.bounds.height })
        func holds() -> [TimeInterval] { (list.gestureRecognizers ?? []).filter { $0.delegate is ProgrammeCarrier }.compactMap { ($0 as? ProgrammeLongPress.Finger)?.minimumPressDuration } }
        func sides() -> Int { (list.gestureRecognizers ?? []).filter { $0 is UIPanGestureRecognizer && $0.delegate is ProgressMonthSwipe }.count }
        // the day that goes stays until the new one has come up, a quarter of a second
        func to(_ day: String) { now += 5; store.press(.day(day)); r.settle(20) }
        XCTAssertEqual(holds(), [ProgrammeCarrier.wait])
        // it knows where the rows are, and what comes of it is asked
        let carrier = try XCTUnwrap((list.gestureRecognizers ?? []).compactMap { $0.delegate as? ProgrammeCarrier }.first), rows = try XCTUnwrap(carrier.rows)
        XCTAssertEqual(rows.bounds.width, 402)
        XCTAssertEqual(rows.bounds.height, 4 * 74, accuracy: 30, "Push has four")
        now += 5
        carrier.done(0, 1)
        guard case .programmeAct(let id, let value, _, _)? = asked.all.last?.intent else { return XCTFail("\(String(describing: asked.all.last?.intent))") }
        XCTAssertEqual([id, value], ["place:3/Push/Bench Press", "1"])
        asked.all.last?.done(.answered(.refused("failed")), nil)
        r.settle()
        XCTAssertEqual(sides(), 1)
        // to the left the finger is taken at the last day too, where nothing comes: it began on a row, and pressed that one else
        func ways() -> [Bool] {
            let s = (list.gestureRecognizers ?? []).compactMap { $0.delegate as? ProgressMonthSwipe }.first
            return s.map { s in [-14, 14].map { GoingFinger().begins(s, at: CGPoint(x: 200, y: 500), by: $0) } } ?? []
        }
        XCTAssertEqual(ways(), [true, false], "Push: to the right it is the way back")
        // another day has rows of its own, and one hold, not two; one with nothing on it has none
        to("Pull")
        XCTAssertEqual([holds().count, sides()], [1, 1])
        XCTAssertEqual(ways(), [true, true])
        to("Arms")
        XCTAssertEqual([holds().count, sides()], [0, 1])
        XCTAssertEqual(ways(), [true, true])
        to("Push")
        XCTAssertEqual([holds().count, sides()], [1, 1])
    }

    /// What hangs on the list takes the fingers that come down on its own part of it, wherever they go from there.
    func testAFingerBesideTheDay() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874)), part = UIView(frame: CGRect(x: 0, y: 200, width: 402, height: 300))
        window.addSubview(part)
        let finger = GoingFinger(), swipe = ProgressMonthSwipe(), hold = ProgrammeHold(), carrier = ProgrammeCarrier(hold)
        hold.names = ["Bench Press", "Overhead Press"]
        (swipe.over, carrier.rows) = (part, part)
        for (y, on) in [(199, false), (201, true), (499, true), (501, false)] as [(CGFloat, Bool)] {
            XCTAssertEqual(finger.begins(swipe, at: CGPoint(x: 200, y: y), by: -60, y == 201 ? -20 : 20), on, "\(y)")
            XCTAssertEqual(finger.begins(carrier, at: CGPoint(x: 200, y: y)), on, "\(y)")
        }
    }

    /// Two fingers at once: the way is the first one's, not the way from the one to the other.
    func testAFingerBesideTheFirst() {
        let first = GoingFinger(), swipe = ProgressMonthSwipe()
        XCTAssertFalse(first.begins(swipe, at: CGPoint(x: 200, y: 400)))
        XCTAssertEqual(first.besideIt(swipe, at: CGPoint(x: 330, y: 400)), [false, false])
        first.lifts()
        XCTAssertTrue(GoingFinger().begins(swipe, at: CGPoint(x: 330, y: 400), by: -60), "it has gone: the next one counts")
    }

    /// SwiftUI's own press begins with the touch, and what has begun stops every other gesture that has not: but not this one.
    /// A finger that has set out, down the list or to the side, does.
    func testThePressUnderTheFingerDoesNotStopTheHold() {
        let hold = ProgrammeLongPress.Finger()
        XCTAssertFalse(hold.canBePrevented(by: UITapGestureRecognizer()))
        XCTAssertTrue(hold.canBePrevented(by: UIPanGestureRecognizer()))
    }

    // MARK: The bar

    private func bar(_ key: String, width: CGFloat = 402, _ file: String = "plan") throws -> (ProgrammeStore, TabScreenController<ProgrammeScreen>, TabTitleBox) {
        let store = try XCTUnwrap(ProgrammeStore(key: key, logs: 1)), asked = Asked()
        store.hooks.ask = { asked.all.append(($0, $1)) }
        let page = TabScreenController(store, look: { nil }, room: .heavyweight, paper: true)
        page.view.frame = CGRect(x: 0, y: 0, width: width, height: 874)
        store.hooks.titled = { page.titled() }
        let box = try XCTUnwrap(page.navigationItem.titleView as? TabTitleBox)
        XCTAssertNil(box.under, "nothing is said before the first answer")
        store.shown()
        asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true, file.prefix(3) == "log" ? "log" : "plan": try ProgrammeViewTests.json(file)])))), nil)
        return (store, page, box)
    }

    /// The week on the glass, and under it what it is; away from this one, the way back.
    func testTheBarOverTheProgramme() throws {
        let (store, page, box) = try bar("pg:plan")
        XCTAssertEqual([page.titleLabel.text, box.under?.text, page.navigationItem.title], ["Week 3 of 12", "This week, base block", "Your programme"])
        XCTAssertEqual(box.under?.accessibilityTraits, .staticText)
        box.frame = CGRect(origin: .zero, size: box.sizeThatFits(.zero))
        box.layoutIfNeeded()
        XCTAssertFalse(box.point(inside: CGPoint(x: -10, y: 5), with: nil))
        store.press(.week(9))
        XCTAssertEqual([page.titleLabel.text, box.under?.text, box.under?.accessibilityLabel], ["Week 9 of 12", "Strength block   Back to this week", "Strength block, Back to this week"])
        XCTAssertEqual(box.under?.accessibilityTraits, .button)
        // the two lines under each other, and a finger beside them still counts
        box.frame = CGRect(origin: .zero, size: box.sizeThatFits(.zero))
        box.layoutIfNeeded()
        let under = try XCTUnwrap(box.under)
        XCTAssertGreaterThanOrEqual(under.frame.minY, page.titleLabel.frame.maxY - 0.5)
        XCTAssertEqual(under.frame.maxY, box.bounds.maxY, accuracy: 0.5)
        XCTAssertTrue(box.point(inside: CGPoint(x: -10, y: -5), with: nil))
        XCTAssertTrue(under.accessibilityActivate())
        XCTAssertEqual(store.desk.week, 3)
        XCTAssertEqual(box.under?.text, "This week, base block")
    }

    /// Where the bar is narrow the block's name goes, the way back stays; VoiceOver still says it.
    func testTheBarOnANarrowIPhone() throws {
        let (store, _, box) = try bar("pg:plan:9/Push", width: 320)
        XCTAssertEqual([box.under?.text, box.under?.accessibilityLabel], ["Back to this week", "Strength block, Back to this week"])
        store.press(.week(3))
        XCTAssertEqual(box.under?.text, "This week, base block")
    }

    func testTheBarOverAFiledWorkout() throws {
        let (_, page, box) = try bar(Self.log, "log")
        XCTAssertEqual([page.titleLabel.text, page.navigationItem.title], ["Chest + Back", "Chest + Back"])
        XCTAssertNil(box.under)
    }

    // MARK: Pictures

    private nonisolated static var shots: URL? {
        ProcessInfo.processInfo.environment["FPUI_SHOTS"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func shoot(_ image: UIImage, _ name: String) throws {
        let dir = try XCTUnwrap(Self.shots)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try XCTUnwrap(image.pngData()).write(to: dir.appendingPathComponent(name + ".png"))
    }

    func testPicturesOfThePlan() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            let room = lime ? "lime" : "heavyweight"
            for (key, name) in [("pg:plan", "this-week"), ("pg:plan:11/Push", "later"), ("pg:plan:4/Pull", "lighter"), ("pg:plan:1/Push", "over"), ("pg:plan:3/Arms", "empty"), ("pg:plan:2/Arms", "none")] {
                try shoot(plan(key: key, lime: lime, height: 960).2.picture(), "\(room)-plan-\(name)")
            }
            try shoot(plan(lime: lime, size: .xxxLarge, width: 320, height: 1500).2.picture(), "\(room)-plan-320xl")
            try shoot(plan(lime: lime, width: 320, height: 1000).2.picture(), "\(room)-plan-320")
            try shoot(plan("plan-kg", lime: lime, height: 960).2.picture(), "\(room)-plan-kg")
            try shoot(plan(lime: lime, height: 960, change: Self.notBegun).2.picture(), "\(room)-plan-not-begun")
            try shoot(plan(lime: lime, height: 960, change: Self.runsAlone).2.picture(), "\(room)-plan-runs-alone")
        }
    }

    /// In a stack, under its bar, as the page stands on the glass: at rest, and with its rows gone under the weeks.
    func testPicturesOfThePlanInItsStack() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            let store = try XCTUnwrap(ProgrammeStore(key: "pg:plan", logs: 1)), asked = Asked()
            store.hooks.ask = { asked.all.append(($0, $1)) }
            let page = TabScreenController(store, look: { nil }, room: lime ? .lime : .heavyweight, paper: !lime), nav = UINavigationController(rootViewController: UIViewController())
            store.hooks.titled = { page.titled() }
            nav.overrideUserInterfaceStyle = lime ? .dark : .light
            nav.pushViewController(page, animated: false)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            window.rootViewController = nav
            window.makeKeyAndVisible()
            defer { window.isHidden = true; window.rootViewController = nil }
            store.shown()
            asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true, "plan": try ProgrammeViewTests.json("plan")])))), nil)
            func picture(_ name: String) throws {
                for _ in 0..<10 { window.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.04)) }
                let format = UIGraphicsImageRendererFormat()
                (format.scale, format.opaque) = (2, true)
                try shoot(UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { c in
                    if !window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) { window.layer.render(in: c.cgContext) }
                }, "\(lime ? "lime" : "heavyweight")-stack-\(name)")
            }
            try picture("rest")
            func scroll(_ v: UIView) -> UIScrollView? { (v as? UIScrollView) ?? v.subviews.lazy.compactMap(scroll).first }
            let list = try XCTUnwrap(scroll(page.view))
            // as far as it goes at the most: another week has fewer rows than this one
            var end: CGFloat { max(0, list.contentSize.height + list.adjustedContentInset.top + list.adjustedContentInset.bottom - list.bounds.height) }
            list.setContentOffset(CGPoint(x: 0, y: list.contentOffset.y + 150), animated: false)
            try picture("scrolled")
            store.press(.week(9))
            try picture("scrolled-week-9")
            XCTAssertEqual(list.contentOffset.y + list.adjustedContentInset.top, min(150, end), accuracy: 2, "another week stays where it stands")
            XCTAssertGreaterThan(end, 20)
            store.press(.day("Pull"))
            try picture("another-day")
            XCTAssertEqual(list.contentOffset.y + list.adjustedContentInset.top, 0, accuracy: 2, "another day is read from its top")
        }
    }
}
#endif
