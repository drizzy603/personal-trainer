#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// An exercise of the programme that is held and taken to another place (build 69): the rows as a finger's way through UIKit's
/// long press draws them, and what the page is asked in the end.
@MainActor
final class ProgrammeRowsTests: XCTestCase {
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

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    @MainActor
    private final class Presses { var all: [ProgrammeDesk.Press] = [] }

    private static let bench = "Bench Press, Main lift, 185 lb, 4 sets of 6, 225 lb by week 11", fly = "Superset, Cable Fly, 30 lb, 3 sets of 10", triceps = "Triceps Pushdown, 50 lb, 3 sets of 10"

    /// The rows of a day of this week, what is pressed on them, and the hold behind them. (SwiftUI installs its representable's
    /// recogniser only under a real touch, so a carrier of its own tells the hold here what a finger does.)
    private func rows(_ id: String = "Push", movable: Bool = true, lime: Bool = false, size: TextSize = .large, height: CGFloat = 460) throws -> (GlassRig, ProgrammeHold, Presses) {
        let plan = try ProgrammePlan(json: ProgrammeViewTests.json("plan")), day = try XCTUnwrap(plan.week(3)?.days.first { $0.id == id })
        let t = try ProgressViewTests.theme(lime, size), hold = ProgrammeHold(), presses = Presses()
        let r = GlassRig(VStack(spacing: 0) { ProgrammeRows(day: day, week: 3, movable: movable, hold: hold) { presses.all.append($0) }; Spacer(minLength: 0) }.padding(.top, 20)
            .background(t.color(.bg)).environment(\.roomTheme, t), CGSize(width: 402, height: height))
        r.host.safeAreaRegions = []
        r.settle()
        rigs.append(r)
        return (r, hold, presses)
    }

    private func top(_ r: GlassRig, _ label: String, file: StaticString = #filePath, line: UInt = #line) -> CGFloat {
        guard let e = r.element(label) else { XCTFail("no \(label) in \(r.labels)", file: file, line: line); return 0 }
        return e.frame.minY
    }

    /// It comes loose where the finger is, goes with it, the others make room, and it is let go.
    func testARowIsHeldAndTakenDown() throws {
        let (r, hold, presses) = try rows()
        let c = ProgrammeCarrier(hold), done: (Int, Int) -> Void = { presses.all.append(.place(from: $0, to: $1)) }
        XCTAssertEqual(hold.names.count, 3)
        let was = [Self.bench, Self.fly, Self.triceps].map { top(r, $0) }, high = r.element(Self.bench)!.frame.height, pair = 2 * high
        XCTAssertEqual(was[1] - was[0], high, accuracy: 1)

        c.changed(.began, finger: CGPoint(x: 200, y: 50), y: 30, window: r.window, done)
        r.settle()
        XCTAssertEqual(hold.drag?.from, 0)
        c.changed(.changed, finger: CGPoint(x: 210, y: 50 + pair / 2 - 4), y: 0, window: r.window, done)
        r.settle()
        XCTAssertEqual(top(r, Self.fly), was[1], accuracy: 1, "not yet past the pair's middle")
        c.changed(.changed, finger: CGPoint(x: 210, y: 50 + pair / 2 + 4), y: 0, window: r.window, done)
        r.settle()
        XCTAssertEqual(top(r, Self.fly), was[1] - high, accuracy: 1)
        XCTAssertEqual(top(r, Self.triceps), was[2] - high, accuracy: 1, "the pair goes as one")
        XCTAssertEqual(r.element(Self.bench)!.frame.midY, was[0] + high / 2 + pair / 2 + 4, accuracy: 2, "under the finger")
        r.press(Self.triceps)
        XCTAssertEqual(presses.all, [], "a finger that has a row presses none")

        c.changed(.ended, finger: CGPoint(x: 210, y: 50 + pair / 2 + 4), y: 0, window: r.window, done)
        r.settle()
        XCTAssertEqual(presses.all, [.place(from: 0, to: 1)])
        XCTAssertNil(hold.drag)
        r.press(Self.triceps)
        XCTAssertEqual(presses.all.last, .lift("3/Push/Triceps Pushdown"))
    }

