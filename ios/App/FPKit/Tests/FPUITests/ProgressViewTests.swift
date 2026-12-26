#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The blocks of the native Progress (build 66) in a window: what VoiceOver meets, what a press tells, what is kept while
/// models come, the sizes a finger needs, and (with FPUI_SHOTS, which xcodebuild passes from TEST_RUNNER_FPUI_SHOTS) every
/// typed screen as a picture. The figures' places are FPCore's `ProgressPlotTests`.
@MainActor
final class ProgressViewTests: XCTestCase {
    // MARK: The accessibility runtime (as CoachHomeViewTests)

    private nonisolated static let axSwitches = [("_AXSSetAutomationEnabled", "_AXSAutomationEnabled"),
                                                 ("_AXSApplicationAccessibilitySetEnabled", "_AXSApplicationAccessibilityEnabled")]
    private nonisolated(unsafe) static var axWas: [(setter: String, value: Int32)] = []

    private nonisolated static func axSet(_ setter: String, _ value: Int32) {
        typealias Set = @convention(c) (Int32) -> Void
        guard let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW), let f = dlsym(lib, setter) else { return }
        unsafeBitCast(f, to: Set.self)(value)
    }

    /// SwiftUI answers with its elements only while an accessibility client is there. (LogViewTests as well.)
    nonisolated static func axOn() {
        typealias Get = @convention(c) () -> Int32
        guard let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW) else { return }
        axWas = axSwitches.compactMap { setter, getter in dlsym(lib, getter).map { (setter, unsafeBitCast($0, to: Get.self)()) } }
        for (setter, _) in axSwitches { axSet(setter, 1) }
    }

    nonisolated static func axOff() {
        for (setter, value) in axWas { axSet(setter, value) }
        axWas = []
    }

    nonisolated override class func setUp() {
        super.setUp()
        axOn()
    }

    nonisolated override class func tearDown() {
        axOff()
        super.tearDown()
    }

    override func setUp() async throws {
        try await super.setUp()
        FPFonts.register()
    }

    private var rigs: [Rig] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        try await super.tearDown()
    }

    // MARK: Fixtures

    nonisolated static func json(_ name: String) throws -> JSONValue {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/progress/typed/\(name).json")
        return try JSONText.parse(utf8: Data(contentsOf: file))
    }

    nonisolated static func blocks(_ name: String) throws -> [ProgressBlock] {
        let json = try json(name)
        return json["page"] == nil ? try ProgressModel(json: json).blocks : try ProgressPage(answer: json).blocks
    }

    /// Blocks typed in a test.
    nonisolated static func typed(_ text: String) throws -> [ProgressBlock] {
        try ProgressPage(json: JSONText.parse("{\"key\":\"k\",\"title\":\"T\",\"blocks\":[\(text)]}")).blocks
    }

    /// A room as the page describes it.
    static func theme(_ lime: Bool, _ size: TextSize = .large) throws -> RoomTheme {
        let m = try ProgressModel(json: json(lime ? "main-lime" : "main"))
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: size)
    }

    // MARK: A screen in a window

    @MainActor
    final class Stage: ObservableObject {
        @Published var blocks: [ProgressBlock]
        @Published var kept = ProgressKept()
        var told: [String] = []
        init(_ blocks: [ProgressBlock]) { self.blocks = blocks }

        var actions: ProgressActions {
            ProgressActions(press: { [unowned self] in told.append("press \($0)") },
                            goal: { [unowned self] in told.append("goal \($0) '\($1)'") },
                            move: { [unowned self] in told.append("move \($0) \($1.iso)") },
                            remove: { [unowned self] in told.append("remove \($0)") },
                            compare: { [unowned self] in told.append("compare \($0.iso) \($1.iso)") },
                            page: { [unowned self] in told.append("page \($0)") },
                            say: { [unowned self] in told.append("say \($0)") })
        }
    }

    struct Screen: View {
        @ObservedObject var stage: Stage
        let theme: RoomTheme
        var raised = false
        /// A main screen of the Log.
        var main = false
        var title: ProgressTitle?
        /// As high as its window, not as its blocks.
        var fills = true
        var body: some View {
            VStack(spacing: 0) {
                title
                ProgressBlocksView(blocks: stage.blocks, kept: $stage.kept, today: ProgressDay("2026-12-18"), actions: stage.actions)
                if fills { Spacer(minLength: 0) }
            }
            .padding(.vertical, 12)
            // as in a scroll view: a height given makes SwiftUI squeeze what would have room
            .fixedSize(horizontal: false, vertical: !fills)
            .background(theme.color(.bg))
            .overlay { ProgressAskView(kept: $stage.kept, actions: stage.actions) }
            .environment(\.roomTheme, theme)
            .environment(\.progressRaised, raised)
            .environment(\.logMain, main)
        }
    }

    @MainActor
    final class Rig {
        let stage: Stage
        let host: UIHostingController<Screen>
        let window: UIWindow

        init(_ blocks: [ProgressBlock], theme: RoomTheme, width: CGFloat, main: Bool = false) {
            stage = Stage(blocks)
            host = UIHostingController(rootView: Screen(stage: stage, theme: theme, main: main))
            host.safeAreaRegions = []
            let fit = host.sizeThatFits(in: CGSize(width: width, height: 20000))
            window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: max(900, ceil(fit.height) + 300)))
            window.rootViewController = host
            window.makeKeyAndVisible()
            host.view.frame = window.bounds
            settle(10)
        }

        func settle(_ turns: Int = 5) {
            for _ in 0..<turns {
                host.view.setNeedsLayout()
                host.view.layoutIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.03))
            }
        }

        func close() {
            window.isHidden = true
            window.rootViewController = nil
        }

        var elements: [CoachHomeViewTests.AXElement] { CoachHomeViewTests.walk(host.view) }
        var labels: [String] { elements.map(\.label) }
        func element(_ label: String) -> CoachHomeViewTests.AXElement? { elements.first { $0.label == label } }

        /// Presses it as VoiceOver's double tap does.
        func press(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            guard let el = element(label) else { return XCTFail("no \(label) in \(labels)", file: file, line: line) }
            _ = el.object.accessibilityActivate()
            settle()
        }

        func all<T: UIView>(_ type: T.Type) -> [T] {
            func walk(_ v: UIView) -> [T] { (v as? T).map { [$0] } ?? [] + v.subviews.flatMap(walk) }
            return walk(host.view)
        }

        /// What was told since the last look.
        func told() -> [String] { defer { stage.told = [] }; return stage.told }
    }

    private func rig(_ name: String, lime: Bool = false, size: TextSize = .large, width: CGFloat = 402) throws -> Rig {
        try rig(Self.blocks(name), lime: lime, size: size, width: width)
    }

    private func rig(_ blocks: [ProgressBlock], lime: Bool = false, size: TextSize = .large, width: CGFloat = 402) throws -> Rig {
        let r = Rig(blocks, theme: try Self.theme(lime, size), width: width)
        rigs.append(r)
        return r
    }

    // MARK: The month

    func testTheMonthsDays() throws {
        let r = try rig("main")
        XCTAssertNotNil(r.element("December 2026"))
        XCTAssertNotNil(r.element("Thursday, December 17, workout"))
        XCTAssertNotNil(r.element("Saturday, December 12, run and activity"))
        XCTAssertNotNil(r.element("Friday, December 18, today, nothing logged"))
        XCTAssertNotNil(r.element("Friday, December 4, nothing logged"))
        XCTAssertFalse(r.labels.contains { $0.hasPrefix("Saturday, December 19") }, "a day to come is no button")
        XCTAssertNotNil(r.element("76,200 lb lifted"))
        r.press("Thursday, December 17, workout")
        XCTAssertEqual(r.told(), ["press page(\"day:2026-12-17\")"])
        r.press("Friday, December 4, nothing logged")
        XCTAssertEqual(r.told(), ["say Nothing logged on Friday, December 4"])
        r.press("Share month")
        XCTAssertEqual(r.told().count, 1)
    }

    /// A day shows the colour of every kind that was logged on it, three as well.
    func testADayShowsEveryKindInIt() throws {
        // how much of the day lies before each line
        let before = ProgressSlice.lines(3).map { $0 < 1 ? $0 * $0 / 2 : 1 - (2 - $0) * (2 - $0) / 2 }
        XCTAssertEqual(before.count, 2)
        for (i, share) in before.enumerated() { XCTAssertEqual(share, CGFloat(i + 1) / 3, accuracy: 1e-9) }
        for lime in [false, true] {
            let t = try Self.theme(lime)
            func day(_ kinds: ProgressKinds) -> UIImage {
                CoachRenderTests.render(ProgressDayLook(day: 25, kinds: kinds, ahead: false, today: false, picked: false).environment(\.roomTheme, t),
                                        size: nil, phone: lime ? .dark : .light, width: 43)
            }
            // beside the first line, on the diagonal, past the last line; no day's number stands there
            let at = [CGPoint(x: 5, y: 29), CGPoint(x: 36.5, y: 7), CGPoint(x: 38, y: 33)]
            let each: [ProgressKinds] = [.workout, .run, .activity], all = day([.workout, .run, .activity])
            for (i, p) in at.enumerated() {
                let shown = CoachHomeStoreTests.pixel(all, p)
                for (k, kind) in each.enumerated() {
                    XCTAssertEqual(shown == CoachHomeStoreTests.pixel(day(kind), p), k == i, "lime \(lime), place \(i): \(shown) against kind \(k)")
                }
            }
            let two = day([.workout, .activity])
            XCTAssertTrue(CoachHomeStoreTests.pixel(two, at[0]) == CoachHomeStoreTests.pixel(all, at[0]))
            XCTAssertTrue(CoachHomeStoreTests.pixel(two, at[2]) == CoachHomeStoreTests.pixel(all, at[2]))
        }
    }

    /// The ring of a day picked to compare lies over the day: the number in its corner stands inside it at every width a
    /// phone gives a day, and is still a number.
    func testADaysNumberIsNeverUnderItsRing() throws {
        for lime in [false, true] {
            for size in [TextSize.large, .xxLarge] {
                let t = try Self.theme(lime, size), high = t.px(46)
                for width in stride(from: CGFloat(31), through: 50, by: 1) {
                    for kinds in [2, 3] {
                        for (today, picked) in [(false, false), (true, false), (false, true), (true, true)] {
                            let ring = ProgressDayLook.ring(today: today, picked: picked)
                            let at = ProgressDayLook.corner(width, high, kinds: kinds, ring: ring, t)
                            XCTAssertGreaterThanOrEqual(at.lead, ring, "\(kinds) kinds, \(width) wide, lime \(lime)")
                            XCTAssertGreaterThanOrEqual(at.size, 9.5, "\(kinds) kinds, \(width) wide, lime \(lime)")
                        }
                    }
                }
            }
        }
    }

    func testPagingTheMonths() throws {
        let r = try rig("main")
        r.press("Previous month")
        XCTAssertEqual(r.told(), ["page 2026-11"])
        XCTAssertNotNil(r.element("November 2026"))
        XCTAssertNotNil(r.element("Sunday, November 8, activity"))
        // a new model keeps the month
        r.stage.blocks = try Self.blocks("main-lime")
        r.settle()
        XCTAssertNotNil(r.element("November 2026"))
        r.press("Previous month")
        r.press("Previous month")
        XCTAssertEqual(r.told(), ["page 2026-10"], "none before the first")
        XCTAssertNotNil(r.element("October 2026"))
        r.press("Next month")
        r.press("Next month")
        r.press("Next month")
        XCTAssertEqual(r.told(), ["page 2026-11", "page 2026-12"])
        XCTAssertEqual(r.stage.kept, ProgressKept())
    }

    /// A drag that goes up or down belongs to the list the month stands in: the month's own pan begins only for one that
    /// goes to the side. (SwiftUI's drag took the finger at its first 12 points, whichever way they went; it attaches a
    /// recogniser only under a real touch, so the drags themselves are seen on a phone or in a UI test.)
    func testADragUpOrDownIsTheLists() {
        final class Going: UIPanGestureRecognizer {
            var way = CGPoint.zero
            override func velocity(in view: UIView?) -> CGPoint { way }
        }
        let going = Going(), swipe = ProgressMonthSwipe()
        func begins(_ x: CGFloat, _ y: CGFloat) -> Bool {
            going.way = CGPoint(x: x, y: y)
            return swipe.gestureRecognizerShouldBegin(going)
        }
        for (x, y) in [(0, -300), (0, 1500), (60, -200), (-300, 300), (100, -90)] as [(CGFloat, CGFloat)] { XCTAssertEqual(begins(x, y), false, "\(x) \(y)") }
        for (x, y) in [(300, 0), (-1500, 40), (200, -100), (-200, 120)] as [(CGFloat, CGFloat)] { XCTAssertEqual(begins(x, y), true, "\(x) \(y)") }
        // and where it goes, once it has begun: to the older month as the finger goes right
        XCTAssertEqual(ProgressMonthSwipe.step(CGPoint(x: 60, y: 20)), -1)
        XCTAssertEqual(ProgressMonthSwipe.step(CGPoint(x: -60, y: -39)), 1)
        XCTAssertNil(ProgressMonthSwipe.step(CGPoint(x: 40, y: 0)), "a nudge")
        XCTAssertNil(ProgressMonthSwipe.step(CGPoint(x: 60, y: -70)), "it turned up")
    }

    func testPickingTwoDays() throws {
        let r = try rig("main")
        r.press("Compare days")
        XCTAssertEqual(r.told(), [])
        XCTAssertNotNil(r.element("Pick two days"))
        XCTAssertNil(r.element("Share month"), "the two buttons leave")
        r.press("Friday, December 4, nothing logged")
        r.press("Sunday, December 6, activity")
        XCTAssertEqual(r.told(), [], "neither compares with anything")
        r.press("Thursday, December 17, workout")
        XCTAssertNotNil(r.element("Pick one more"))
        XCTAssertTrue(r.element("Thursday, December 17, workout")?.traits.contains(.selected) ?? false)
        XCTAssertTrue(r.element("Tuesday, December 15, run")?.traits.contains(.notEnabled) ?? false)
        r.press("Tuesday, December 15, run")
        XCTAssertEqual(r.told(), [])
        r.press("Previous month")
        XCTAssertEqual(r.told(), ["page 2026-11"])
        r.press("Wednesday, November 18, workout")
        XCTAssertEqual(r.told(), ["compare 2026-11-18 2026-12-17"])
        r.press("Cancel")
        XCTAssertNil(r.stage.kept.picks)
        XCTAssertNotNil(r.element("Compare days"))
    }

    // MARK: Tiles and rows

    func testTilesAndRows() throws {
        let r = try rig("main")
        XCTAssertTrue(r.labels.contains { $0.hasPrefix("4 of 5 days this week") }, "\(r.labels)")
        let lift = try XCTUnwrap(r.labels.first { $0.hasPrefix("Bench Press") })
        XCTAssertEqual(lift, "Bench Press, 216 lb, Up 6 lb, 185 lb × 5 last time")
        r.press(lift)
        XCTAssertEqual(r.told(), ["press page(\"lift:Bench Press\")"])
        // once, however the row is drawn
        XCTAssertEqual(r.labels.filter { $0.contains("Bench Press") }.count, 1)
    }

    // MARK: The charts

    func testTheCurveIsOneElement() throws {
        let r = try rig("page-lift")
        let chart = try XCTUnwrap(r.element("Chart"))
        XCTAssertTrue(chart.traits.contains(.adjustable))
        XCTAssertEqual(chart.value, "216 lb, Monday, December 14")
        chart.object.accessibilityDecrement()
        r.settle()
        let before = try XCTUnwrap(r.element("Chart")?.value)
        XCTAssertNotEqual(before, "216 lb, Monday, December 14")
        var seen = Set([before])
        for _ in 0..<80 {
            r.element("Chart")?.object.accessibilityDecrement()
            r.settle(1)
            seen.insert(r.element("Chart")?.value ?? "")
        }
        XCTAssertTrue(seen.contains("207 lb, Monday, October 5"), "\(seen.sorted())")
        // the giant number is what the page says, whatever VoiceOver reads
        XCTAssertTrue(r.labels.contains { $0.hasPrefix("216 lb estimated, What you could lift once today") }, "\(r.labels)")
        r.element("Chart")?.object.accessibilityIncrement()
        r.settle()
        XCTAssertNotNil(r.element("Chart")?.value)
    }

    /// As a touch does it (`sendActions` goes through UIApplication, which reaches no target in a test host).
    private static func choose(_ i: Int, _ c: UISegmentedControl) {
        c.selectedSegmentIndex = i
        for case let target as NSObject in c.allTargets {
            for action in c.actions(forTarget: target, forControlEvent: .valueChanged) ?? [] { target.perform(NSSelectorFromString(action), with: c) }
        }
    }

    func testARangeIsKept() throws {
        let r = try rig("page-lift")
        let segments = try XCTUnwrap(r.all(UISegmentedControl.self).first)
        XCTAssertEqual((0..<segments.numberOfSegments).map { segments.titleForSegment(at: $0) }, ["4 weeks", "3 months", "6 months", "All"])
        XCTAssertEqual(segments.selectedSegmentIndex, 2)
        Self.choose(0, segments)
        r.settle()
        XCTAssertEqual(r.stage.kept.ranges, ["curve": "4w"])
        r.stage.blocks = try Self.blocks("page-pace")
        r.settle()
        r.stage.blocks = try Self.blocks("page-lift")
        r.settle()
        XCTAssertEqual(r.all(UISegmentedControl.self).first?.selectedSegmentIndex, 0)
    }

    /// To be measured asks for no layout: a page with a curve and a button over the bar was laid out without end.
    func testMeasuringASwitchChangesNothing() throws {
        let choices = [ProgressSegments.Choice(id: "a", title: "4 weeks"), .init(id: "b", title: "All")]
        let host = UIHostingController(rootView: ProgressSegments(choices: choices, chosen: "a", label: "Range") { _ in })
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 360, height: 200))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil }
        func find(_ v: UIView) -> UISegmentedControl? { (v as? UISegmentedControl) ?? v.subviews.lazy.compactMap(find).first }
        for _ in 0..<5 { host.view.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.03)) }
        let c = try XCTUnwrap(find(host.view))
        c.layoutIfNeeded()
        XCTAssertFalse(c.layer.needsLayout())
        for width in [340, 330, 320] as [CGFloat] { _ = host.sizeThatFits(in: CGSize(width: width, height: 200)) }
        XCTAssertFalse(c.layer.needsLayout())
    }

    /// Nor where the titles are smaller at the one width than at the other: a page asks at both in turn.
    func testMeasuringATightSwitchChangesNothing() throws {
        let choices = ["4 weeks", "12 weeks", "6 months", "One year", "All of it"].map { ProgressSegments.Choice(id: $0, title: $0) }
        let host = UIHostingController(rootView: ProgressSegments(choices: choices, chosen: nil, label: "Range") { _ in })
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 200))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil }
        func find(_ v: UIView) -> UISegmentedControl? { (v as? UISegmentedControl) ?? v.subviews.lazy.compactMap(find).first }
        for _ in 0..<5 { host.view.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.03)) }
        let c = try XCTUnwrap(find(host.view))
        func size() -> CGFloat? { (c.titleTextAttributes(for: .normal)?[.font] as? UIFont)?.pointSize }
        c.layoutIfNeeded()
        let was = size()
        XCTAssertNotNil(was)
        for width in [320, 400, 300, 400] as [CGFloat] {
            _ = host.sizeThatFits(in: CGSize(width: width, height: 200))
            XCTAssertEqual(size(), was, "\(width)")
            XCTAssertFalse(c.layer.needsLayout(), "\(width)")
        }
        // laid out narrower, it does take smaller titles
        window.frame.size.width = 300
        for _ in 0..<5 { host.view.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.03)) }
        XCTAssertLessThan(try XCTUnwrap(size()), try XCTUnwrap(was))
    }

    func testTheBarsAreOneElement() throws {
        let r = try rig("main")
        let chart = try XCTUnwrap(r.elements.first { $0.label == "Each week, Lifting" })
        XCTAssertTrue(chart.traits.contains(.adjustable))
        XCTAssertEqual(chart.value?.hasPrefix("29,100 lb lifted, This week so far"), true, chart.value ?? "")
        chart.object.accessibilityDecrement()
        r.settle()
        XCTAssertEqual(r.element("Each week, Lifting")?.value?.contains("Week of"), true)
        let sides = try XCTUnwrap(r.all(UISegmentedControl.self).first)
        Self.choose(1, sides)
        r.settle()
        XCTAssertEqual(r.element("Each week, Running")?.value?.contains("km run"), true)
        XCTAssertEqual(r.stage.kept.tabs, ["weeks": "run"])
    }

    /// Weighed every day for `n` days.
    static func daily(_ n: Int) throws -> ProgressCurve {
        let today = ProgressDay("2026-12-18")!
        let pts = (0..<n).map { i -> String in
            let d = ProgressDay(number: today.number - n + 1 + i), v = String(format: "%.1f", 180 + 6 * sin(Double(i) / 40) + Double(i * 7919 % 13) / 10)
            return "[\"\(d.iso)\",\(v),\"\(v)\",\"\(d.words(today: today))\"]"
        }.joined(separator: ",")
        guard case .curve(let c) = try typed("""
        {"kind":"curve","id":"curve","num":"180.4","unit":"lb","words":"Weighed today","pts":[\(pts)],"least":3,"goal":{"v":180,"text":"Goal 180 lb"},
         "ranges":[{"id":"4w","title":"4 weeks","from":"2026-11-20","words":"Down 1 lb in 4 weeks"},{"id":"all","title":"All","from":"2020-01-01"}],"range":"all"}
        """)[0] else { throw XCTSkip("a curve") }
        return c
    }

    /// Under a finger only the picture is drawn again: the words, their widths and the places of two years of weigh-ins are
    /// not worked out anew at each of its moves. (In a debug build a move took 88 ms when they were, against 0.1 over a
    /// month, and takes 3 to 6: the longer line's own drawing.)
    func testAFingersMoveWorksNothingOutAnew() throws {
        func least(_ n: Int) throws -> Double {
            let r = try rig([.curve(Self.daily(n))])
            r.settle()
            func finger(_ v: UIView) -> ProgressFinger.Coordinator? {
                for g in v.gestureRecognizers ?? [] { if let c = g.delegate as? ProgressFinger.Coordinator { return c } }
                return v.subviews.lazy.compactMap(finger).first
            }
            let f = try XCTUnwrap(finger(r.host.view))
            return (0..<30).map { i in
                let from = CACurrentMediaTime()
                f.parent.at(CGFloat(30 + i * 9))
                r.host.view.setNeedsLayout()
                r.host.view.layoutIfNeeded()
                CATransaction.flush()
                let took = CACurrentMediaTime() - from
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
                return took * 1000
            }.min()!
        }
        let month = try least(28), years = try least(760)
        print("a finger's move: \(String(format: "%.1f ms over 28 days, %.1f ms over 760", month, years))")
        XCTAssertLessThan(years, 200 * max(month, 0.2))
    }

    /// A finger reads from the first touch, scrolls when it goes up or down, and once it has gone sideways never scrolls.
    func testAFingerOnAChart() {
        var h = ProgressHold()
        XCTAssertEqual(h.moved(CGPoint(x: 5, y: 5)), .nothing, "no touch began")
        XCTAssertEqual(h.began(CGPoint(x: 100, y: 50)), .hold(100))
        XCTAssertEqual(h.moved(CGPoint(x: 104, y: 58)), .hold(104))
        XCTAssertEqual(h.moved(CGPoint(x: 104, y: 61)), .scroll)
        XCTAssertEqual(h.moved(CGPoint(x: 180, y: 61)), .nothing, "it scrolls to its end")
        XCTAssertEqual(h.began(CGPoint(x: 100, y: 50)), .hold(100))
        XCTAssertFalse(h.locked)
        XCTAssertEqual(h.moved(CGPoint(x: 111, y: 55)), .hold(111))
        XCTAssertTrue(h.locked)
        XCTAssertEqual(h.moved(CGPoint(x: 120, y: 200)), .hold(120), "it went sideways first")
    }

    // MARK: Goals

    private func type(_ text: String, in f: UITextField, _ r: Rig, leave: Bool = true) {
        f.delegate?.textFieldDidBeginEditing?(f)
        r.settle()
        f.text = text
        if leave { f.delegate?.textFieldDidEndEditing?(f); r.settle() }
    }

    func testAGoalsField() throws {
        let r = try rig("page-goals")
        let f = try XCTUnwrap(r.all(UITextField.self).first { $0.accessibilityLabel == "Bench press goal in lb" })
        XCTAssertEqual(f.text, "225")
        XCTAssertEqual(f.keyboardType, .decimalPad)
        XCTAssertEqual(r.all(UITextField.self).first { $0.accessibilityLabel?.hasPrefix("5 km") ?? false }?.keyboardType, .numbersAndPunctuation)
        type("225 ", in: f, r)
        XCTAssertEqual(r.told(), [], "the same goal")
        type("230", in: f, r)
        XCTAssertEqual(r.told(), ["goal goal.bench '230'"])
        XCTAssertEqual(r.stage.kept.typed, ["goal.bench": "230"])
        f.delegate?.textFieldDidEndEditing?(f)
        XCTAssertEqual(r.told(), [], "told once")
        // the page's answer: it did not take it
        r.stage.kept.settle(r.stage.blocks)
        r.settle()
        XCTAssertEqual(r.all(UITextField.self).first { $0.accessibilityLabel == "Bench press goal in lb" }?.text, "225")
        XCTAssertEqual(f.delegate?.textField?(f, shouldChangeCharactersIn: NSRange(location: 3, length: 0), replacementString: "123456"), false, "no room for nine")
    }

    func testAGoalNotSetYet() throws {
        let r = try rig("page-goals")
        XCTAssertFalse(r.all(UITextField.self).contains { $0.accessibilityLabel == "Back squat goal in lb" })
        r.press("Back squat, Heaviest so far 275 lb, Set a goal")
        let f = try XCTUnwrap(r.all(UITextField.self).first { $0.accessibilityLabel == "Back squat goal in lb" })
        type("", in: f, r)
        XCTAssertEqual(r.told(), [])
        XCTAssertNotNil(r.element("Back squat, Heaviest so far 275 lb, Set a goal"), "left empty: its button is back")
        r.press("Back squat, Heaviest so far 275 lb, Set a goal")
        let g = try XCTUnwrap(r.all(UITextField.self).first { $0.accessibilityLabel == "Back squat goal in lb" })
        type("345", in: g, r)
        XCTAssertEqual(r.told(), ["goal goal.squat '345'"])
        XCTAssertNil(r.element("Back squat, Heaviest so far 275 lb, Set a goal"))
    }

    // MARK: The day

    func testAWorkout() throws {
        let r = try rig("page-day")
        let line = "Back Squat, Record, 275 lb × 5, Best of 4 sets"
        XCTAssertEqual(r.element(line)?.value, "Closed")
        XCTAssertNil(r.element("Set 4, 275 lb × 4, effort 10"))
        r.press(line)
        XCTAssertEqual(r.element(line)?.value, "Open")
        XCTAssertNotNil(r.element("Set 4, 275 lb × 4, effort 10"))
        r.press(line)
        XCTAssertNil(r.element("Set 4, 275 lb × 4, effort 10"))
        r.press("Edit")
        r.press("Share")
        XCTAssertEqual(r.told().count, 2)
        r.press("Delete workout")
        XCTAssertEqual(r.told(), [], "it asks first")
        XCTAssertNotNil(r.element("Delete this workout?"))
        r.press("Cancel")
        XCTAssertNil(r.element("Delete this workout?"))
        XCTAssertEqual(r.told(), [])
        r.press("Delete workout")
        r.press("Delete")
        XCTAssertEqual(r.told(), ["remove delete:session:1766000000001:2026-12-17"])
        XCTAssertNil(r.stage.kept.ask)
    }

    func testMovingAWorkout() throws {
        let r = try rig("page-day")
        r.press("Move")
        guard case .move(let m)? = r.stage.kept.ask else { return XCTFail("the calendar is open") }
        XCTAssertEqual(m.max.iso, "2026-12-18")
        XCTAssertFalse(r.all(UIDatePicker.self).isEmpty)
        // a day is the same day wherever the iPhone is, on the days the clocks change too
        for zone in ["Pacific/Kiritimati", "America/Los_Angeles", "Pacific/Pago_Pago", "Asia/Kolkata"] {
            let z = try XCTUnwrap(TimeZone(identifier: zone))
            for iso in ["2026-12-17", "2026-03-08", "2026-11-01", "2028-02-29"] {
                let d = try XCTUnwrap(ProgressDay(iso))
                XCTAssertEqual(ProgressMoveView.day(ProgressMoveView.date(d, zone: z), zone: z), d, "\(iso) \(zone)")
            }
        }
    }

    /// The calendar and the buttons under it stay where they are when a day is picked.
    func testTheCalendarKeepsItsHeight() throws {
        let r = try rig("page-day")
        r.press("Move")
        r.settle(20)
        let picker = try XCTUnwrap(r.all(UIDatePicker.self).first)
        func places() -> [CGFloat] { [picker.convert(picker.bounds, to: nil).minY, r.element("Cancel")?.frame.minY ?? 0] }
        let before = places()
        picker.date = ProgressMoveView.date(try XCTUnwrap(ProgressDay("2026-12-16")))
        picker.sendActions(for: .valueChanged)
        for target in picker.allTargets.compactMap({ $0 as? NSObject }) {
            for act in picker.actions(forTarget: target, forControlEvent: .valueChanged) ?? [] { target.perform(NSSelectorFromString(act), with: picker) }
        }
        r.settle(20)
        XCTAssertFalse(r.element("Move")?.traits.contains(.notEnabled) ?? true, "the day is picked")
        XCTAssertEqual(places(), before)
    }

    /// The questions of a log over a phone's whole glass.
    private func asked(_ width: CGFloat, _ height: CGFloat, _ size: TextSize = .large, lime: Bool = false, edge: CGFloat = 20) throws -> (window: UIWindow, picker: UIDatePicker, words: [CoachHomeViewTests.AXElement]) {
        guard case .log(let l) = try Self.blocks("page-day")[0], let move = l.move else { throw XCTSkip("the fixture's log moves") }
        let host = UIHostingController(rootView: ProgressMoveView(move: move, edge: edge) { _ in }.environment(\.roomTheme, try Self.theme(lime, size)))
        host.safeAreaRegions = []
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: height))
        window.rootViewController = host
        window.isHidden = false
        for _ in 0..<15 {
            window.layoutIfNeeded()
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        }
        func walk(_ v: UIView) -> [UIDatePicker] { (v as? UIDatePicker).map { [$0] } ?? v.subviews.flatMap(walk) }
        return (window, try XCTUnwrap(walk(host.view).first), CoachHomeViewTests.walk(host.view))
    }

    /// The calendar has the height it asks for from the start. Given more it draws its weeks further apart, until the first
    /// tap on a day: then it goes back to its own height, and the second of two taps on a spot chose the week after. (A day
    /// set by code does not bring that about; it is seen under a finger only.)
    func testTheCalendarIsAsHighAsItAsks() throws {
        for (width, height) in [(402, 874), (375, 667), (440, 956)] as [(CGFloat, CGFloat)] {
            let a = try asked(width, height, edge: 59)
            defer { a.window.isHidden = true; a.window.rootViewController = nil }
            XCTAssertEqual(a.picker.datePickerStyle, .inline)
            let asks = a.picker.systemLayoutSizeFitting(CGSize(width: a.picker.bounds.width, height: 0), withHorizontalFittingPriority: .required,
                                                        verticalFittingPriority: .fittingSizeLevel).height
            XCTAssertEqual(a.picker.bounds.height, asks, accuracy: 1, "\(width)")
        }
    }

    /// On a narrow phone, and on a low one, the wheel stands on the card, and the card 16 points from the glass' sides.
    func testTheWheelKeepsToItsCard() throws {
        for (width, height, size) in [(320, 568, .large), (320, 568, .xxLarge), (375, 500, .large)] as [(CGFloat, CGFloat, TextSize)] {
            let a = try asked(width, height, size), what = "\(width) x \(height)"
            defer { a.window.isHidden = true; a.window.rootViewController = nil }
            XCTAssertEqual(a.picker.datePickerStyle, .wheels, what)
            let wheel = a.picker.convert(a.picker.bounds, to: nil)
            XCTAssertGreaterThanOrEqual(wheel.minX, 31, what)
            XCTAssertLessThanOrEqual(wheel.maxX, width - 31, what)
            let cancel = try XCTUnwrap(a.words.first { $0.label == "Cancel" }).frame, move = try XCTUnwrap(a.words.last { $0.label == "Move" }).frame
            XCTAssertEqual(cancel.minX, 32, accuracy: 1, what)
            XCTAssertEqual(move.maxX, width - 32, accuracy: 1, what)
            XCTAssertLessThanOrEqual(wheel.maxY, cancel.minY, what)
            XCTAssertLessThanOrEqual(cancel.maxY, height - 20, what)
            XCTAssertGreaterThanOrEqual(cancel.height, 44, what)
        }
    }

    /// A log dated after the last day it may go to starts the calendar on that day: none after it can be picked.
    func testMovingALogDatedAhead() throws {
        let r = try rig(Self.typed("""
        {"kind":"log","id":"g","mark":1,"title":"Push","move":{"act":"m","day":"2026-12-28","max":"2026-12-18"}}
        """))
        r.press("Move")
        r.settle(20)
        let picker = try XCTUnwrap(r.all(UIDatePicker.self).first)
        XCTAssertEqual(ProgressMoveView.day(picker.date).iso, "2026-12-18")
        XCTAssertEqual(picker.maximumDate.map { ProgressMoveView.day($0).iso }, "2026-12-18")
        // the first Move opened the calendar; the calendar's own is the last
        try XCTUnwrap(r.elements.last { $0.label == "Move" }).object.accessibilityActivate()
        r.settle()
        XCTAssertEqual(r.told(), ["move m 2026-12-18"])
    }

    func testADayWithTwoLogs() throws {
        let r = try rig("page-day-two")
        XCTAssertNil(r.element("Delete workout"))
        XCTAssertNil(r.element("Edit"))
        XCTAssertEqual(r.labels.filter { $0.hasPrefix("More for ") }.count, 2, "\(r.labels)")
    }

    // MARK: Small blocks

    func testTheStepper() throws {
        let r = try rig("page-week")
        r.press("One week on")
        r.press("One week on")
        r.press("One week back")
        XCTAssertEqual(r.told(), ["press act(\"week\", value: Optional(\"10\"))", "press act(\"week\", value: Optional(\"10\"))", "press act(\"week\", value: Optional(\"8\"))"])
        let soon = try rig("page-week-soon")
        soon.press("More")
        XCTAssertEqual(soon.told(), [])
    }

    func testNothingYet() throws {
        let r = try rig("main-empty")
        let button = try XCTUnwrap(r.elements.first { $0.traits.contains(.button) })
        r.press(button.label)
        XCTAssertEqual(r.told().count, 1)
    }

    /// Texts and shapes no fixture holds: nothing here may fall over.
    func testOddShapes() throws {
        let long = "Single Arm Dumbbell Bulgarian Split Squat With A Long Pause 🏋🏽‍♀️"
        for width: CGFloat in [320, 402] {
            _ = try rig(Self.typed("""
            {"kind":"rows","id":"a","rows":[]},{"kind":"rows","id":"a","head":"\(long)","sub":"\(long)","rows":[
              {"id":"x","title":"\(long)","value":"\(long)"},{"id":"x","title":"\(long)","sub":"\(long)","icon":"no.such.symbol","tap":{"page":"p"}},
              {"id":"l","kind":"lift","title":"\(long)","num":"1,234.5","unit":"lb","tap":{"page":"p"}},{"id":"l","kind":"lift","title":"A","sub":"\(long)","spark":[1],"num":"9","unit":"","change":"\(long)"},
              {"id":"g","kind":"goal","title":"\(long)","unit":"per km","value":"123456789012","keys":"clock","spoken":"g","set":"Set a goal","act":"g","part":7}]},
            {"kind":"curve","id":"c","num":"123,456.5","unit":"\(long)","words":"\(long)","pts":[["2026-12-17",5,"5","a"],["2026-12-17",5,"5","b"]],"least":0,"ranges":[],"range":"no"},
            {"kind":"bars","id":"b","tabs":[{"id":"t","title":"T","unit":"\(long)","bars":[{"v":0,"text":"0","words":"\(long)"}]}]},
            {"kind":"log","id":"g","mark":2,"title":"\(long)","sub":"\(long)","lines":[{"title":"\(long)","tag":"Record","value":"\(long)"}],"facts":[["\(long)","\(long)"]],"note":"\(long)"},
            {"kind":"stepper","id":"s","big":"\(long)","words":"\(long)"},{"kind":"big","id":"i","num":"1,234,567.5","unit":"\(long)","part":0}
            """), size: .xxLarge, width: width)
        }
    }

    // MARK: Room for a finger, and for the words

    /// Every button takes a press 44 points high, and nothing stands out of the screen, at every width and text size.
    func testEverythingFitsAndCanBePressed() throws {
        for name in ["main", "page-lift", "page-goals", "page-day", "page-day-two", "page-week", "page-one", "main-empty"] {
            for (width, size) in [(402, TextSize.large), (375, .large), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
                let r = try rig(name, size: size, width: width)
                for el in r.elements where !el.isField {
                    let at = "\(name) \(width) \(size): \(el.label) \(el.frame)"
                    XCTAssertGreaterThanOrEqual(el.frame.minX, -0.5, at)
                    XCTAssertLessThanOrEqual(el.frame.maxX, width + 0.5, at)
                    if el.traits.contains(.button) { XCTAssertGreaterThanOrEqual(el.frame.height, 43.5, at) }
                }
                r.close()
            }
        }
    }

    /// A lift keeps its name: too narrow for the three side by side, the curve and the figures go under it.
    func testALiftRowStacks() throws {
        func height(_ width: CGFloat, _ size: TextSize) throws -> CGFloat {
            guard case .rows(let rows) = try Self.blocks("main")[2], case .lift(let lift) = rows.rows[0] else { return 0 }
            let host = UIHostingController(rootView: ProgressLiftRow(row: lift).environment(\.roomTheme, try Self.theme(false, size)))
            return host.sizeThatFits(in: CGSize(width: width, height: 2000)).height
        }
        XCTAssertEqual(try height(370, .large), 74, accuracy: 1)
        XCTAssertGreaterThan(try height(280, .xxLarge), 74 * 1.24 + 20)
    }

    private func height<V: View>(_ view: V, _ width: CGFloat, _ size: TextSize = .large, room: CGFloat = 2000) throws -> CGFloat {
        let host = UIHostingController(rootView: view.environment(\.roomTheme, try Self.theme(false, size)))
        host.safeAreaRegions = []
        return host.sizeThatFits(in: CGSize(width: width, height: room)).height
    }

    /// The words under three figures stand on one line, a unit beside the figure or not.
    func testAFigureIsAsHighWithoutItsUnit() throws {
        for size in [TextSize.large, .xxLarge] {
            let with = try height(ProgressFactView(fact: ProgressFact(value: "37.8 km", words: "run"), quietUnit: true), 200, size)
            XCTAssertEqual(try height(ProgressFactView(fact: ProgressFact(value: "3", words: "run"), quietUnit: true), 200, size), with, accuracy: 0.01)
        }
    }

    /// One under the other the tiles are as high as their words, whatever room there is.
    func testTilesUnderEachOther() throws {
        guard case .tiles(let tiles) = try Self.blocks("main")[1] else { return XCTFail("the tiles") }
        XCTAssertLessThan(try height(ProgressTilesView(block: tiles), 320, .xxLarge, room: 5000), 420)
        XCTAssertGreaterThan(try height(ProgressTilesView(block: tiles), 320, .xxLarge, room: 5000), 250)
    }

    /// The week stands on one line, over its two buttons where it would not fit between them; the buttons stay where they
    /// are from week 9 to week 10, whatever the width.
    func testTheWeekIsNeverBroken() throws {
        func stepper(_ big: String) throws -> ProgressStepperView {
            guard case .stepper(let week) = try Self.typed("{\"kind\":\"stepper\",\"id\":\"w\",\"big\":\"\(big)\",\"words\":\"of 12\"}")[0] else { throw CocoaError(.coderInvalidValue) }
            return ProgressStepperView(block: week, actions: ProgressActions())
        }
        let view = try stepper("Week 12")
        XCTAssertEqual(try height(view, 402), 16 + 40 + 20 + 16, accuracy: 1)
        XCTAssertEqual(try height(view, 320), 16 + 40 + 20 + 16, accuracy: 1)
        XCTAssertEqual(try height(view, 320, .xxLarge), try Self.theme(false, .xxLarge).px(16 + 40 + 20 + 8 + 52 + 16), accuracy: 2)
        for width in stride(from: CGFloat(320), through: 440, by: 5) {
            XCTAssertEqual(try height(stepper("Week 9"), width, .xxLarge), try height(stepper("Week 10"), width, .xxLarge), accuracy: 0.1, "\(width)")
        }
    }

    /// A row that does something here is drawn as Settings draws an action; one that opens something has its chevron.
    func testARowThatActs() throws {
        let rows = try Self.blocks("main").compactMap { if case .rows(let r) = $0 { return r.rows } else { return nil } }.joined()
        let acts = rows.compactMap { if case .plain(let r) = $0, ProgressPlainRow(row: r).acts { return r.title } else { return nil } }
        XCTAssertEqual(acts, ["Save a copy now", "Not now"])
    }

    func testTheRoomBetweenBlocks() throws {
        let main = try Self.blocks("main")
        XCTAssertEqual(main.indices.map { ProgressBlocksView.gap(main[$0], after: $0 > 0 ? main[$0 - 1] : nil) }, [0, 12, 26, 26, 26, 26, 26])
        let lift = try Self.blocks("page-lift")
        XCTAssertEqual(lift.indices.map { ProgressBlocksView.gap(lift[$0], after: $0 > 0 ? lift[$0 - 1] : nil) }, [0, 26, 26])
        let miles = try Self.blocks("page-milestones")
        XCTAssertEqual(miles.indices.map { ProgressBlocksView.gap(miles[$0], after: $0 > 0 ? miles[$0 - 1] : nil) }, [0, 26])
        XCTAssertEqual(ProgressBlocksView.names(try Self.typed("{\"kind\":\"note\",\"id\":\"n\",\"text\":\"a\"},{\"kind\":\"note\",\"id\":\"n\",\"text\":\"b\"}")), ["n#1", "n#2"])
    }

    // MARK: Pictures

    private nonisolated static var shots: URL? {
        ProcessInfo.processInfo.environment["FPUI_SHOTS"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private static let title = ProgressTitle(text: "Progress", pill: ProgressPill(text: "Week 9 of 12", tap: .page("week")), actions: ProgressActions())

    private func shoot<V: View>(_ view: V, _ name: String, lime: Bool, width: CGFloat, size: CGSize? = nil) throws {
        let dir = try XCTUnwrap(Self.shots)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let image = CoachRenderTests.render(view, size: size, phone: lime ? .dark : .light, width: width, passes: 8) { _ in
            // a question fades in
            if size != nil { RunLoop.main.run(until: Date().addingTimeInterval(0.6)) }
        }
        try XCTUnwrap(image.pngData()).write(to: dir.appendingPathComponent("\(lime ? "lime" : "heavyweight")-\(name).png"))
    }

    /// Every typed screen in both rooms, at 402 points and at 320 with the largest text (only with FPUI_SHOTS).
    func testPictures() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        let names = ["main", "main-empty", "page-lift", "page-pace", "page-goals", "page-day", "page-day-two", "page-milestones", "page-one", "page-week", "page-week-soon"]
        for lime in [false, true] {
            for name in names {
                for (width, size, tag) in [(402, TextSize.large, "402"), (375, .large, "375"), (320, .xxLarge, "320xl"), (320, .large, "320")] as [(CGFloat, TextSize, String)] {
                    if ["375", "320"].contains(tag), !["main", "page-lift", "page-day"].contains(name) { continue }
                    let t = try Self.theme(lime, size), stage = Stage(try Self.blocks(name))
                    if name == "page-day" { stage.kept.open = Set([0, 3].compactMap { i in if case .log(let l) = stage.blocks[0] { return ProgressKept.fold(l, i) }; return nil }) }
                    let day = name.hasPrefix("page-day")
                    try shoot(Screen(stage: stage, theme: t, raised: day, title: name.hasPrefix("main") ? Self.title : nil, fills: false), "\(name)-\(tag)", lime: lime, width: width)
                }
            }
        }
    }

    /// The states a press or a finger makes (only with FPUI_SHOTS).
    func testPicturesOfStates() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            let t = try Self.theme(lime)
            func main(_ name: String, _ change: (inout ProgressKept) -> Void) throws {
                let stage = Stage(Array(try Self.blocks("main").prefix(4)))
                change(&stage.kept)
                try shoot(Screen(stage: stage, theme: t, title: Self.title, fills: false), name, lime: lime, width: 402)
            }
            try main("pick-one") { $0.picks = [ProgressDay("2026-12-07")!] }
            try main("november") { $0.months = ["month": "2026-11"] }
            try main("october") { $0.months = ["month": "2026-10"] }
            try main("running") { $0.tabs = ["weeks": "run"] }
            guard case .curve(let lift) = try Self.blocks("page-lift")[0], case .curve(let pace) = try Self.blocks("page-pace")[0],
                  case .bars(let bars) = try Self.blocks("main")[3] else { return XCTFail("the charts") }
            func alone<V: View>(_ v: V, _ name: String) throws {
                try shoot(v.padding(.vertical, 12).frame(width: 402).background(t.color(.bg)).environment(\.roomTheme, t), name, lime: lime, width: 402)
            }
            for (i, id) in lift.ranges.map(\.id).enumerated() {
                var k = ProgressKept()
                k.ranges[lift.id] = id
                try alone(ProgressCurveView(block: lift, kept: .constant(k)), "lift-range\(i)")
            }
            try alone(ProgressCurveView(block: lift, kept: .constant(ProgressKept()), held: 12), "lift-held")
            try alone(ProgressCurveView(block: lift, kept: .constant(ProgressKept()), held: 0), "lift-held-first")
            try alone(ProgressCurveView(block: lift, kept: .constant(ProgressKept()), held: 999), "lift-held-last")
            try alone(ProgressCurveView(block: pace, kept: .constant(ProgressKept()), held: 2), "pace-held")
            try alone(ProgressBarsCard(block: bars, kept: .constant(ProgressKept()), held: 3), "bars-held")
            try alone(ProgressCurveView(block: try Self.daily(760), kept: .constant(ProgressKept())), "goal-on-the-curve")
            guard case .log(let day) = try Self.blocks("page-day")[0], let move = day.move else { return XCTFail("the day moves") }
            for (width, height, size, tag) in [(320, 568, .large, "320"), (320, 568, .xxLarge, "320xl"), (375, 667, .large, "375"), (375, 667, .xxLarge, "375xl")] as [(CGFloat, CGFloat, TextSize, String)] {
                try shoot(ProgressMoveView(move: move, edge: 20) { _ in }.environment(\.roomTheme, try Self.theme(lime, size)), "move-\(tag)", lime: lime, width: width, size: CGSize(width: width, height: height))
            }
            guard case .bars(let new) = try Self.typed("""
            {"kind":"bars","id":"b","head":"Each week","tabs":[{"id":"t","title":"Lifting","unit":"lb lifted","bars":[
              {"v":24000,"text":"24,000","words":"Week of November 30"},{"v":0,"text":"0","words":"Week of December 7"},{"v":0,"text":"0","words":"This week so far"}]}]}
            """)[0] else { return XCTFail("the bars") }
            try alone(ProgressBarsCard(block: new, kept: .constant(ProgressKept())), "bars-nothing-yet")
            let phone = CGSize(width: 402, height: 874)
            for ask in ["delete", "move"] {
                let stage = Stage(try Self.blocks("page-day"))
                guard case .log(let log) = stage.blocks[0] else { return }
                stage.kept.ask = ask == "move" ? .move(try XCTUnwrap(log.move)) : .remove(try XCTUnwrap(log.remove))
                try shoot(Screen(stage: stage, theme: t, raised: true), "ask-\(ask)", lime: lime, width: 402, size: phone)
            }
        }
    }
}
#endif