    /// Let go where it was, or taken from the finger: nothing is asked, and it stands where it stood.
    func testARowThatStays() throws {
        for end in [UIGestureRecognizer.State.ended, .cancelled, .failed] {
            let (r, hold, presses) = try rows()
            let c = ProgrammeCarrier(hold), was = top(r, Self.bench), way: CGFloat = end == .ended ? 20 : 300
            for (state, y) in [(.began, 50), (.changed, 50 + way), (end, 50 + way)] as [(UIGestureRecognizer.State, CGFloat)] {
                c.changed(state, finger: CGPoint(x: 200, y: y), y: 30, window: r.window) { presses.all.append(.place(from: $0, to: $1)) }
            }
            r.settle()
            XCTAssertEqual(presses.all, [])
            XCTAssertNil(hold.drag)
            XCTAssertEqual(top(r, Self.bench), was, accuracy: 0.5)
        }
    }

    /// The finger that lets go of a row presses none, also where the row is home at once (Reduce Motion, as here): its own press
    /// comes in the same moment.
    func testLettingGoIsNoPress() throws {
        let (r, hold, presses) = try rows()
        let c = ProgrammeCarrier(hold)
        for state in [UIGestureRecognizer.State.began, .ended] {
            c.changed(state, finger: CGPoint(x: 200, y: 50), y: 30, window: r.window) { presses.all.append(.place(from: $0, to: $1)) }
        }
        XCTAssertNil(hold.drag)
        r.press(Self.bench)
        XCTAssertEqual(presses.all, [])
        r.settle()
        r.press(Self.bench)
        XCTAssertEqual(presses.all, [.lift("3/Push/Bench Press")])
    }

    /// What the finger had is gone under it (another week was pressed, the day has other rows now), or there was nothing to take
    /// where it rested: it is down still, and lifting it presses nothing either.
    func testAFingerThatLostItsRowPressesNone() throws {
        let (r, hold, presses) = try rows()
        let c = ProgrammeCarrier(hold)
        func finger(_ s: UIGestureRecognizer.State, _ y: CGFloat) { c.changed(s, finger: CGPoint(x: 200, y: 20 + y), y: y, window: r.window) { presses.all.append(.place(from: $0, to: $1)) } }
        for y in [30, 900] as [CGFloat] {
            finger(.began, y)
            XCTAssertEqual(hold.drag != nil, y == 30)
            hold.lost()
            r.settle()
            r.press(Self.triceps)
            XCTAssertEqual(presses.all, [], "\(y): it is down still")
            finger(.ended, y)
            r.press(Self.triceps)
            XCTAssertEqual(presses.all, [], "\(y): its own press comes in the same moment")
            r.settle()
            r.press(Self.triceps)
            XCTAssertEqual(presses.all.popLast(), .lift("3/Push/Triceps Pushdown"), "\(y)")
        }
        // the list it hung on was taken away with it, and nobody said that it has gone: the next one to come down tells
        finger(.began, 30)
        hold.lost()
        r.settle()
        XCTAssertTrue(GoingFinger().begins(c))
        r.press(Self.triceps)
        XCTAssertEqual(presses.all, [.lift("3/Push/Triceps Pushdown")])
    }

    /// Of a week that is over nothing comes loose, and beside the rows there is nothing to take.
    func testWhatDoesNotComeLoose() throws {
        let (r, hold, _) = try rows(movable: false)
        let c = ProgrammeCarrier(hold)
        XCTAssertFalse(c.gestureRecognizerShouldBegin(UILongPressGestureRecognizer()))
        let (r2, hold2, _) = try rows()
        let c2 = ProgrammeCarrier(hold2)
        XCTAssertTrue(c2.gestureRecognizerShouldBegin(UILongPressGestureRecognizer()))
        c2.changed(.began, finger: CGPoint(x: 200, y: 900), y: 900, window: r2.window) { _, _ in }
        XCTAssertNil(hold2.drag)
        c.changed(.began, finger: CGPoint(x: 200, y: 50), y: 30, window: r.window) { _, _ in }
        XCTAssertNil(hold.drag)
    }

    /// Without a finger: VoiceOver's own words for it, one place at a time.
    func testMovedByVoiceOver() throws {
        let (r, _, presses) = try rows()
        func actions(_ label: String) -> [UIAccessibilityCustomAction] { r.element(label)?.object.accessibilityCustomActions ?? [] }
        let last = "Overhead Press, 100 lb, 3 sets of 10, changed by you"
        XCTAssertEqual(actions(Self.bench).map(\.name), ["Move down"])
        XCTAssertEqual(Set(actions(Self.fly).map(\.name)), ["Move up", "Move down"])
        XCTAssertEqual(Set(actions(Self.triceps).map(\.name)), ["Move up", "Move down"])
        XCTAssertEqual(actions(last).map(\.name), ["Move up"])
        let up = try XCTUnwrap(actions(Self.triceps).first { $0.name == "Move up" })
        XCTAssertEqual(up.actionHandler?(up), true)
        XCTAssertEqual(presses.all, [.place(from: 1, to: 0)])
        XCTAssertEqual(try rows(movable: false).0.elements.flatMap { $0.object.accessibilityCustomActions ?? [] }.count, 0)
    }

    // MARK: The list goes along

    func testHowFastTheListGoes() {
        func speed(_ y: CGFloat) -> CGFloat { ProgrammeCarrier.speed(y, 100, 700) }
        XCTAssertEqual(speed(400), 0)
        XCTAssertEqual(speed(164), 0)
        XCTAssertEqual(speed(636), 0)
        XCTAssertEqual(speed(132), -280)
        XCTAssertEqual(speed(668), 280)
        XCTAssertEqual([speed(100), speed(20), speed(700), speed(860)], [-560, -560, 560, 560])
    }

    /// Near the end of what is seen the list goes on under a finger that rests, the row stays with the finger, and it stops at the last of it.
    func testTheListGoesAlong() throws {
        let (r, hold, _) = try rows()
        let c = ProgrammeCarrier(hold), list = UIScrollView(frame: CGRect(x: 0, y: 0, width: 402, height: 400))
        list.contentInsetAdjustmentBehavior = .never
        list.contentSize = CGSize(width: 402, height: 420)
        r.window.addSubview(list)
        // it is the list under the finger, on top of the rows here
        c.changed(.began, finger: CGPoint(x: 200, y: 50), y: 30, window: r.window) { _, _ in }
        c.changed(.changed, finger: CGPoint(x: 200, y: 200), y: 0, window: r.window) { _, _ in }
        c.scroll(list, 0.1)
        XCTAssertEqual(list.contentOffset.y, 0, "in the middle nothing goes")
        c.changed(.changed, finger: CGPoint(x: 200, y: 368), y: 0, window: r.window) { _, _ in }
        let was = try XCTUnwrap(hold.drag?.shift(0))
        c.scroll(list, 0.025)
        XCTAssertEqual(list.contentOffset.y, 7, accuracy: 0.5)
        XCTAssertEqual(hold.drag?.shift(0) ?? 0, min(was + 7, 4 * 74 - 74 + ProgrammeDrag.slack), accuracy: 0.6)
        for _ in 0..<8 { c.scroll(list, 0.025) }
        XCTAssertEqual(list.contentOffset.y, 20, "its end")
        c.changed(.changed, finger: CGPoint(x: 200, y: 10), y: 0, window: r.window) { _, _ in }
        for _ in 0..<8 { c.scroll(list, 0.025) }
        XCTAssertEqual(list.contentOffset.y, 0)
        c.changed(.cancelled, finger: .zero, y: 0, window: r.window) { _, _ in }
        list.removeFromSuperview()
    }

    /// The day goes from the glass with a row in the finger: the hold ends with it, or the list would go on by itself.
    func testTheRowsGoWithOneInTheFinger() throws {
        let (r, hold, presses) = try rows()
        let c = ProgrammeCarrier(hold)
        c.changed(.began, finger: CGPoint(x: 200, y: 50), y: 30, window: r.window) { presses.all.append(.place(from: $0, to: $1)) }
        XCTAssertNotNil(hold.drag)
        r.host.rootView = AnyView(Color.clear)
        r.settle()
        XCTAssertNil(hold.drag)
        XCTAssertEqual(presses.all, [])
    }

    // MARK: Pictures

    func testPicturesOfARowThatIsHeld() throws {
        guard let to = ProcessInfo.processInfo.environment["FPUI_SHOTS"], !to.isEmpty else { throw XCTSkip("no FPUI_SHOTS") }
        for (name, lime, size) in [("held-paper", false, TextSize.large), ("held-lime", true, .large), ("held-paper-xl", false, .xLarge)] {
            let (r, hold, _) = try rows(lime: lime, size: size), c = ProgrammeCarrier(hold)
            c.changed(.began, finger: CGPoint(x: 200, y: 50), y: 30, window: r.window) { _, _ in }
            c.changed(.changed, finger: CGPoint(x: 200, y: 142), y: 0, window: r.window) { _, _ in }
            r.settle()
            try XCTUnwrap(r.picture().pngData()).write(to: URL(fileURLWithPath: to, isDirectory: true).appendingPathComponent("rows-\(name).png"))
        }
    }
}
#endif
