#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The Capacitor bridge controller's stand-in: its view is the web view, and its `viewDidAppear` takes focus while its own
/// `hasInitialFocus` is on, as CAPBridgeViewController's does unless the descriptor says false (AppDelegate keeps it
/// false; probe61 question 1: under the funnel UIKit sends it a lone `viewDidAppear` on every switch).
final class StandInWebController: UIViewController {
    let webView: WKWebView
    var hasInitialFocus = false
    private(set) var didAppear = 0

    init(webView: WKWebView) {
        self.webView = webView
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func loadView() { view = webView }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        didAppear += 1
        if hasInitialFocus { _ = webView.becomeFirstResponder() }
    }
}

/// A tab root in a real window (its scene set when the test host has one, as ShellBridgeTests does), its web
/// controller's stand-in over a RecordingWebView, a plain controller standing for the hub, and every hook recorded.
@available(iOS 26.0, *)
@MainActor
final class RootRig {
    let window: UIWindow
    let webView: RecordingWebView
    let web: StandInWebController
    let root: RootTabController
    /// The hub's stand-in (H10 gives the real one).
    let home = UIViewController()
    var covered: [Bool] = []
    var selections: [(tab: String, seq: Int, source: RootTabController.Source, again: Bool)] = []
    var strays: [String] = []
    var bars: [BarMetrics] = []
    var sections: [Bool] = []
    var shown: [Bool] = []
    var visits: [Bool] = []
    /// What a native tab over the page was told, by its name ("progress on", "progress visit off", ...).
    var told: [String] = []
    /// The native Settings' stand-in: a stack with a list at its root, as SettingsNavigationController is.
    let list = UITableViewController()
    private(set) lazy var settings = UINavigationController(rootViewController: list)
    /// A second native tab's stand-in, for the cases whose table has two rows.
    let otherList = UITableViewController()
    private(set) lazy var other = UINavigationController(rootViewController: otherList)
    /// The native Log's stand-in, and the workout's: full over it, small over the bar.
    let logList = UITableViewController()
    private(set) lazy var log = UINavigationController(rootViewController: logList)
    let full = UIViewController()
    let field = UITextField(frame: CGRect(x: 20, y: 200, width: 200, height: 44))
    let small = UILabel()
    /// The sizes the workout went to, as the page is told.
    var places: [String] = []
    /// Each `coachShown` at which the Coach stack's window membership did not match the selection (ScreenHost reads the
    /// stack's window there: `selectionChanged()`). Empty while the funnel's selection lands in its own call, as under
    /// `performWithoutAnimation` on iOS 26.x and 27 (a plain set on iOS 26.x starts an animated tab transition instead).
    var stackAstray: [String] = []
    /// VoiceOver's screen changes: the argument, NSNull for none.
    var posts: [AnyObject] = []
    var runs: [RootTabController.FunnelRun] = []
    /// Every hook in order ("covered on", "selected progress 3 tap", "section on", ...).
    var events: [String] = []
    var reduceMotion = false
    /// The last time the root did anything (a hook, a post): a rig still for more than a second is let go between cases.
    var lastActive = Date()

    init(first: String, look: TabsModel, native: [String] = RootTabController.nativeTabs) {
        let frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window = UIWindow(frame: frame)
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        webView = RecordingWebView(frame: frame)
        // as Capacitor leaves it: capacitor.config.json's one colour, whatever the room
        webView.backgroundColor = Self.config
        webView.scrollView.backgroundColor = Self.config
        web = StandInWebController(webView: webView)
        web.loadViewIfNeeded()
        home.view.backgroundColor = .systemTeal
        root = RootTabController(web: web, webView: webView, first: first, look: look, native: native)
        var h = RootTabController.Hooks()
        h.covered = { [weak self] on in
            self?.lastActive = Date()
            self?.covered.append(on)
            self?.events.append("covered \(on ? "on" : "off")")
        }
        h.selected = { [weak self] tab, seq, source, again in
            self?.lastActive = Date()
            self?.selections.append((tab, seq, source, again))
            self?.events.append("selected \(tab) \(seq) \(source.word)\(again ? " again" : "")")
        }
        h.stray = { [weak self] tab in
            self?.lastActive = Date()
            self?.strays.append(tab)
            self?.events.append("stray \(tab)")
        }
        h.barChanged = { [weak self] bar in
            self?.lastActive = Date()
            self?.bars.append(bar)
            self?.events.append("bar \(bar.h) \(bar.safe) \(bar.rev)")
        }
        h.section = { [weak self] on in
            self?.lastActive = Date()
            self?.sections.append(on)
            self?.events.append("section \(on ? "on" : "off")")
        }
        h.coachShown = { [weak self] on in
            guard let self else { return }
            self.lastActive = Date()
            self.shown.append(on)
            self.events.append("coachShown \(on)")
            let inWindow = self.root.coachSlot.nav.viewIfLoaded?.window != nil
            if inWindow != (self.root.selected == "coach") {
                self.stackAstray.append("\(self.root.selected): the Coach stack \(inWindow ? "in" : "out of") the window")
            }
        }
        h.nativeShown = { [weak self] tab, on in
            self?.lastActive = Date()
            self?.told.append("\(tab) \(on ? "on" : "off")")
        }
        h.visitChanged = { [weak self] tab, on in
            self?.lastActive = Date()
            self?.told.append("\(tab) visit \(on ? "on" : "off")")
            self?.visits.append(on)
            self?.events.append("visit \(on ? "on" : "off")")
        }
        h.workoutPlaced = { [weak self] place in
            self?.lastActive = Date()
            self?.places.append(place.rawValue)
            self?.events.append("workout \(place.rawValue)")
        }
        full.view.backgroundColor = .systemIndigo
        full.view.addSubview(field)
        small.text = "Push day"
        root.hooks = h
        root.postScreenChanged = { [weak self] arg in
            self?.lastActive = Date()
            self?.posts.append((arg as AnyObject?) ?? NSNull())
            self?.events.append("post")
        }
        root.reduceMotion = { [weak self] in self?.reduceMotion ?? false }
        root.onFunnelRun = { [weak self] run in self?.runs.append(run) }
        window.rootViewController = root
        window.makeKeyAndVisible()
        root.view.layoutIfNeeded()
    }

    static let config = UIColor(red: 0.5, green: 0.6, blue: 0.7, alpha: 1)

    var nav: UINavigationController { root.coachSlot.nav }

    /// Forgets every recorded hook (the setup's own).
    func clear() {
        covered = []
        selections = []
        strays = []
        bars = []
        sections = []
        shown = []
        visits = []
        told = []
        posts = []
        runs = []
        events = []
        places = []
    }

    /// Open sections now (each `true` opens one, each `false` closes one).
    var openSections: Int { sections.reduce(0) { $0 + ($1 ? 1 : -1) } }

    func slot(_ tab: String) -> UIViewController { root.slots[ShellTabs.ids.firstIndex(of: tab)!] }

    /// The bar frame's cover of the web view's bottom edge, measured here (contract 7.1); the workout's small bar over it too.
    func cover() -> Int {
        let bars = [root.tabBar, root.bottomAccessory?.contentView].compactMap { $0 }.filter { $0.window != nil }
        return Int((bars.map { webView.bounds.maxY - $0.convert($0.bounds, to: webView).minY }.max() ?? 0).rounded())
    }

    /// The owner's tap as UIKit makes it: `shouldSelect` on the tab's slot, which must answer false.
    @discardableResult
    func tap(_ tab: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        let answer = root.tabBarController(root, shouldSelect: slot(tab))
        XCTAssertFalse(answer, "shouldSelect answers false for \(tab)", file: file, line: line)
        return answer
    }

    /// The controller that decides the status bar's style: the end of the `childForStatusBarStyle` chain.
    func statusController() -> UIViewController {
        var c: UIViewController = root
        while let next = c.childForStatusBarStyle { c = next }
        return c
    }

    /// Lets the web view go on purpose: its moves out of the window from now on are not faults.
    func letGo() {
        webView.live = false
        window.isHidden = true
        window.rootViewController = nil
    }
}

/// A view that is first responder somewhere under `v` (a web view's own content view included).
@MainActor
func firstResponderView(under v: UIView) -> UIView? {
    if v.isFirstResponder { return v }
    for s in v.subviews { if let r = firstResponderView(under: s) { return r } }
    return nil
}

/// Whether `v` or one of its superviews is hidden.
@MainActor
func inHiddenView(_ v: UIView) -> Bool {
    var c: UIView? = v
    while let x = c {
        if x.isHidden { return true }
        c = x.superview
    }
    return false
}

/// RootTabController (11-shell.md H4 as delta section 14 changed it) on a real UIWindow with a RecordingWebView standing
/// for the page: the funnel never takes the web view out of the window (I1, sampled for three run-loop turns after every
/// run, never for a fixed second), one funnel (I2), focus (I5), the bar against `Fixtures/shell/bar.json` (G25), the
/// room, the fallback, VoiceOver, the status bar, the hold, the modes per scene (I13) and `describe()`.
///
/// A rig stays alive and live (its window only hidden) until it has been still for more than a second, checked as each
/// case starts, and the class's last case waits one second for the rest, so a move out of the window that comes late
/// from any rig is still counted, with no wait per change; only then is a rig let go (each holds a WebContent process).
/// Tabs are driven as UIKit drives them: `shouldSelect` for a tap, and in case 9 the bar's own control through
/// `sendActions(for: .touchUpInside)` (never `accessibilityActivate()`, which returns false on the glass bar, delta 14.2).
@available(iOS 26.0, *)
@MainActor
final class RootTabControllerTests: XCTestCase {
    typealias Mode = RootTabController.CoachMode

    /// The rigs not let go yet: every rig of the running case, and those of earlier cases still within a second of
    /// their last change.
    static var kept: [RootRig] = []

    nonisolated private static let heavy = TabsModel.defaults(for: .heavyweight)
    nonisolated private static let lime = TabsModel.defaults(for: .lime)
    /// How much longer a bound on time is on CI (as ScreenHostTests).
    private static let slack: Double = ProcessInfo.processInfo.environment["CI"] == nil ? 1 : 10

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
                          "the tab root exists only on iOS 26 and later (D39)")
        try await WebKitWarmUp.ensure()
        Self.releaseStill()
    }

    /// Lets go of the rigs still for more than a second: a late move out of the window would have come by then.
    private static func releaseStill() {
        let now = Date()
        kept.removeAll { r in
            guard now.timeIntervalSince(r.lastActive) > 1 else { return false }
            r.letGo()
            return true
        }
    }

    nonisolated override class func tearDown() {
        MainActor.assumeIsolated {
            for rig in kept { rig.letGo() }
            kept = []
        }
        super.tearDown()
    }

    // MARK: Helpers

    /// A new rig in `mode` (NATIVE through `setHome`, WEB through `setCoachMode`), its setup's hooks forgotten. The
    /// windows of earlier rigs are hidden (their views stay in them).
    /// `rest`: how long what a sheet covered takes no touch once it is gone; none here, where what is in front is asked by a
    /// touch, but in the case that holds the rest itself (nil: the app's own).
    private func rig(first: String = "log", mode: Mode = .waiting, settings: RootTabController.NativeMode = .web,
                     look: TabsModel = RootTabControllerTests.heavy, native: [String] = RootTabController.nativeTabs, rest: TimeInterval? = 0) -> RootRig {
        for r in Self.kept { r.window.isHidden = true }
        let r = RootRig(first: first, look: look, native: native)
        if let rest { r.root.rest = rest }
        switch mode {
        case .waiting: break
        case .native: r.root.setHome(r.home)
        case .web: r.root.setCoachMode(.web)
        }
        if settings == .native {
            r.root.install(r.settings, for: "settings")
            r.root.setMode(.native, for: "settings")
        }
        r.root.view.layoutIfNeeded()
        r.clear()
        Self.kept.append(r)
        return r
    }

    /// Turns the main run loop `turns` times, sampling at every turn boundary (a run-loop observer) and after each turn
    /// whether the web view is in a window; the number of samples that found it out of one.
    private func outsideOverTurns(_ v: UIView, turns: Int = 3) -> Int {
        var outside = 0
        let observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, CFRunLoopActivity.allActivities.rawValue, true, 0) { _, _ in
            MainActor.assumeIsolated { if v.window == nil { outside += 1 } }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        for _ in 0..<turns {
            _ = RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.004))
            if v.window == nil { outside += 1 }
        }
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
        return outside
    }

    /// I1 after one change: the web view in the window during the change (no move out of it logged) and for three turns
    /// after it, the window's root unchanged, the web controller in the selected tab's slot.
    private func checkInWindow(_ r: RootRig, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        let moves = RecordingWebView.nilMovesWhileLive(of: r.webView)
        XCTAssertNotNil(r.webView.window, "\(what): in the window when the change returns", file: file, line: line)
        XCTAssertEqual(outsideOverTurns(r.webView), 0, "\(what): in the window for three turns after it", file: file, line: line)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: r.webView), moves, "\(what): no move out of the window after it", file: file, line: line)
        XCTAssertEqual(moves, 0, "\(what): no move out of the window", file: file, line: line)
        XCTAssertTrue(r.window.rootViewController === r.root, "\(what): the window's root unchanged", file: file, line: line)
        XCTAssertTrue(r.web.parent === r.slot(r.root.selected), "\(what): the web controller in \(r.root.selected)'s slot", file: file, line: line)
        XCTAssertEqual(r.stackAstray, [], "\(what): at every coachShown the Coach stack is in the window exactly while Coach is selected",
                       file: file, line: line)
    }

    /// A colour as the page writes it (`#rrggbb`), nil for none.
    private func css(_ c: UIColor?) -> String? { c.flatMap { RGBA(uiColor: $0)?.css } }

    /// Polls every 20 ms until `ok` holds; false if it never did within `timeout` (times the CI factor).
    private func until(_ timeout: Double = 3, _ ok: () -> Bool) async throws -> Bool {
        let end = Date().addingTimeInterval(timeout * Self.slack)
        while !ok() {
            if Date() > end { return false }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        return true
    }

    /// The four ways a selection can come in, as the cases drive them.
    private enum Way: CaseIterable {
        case tap, page, deepLink, stray
    }

    private func drive(_ r: RootRig, _ way: Way, to tab: String) {
        switch way {
        case .tap: r.tap(tab)
        case .page: r.root.select(tab, source: .page(intent: nil))
        case .deepLink: r.root.select(tab, source: .deepLink(share: tab == "coach"))
        case .stray: r.root.selectedIndex = ShellTabs.ids.firstIndex(of: tab)!
        }
    }

    /// The bar's state table (contract 3.4, 10.3; G25), from FPCoreTests' fixtures in the source tree.
    private struct BarRow {
        let selected: String
        let coach: Mode
        let settings: RootTabController.NativeMode
        let log: RootTabController.NativeMode
        let workout: RootTabController.WorkoutPlace
        let sheets: Bool
        let fellBack: Bool
        let hidden: Bool
        let small: Bool
        var name: String { "\(selected) coach=\(coach.rawValue) settings=\(settings.rawValue) log=\(log.rawValue) workout=\(workout.rawValue) sheets=\(sheets) fellBack=\(fellBack)" }
    }

    private static let barFile: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("FPCoreTests/Fixtures/shell/bar.json")

    private func barRows() throws -> [BarRow] {
        let o = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.barFile)) as? [String: Any]
        XCTAssertEqual(o?["v"] as? Int, 1, "bar.json v")
        let rows = try XCTUnwrap(o?["rows"] as? [[String: Any]], "bar.json rows")
        return try rows.enumerated().map { i, row in
            guard let s = row["selected"] as? String, ShellTabs.isTab(s), let m = (row["coach"] as? String).flatMap(Mode.init(rawValue:)),
                  let sheets = row["sheets"] as? Bool, let fell = row["fellBack"] as? Bool, let hidden = row["hidden"] as? Bool
            else { throw CocoaError(.fileReadCorruptFile, userInfo: [NSDebugDescriptionErrorKey: "bar.json row \(i) does not read"]) }
            func word<T: RawRepresentable>(_ key: String, _ none: T) throws -> T where T.RawValue == String {
                guard let w = row[key] as? String else { return none }
                guard let value = T(rawValue: w) else { throw CocoaError(.fileReadCorruptFile) }
                return value
            }
            return BarRow(selected: s, coach: m, settings: try word("settings", .web), log: try word("log", .web), workout: try word("workout", .web),
                          sheets: sheets, fellBack: fell, hidden: hidden, small: row["small"] as? Bool ?? false)
        }
    }

    /// The UIControls under the tab bar that draw `title` (UIKit draws each item twice on iOS 26 and 27), found as the
    /// probe's `tapTab` finds them: by the label they draw, never by class name or their own label (delta 14.2).
    private func controls(_ r: RootRig, drawing title: String) -> [UIControl] {
        func draws(_ v: UIView) -> Bool {
            if let l = v as? UILabel, l.text == title { return true }
            return v.subviews.contains(where: draws)
        }
        var found: [UIControl] = []
        func walk(_ v: UIView) {
            if let c = v as? UIControl, draws(c) { found.append(c); return }
            v.subviews.forEach(walk)
        }
        walk(r.root.tabBar)
        return found
    }

    /// The item of `tabBar.items` whose label is the model's `a11y`, then the first control that draws its title.
    private func tabControl(_ r: RootRig, _ tab: String) -> UIControl? {
        guard let a11y = r.root.look.item(tab)?.a11y,
              let item = r.root.tabBar.items?.first(where: { $0.accessibilityLabel == a11y }),
              let title = item.title else { return nil }
        return controls(r, drawing: title).first
    }

    // MARK: 1. I1: never out of the window

    /// Every source (a tap through `shouldSelect` exactly as UIKit calls it, page, deep link, a stray) times every tab
    /// pair times Coach WAITING, NATIVE and WEB; the first frame on every tab (always WAITING: the mode starts there in
    /// every scene); every Coach mode change with Coach selected and not; the fallback with Coach selected in each mode.
    func test01NeverOutOfTheWindow() throws {
        var cases = 0
        var firstFrames: [String: RootRig] = [:]
        for first in ShellTabs.ids {
            let r = rig(first: first)
            firstFrames[first] = r
            checkInWindow(r, "initial \(first)")
            cases += 1
        }
        for mode in [Mode.waiting, .native, .web] {
            let r = rig(mode: mode)
            for way in Way.allCases {
                for from in ShellTabs.ids {
                    for to in ShellTabs.ids where to != from {
                        r.root.select(from, source: .page(intent: nil))
                        drive(r, way, to: to)
                        XCTAssertEqual(r.root.selected, to, "\(way) \(from) -> \(to), Coach \(mode.rawValue)")
                        checkInWindow(r, "\(way) \(from) -> \(to), Coach \(mode.rawValue)")
                        cases += 1
                    }
                }
            }
            XCTAssertEqual(r.root.strays, 12, "the strays were counted")
        }
        var onCoach: [Mode: RootRig] = [:]
        for coachSelected in [true, false] {
            for order in [[Mode.native, .web], [Mode.web, .native]] {
                // WAITING turns NATIVE or WEB, then the other way round on the same root
                let r = rig(first: coachSelected ? "coach" : "progress")
                for to in order {
                    let from = r.root.coachMode
                    if to == .native { r.root.setHome(r.home) } else { r.root.setCoachMode(to) }
                    XCTAssertEqual(r.root.coachMode, to)
                    checkInWindow(r, "Coach \(from.rawValue) -> \(to.rawValue), Coach selected: \(coachSelected)")
                    cases += 1
                }
                if coachSelected { onCoach[r.root.coachMode] = r }
            }
        }
        let fallbacks: [(Mode, RootRig?)] = [(.waiting, firstFrames["coach"]), (.native, onCoach[.native]), (.web, onCoach[.web])]
        for (mode, r) in fallbacks {
            let r = try XCTUnwrap(r)
            XCTAssertEqual(r.root.selected, "coach")
            XCTAssertEqual(r.root.coachMode, mode)
            r.root.fallBack(why: .failures, at: Date())
            checkInWindow(r, "fallback from Coach \(mode.rawValue)")
            cases += 1
        }
        XCTAssertEqual(cases, 4 + 3 * 4 * 12 + 8 + 3)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(), 0, "no web view of the class left its window")
    }

    // MARK: 2. I2: one funnel

    func test02OneFunnel() throws {
        let r = rig(mode: .native)
        for tab in ["progress", "coach", "settings", "log"] {
            let runs = r.runs.count
            r.tap(tab)
            XCTAssertEqual(r.runs.count, runs + 1, "one run for a tap on \(tab)")
            XCTAssertEqual(r.runs.last?.source, .tap)
            XCTAssertEqual(r.root.selected, tab)
        }
        r.root.select("settings", source: .page(intent: nil))
        r.root.select("coach", source: .deepLink(share: false))
        XCTAssertEqual(r.root.strays, 0, "the setters saw sets from inside the funnel only")
        XCTAssertEqual(r.strays, [])

        // one run's order (contract 8.1 steps 1-7): covered before the move into a native Coach tab, after the move out of
        // it, then the seq, VoiceOver, and the shell told whether Coach shows, all inside one section
        r.tap("log")
        r.clear()
        r.tap("coach")
        let into = r.root.seq
        XCTAssertEqual(r.events, ["section on", "covered on", "selected coach \(into) tap", "post", "coachShown true", "section off"])
        r.clear()
        r.tap("progress")
        XCTAssertEqual(r.events, ["section on", "covered off", "selected progress \(into + 1) tap", "coachShown false", "section off"])
        r.clear()
        r.root.select("settings", source: .page(intent: nil))
        XCTAssertEqual(r.events, ["section on", "selected settings \(into + 2) page", "post", "coachShown false", "section off"])

        r.root.selectedIndex = 1
        XCTAssertEqual(r.root.strays, 1, "a stray is counted once")
        XCTAssertEqual(r.strays, ["progress"])
        XCTAssertEqual(r.root.selected, "progress", "and redirected through the funnel")
        XCTAssertEqual(r.runs.last?.source, .stray)
        XCTAssertEqual(r.selections.last?.source, .stray)

        r.root.selectedViewController = r.slot("settings")
        XCTAssertEqual(r.root.strays, 2)
        XCTAssertEqual(r.root.selected, "settings")
        XCTAssertEqual(r.strays, ["progress", "settings"])

        let runs = r.runs.count
        r.root.selectedIndex = 3
        XCTAssertEqual(r.root.strays, 3, "a stray to the selected tab is counted")
        XCTAssertEqual(r.runs.count, runs, "and moves nothing")
        r.root.selectedIndex = 9
        XCTAssertEqual(r.root.strays, 4, "a stray to no tab is counted")
        XCTAssertEqual(r.strays.last, "index 9")
        XCTAssertEqual(r.root.selected, "settings", "and moves nothing")
        checkInWindow(r, "after the strays")
    }

    // MARK: 3. Idempotence and again

    func test03IdempotenceAndAgain() throws {
        let r = rig(mode: .native)
        r.root.select("progress", source: .page(intent: nil))
        r.clear()
        let seq = r.root.seq
        for source in [RootTabController.Source.page(intent: nil), .page(intent: "chat"), .deepLink(share: false),
                       .deepLink(share: true), .initial, .fallback] {
            let answer = r.root.select("progress", source: source)
            XCTAssertEqual(answer.tab, "progress")
            XCTAssertEqual(answer.seq, seq, "\(source.word) to the selected tab answers the current seq")
        }
        XCTAssertTrue(r.selections.isEmpty, "and calls nothing")
        XCTAssertTrue(r.runs.isEmpty, "and records no run")
        XCTAssertTrue(r.covered.isEmpty)

        r.tap("progress")
        XCTAssertEqual(r.root.seq, seq + 1, "the owner's re-tap takes the next seq")
        XCTAssertEqual(r.selections.count, 1)
        XCTAssertEqual(r.selections.first?.tab, "progress")
        XCTAssertEqual(r.selections.first?.seq, seq + 1)
        XCTAssertEqual(r.selections.first?.source, .tap)
        XCTAssertEqual(r.selections.first?.again, true)
        XCTAssertEqual(r.runs.last?.moved, false)
        XCTAssertEqual(r.runs.last?.json["again"] as? Bool, true)
        XCTAssertTrue(r.posts.isEmpty, "a re-tap posts nothing of its own")
        XCTAssertEqual(r.sections, [], "a re-tap moves nothing")

        r.root.select("progress", source: .fallback)
        r.root.select("runner", source: .page(intent: nil))
        XCTAssertEqual(r.root.selected, "progress", "an unknown id moves nothing")
        XCTAssertEqual(r.root.seq, seq + 1)
    }

    // MARK: 4. I5: focus

    /// No first responder in a hidden view after a run: wherever focus sits, it is resigned before `covered(true)`.
    private func assertNoHiddenFocus(_ r: RootRig, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        if let fr = firstResponderView(under: r.window) {
            XCTAssertFalse(inHiddenView(fr), "\(what): no first responder in a hidden view (\(type(of: fr)))", file: file, line: line)
        }
    }

    /// The web view's own focus (WebKit's content view, as a focused web field holds it) and a native field inside the web
    /// view (a web field's stand-in) are both resigned before `covered(true)`: the field hands first responder to WebKit's
    /// content view as it resigns, so the funnel ends editing inside the web view once more. Then every run goes through
    /// the web controller's `viewDidAppear` (UIKit sends a lone one per switch in the app, probe61 question 1; where this
    /// host sends none, UIKit's appearance API drives it): with its focus flag off, as the app keeps it, no first
    /// responder ends up in a hidden view; with it on, the hidden web view takes focus, which is what the flag keeps out.
    func test04Focus() throws {
        let r = rig(mode: .native)
        _ = r.webView.becomeFirstResponder()
        try XCTSkipUnless(firstResponderView(under: r.webView) != nil, "this host gives the web view no first responder")
        var underWebAtCover: Bool?
        var fieldAtCover: Bool?
        r.root.hooks.covered = { on in if on { underWebAtCover = firstResponderView(under: r.webView) != nil } }
        r.tap("coach")
        XCTAssertEqual(underWebAtCover, false, "the web view's focus ended before covered(true)")
        assertNoHiddenFocus(r, "after the run into Coach")
        _ = outsideOverTurns(r.webView)
        assertNoHiddenFocus(r, "three turns later")

        r.tap("log")
        let field = UITextField(frame: CGRect(x: 20, y: 120, width: 200, height: 44))
        r.webView.addSubview(field)
        XCTAssertTrue(field.becomeFirstResponder() && field.isFirstResponder, "the field takes focus")
        underWebAtCover = nil
        r.root.hooks.covered = { on in
            if on {
                fieldAtCover = field.isFirstResponder
                underWebAtCover = firstResponderView(under: r.webView) != nil
            }
        }
        r.tap("coach")
        XCTAssertEqual(fieldAtCover, false, "the field resigned before covered(true)")
        XCTAssertEqual(underWebAtCover, false, "and nothing in the web view took over its focus")
        assertNoHiddenFocus(r, "after the run into Coach with a field")
        _ = outsideOverTurns(r.webView)
        assertNoHiddenFocus(r, "three turns later")
        field.removeFromSuperview()

        var hostSent = false
        func appear() {
            let before = r.web.didAppear
            _ = outsideOverTurns(r.webView)
            if r.web.didAppear > before { hostSent = true; return }
            r.web.beginAppearanceTransition(true, animated: false)
            r.web.endAppearanceTransition()
        }
        for tab in ["log", "coach", "progress", "coach", "settings", "coach", "log"] {
            let appeared = r.web.didAppear
            r.tap(tab)
            appear()
            XCTAssertGreaterThan(r.web.didAppear, appeared, "\(tab): the web controller's viewDidAppear ran")
            assertNoHiddenFocus(r, "after \(tab)")
        }
        print("RootTabControllerTests: UIKit sent the web controller's viewDidAppear itself: \(hostSent)")

        r.web.hasInitialFocus = true
        r.tap("coach")
        appear()
        let taken = firstResponderView(under: r.webView)
        XCTAssertTrue(taken.map(inHiddenView) ?? false, "the control: with the flag on, the hidden web view takes focus")
        r.web.hasInitialFocus = false
        r.webView.endEditing(true)
        r.tap("log")
    }

    // MARK: 5. Hidden behind the native Coach tab

    func test05HiddenBehindCoach() throws {
        let r = rig()
        for mode in [Mode.waiting, .native, .web] {
            if mode == .native { r.root.setHome(r.home) } else if mode == .web { r.root.setCoachMode(.web) }
            for tab in ShellTabs.ids + ["coach"] {
                r.root.select(tab, source: .page(intent: nil))
                let hidden = tab == "coach" && mode != .web
                XCTAssertEqual(r.webView.isHidden, hidden, "\(tab), Coach \(mode.rawValue): isHidden")
                XCTAssertEqual(r.webView.accessibilityElementsHidden, hidden, "\(tab), Coach \(mode.rawValue): hidden from VoiceOver")
                XCTAssertEqual(r.webView.convert(r.webView.bounds, to: nil), r.window.bounds,
                               "\(tab), Coach \(mode.rawValue): full-bleed (innerHeight constant)")
                if tab == "coach" {
                    XCTAssertTrue(r.webView.superview === r.root.coachSlot.webArea, "in the Coach slot's web area")
                    XCTAssertEqual(r.nav.view.isHidden, mode == .web, "the stack shows exactly while not WEB")
                }
            }
        }
    }

    // MARK: 6. The bar

    /// Every row of `Fixtures/shell/bar.json`. A live row is reached two ways, on one root per Coach mode: the tab first
    /// and then the sheets state, and the sheets state on another tab first and then a selection of the row's tab. The
    /// fallback rows take one root per tab (the fallback is for good), each sheets state set after it.
    func test06BarTable() throws {
        let rows = try barRows()
        XCTAssertEqual(rows.count, 53, "bar.json: 30 live rows, 8 after the fallback and 15 with a workout")
        var live: [String: RootRig] = [:]
        var fallen: [String: RootRig] = [:]
        for row in rows where row.fellBack {
            // after the fallback nothing selects any more: one root per tab, fallen back from NATIVE there, then each
            // sheets state on it
            let r: RootRig
            if let f = fallen[row.selected] {
                r = f
            } else {
                r = rig(mode: .native)
                r.root.select(row.selected, source: .page(intent: nil))
                r.root.fallBack(why: .policy, at: Date())
                fallen[row.selected] = r
            }
            r.root.setSheets(open: row.sheets)
            r.root.view.layoutIfNeeded()
            XCTAssertEqual(r.root.selected, row.selected, row.name)
            XCTAssertEqual(r.root.coachMode, row.coach, row.name)
            XCTAssertEqual(r.root.sheetsOpen, row.sheets, row.name)
            XCTAssertEqual(r.root.isTabBarHidden, row.hidden, row.name)
            XCTAssertEqual(r.root.barMetrics().h, row.hidden ? 0 : r.cover(), row.name)
        }
        for row in rows where !row.fellBack {
            for sheetsFirst in [false, true] {
                let what = "\(row.name), \(sheetsFirst ? "sheets first" : "tab first")"
                let mode = "\(row.coach.rawValue) \(row.settings.rawValue) \(row.log.rawValue)"
                let r: RootRig
                if let shared = live[mode] {
                    r = shared
                    r.root.setSheets(open: false)
                    r.root.setWorkout(.web)
                } else {
                    r = rig(mode: row.coach, settings: row.settings)
                    if row.log == .native { giveWorkout(r) }
                    live[mode] = r
                }
                if sheetsFirst {
                    let other = ShellTabs.ids.first { $0 != row.selected && $0 != "coach" }!
                    r.root.select(other, source: .page(intent: nil))
                    r.root.setSheets(open: row.sheets)
                    if row.workout == .small { r.root.setWorkout(.small) }
                    r.root.select(row.selected, source: .page(intent: nil))
                    r.root.setWorkout(row.workout)
                } else {
                    r.root.select(row.selected, source: .page(intent: nil))
                    r.root.setWorkout(row.workout)
                    r.root.setSheets(open: row.sheets)
                }
                r.root.view.layoutIfNeeded()
                XCTAssertEqual(r.root.selected, row.selected, what)
                XCTAssertEqual(r.root.coachMode, row.coach, what)
                XCTAssertEqual(r.root.mode(of: "settings"), row.settings, what)
                XCTAssertEqual(r.root.sheetsOpen, row.sheets, what)
                XCTAssertEqual(r.root.isTabBarHidden, row.hidden, what)
                XCTAssertEqual(r.root.workout, row.workout, what)
                XCTAssertEqual(r.root.bottomAccessory != nil, row.small, "\(what): the workout's small bar")
                let m = r.root.barMetrics()
                if row.hidden {
                    XCTAssertEqual(m.h, 0, "\(what): h is 0 while hidden")
                } else {
                    XCTAssertGreaterThan(m.h, 0, what)
                    XCTAssertEqual(m.h, r.cover(), "\(what): h is the bar frame's cover")
                }
                XCTAssertEqual(m.safe, Int(r.window.safeAreaInsets.bottom.rounded()), "\(what): safe is the window's inset")
            }
        }
    }

    func test06BarSheetsAndMetrics() async throws {
        XCTAssertTrue(RootTabController.predicted(screen: CGSize(width: 390, height: 844)) == (83, 34))
        XCTAssertTrue(RootTabController.predicted(screen: CGSize(width: 375, height: 667)) == (83, 0))
        XCTAssertTrue(RootTabController.predicted(screen: CGSize(width: 844, height: 390)) == (83, 34))

        let r = rig(mode: .native)
        XCTAssertEqual(r.root.tabBarMinimizeBehavior, .never, "the bar never minimizes (delta 14.5)")
        XCTAssertTrue(r.webView.scrollView.bottomEdgeEffect.isHidden, "no scroll-edge effect over the web slots (delta 14.5)")
        let shown = r.root.barMetrics()
        XCTAssertFalse(r.root.isTabBarHidden)
        XCTAssertEqual(shown.h, r.cover(), "h is the bar frame's cover in the web view's coordinates")
        XCTAssertGreaterThan(shown.h, 0)
        print("RootTabControllerTests: the bar here: h \(shown.h), safe \(shown.safe), frame \(r.root.tabBar.frame)")

        // a sheet on a web tab hides the bar at once, and the answer carries the numbers with a newer rev
        let open = r.root.setSheets(open: true)
        XCTAssertTrue(r.root.isTabBarHidden, "hidden in the same turn")
        XCTAssertEqual(r.root.barCalls.last?.hidden, true)
        XCTAssertEqual(r.root.barCalls.last?.animated, false, "a hide is never animated")
        XCTAssertEqual(open.h, 0)
        XCTAssertGreaterThan(open.rev, shown.rev, "rev rises")
        XCTAssertTrue(r.bars.isEmpty, "the answer carries the numbers: no tabs.bar")
        XCTAssertEqual(r.openSections, 0)
        XCTAssertEqual(r.sections, [true, false], "the hide runs inside the section")

        // into a native Coach tab with the sheet still open: the bar shows (an overlay in the hidden page covers nothing)
        r.clear()
        r.tap("coach")
        XCTAssertFalse(r.root.isTabBarHidden, "a native Coach tab keeps its bar")
        XCTAssertEqual(r.bars.last?.h, r.cover(), "the shell's own change goes out as tabs.bar")
        XCTAssertGreaterThan(r.bars.last?.rev ?? 0, open.rev)
        let onCoach = r.root.setSheets(open: true)
        XCTAssertFalse(r.root.isTabBarHidden, "sheets on a native Coach tab do not hide it")
        XCTAssertGreaterThan(onCoach.h, 0)

        // back to a web tab with the state open: hidden, and barChanged
        r.clear()
        r.tap("progress")
        XCTAssertTrue(r.root.isTabBarHidden)
        XCTAssertEqual(r.bars.map(\.h), [0], "one tabs.bar with h 0")
        let revHidden = r.bars.last?.rev ?? 0

        // resetSheets (a document start) shows it again on a web tab
        let reset = r.root.resetSheets()
        XCTAssertFalse(r.root.isTabBarHidden)
        XCTAssertFalse(r.root.sheetsOpen)
        XCTAssertEqual(reset.h, r.cover())
        XCTAssertGreaterThan(reset.rev, revHidden)
        try await settleSections(r)

        // a safe-area change of the selected slot alone (the bar's frame unmoved) leaves h as it was
        let before = r.root.barMetrics()
        let barFrame = r.root.tabBar.frame
        r.clear()
        r.slot("progress").additionalSafeAreaInsets.bottom = 20
        r.root.view.setNeedsLayout()
        r.root.view.layoutIfNeeded()
        XCTAssertEqual(r.root.tabBar.frame, barFrame)
        let after = r.root.barMetrics()
        XCTAssertEqual(after.h, before.h, "h follows the bar's frame, not the slot's inset")
        XCTAssertEqual(after.rev, before.rev)
        XCTAssertTrue(r.bars.isEmpty, "nothing to tell the page")
        r.slot("progress").additionalSafeAreaInsets.bottom = 0
        r.root.view.layoutIfNeeded()

        // the show animates, its section open until the animation is done and never past RootTabController.showSection
        // (on iOS 26.5 the transaction carrying UIKit's fade never completes), except under Reduce Motion
        r.root.setSheets(open: true)
        r.root.setSheets(open: false)
        XCTAssertEqual(r.root.barCalls.last?.hidden, false)
        XCTAssertEqual(r.root.barCalls.last?.animated, true, "the show animates")
        XCTAssertEqual(r.openSections, 1, "the show's section is open while it animates")
        let shownAt = Date()
        try await settleSections(r)
        XCTAssertLessThan(Date().timeIntervalSince(shownAt), RootTabController.showSection + 0.5 * Self.slack, "and closed in time")
        XCTAssertEqual(r.sections.filter { !$0 }.count, r.sections.filter { $0 }.count, "once")
        r.reduceMotion = true
        r.root.setSheets(open: true)
        r.root.setSheets(open: false)
        XCTAssertEqual(r.root.barCalls.last?.hidden, false)
        XCTAssertEqual(r.root.barCalls.last?.animated, false, "no animation under Reduce Motion")
        XCTAssertEqual(r.openSections, 0, "a still show closes its section at once")
    }

    /// Waits for every open section to close (an animated show's ends at its animation's end).
    private func settleSections(_ r: RootRig, file: StaticString = #filePath, line: UInt = #line) async throws {
        let closed = try await until { r.openSections == 0 }
        XCTAssertTrue(closed, "every section closed", file: file, line: line)
    }

    /// No safe-area hold in build 61 (delta 14.3): nothing touches the web controller's insets, and the Coach stack's own
    /// bottom inset is the bar's cover, with the hub and with the chat pushed.
    func test06NoSafeAreaHold() throws {
        let r = rig(first: "coach", mode: .native)
        r.root.view.layoutIfNeeded()
        let h = r.root.barMetrics().h
        XCTAssertGreaterThan(h, 0)
        XCTAssertEqual(Int(r.nav.view.safeAreaInsets.bottom.rounded()), h, "the stack's bottom inset is the bar's cover (hub)")
        XCTAssertEqual(Int(r.home.view.safeAreaInsets.bottom.rounded()), h, "the hub's bottom inset is the bar's cover")
        let chat = UIViewController()
        chat.hidesBottomBarWhenPushed = false
        r.nav.pushViewController(chat, animated: false)
        r.root.view.layoutIfNeeded()
        XCTAssertFalse(r.root.isTabBarHidden, "the bar stays over the pushed chat (D9)")
        XCTAssertEqual(Int(r.nav.view.safeAreaInsets.bottom.rounded()), h, "the stack's bottom inset is the bar's cover (chat)")
        XCTAssertEqual(Int(chat.view.safeAreaInsets.bottom.rounded()), h, "the chat's bottom inset is the bar's cover")
        for tab in ["log", "coach", "settings"] {
            r.root.select(tab, source: .page(intent: nil))
            r.root.setSheets(open: true)
            r.root.setSheets(open: false)
            XCTAssertEqual(r.web.additionalSafeAreaInsets, .zero, "\(tab): no inset set on the web controller")
            for s in r.root.slots { XCTAssertEqual(s.additionalSafeAreaInsets, .zero, "\(tab): none on a slot") }
            XCTAssertEqual(r.nav.additionalSafeAreaInsets, .zero, "\(tab): none on the stack")
        }
    }

    // MARK: 7. The room

    /// Whether this runtime's glass gives its platter's content its ancestors' style, so that a test window shows the style
    /// UIKit draws the content in: iOS 27 and later. iOS 26.x's glass gives its content the style it reads from what is
    /// drawn under the bar, whatever any ancestor wears (the H9 review on 26.5: in a test window, which draws nothing, the
    /// content keeps the phone's style over any ground; in the app the room's own page under the bar gives the room's
    /// style and content unlike it flips the bar, renders in both rooms and both phone appearances; TabBarLook's doc).
    nonisolated private static let glassContentInherits = ProcessInfo.processInfo.isOperatingSystemAtLeast(
        OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0))

    /// The room's style on the bar and on its container whatever the phone's, on every runtime (found in H9's by-hand run on
    /// iOS 27.0: the bar's own override reached the bar but not its platter's content, which took the window's style, so
    /// Lime on a phone in light mode drew light glass with black items and its selected item all but unreadable, and
    /// Heavyweight on a phone in dark mode dark glass). The container is the bar's ancestor directly under the root's view
    /// and never holds the web view or a slot; the web view and the root keep the phone's style on every tab, and the root,
    /// the slots and the window carry no style of their own. The host's own appearance stands for the phone's (a window's
    /// override does not reach the root here), and one of the two rooms is always unlike it.
    func test07aTheBarAndItsContainerWearTheRoomWhateverThePhone() throws {
        try roomCase(glass: false)
    }

    /// Every view UIKit draws the glass bar with wears the room's style whatever the phone's, on every tab: the platter's
    /// content takes it from the bar's container (iOS 27 and later; with the bar's override alone it took the window's).
    /// iOS 26.x's glass gives its content the style it reads from a scroll view drawn under the bar, else the phone's, never
    /// its ancestors' (TabBarLook), and this host draws no window (no window scene).
    func test07bTheGlassWearsTheRoomWhateverThePhone() throws {
        try XCTSkipUnless(Self.glassContentInherits, "iOS 26.x: the glass gives its content the style it reads from a scroll view "
                          + "drawn under the bar, else the phone's, never its ancestors' (TabBarLook), and this host draws no window; "
                          + "test07a holds the bar and its container here, TabBarGroundTests the ground under every Coach screen, "
                          + "and tests/tools/tab-glass.py the drawn glass in the app")
        try roomCase(glass: true)
    }

    /// test07a and test07b: each room on a rig of its own, every tab selected in turn; `glass` also walks every view UIKit
    /// draws the bar with.
    private func roomCase(glass: Bool) throws {
        var unlike = 0
        for look in [Self.lime, Self.heavy] {
            let r = rig(first: "progress", mode: .native, look: look)
            let room: UIUserInterfaceStyle = look.paper ? .light : .dark
            let phone = r.window.traitCollection.userInterfaceStyle
            if phone != room { unlike += 1 }
            let container = try XCTUnwrap(r.root.barContainer, "\(look.room.id): the bar sits in a container under the root's view")
            XCTAssertTrue(container.superview === r.root.view)
            XCTAssertFalse(r.webView.isDescendant(of: container), "the container never holds the web view")
            for s in r.root.slots { XCTAssertFalse(s.view.isDescendant(of: container), "nor a slot") }
            if container !== r.root.tabBar {
                XCTAssertEqual(container.overrideUserInterfaceStyle, room, "\(look.room.id): the container wears the room")
            }
            for tab in ShellTabs.ids {
                r.root.select(tab, source: .page(intent: nil))
                r.root.view.layoutIfNeeded()
                XCTAssertEqual(r.root.tabBar.traitCollection.userInterfaceStyle, room, "\(look.room.id) \(tab): the bar wears the room")
                XCTAssertEqual(container.traitCollection.userInterfaceStyle, room, "\(look.room.id) \(tab): so does its container")
                if glass {
                    var drawn: [UIView] = []
                    func walk(_ v: UIView) { drawn.append(v); v.subviews.forEach(walk) }
                    walk(r.root.tabBar)
                    XCTAssertGreaterThan(drawn.count, 4, "\(look.room.id): UIKit draws the bar with views of its own")
                    let off = drawn.filter { $0.traitCollection.userInterfaceStyle != room }.map { NSStringFromClass(type(of: $0)) }
                    XCTAssertEqual(off, [], "\(look.room.id) \(tab) on a phone in \(TabBarLook.word(phone)) mode: every view of the bar wears the room")
                }
                XCTAssertEqual(r.webView.traitCollection.userInterfaceStyle, phone, "\(look.room.id) \(tab): the web view keeps the phone's style")
                XCTAssertEqual(r.root.traitCollection.userInterfaceStyle, phone, "\(look.room.id) \(tab): so does the root")
            }
            XCTAssertEqual(r.root.overrideUserInterfaceStyle, .unspecified, "never the root")
            for s in r.root.slots { XCTAssertEqual(s.overrideUserInterfaceStyle, .unspecified, "never a slot") }
            XCTAssertEqual(r.window.overrideUserInterfaceStyle, .unspecified, "never the window")
        }
        XCTAssertEqual(unlike, 1, "one room is unlike the phone's appearance")
    }

    /// The room's style never stays on a container that holds a slot or the web view (contract 6.1: their traits, the web
    /// keyboards and the page's `prefers-color-scheme` are the phone's): a layout pass that finds one under the container
    /// it painted (UIKit hosting the bar anew) gives the container back the style it had, and once it holds none again
    /// the next pass paints it with the room.
    func test07cTheContainerGivesItsStyleBackOnceItHoldsASlotOrTheWebView() throws {
        let r = rig(first: "progress", mode: .native, look: Self.lime)
        let container = try XCTUnwrap(r.root.barContainer)
        try XCTSkipIf(container === r.root.tabBar, "the bar sits directly under the root's view here: no container is painted")
        XCTAssertEqual(container.overrideUserInterfaceStyle, .dark, "painted with the room")
        let phone = r.window.traitCollection.userInterfaceStyle
        func layout() {
            r.root.view.setNeedsLayout()
            r.root.view.layoutIfNeeded()
        }

        let slot = r.slot("settings")
        container.addSubview(slot.view)
        layout()
        XCTAssertEqual(container.overrideUserInterfaceStyle, .unspecified, "a slot under it: the style it had")
        XCTAssertEqual(slot.view.traitCollection.userInterfaceStyle, phone, "the slot keeps the phone's style")
        slot.view.removeFromSuperview()
        layout()
        XCTAssertEqual(container.overrideUserInterfaceStyle, .dark, "none under it: the room again")

        container.addSubview(r.webView)
        layout()
        XCTAssertEqual(container.overrideUserInterfaceStyle, .unspecified, "the web view under it: the style it had")
        XCTAssertEqual(r.webView.traitCollection.userInterfaceStyle, phone, "the web view keeps the phone's style")
        r.root.select("log", source: .page(intent: nil))
        layout()
        XCTAssertTrue(r.web.parent === r.slot("log"), "the funnel placed the page in Log's slot")
        XCTAssertFalse(r.webView.isDescendant(of: container))
        XCTAssertEqual(container.overrideUserInterfaceStyle, .dark, "the web view back in a slot: the room again")
        checkInWindow(r, "the page back through the funnel")
    }

    func test07Room() throws {
        var heavyRig: RootRig?
        for (look, style, tint) in [(Self.lime, UIUserInterfaceStyle.dark, "#f4f4f1"), (Self.heavy, .light, "#0a43f5")] {
            let r = rig(first: "coach", mode: .native, look: look)
            if look.paper { heavyRig = r }
            XCTAssertEqual(r.root.firstRoom, look.room.id, "\(look.room.id): the room the root was built with")
            XCTAssertEqual(r.root.describe()["firstRoom"] as? String, look.room.id, "\(look.room.id): describe() says it")
            XCTAssertEqual(r.root.tabBar.overrideUserInterfaceStyle, style, "\(look.room.id): the bar's style, set explicitly")
            XCTAssertEqual(r.nav.overrideUserInterfaceStyle, style, "\(look.room.id): the stack's style")
            XCTAssertEqual(css(r.root.tabBar.tintColor), tint, "\(look.room.id): tint")
            XCTAssertEqual(css(r.root.tabBar.unselectedItemTintColor), look.idle.css, "\(look.room.id): idle")
            XCTAssertEqual(r.window.overrideUserInterfaceStyle, .unspecified, "never the window")
            XCTAssertEqual(r.root.overrideUserInterfaceStyle, .unspecified, "never the root")
            for s in r.root.slots { XCTAssertEqual(s.overrideUserInterfaceStyle, .unspecified, "never a slot") }
            XCTAssertEqual(r.web.overrideUserInterfaceStyle, .unspecified)
            for tab in ShellTabs.ids {
                r.root.select(tab, source: .page(intent: nil))
                XCTAssertEqual(r.webView.traitCollection.userInterfaceStyle, r.window.traitCollection.userInterfaceStyle,
                               "\(look.room.id) \(tab): the web view's style is the window's")
            }
            XCTAssertEqual(css(r.root.coachSlot.waiting.view.backgroundColor), Tokens.defaults(for: look.room).color(.bg).css,
                           "the WAITING ground is the room's bg")
            XCTAssertEqual(css(r.nav.view.backgroundColor), Tokens.defaults(for: look.room).color(.bg).css,
                           "the stack's ground is the room's bg")
        }

        // a model's titles and labels: each item labelled exactly its a11y, each with its title (the Large Content
        // Viewer's words), the glyphs the shell's
        let json = ##"{"v":1,"rev":3,"boot":"b1","room":"heavyweight","paper":true,"tint":"#112233","idle":"#445566","items":[{"id":"settings","title":"Setup","a11y":"Setup tab"},{"id":"log","title":"Journal","a11y":"Journal tab"},{"id":"progress","title":"Gains","a11y":"Gains tab"},{"id":"coach","title":"Trainer","a11y":"Trainer tab"}]}"##
        let model = try TabsModel.decode(json)
        let r = try XCTUnwrap(heavyRig)
        r.root.apply(model)
        r.root.view.layoutIfNeeded()
        let items = try XCTUnwrap(r.root.tabBar.items)
        XCTAssertEqual(items.count, 4)
        for (i, id) in ShellTabs.ids.enumerated() {
            XCTAssertEqual(items[i].accessibilityLabel, model.item(id)?.a11y, "\(id): the label is exactly a11y")
            XCTAssertEqual(items[i].title, model.item(id)?.title, "\(id): the title")
            XCTAssertNotNil(items[i].image, "\(id): a glyph")
        }
        XCTAssertEqual(css(r.root.tabBar.tintColor), "#112233")
        XCTAssertEqual(css(r.root.tabBar.unselectedItemTintColor), "#445566")
        r.root.apply(Self.lime)
        XCTAssertEqual(r.root.tabBar.overrideUserInterfaceStyle, .dark, "a page's model in the other room")
        XCTAssertEqual(r.root.describe()["firstRoom"] as? String, "heavyweight", "the first frame's room stays what it was")
        r.root.apply(model)
        r.root.view.layoutIfNeeded()

        // the items keep UIKit's own traits (contract 6.1, I17): the root sets none on an item, and UIKit's selection, which
        // its accessibility reads as `.selected`, follows the funnel on both copies UIKit draws. What each drawn control
        // tells accessibility is held to UIKit's own tab bar on this OS (a plain UITabBarController with the same titles and
        // the same tab selected): an element exactly when UIKit's own control is, with its traits. `.button` and `.selected`
        // are read only where UIKit's own controls carry them, that is where the accessibility runtime is loaded: in this
        // host on iOS 26.5 and 27.0 the controls are no elements; on 27.2 they are elements with no traits at all, a plain
        // bar's the same (17 Nov); in the app probe61 read them, and the device checklist's VoiceOver line hears them
        r.root.select("progress", source: .page(intent: nil))
        r.root.view.layoutIfNeeded()
        _ = outsideOverTurns(r.webView)
        let reference = plainBarControls(titles: items.map { $0.title ?? "" }, selected: try XCTUnwrap(ShellTabs.ids.firstIndex(of: "progress")))
        var axLoaded = false
        for (i, id) in ShellTabs.ids.enumerated() {
            XCTAssertEqual(items[i].accessibilityTraits, UITabBarItem().accessibilityTraits, "\(id): no trait of the root's on the item")
            let cs = controls(r, drawing: items[i].title ?? "")
            XCTAssertFalse(cs.isEmpty, "\(id): UIKit draws a control for the item")
            XCTAssertEqual(cs.count, reference[i].count, "\(id): as many drawn controls as UIKit's own bar")
            for (k, c) in cs.enumerated() {
                XCTAssertEqual(c.isSelected, id == "progress", "\(id): selected exactly when its tab is")
                guard k < reference[i].count else { continue }
                let own = reference[i][k]
                XCTAssertEqual(c.isAccessibilityElement, own.element, "\(id): an accessibility element exactly when UIKit's own control is")
                XCTAssertEqual(c.accessibilityTraits, own.traits, "\(id): UIKit's own control's traits")
                guard c.isAccessibilityElement, own.traits.contains(.button) else { continue }
                axLoaded = true
                XCTAssertTrue(c.accessibilityTraits.contains(.button), "\(id): a button")
                XCTAssertEqual(c.accessibilityTraits.contains(.selected), id == "progress", "\(id): .selected exactly when selected")
            }
        }
        print("RootTabControllerTests: the bar's controls carry UIKit's accessibility traits here: \(axLoaded)")
    }

    /// What UIKit's own tab bar draws for `titles` with tab `selected` chosen, on this OS: for each title, each control
    /// that draws it (found as `controls` finds them), whether it is an accessibility element and its traits.
    private func plainBarControls(titles: [String], selected: Int) -> [[(element: Bool, traits: UIAccessibilityTraits)]] {
        let tbc = UITabBarController()
        var vcs: [UIViewController] = []
        for (i, t) in titles.enumerated() {
            let vc = UIViewController()
            vc.tabBarItem = UITabBarItem(title: t, image: UIImage(systemName: "circle"), tag: i)
            vcs.append(vc)
        }
        tbc.viewControllers = vcs
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        window.rootViewController = tbc
        window.makeKeyAndVisible()
        tbc.selectedIndex = selected
        tbc.view.layoutIfNeeded()
        _ = outsideOverTurns(tbc.view)
        var out: [[(element: Bool, traits: UIAccessibilityTraits)]] = []
        for t in titles {
            func draws(_ v: UIView) -> Bool {
                if let l = v as? UILabel, l.text == t { return true }
                return v.subviews.contains(where: draws)
            }
            var found: [(element: Bool, traits: UIAccessibilityTraits)] = []
            func walk(_ v: UIView) {
                if let c = v as? UIControl, draws(c) { found.append((element: c.isAccessibilityElement, traits: c.accessibilityTraits)); return }
                v.subviews.forEach(walk)
            }
            walk(tbc.tabBar)
            out.append(found)
        }
        window.isHidden = true
        window.rootViewController = nil
        return out
    }

    // MARK: 8. The fallback

    func test08Fallback() throws {
        for mode in [Mode.waiting, .native, .web] {
            let r = rig(first: "coach", mode: mode)
            r.root.setSheets(open: false)
            r.clear()
            let seq = r.root.seq
            let at = Date()
            r.root.fallBack(why: .failures, at: at)
            XCTAssertTrue(r.root.isTabBarHidden, "the bar hidden")
            XCTAssertEqual(r.root.barCalls.last?.animated, false, "without animation")
            XCTAssertEqual(r.root.coachMode, .web, "the Coach tab WEB for the rest of the scene")
            XCTAssertTrue(r.webView.superview === r.root.coachSlot.webArea, "the web view shown where it was")
            XCTAssertFalse(r.webView.isHidden)
            XCTAssertFalse(r.webView.accessibilityElementsHidden)
            XCTAssertTrue(r.nav.view.isHidden)
            XCTAssertFalse(r.root.held)
            XCTAssertEqual(r.openSections, 0)
            XCTAssertEqual(r.sections.first, true, "inside the section")
            XCTAssertTrue(r.covered.isEmpty, "covered off is the bridge's (H8)")
            XCTAssertEqual(r.posts.count, mode == .web ? 0 : 1, "VoiceOver hears the page that replaced the stack")
            XCTAssertEqual(r.shown.last, false)

            // later selections, sheets, modes and a second fallback move nothing
            r.clear()
            XCTAssertTrue(r.root.select("log", source: .page(intent: nil)) == ("coach", seq))
            r.tap("progress")
            r.root.selectedIndex = 3
            XCTAssertEqual(r.root.selected, "coach")
            XCTAssertEqual(r.root.seq, seq)
            XCTAssertTrue(r.runs.isEmpty)
            XCTAssertTrue(r.selections.isEmpty)
            XCTAssertEqual(r.root.setSheets(open: false).h, 0)
            XCTAssertTrue(r.root.isTabBarHidden, "hidden for good")
            r.root.resetSheets()
            XCTAssertTrue(r.root.isTabBarHidden, "hidden for good after a document start too")
            r.root.setHome(r.home)
            r.root.setCoachMode(.native)
            XCTAssertEqual(r.root.coachMode, .web)
            r.root.fallBack(why: .policy, at: Date())
            XCTAssertEqual(r.root.fellBack?.why, .failures, "once")
            XCTAssertTrue(r.bars.isEmpty, "no tabs.bar after the fallback")
            let d = r.root.describe()["fellBack"] as? [String: Any]
            XCTAssertEqual(d?["why"] as? String, "failures")
            XCTAssertEqual(d?["at"] as? Double, (at.timeIntervalSince1970 * 1000).rounded())
            checkInWindow(r, "after the fallback from Coach \(mode.rawValue)")
        }

        // on a web tab: the web view stays in its slot, shown; the bar hidden
        let r = rig(first: "settings", mode: .native)
        r.root.fallBack(why: .switch, at: Date())
        XCTAssertTrue(r.webView.superview === r.slot("settings").view)
        XCTAssertFalse(r.webView.isHidden)
        XCTAssertTrue(r.root.isTabBarHidden)
        XCTAssertEqual(r.root.coachMode, .web)
        XCTAssertTrue(r.posts.isEmpty, "nothing changed under VoiceOver but the bar")
    }

    /// I5 at the fallback (contract 8.5, 10.3): a native field focused on the selected Coach tab's stack (the connect
    /// screen's key field, a hub field, a field of the pushed chat) resigns before the stack hides, as it does when the
    /// tab turns WEB: no first responder stays in a hidden view, so no keys stay up over the page and nothing typed goes
    /// into a hidden field. On a web tab nothing hides, and a field in the web view keeps its focus.
    func test08bTheFallbackEndsEditingBeforeTheStackHides() throws {
        for pushed in [false, true] {
            let what = pushed ? "a field of the pushed screen" : "a field of the home"
            let r = rig(first: "coach", mode: .native)
            var host = r.home
            if pushed {
                host = UIViewController()
                r.nav.pushViewController(host, animated: false)
                r.root.view.layoutIfNeeded()
            }
            let field = UITextField(frame: CGRect(x: 20, y: 120, width: 200, height: 44))
            host.view.addSubview(field)
            XCTAssertTrue(field.becomeFirstResponder() && field.isFirstResponder, "\(what) takes focus")
            r.root.fallBack(why: .policy, at: Date())
            XCTAssertTrue(r.nav.view.isHidden, "\(what): the stack hidden")
            XCTAssertFalse(field.isFirstResponder, "\(what): resigned")
            assertNoHiddenFocus(r, "\(what), after the fallback")
            _ = outsideOverTurns(r.webView)
            assertNoHiddenFocus(r, "\(what), three turns later")
            field.removeFromSuperview()
        }

        let w = rig(first: "settings", mode: .native)
        let field = UITextField(frame: CGRect(x: 20, y: 120, width: 200, height: 44))
        w.webView.addSubview(field)
        XCTAssertTrue(field.becomeFirstResponder() && field.isFirstResponder, "a web field takes focus")
        w.root.fallBack(why: .switch, at: Date())
        XCTAssertTrue(field.isFirstResponder, "a web tab: nothing hides, the page keeps its focus")
        assertNoHiddenFocus(w, "a web tab, after the fallback")
        field.resignFirstResponder()
        field.removeFromSuperview()
    }

    // MARK: 9. VoiceOver and the other routes in

    func test09RoutesIn() throws {
        let r = rig(mode: .native)
        guard let progress = tabControl(r, "progress") else {
            throw XCTSkip("this host draws no control for the bar's items (the probe's tapTab finds them in the app)")
        }
        XCTAssertFalse(progress.accessibilityActivate(), "accessibilityActivate() selects nothing on the glass bar (delta 14.2)")
        XCTAssertEqual(r.root.selected, "log")
        XCTAssertTrue(r.runs.isEmpty)
        progress.sendActions(for: .touchUpInside)
        XCTAssertEqual(r.root.selected, "progress", "the control's own action runs the funnel")
        XCTAssertEqual(r.runs.count, 1, "once")
        XCTAssertEqual(r.runs.last?.source, .tap)
        XCTAssertEqual(r.root.strays, 0, "no stray")

        let coach = try XCTUnwrap(tabControl(r, "coach"))
        coach.sendActions(for: .touchUpInside)
        XCTAssertEqual(r.root.selected, "coach")
        XCTAssertEqual(r.runs.count, 2)
        let again = try XCTUnwrap(tabControl(r, "coach"))
        again.sendActions(for: .touchUpInside)
        XCTAssertEqual(r.runs.count, 3, "a re-tap through the control")
        XCTAssertEqual(r.selections.last?.again, true)
        XCTAssertEqual(r.root.strays, 0)
        checkInWindow(r, "the routes in")
    }

    func test09VoiceOver() async throws {
        let r = rig(mode: .native)
        // entering a NATIVE Coach tab posts at once, with the stack's top view
        r.tap("coach")
        XCTAssertEqual(r.posts.count, 1)
        XCTAssertTrue(r.posts.first === r.home.view, "the stack's top view")
        XCTAssertTrue(r.events.firstIndex(of: "post")! < r.events.lastIndex(of: "section off")!, "in the run's turn")

        // a tap to a web tab posts nothing in its own turn, then the web view at announceWeb(seq)
        r.clear()
        r.tap("progress")
        XCTAssertTrue(r.posts.isEmpty, "nothing until the page has drawn the tab")
        let s = r.root.seq
        r.root.announceWeb(seq: s)
        XCTAssertEqual(r.posts.count, 1)
        XCTAssertTrue(r.posts.first === r.webView)
        r.root.announceWeb(seq: s)
        XCTAssertEqual(r.posts.count, 1, "once")

        // an announceWeb for a seq a newer run replaced posts nothing
        r.clear()
        r.tap("settings")
        let s1 = r.root.seq
        r.root.select("log", source: .deepLink(share: false))
        let s2 = r.root.seq
        r.root.announceWeb(seq: s1)
        XCTAssertTrue(r.posts.isEmpty, "a newer run replaced it")
        r.tap("log")
        XCTAssertEqual(r.root.seq, s2 + 1, "a re-tap")
        r.root.announceWeb(seq: s2 + 1)
        XCTAssertTrue(r.posts.isEmpty, "a re-tap posts nothing of its own")
        r.root.announceWeb(seq: s2)
        XCTAssertEqual(r.posts.count, 1, "the deep link's run, still the newest move, is heard")

        // a page run to a web tab posts once at its end
        r.clear()
        r.root.select("settings", source: .page(intent: nil))
        XCTAssertEqual(r.posts.count, 1)
        XCTAssertTrue(r.posts.first === r.webView)
        r.root.announceWeb(seq: r.root.seq)
        XCTAssertEqual(r.posts.count, 1, "once")

        // a stray to a web tab waits for its tabs.select like a tap
        r.clear()
        r.root.selectedIndex = 1
        XCTAssertTrue(r.posts.isEmpty)
        r.root.announceWeb(seq: r.root.seq)
        XCTAssertEqual(r.posts.count, 1)

        // a held entry: nothing at the entry, the top view when the hold runs out
        r.clear()
        r.root.holdBudget = 0.2
        r.root.select("coach", source: .page(intent: "chat"))
        XCTAssertTrue(r.root.held)
        XCTAssertTrue(r.posts.isEmpty, "held: nothing yet")
        let ended = try await until { !r.root.held }
        XCTAssertTrue(ended)
        XCTAssertEqual(r.posts.count, 1, "heard when the hold ends")
        XCTAssertTrue(r.posts.first === r.home.view)
        XCTAssertEqual(r.shown.last, true, "ScreenHost follows (markers, anchor)")

        // a hold a push ends posts nothing of the root's (ScreenHost announces the chat)
        r.root.select("log", source: .page(intent: nil))
        r.clear()
        r.root.select("coach", source: .deepLink(share: true))
        XCTAssertTrue(r.root.held)
        r.root.releaseHold()
        XCTAssertFalse(r.root.held)
        XCTAssertTrue(r.posts.isEmpty, "releaseHold() posts nothing")

        // a WEB Coach tab is a web destination; a WAITING one posts its ground
        let w = rig(mode: .web)
        w.tap("coach")
        XCTAssertTrue(w.posts.isEmpty)
        w.root.announceWeb(seq: w.root.seq)
        XCTAssertTrue(w.posts.first === w.webView)
        let g = rig(mode: .waiting)
        g.tap("coach")
        XCTAssertEqual(g.posts.count, 1)
        XCTAssertTrue(g.posts.first === g.root.coachSlot.waiting.view, "the WAITING ground")
        // turning NATIVE on the selected tab posts the home, turning WEB the page
        g.clear()
        g.root.setHome(g.home)
        XCTAssertTrue(g.posts.last === g.home.view)
        g.root.setCoachMode(.web)
        XCTAssertTrue(g.posts.last === g.webView)
        XCTAssertEqual(g.posts.count, 2)
    }

    /// Contract 8.1 step 7, D45, I17: the newest move into a web tab that VoiceOver has not heard is `pendingWebAnnounce`
    /// (the bridge posts it after a hello for a run whose `tabs.select` no document answered); one that the scene's
    /// fallback overtakes is still heard once the page has drawn the tab (the fallback changes no selection), and once.
    func test09bAnUnheardWebMoveIsPendingAndSurvivesTheFallback() throws {
        let r = rig(mode: .native)
        XCTAssertNil(r.root.pendingWebAnnounce, "the first frame waits for nobody")
        r.tap("progress")
        let s = r.root.seq
        XCTAssertEqual(r.root.pendingWebAnnounce, s)
        r.root.announceWeb(seq: s)
        XCTAssertNil(r.root.pendingWebAnnounce, "heard")
        r.tap("settings")
        r.tap("coach")
        XCTAssertNil(r.root.pendingWebAnnounce, "a NATIVE Coach tab is heard at once: nothing waits")
        r.root.select("log", source: .page(intent: nil))
        XCTAssertNil(r.root.pendingWebAnnounce, "a page run is heard at its end")

        r.clear()
        r.tap("progress")
        let p = r.root.seq
        r.root.fallBack(why: .failures, at: Date())
        XCTAssertTrue(r.posts.isEmpty, "the page has not drawn Progress yet")
        XCTAssertEqual(r.root.pendingWebAnnounce, p, "still waiting after the fallback")
        r.root.announceWeb(seq: p)
        XCTAssertEqual(r.posts.count, 1, "heard once the page has drawn it")
        XCTAssertTrue(r.posts.first === r.webView)
        r.root.announceWeb(seq: p)
        XCTAssertEqual(r.posts.count, 1, "once")
        XCTAssertNil(r.root.pendingWebAnnounce)
    }

#if DEBUG
    /// Contract 15.3 (a funnel run's event says when its `.screenChanged` was posted) and 8.1 step 7 ("a re-tap posts
    /// nothing of its own"; the H11 review): every post names the run whose step 7 it is, never the root's seq at the
    /// post. A tap to a web tab, then the owner's re-tap before the page has drawn it: the move is heard under its own
    /// seq once its page answers, though the re-tap took the next one. A NATIVE Coach tab entered: its run, at once; a
    /// hold that runs out: the run that entered; the Coach tab's mode turning under the owner, and the fallback: no run.
    func test09cEachScreenChangeNamesTheRunItBelongsTo() async throws {
        let r = rig(mode: .native)
        var heard: [(run: Int?, why: String, argument: AnyObject)] = []
        r.root.onScreenChanged = { argument, run, why in heard.append((run, why, (argument as AnyObject?) ?? NSNull())) }

        r.tap("progress")
        let move = r.root.seq
        r.tap("progress")
        XCTAssertEqual(r.root.seq, move + 1, "the re-tap took the next seq")
        XCTAssertTrue(heard.isEmpty, "nothing heard before the page has drawn Progress, nothing for the re-tap")
        r.root.announceWeb(seq: move + 1)
        XCTAssertTrue(heard.isEmpty, "the re-tap's answer: nothing of its own")
        r.root.announceWeb(seq: move)
        XCTAssertEqual(heard.count, 1)
        XCTAssertEqual(heard.last?.run, move, "the move's run, though the root's seq is the re-tap's (\(r.root.seq))")
        XCTAssertEqual(heard.last?.why, "run")
        XCTAssertTrue(heard.last?.argument === r.webView)
        XCTAssertEqual(r.posts.count, 1, "the post itself, as before")

        r.tap("coach")
        XCTAssertEqual(heard.last?.run, r.root.seq, "a NATIVE Coach tab: its own run, at once")
        XCTAssertEqual(heard.last?.why, "run")
        XCTAssertTrue(heard.last?.argument === r.home.view)

        r.tap("log")
        r.root.holdBudget = 0.2
        r.root.select("coach", source: .page(intent: "chat"))
        let entered = r.root.seq
        XCTAssertTrue(r.root.held)
        r.tap("coach")
        XCTAssertEqual(r.root.seq, entered + 1, "a re-tap while held")
        let ended = try await until { !r.root.held }
        XCTAssertTrue(ended)
        XCTAssertEqual(heard.last?.run, entered, "the hold ran out: the run that entered, not the re-tap")
        XCTAssertEqual(heard.last?.why, "hold")

        r.root.setCoachMode(.web)
        XCTAssertNil(heard.last?.run, "the mode turned: no run made it")
        XCTAssertEqual(heard.last?.why, "mode")
        XCTAssertTrue(heard.last?.argument === r.webView)
        r.root.setHome(r.home)
        XCTAssertEqual(heard.last?.why, "mode")
        XCTAssertTrue(heard.last?.argument === r.home.view)
        let before = heard.count
        r.root.fallBack(why: .failures, at: Date())
        XCTAssertEqual(heard.count, before + 1)
        XCTAssertNil(heard.last?.run, "the fallback: no run made it")
        XCTAssertEqual(heard.last?.why, "fallback")
        XCTAssertEqual(heard.count, r.posts.count, "one report per post")
    }
#endif

    // MARK: 10. The status bar

    func test10StatusBar() throws {
        for look in [Self.heavy, Self.lime] {
            let r = rig(first: "coach", look: look)
            XCTAssertTrue(r.statusController() === r.root.coachSlot.waiting, "WAITING: the ground decides")
            XCTAssertEqual(r.statusController().preferredStatusBarStyle, look.paper ? .darkContent : .lightContent, "the room's style")
            r.root.select("log", source: .page(intent: nil))
            XCTAssertTrue(r.statusController() === r.web, "a web slot: the web controller")
            r.root.setHome(r.home)
            r.root.select("coach", source: .page(intent: nil))
            XCTAssertTrue(r.statusController() === r.home, "NATIVE: the stack's top")
            let chat = UIViewController()
            r.nav.pushViewController(chat, animated: false)
            XCTAssertTrue(r.statusController() === chat, "the pushed chat")
            r.nav.popViewController(animated: false)
            r.root.setCoachMode(.web)
            XCTAssertTrue(r.statusController() === r.web, "WEB: the web controller")
        }
    }

    // MARK: 11. The hold

    func test11Hold() async throws {
        let r = rig(mode: .native)
        r.root.holdBudget = 0.25
        let entries: [(String, RootTabController.Source, Bool)] = [
            ("a page selection for the chat", .page(intent: "chat"), false),
            ("a page selection for setup", .page(intent: "intake"), false),
            ("a warm share", .deepLink(share: true), false),
            ("a tap while the model resumes", .tap, true),
            ("a deep link while the model resumes", .deepLink(share: false), true),
        ]
        for (name, source, resume) in entries {
            for ending in ["release", "time"] {
                r.tap("log")
                r.clear()
                r.root.coachResume = resume
                if source == .tap { r.tap("coach") } else { r.root.select("coach", source: source) }
                XCTAssertTrue(r.root.held, "\(name): held")
                XCTAssertEqual(r.home.view.alpha, 0, "\(name): no hub on top of the selected tab while held")
                XCTAssertEqual((r.root.describe()["coach"] as? [String: Any])?["held"] as? Bool, true)
                XCTAssertTrue(r.posts.isEmpty, "\(name): nothing heard while held")
                if ending == "release" {
                    r.root.releaseHold()
                    XCTAssertTrue(r.posts.isEmpty, "\(name): a hold the push ends is ScreenHost's to announce")
                } else {
                    let ended = try await until { !r.root.held }
                    XCTAssertTrue(ended, "\(name): the hold runs out")
                    XCTAssertTrue(r.posts.last === r.home.view, "\(name): the hub heard when the hold runs out")
                }
                XCTAssertFalse(r.root.held, "\(name), \(ending): the hold ended")
                XCTAssertEqual(r.home.view.alpha, 1, "\(name), \(ending): the hub shows")
                r.root.coachResume = false
            }
        }

        // nothing held: a plain tap, a start link, a page selection without intent
        let plain: [(String, RootTabController.Source)] = [("a tap", .tap), ("a start link", .deepLink(share: false)),
                                                           ("a page selection", .page(intent: nil))]
        for (name, source) in plain {
            r.tap("log")
            if source == .tap { r.tap("coach") } else { r.root.select("coach", source: source) }
            XCTAssertFalse(r.root.held, "\(name): nothing held")
            XCTAssertEqual(r.home.view.alpha, 1)
        }

        // nothing held with the chat pushed
        r.tap("log")
        let chat = UIViewController()
        r.nav.pushViewController(chat, animated: false)
        r.root.coachResume = true
        r.root.select("coach", source: .page(intent: "chat"))
        XCTAssertFalse(r.root.held, "the chat pushed: nothing held")
        r.root.coachResume = false
        r.nav.popViewController(animated: false)

        // nothing held on a WAITING or a WEB Coach tab
        for mode in [Mode.waiting, .web] {
            let w = rig(mode: mode)
            w.root.coachResume = true
            w.root.select("coach", source: .page(intent: "chat"))
            XCTAssertFalse(w.root.held, "Coach \(mode.rawValue): nothing held")
        }

        // leaving Coach, turning WEB and the fallback drop a hold, with no word to VoiceOver about the hub
        for drop in ["leave", "web", "fallback"] {
            r.tap("log")
            if r.root.coachMode == .web { r.root.setHome(r.home) }
            r.root.select("coach", source: .page(intent: "chat"))
            XCTAssertTrue(r.root.held, "\(drop): held first")
            r.clear()
            switch drop {
            case "leave": r.tap("log")
            case "web": r.root.setCoachMode(.web)
            default: r.root.fallBack(why: .page, at: Date())
            }
            XCTAssertFalse(r.root.held, "\(drop) drops the hold")
            XCTAssertEqual(r.home.view.alpha, 1)
            XCTAssertFalse(r.posts.contains { $0 === r.home.view }, "\(drop): the hub is not announced")
        }
        try await Task.sleep(nanoseconds: UInt64(0.5 * 1_000_000_000))
        XCTAssertFalse(r.posts.contains { $0 === r.home.view }, "a dropped hold's time runs out silently")
    }

    // MARK: 12. Stress

    /// 500 random funnel runs (taps, page and deep-link selections, strays), with Coach turning NATIVE and WEB and the
    /// sheets opening and closing among them: never out of the window, sampled as case 1 samples.
    func test12Stress() throws {
        let r = rig(mode: .native)
        var rng = SplitMix(seed: 61)
        var moved = 0
        for i in 0..<500 {
            let tab = ShellTabs.ids[Int(rng.next() % 4)]
            let way = Way.allCases[Int(rng.next() % 4)]
            switch rng.next() % 10 {
            case 0: r.root.setCoachMode(r.root.coachMode == .web ? .native : .web)
            case 1: r.root.setSheets(open: !r.root.sheetsOpen)
            default: break
            }
            if r.root.coachMode == .web, rng.next() % 3 == 0 { r.root.setHome(r.home) }
            let before = r.root.selected
            drive(r, way, to: tab)
            if before != tab { moved += 1 }
            XCTAssertEqual(r.root.selected, tab, "run \(i)")
            checkInWindow(r, "run \(i): \(way) \(before) -> \(tab)")
        }
        XCTAssertGreaterThan(moved, 300)
        XCTAssertEqual(r.openSections, 0)
    }

    // MARK: 13. The first frame on Coach

    func test13FirstFrameOnCoach() throws {
        let frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        let webView = RecordingWebView(frame: frame)
        let web = StandInWebController(webView: webView)
        web.loadViewIfNeeded()
        let root = RootTabController(web: web, webView: webView, first: "coach", look: Self.heavy)
        XCTAssertEqual(root.selected, "coach")
        XCTAssertEqual(root.coachMode, .waiting)
        XCTAssertTrue(webView.superview === root.coachSlot.webArea, "placed in the Coach slot at the end of init")
        XCTAssertTrue(web.parent === root.coachSlot)
        XCTAssertTrue(webView.isHidden)
        XCTAssertTrue(webView.accessibilityElementsHidden)
        XCTAssertEqual(root.funnelRuns.map(\.source), [.initial])
        XCTAssertEqual(root.seq, 0)

        let window = UIWindow(frame: frame)
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        window.rootViewController = root
        window.makeKeyAndVisible()
        root.view.layoutIfNeeded()
        XCTAssertTrue(webView.window === window, "in the window in the turn the root became the window's root")
        XCTAssertTrue(webView.isHidden)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: webView), 0)
        XCTAssertEqual(RecordingWebView.moves.filter { $0.view == webView.serial }.map(\.intoWindow), [true])
        webView.live = false
        window.isHidden = true
    }

    // MARK: 14. Modes per scene, describe

    func test14ModesPerScene() throws {
        let r = rig(first: "coach")
        XCTAssertEqual(r.root.coachMode, .waiting)
        XCTAssertEqual((r.root.describe()["coach"] as? [String: Any])?["root"] as? String, "waiting")
        r.root.setHome(r.home)
        XCTAssertEqual(r.root.coachMode, .native, "WAITING turns NATIVE")
        XCTAssertEqual(r.covered, [true], "the selected tab turning NATIVE covers the page")
        r.root.setCoachMode(.waiting)
        XCTAssertEqual(r.root.coachMode, .native, "and never back")
        r.root.setCoachMode(.web)
        XCTAssertEqual(r.root.coachMode, .web)
        XCTAssertEqual(r.covered, [true, false], "turning WEB uncovers it")
        XCTAssertFalse(r.webView.isHidden)
        r.root.setCoachMode(.waiting)
        XCTAssertEqual(r.root.coachMode, .web, "WEB never turns WAITING")
        r.root.homeRoute = { "hub" }
        r.root.setHome(r.home)
        XCTAssertEqual(r.root.coachMode, .native, "WEB turns NATIVE again on setHome")
        XCTAssertTrue(r.webView.isHidden)
        XCTAssertEqual((r.root.describe()["coach"] as? [String: Any])?["root"] as? String, "hub")
        XCTAssertEqual(r.nav.viewControllers.first, r.home)

        let w = rig()
        w.root.setCoachMode(.native)
        XCTAssertEqual(w.root.coachMode, .waiting, "NATIVE needs a home")
        w.root.setCoachMode(.web)
        XCTAssertEqual(w.root.coachMode, .web, "WAITING turns WEB")
        w.root.setCoachMode(.waiting)
        XCTAssertEqual(w.root.coachMode, .web)
        XCTAssertTrue(w.covered.isEmpty, "Coach not selected: nothing to cover")
        w.root.setHome(w.home)
        XCTAssertEqual(w.root.coachMode, .native)
        XCTAssertTrue(w.covered.isEmpty, "Coach not selected: nothing to cover")
        XCTAssertEqual(w.shown, [false, false], "ScreenHost hears every mode change (Coach not shown)")

        // describe: every field of contract 15.3, at most 50 runs, one onFunnelRun per run
        r.clear()
        var made = 0
        for i in 0..<60 {
            r.root.select(ShellTabs.ids[i % 4], source: i % 2 == 0 ? .tap : .page(intent: nil))
            made += 1
        }
        XCTAssertEqual(r.runs.count, made, "onFunnelRun once per run")
        let d = r.root.describe()
        XCTAssertTrue(JSONSerialization.isValidJSONObject(d), "describe() serialises")
        for key in ["kind", "fellBack", "selected", "seq", "web", "bar", "coach", "sheetsOpen", "strays", "runs"] {
            XCTAssertNotNil(d[key], "describe().\(key)")
        }
        XCTAssertEqual(d["kind"] as? String, "tabs")
        XCTAssertTrue(d["fellBack"] is NSNull)
        let web = try XCTUnwrap(d["web"] as? [String: Any])
        for key in ["slot", "inWindow", "hidden", "a11yHidden", "frame", "safeBottom"] { XCTAssertNotNil(web[key], "web.\(key)") }
        let bar = try XCTUnwrap(d["bar"] as? [String: Any])
        for key in ["hidden", "h", "safe", "rev", "frame", "slotInset", "tint", "style", "minimize"] { XCTAssertNotNil(bar[key], "bar.\(key)") }
        XCTAssertEqual(bar["minimize"] as? String, "never")
        XCTAssertEqual(bar["style"] as? String, "light")
        XCTAssertEqual(bar["tint"] as? String, Self.heavy.tint.css)
        let coach = try XCTUnwrap(d["coach"] as? [String: Any])
        for key in ["mode", "root", "pushed", "depth", "interactivePop", "held"] { XCTAssertNotNil(coach[key], "coach.\(key)") }
        let runs = try XCTUnwrap(d["runs"] as? [[String: Any]])
        XCTAssertEqual(runs.count, 50, "the last 50 runs")
        for key in ["source", "from", "to", "seq", "moved", "t0", "t1"] { XCTAssertNotNil(runs.last?[key], "runs[].\(key)") }
        XCTAssertEqual(runs.last?["seq"] as? Int, r.root.seq)
        XCTAssertEqual(d["seq"] as? Int, r.root.seq)
        XCTAssertEqual(web["slot"] as? String, r.root.selected)
    }

    // MARK: 15. The native Settings tab

    /// The web view as Capacitor leaves it once its first load is over: opaque.
    private func dress(_ r: RootRig) {
        r.webView.isOpaque = true
    }

    private func assertOwnGround(_ r: RootRig, _ what: String, line: UInt = #line) {
        let ground = TabBarLook.background(r.root.look)
        XCTAssertTrue(r.webView.isOpaque, "\(what): opaque", line: line)
        XCTAssertEqual(r.webView.backgroundColor, ground, "\(what): the room's ground", line: line)
        XCTAssertEqual(r.webView.scrollView.backgroundColor, ground, "\(what): and its scroll view's", line: line)
        XCTAssertNotEqual(r.webView.underPageBackgroundColor?.cgColor.alpha, 0, "\(what): and WebKit's under the page", line: line)
    }

    private func assertClear(_ r: RootRig, _ what: String, line: UInt = #line) {
        XCTAssertFalse(r.webView.isOpaque, "\(what): not opaque", line: line)
        XCTAssertEqual(r.webView.backgroundColor, .clear, what, line: line)
        XCTAssertEqual(r.webView.scrollView.backgroundColor, .clear, what, line: line)
        XCTAssertEqual(r.webView.underPageBackgroundColor?.cgColor.alpha, 0, what, line: line)
    }

    /// The list is what the owner sees and touches in the middle of the screen (nil: the page is).
    private func assertTop(_ r: RootRig, list: Bool, _ what: String, line: UInt = #line) {
        let hit = r.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)
        let view: UIView = list ? r.settings.view : r.webView
        XCTAssertTrue(hit?.isDescendant(of: view) == true, "\(what): a touch reaches \(list ? "the list" : "the page"), not \(String(describing: hit))", line: line)
        XCTAssertEqual(r.webView.isHidden, list, what, line: line)
        XCTAssertEqual(r.webView.accessibilityElementsHidden, list, what, line: line)
    }

    /// What the list draws as it comes on screen is its own to answer for: by then its marker stands and the bar's section
    /// has ended, so a death there turns Settings off at the next launch and leaves the bar and the Coach tab alone. The
    /// owner's tap on the tab, from Log and from the native Coach tab (whose marker goes first), and the tab turning NATIVE
    /// while it is the one selected. Under one of the page's sheets (the web Settings' own switch) the list is not what
    /// covers the page: it has no marker, and nothing is turned off.
    func test15ADeathWhileTheListComesOnScreenTurnsOnlySettingsOff() throws {
        final class Spy: UIView {
            var drawn: (() -> Void)?
            override func layoutSubviews() {
                super.layoutSubviews()
                drawn?()
            }
        }
        FPFonts.register()
        let fm = FileManager.default
        for what in ["a tap on Log", "a tap on Coach", "the selected tab turns NATIVE", "the selected tab turns NATIVE under a sheet"] {
            let selected = what.hasPrefix("the selected tab"), under = what.hasSuffix("under a sheet")
            let base = fm.temporaryDirectory.appendingPathComponent("fp-first-\(UUID().uuidString)", isDirectory: true)
            let then = base.appendingPathExtension("then")
            try fm.createDirectory(at: base, withIntermediateDirectories: true)
            defer { for u in [base, then] { try? fm.removeItem(at: u) } }
            let r = rig()
            let host = SettingsHost(shellBuild: "65", pageBuild: "P1", folder: base) { true }
            let bar = try XCTUnwrap(SectionMarker(folder: base, piece: .tabs))
            XCTAssertTrue(bar.begin(shell: "65", page: "P1"))
            r.root.hooks.section = { $0 ? bar.enter() : bar.leave() }
            r.root.hooks.nativeShown = { host.shown($1) }
            r.root.hooks.visitChanged = { host.visit($1) }
            let screens = ScreenHost(presenter: r.root, webView: r.webView, shellBuild: "65", pageBuild: "P1", markerFolder: base,
                                     coach: CoachStore(draft: CoachComposerDraft(defaults: nil)))
            screens.isActive = { true }
            screens.attachStack(r.root.coachSlot.nav, state: StackState(
                selected: { r.root.selected == "coach" }, native: { r.root.coachMode == .native }, held: { r.root.held },
                releaseHold: { r.root.releaseHold() }, setHome: { r.root.setHome($0) }))
            r.root.hooks.coachShown = { _ in screens.selectionChanged() }
            defer {
                r.root.hooks = RootTabController.Hooks()
                host.tearDown()
                screens.tearDown()
            }
            XCTAssertTrue(host.update(SettingsFixtures.model(SettingsFixtures.State())))
            XCTAssertTrue(host.present(in: r.root))
            if selected {
                host.dismiss()
                r.tap("settings")
                r.root.setSheets(open: under)
            } else if what == "a tap on Coach" {
                screens.update("coachHome", model: try CoachHomeViewTests.model(CoachHomeViewTests.hubJSON()))
                XCTAssertTrue(screens.present("coachHome"))
                r.tap("coach")
                XCTAssertEqual(ScreenMarkers(folder: base).found(defaultShell: "65").compactMap { $0.1?.line }, ["presenting coachHome@P1 shell 65"], what)
            }
            let list = try XCTUnwrap((r.root.native["settings"]?.slot.content as? UINavigationController)?.viewControllers.first)
            list.loadViewIfNeeded()
            let spy = Spy(frame: list.view.bounds)
            list.view.addSubview(spy)
            var inside: Bool?
            spy.drawn = {
                guard inside == nil, spy.window != nil, !inHiddenView(spy) else { return }
                inside = bar.isInside
                try? fm.copyItem(at: base, to: then)
            }
            if selected { XCTAssertTrue(host.present(in: r.root)) } else { r.tap("settings") }
            XCTAssertEqual(inside, false, "\(what): the list draws outside the bar's section")
            XCTAssertFalse(bar.isInside, "\(what): and nothing is left open")
            // what the next launch reads, had the app died at that drawing
            let found = ScreenMarkers(folder: then).found(defaultShell: "65").compactMap(\.1) + SectionMarker.stale(folder: then).map(\.1)
            XCTAssertEqual(found.map(\.line), under ? [] : ["presenting settings@P1 shell 65"], what)
            var book = BreakerBook()
            book.recordStaleMarkers(found, at: Date())
            let next = ScreenGate.evaluate(binary: ["coach", "coachHome", "settings", "tabs"], deviceOff: [], policy: Policy(), book: book, shellBuild: "65", pageBuild: "P1",
                                           tabsRoot: book.disabled(piece: "tabs", shell: "65", page: "P1") == nil, os: 27)
            XCTAssertEqual(next.on.sorted(), under ? ["coach", "coachHome", "settings", "tabs"] : ["coach", "coachHome", "tabs"], what)
            r.tap("log")
            XCTAssertTrue(ScreenMarkers(folder: base).found(defaultShell: "65").isEmpty, "\(what): the list left the screen")
        }
    }

    /// Without native Settings the slot is a web tab's: nothing of it is in the tree and the web view keeps its ground.
    func test15SettingsStaysTheWebTabUntilItsStackIsInstalled() throws {
        let r = rig()
        dress(r)
        r.root.setMode(.native, for: "settings")
        XCTAssertEqual(r.root.mode(of: "settings"), .web, "NATIVE needs its content")
        r.tap("settings")
        XCTAssertTrue(r.webView.superview === r.slot("settings").view)
        XCTAssertEqual(r.slot("settings").view.subviews.count, 1, "the web view and nothing else")
        XCTAssertTrue(r.statusController() === r.web)
        XCTAssertTrue(r.covered.isEmpty)
        r.root.setSheets(open: true)
        XCTAssertTrue(r.visits.isEmpty, "a sheet on a web tab is no visit")
        r.root.setSheets(open: false)
        assertOwnGround(r, "a web Settings")
        r.root.install(r.settings, for: "settings")
        XCTAssertEqual(r.root.mode(of: "settings"), .web, "installed: still the page's")
        assertTop(r, list: false, "installed, WEB")
        XCTAssertNil(try XCTUnwrap(r.root.native["settings"]).slot.ground.superview, "no ground of the shell's under the bar on a web tab")
    }

    func test15CoveredIsSaidOncePerCoveringAndNeverBetweenNativeTabs() throws {
        let r = rig(mode: .native, settings: .native)
        for tab in ["settings", "coach", "settings", "log"] { r.tap(tab) }
        XCTAssertEqual(r.covered, [true, false], "Log, Settings, Coach, Settings, Log")
        XCTAssertEqual(r.events.filter { $0.hasPrefix("covered") || $0.hasPrefix("selected") },
                       ["covered on", "selected settings 1 tap", "selected coach 2 tap", "selected settings 3 tap", "covered off", "selected log 4 tap"],
                       "said before the native screen shows and once it has gone")
        r.clear()
        r.tap("settings")
        r.root.setSheets(open: true)
        r.root.setSheets(open: false)
        XCTAssertEqual(r.covered, [true, false, true], "a visit uncovers the page")
        XCTAssertEqual(r.visits, [true, false])
        r.clear()
        r.root.setMode(.web, for: "settings")
        XCTAssertEqual(r.covered, [false], "WEB under the owner")
        XCTAssertTrue(r.posts.last === r.webView, "VoiceOver hears the page")
        r.root.setMode(.native, for: "settings")
        XCTAssertEqual(r.covered, [false, true], "and NATIVE again")
        XCTAssertTrue(r.posts.last === r.list.view, "VoiceOver hears the list")
        r.clear()
        r.tap("log")
        r.clear()
        r.root.setMode(.web, for: "settings")
        r.root.setMode(.native, for: "settings")
        XCTAssertTrue(r.events.isEmpty, "not selected: nothing to say")
        XCTAssertEqual(r.openSections, 0)
    }

    func test15AVisitShowsThePageOverTheListAndTakesTheBarDownInOneTurn() async throws {
        let r = rig(settings: .native)
        dress(r)
        r.tap("settings")
        r.root.view.layoutIfNeeded()
        assertTop(r, list: true, "native")
        assertClear(r, "native, hidden")
        XCTAssertTrue(r.posts.last === r.list.view)
        let kept = r.settings.view.safeAreaInsets.bottom
        XCTAssertEqual(kept, CGFloat(r.cover()), "the list keeps clear of the bar")
        let field = UITextField(frame: CGRect(x: 20, y: 120, width: 200, height: 44))
        r.list.view.addSubview(field)
        XCTAssertTrue(field.becomeFirstResponder())
        r.clear()
        let bar = r.root.setSheets(open: true)
        XCTAssertTrue(r.root.visit)
        XCTAssertEqual(bar.h, 0, "the answer's numbers are the hidden bar's")
        XCTAssertTrue(r.root.isTabBarHidden)
        assertTop(r, list: false, "in a visit")
        assertClear(r, "in a visit")
        XCTAssertTrue(r.settings.view.accessibilityElementsHidden, "VoiceOver leaves the list")
        XCTAssertFalse(r.settings.view.isHidden, "the list stays drawn")
        XCTAssertFalse(field.isFirstResponder, "no keys of the list's over the sheet")
        XCTAssertEqual(r.settings.view.safeAreaInsets.bottom, kept, "the list does not move as the bar goes")
        XCTAssertEqual(r.events.last, "visit on", "last of all: \(r.events)")
        checkInWindow(r, "a visit began")
        XCTAssertEqual(r.settings.view.safeAreaInsets.bottom, kept, "nor later")
        r.clear()
        r.root.setSheets(open: false)
        XCTAssertFalse(r.root.visit)
        assertTop(r, list: true, "after the visit")
        XCTAssertFalse(r.settings.view.accessibilityElementsHidden)
        XCTAssertFalse(r.root.isTabBarHidden)
        XCTAssertEqual(r.settings.view.safeAreaInsets.bottom, kept, "nor as it comes back")
        XCTAssertEqual(r.events.first, "covered on")
        XCTAssertEqual(r.events.last, "visit off")
        XCTAssertTrue(r.posts.isEmpty, "the list puts VoiceOver back on its row itself")
        checkInWindow(r, "a visit ended")
        try await settleSections(r)
    }

    /// A list scrolled to its very end has no room to spare: with the room for the bar taken away before the bar was back,
    /// closing a sheet of the page's let the whole list slide down by the bar's height and left its foot behind the bar
    /// (seen by real taps on 22 Dec). With and without the show's animation, and when a new document ends the visit.
    func test15AListAtItsEndStaysWhereItStoodThroughAVisit() throws {
        final class Rows: NSObject, UITableViewDataSource {
            func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 60 }
            func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell { UITableViewCell() }
        }
        let rows = Rows()
        for still in [false, true] {
            let how = still ? "still" : "animated"
            let r = rig(settings: .native)
            r.reduceMotion = still
            let list = r.list.tableView!
            list.rowHeight = 60
            list.estimatedRowHeight = 0
            list.dataSource = rows
            r.tap("settings")
            r.root.view.layoutIfNeeded()
            let room = list.adjustedContentInset.bottom
            XCTAssertEqual(room, CGFloat(r.cover()), "the list keeps clear of the bar")
            let end = list.contentSize.height - list.bounds.height + room
            list.contentOffset.y = end
            var places: [CGFloat] = []
            let watch = list.observe(\.contentOffset, options: [.new]) { t, _ in MainActor.assumeIsolated { places.append(t.contentOffset.y) } }
            for close in ["the sheet closed", "a new document"] {
                r.root.setSheets(open: true)
                checkInWindow(r, "a visit from the list's end")
                XCTAssertEqual(list.contentOffset.y, end, accuracy: 0.5, "in the visit (\(how))")
                if close == "the sheet closed" { r.root.setSheets(open: false) } else { r.root.resetSheets() }
                checkInWindow(r, close)
                XCTAssertEqual(list.contentOffset.y, end, accuracy: 0.5, "\(close) (\(how))")
                XCTAssertEqual(list.adjustedContentInset.bottom, room, accuracy: 0.5, "\(close): the bar's own room again, no more (\(how))")
            }
            watch.invalidate()
            XCTAssertEqual(places.filter { abs($0 - end) > 0.5 }, [], "it never moved in between (\(how))")
        }
    }

    /// A tab change with the page's sheet open: every web tab has the ordinary page, shown and with its own ground once
    /// the page has drawn it; back on Settings the visit goes on.
    func test15LeavingAVisitGivesEveryWebTabTheOrdinaryPage() throws {
        for coach in [Mode.native, .web] {
            let r = rig(mode: coach, settings: .native)
            dress(r)
            for tab in ["log", "progress", "coach"] {
                let what = "\(tab), Coach \(coach.rawValue)"
                r.root.select("settings", source: .page(intent: nil))
                r.root.setSheets(open: true)
                r.clear()
                r.root.select(tab, source: .page(intent: nil))
                XCTAssertFalse(r.root.visit, what)
                XCTAssertEqual(r.visits, [false], what)
                let sel = try XCTUnwrap(r.events.firstIndex { $0.hasPrefix("selected") })
                XCTAssertLessThan(sel, try XCTUnwrap(r.events.firstIndex(of: "visit off")), "\(what): the tab is left first")
                assertClear(r, "\(what), the page not yet drawn")
                r.root.webDrawn(seq: r.root.seq - 1)
                assertClear(r, "\(what), an older answer")
                r.root.webDrawn(seq: r.root.seq)
                assertOwnGround(r, what)
                let native = tab == "coach" && coach == .native
                XCTAssertEqual(r.webView.isHidden, native, what)
                XCTAssertEqual(r.root.isTabBarHidden, !native, "\(what): the page's sheet is still open")
                XCTAssertEqual(r.covered, native ? [true] : [], what)
                r.clear()
                r.root.select("settings", source: .page(intent: nil))
                XCTAssertTrue(r.root.visit, "\(what): and back")
                XCTAssertEqual(r.visits, [true], what)
                assertTop(r, list: false, "\(what): and back")
                assertClear(r, "\(what): and back")
                r.root.setSheets(open: false)
                r.root.view.layoutIfNeeded()
                XCTAssertEqual(r.settings.view.safeAreaInsets.bottom, CGFloat(r.cover()), what)
                r.root.select("log", source: .page(intent: nil))
                r.root.webDrawn(seq: r.root.seq)
                assertOwnGround(r, "\(what): left again")
                checkInWindow(r, what)
            }
        }
    }

    func test15ComingBackBeforeThePageHasDrawnKeepsTheWebViewClear() throws {
        let r = rig(settings: .native)
        dress(r)
        r.tap("settings")
        r.tap("log")
        let left = r.root.seq
        r.tap("settings")
        r.root.webDrawn(seq: left)
        assertClear(r, "the late answer of the run before")
        r.tap("progress")
        r.root.webDrawn(seq: left)
        assertClear(r, "and it is no answer to the next one")
        r.root.webDrawn(seq: r.root.seq)
        assertOwnGround(r, "the page has drawn Progress")
        let bg = css(TabBarLook.background(r.root.look))
        for tab in ["log", "progress", "settings"] {
            XCTAssertEqual(css(r.slot(tab).view.backgroundColor), bg, "\(tab): the room's ground behind a clear page")
        }
    }

    /// The clock follows the room while the native Settings is up, in a visit and until the page has drawn the next tab.
    func test15TheClockIsTheRoomsFromTheListToTheNextTabsPage() throws {
        for look in [Self.heavy, Self.lime] {
            let r = rig(mode: .native, settings: .native, look: look)
            let style: UIStatusBarStyle = look.paper ? .darkContent : .lightContent
            func own(_ what: String, line: UInt = #line) {
                XCTAssertTrue(r.statusController() === r.root, what, line: line)
                XCTAssertEqual(r.root.preferredStatusBarStyle, style, what, line: line)
            }
            r.tap("settings")
            own("the list")
            r.root.setSheets(open: true)
            own("a visit")
            r.root.setSheets(open: false)
            r.tap("log")
            own("Log, not drawn yet")
            r.root.webDrawn(seq: r.root.seq)
            XCTAssertTrue(r.statusController() === r.web, "Log: the web controller, as ever")
            r.tap("settings")
            r.tap("coach")
            XCTAssertTrue(r.statusController() === r.home, "a native Coach tab: its own stack")
            r.root.webDrawn(seq: r.root.seq)
            r.tap("settings")
            r.root.setMode(.web, for: "settings")
            own("WEB, the page not told yet")
            r.root.webDrawn(seq: r.root.seq)
            XCTAssertTrue(r.statusController() === r.web, "WEB: the web controller")
        }
    }

    /// The scene's fallback takes the native Settings with it, the page's sheet that was open staying in the owner's hands.
    func test15TheFallbackTakesSettingsToo() throws {
        for sheet in [false, true] {
            let what = sheet ? "in a visit" : "on the list"
            let r = rig(mode: .native, settings: .native)
            dress(r)
            r.tap("settings")
            r.root.setSheets(open: sheet)
            XCTAssertEqual(r.root.covers, !sheet, "what the bridge reads before it falls back")
            r.clear()
            r.root.fallBack(why: .failures, at: Date())
            XCTAssertEqual(r.root.mode(of: "settings"), .web, what)
            XCTAssertFalse(r.root.covers, what)
            assertTop(r, list: false, what)
            XCTAssertTrue(r.settings.view.isHidden, what)
            XCTAssertNil(try XCTUnwrap(r.root.native["settings"]).slot.ground.superview, what)
            XCTAssertEqual(r.visits, sheet ? [false] : [], what)
            XCTAssertEqual(r.posts.count, sheet ? 0 : 1, "\(what): VoiceOver hears the page that replaced the list")
            assertClear(r, "\(what): the page has not drawn its Settings yet")
            r.root.webDrawn(seq: r.root.seq)
            assertOwnGround(r, what)
            r.root.install(UIViewController(), for: "settings")
            r.root.setMode(.native, for: "settings")
            XCTAssertEqual(r.root.mode(of: "settings"), .web, "\(what): for good")
            checkInWindow(r, what)
        }
    }

    /// Capacitor's own turn of `isOpaque` around its first load (WebViewDelegationHandler: false as it begins, what it was
    /// as it ends), and a later load, with the native Settings up and on Log.
    func test15APageLoadLeavesTheWebViewAsTheTabNeedsIt() async throws {
        final class Handler: NSObject, WKNavigationDelegate {
            var saved: Bool?
            var loads = 0
            func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
                if let s = saved { webView.isOpaque = s }
                saved = nil
                loads += 1
            }
        }
        let h = Handler()
        let r = rig(settings: .native)
        dress(r)
        r.webView.navigationDelegate = h
        h.saved = r.webView.isOpaque
        r.webView.isOpaque = false
        r.webView.loadHTMLString("<p>one</p>", baseURL: nil)
        r.tap("settings")
        let first = try await until(20) { h.loads == 1 }
        XCTAssertTrue(first)
        let clear = try await until { !r.webView.isOpaque }
        XCTAssertTrue(clear, "the load ended under the native Settings")
        r.webView.reload()
        let second = try await until(20) { h.loads == 2 }
        XCTAssertTrue(second)
        _ = outsideOverTurns(r.webView)
        assertClear(r, "reloaded under the native Settings")
        r.tap("log")
        r.root.webDrawn(seq: r.root.seq)
        assertOwnGround(r, "on Log")
        r.webView.reload()
        let third = try await until(20) { h.loads == 3 }
        XCTAssertTrue(third)
        _ = outsideOverTurns(r.webView)
        assertOwnGround(r, "reloaded on Log")
        r.webView.navigationDelegate = nil
    }

    /// A document start in a visit: the sheet went with its page, so the list is the owner's again, the bar up.
    func test15ADocumentStartEndsTheVisit() throws {
        let r = rig(settings: .native)
        r.tap("settings")
        r.root.setSheets(open: true)
        r.root.resetSheets()
        XCTAssertEqual(r.visits, [true, false])
        assertTop(r, list: true, "after a document start")
        XCTAssertFalse(r.root.isTabBarHidden)
        let s = try XCTUnwrap(r.root.describe()["settings"] as? [String: Any])
        XCTAssertEqual(s["mode"] as? String, "native")
        XCTAssertEqual(s["visit"] as? Bool, false)
    }

    /// The web view's own ground shows wherever the page has drawn nothing: at a cold start, through a reload, as the next
    /// tab comes after a native one, and behind the keys once the page has moved up for them. Capacitor's is one colour for
    /// every room, so up to build 65 Lime flashed Heavyweight's paper there. The room's from the first frame, through every
    /// change of the room, one made while the web view is clear included; what Capacitor does with `isOpaque` stays its own.
    func test15TheWebViewsOwnGroundIsTheRooms() throws {
        for (look, other) in [(Self.heavy, Self.lime), (Self.lime, Self.heavy)] {
            let r = rig(settings: .native, look: look)
            func wears(_ l: TabsModel, _ what: String, line: UInt = #line) {
                XCTAssertEqual(css(r.webView.backgroundColor), css(TabBarLook.background(l)), "\(look.room.id), \(what)", line: line)
                XCTAssertEqual(css(r.webView.scrollView.backgroundColor), css(TabBarLook.background(l)), "\(look.room.id), \(what): its scroll view", line: line)
            }
            wears(look, "the first frame")
            r.webView.isOpaque = false
            r.root.apply(other)
            wears(other, "the room changed")
            XCTAssertFalse(r.webView.isOpaque, "Capacitor's, while its first load runs")
            r.webView.isOpaque = true
            r.tap("settings")
            assertClear(r, "native Settings")
            r.root.apply(look)
            assertClear(r, "the room changed there")
            r.tap("log")
            r.root.webDrawn(seq: r.root.seq)
            assertOwnGround(r, "Log after it")
            wears(look, "Log after it")
        }
    }

    /// A sheet of the page's goes and what it covered is back under the finger. For a moment the bar takes no touch, nor
    /// does the page behind it, nor the native list: the second of two quick taps on the sheet's own button pressed them up
    /// to build 65 ("Begin workout" tapped twice opened Progress). The page guards what it draws itself. The next sheet
    /// has every touch at once.
    func test15WhatASheetCoveredTakesNoTouchForAMoment() async throws {
        let r = rig(settings: .native, rest: nil)
        XCTAssertEqual(r.root.rest, 0.35, "as long as an answered question's (ShellOverlay.linger) and the page's own")
        r.root.rest = 0.6
        r.root.view.layoutIfNeeded()
        let bar = CGPoint(x: 150, y: r.root.view.bounds.maxY - 50), middle = CGPoint(x: 195, y: 400)
        func at(_ p: CGPoint) -> String {
            guard let hit = r.root.view.hitTest(p, with: nil) else { return "nothing" }
            for (name, v) in [("the bar", r.root.tabBar), ("the page", r.webView), ("the list", r.settings.view!)] as [(String, UIView)] where hit.isDescendant(of: v) { return name }
            return "\(type(of: hit))"
        }
        XCTAssertEqual(at(bar), "the bar")
        r.root.setSheets(open: true)
        XCTAssertEqual(at(bar), "the page", "the sheet's own button")
        r.root.setSheets(open: false)
        XCTAssertEqual(at(bar), "RestView", "Log: the bar is back and rests")
        XCTAssertEqual(at(middle), "the page", "Log: the page guards its own")
        let up = try await until { at(bar) == "the bar" }
        XCTAssertTrue(up, "Log: and then it is the bar's again")
        r.tap("settings")
        XCTAssertEqual(at(middle), "the list", "no rest after a tap on a tab")
        r.root.setSheets(open: true)
        XCTAssertEqual(at(middle), "the page")
        r.root.setSheets(open: false)
        XCTAssertEqual([at(middle), at(bar)], ["RestView", "RestView"], "Settings: the list and the bar rest")
        r.root.setSheets(open: true)
        XCTAssertEqual([at(middle), at(bar)], ["the page", "the page"], "the next sheet has every touch at once")
        r.root.setSheets(open: false)
        let list = try await until { at(middle) == "the list" && at(bar) == "the bar" }
        XCTAssertTrue(list, "Settings: and then the list's again")
        checkInWindow(r, "after the rests")
        // nothing was uncovered: a sheet's state over the native Coach tab, a document start with none open
        let c = rig(mode: .native, rest: nil)
        c.tap("coach")
        c.root.setSheets(open: true)
        c.root.setSheets(open: false)
        c.root.resetSheets()
        c.root.view.layoutIfNeeded()
        XCTAssertTrue(c.root.view.hitTest(bar, with: nil)?.isDescendant(of: c.root.tabBar) == true, "the Coach tab kept its bar all along")
    }

    /// The sheet's button leads into the native Coach tab (Build day's "Ask the coach to build it"): the page selects the tab
    /// first and its sheet's `sheets {open: false}` comes after, so the selection is what brings the bar back under the
    /// finger, and the Coach's own stack with it. Both rest, whatever the sheet's own call says after it, from a web tab
    /// and out of a visit alike; and the stack rests too where the sheet's call came first. The owner's own tap on the tab
    /// uncovers nothing.
    func test15ASheetsButtonIntoTheNativeCoachRestsToo() async throws {
        for from in ["log", "settings"] {
            let r = rig(mode: .native, settings: .native, rest: nil)
            r.root.rest = 0.6
            r.root.view.layoutIfNeeded()
            let bar = CGPoint(x: 150, y: r.root.view.bounds.maxY - 50), middle = CGPoint(x: 195, y: 400)
            func at(_ p: CGPoint) -> String {
                guard let hit = r.root.view.hitTest(p, with: nil) else { return "nothing" }
                for (name, v) in [("the bar", r.root.tabBar), ("the page", r.webView), ("the Coach", r.nav.view!)] as [(String, UIView)] where hit.isDescendant(of: v) { return name }
                return "\(type(of: hit))"
            }
            r.tap(from)
            r.root.setSheets(open: true)
            XCTAssertEqual([at(middle), at(bar)], ["the page", "the page"], "\(from): the sheet")
            r.root.select("coach", source: .page(intent: "chat"))
            XCTAssertEqual([at(middle), at(bar)], ["RestView", "RestView"], "\(from): the Coach and the bar rest")
            r.root.setSheets(open: false)
            XCTAssertEqual([at(middle), at(bar)], ["RestView", "RestView"], "\(from): the sheet's own call ends no rest")
            let up = try await until { at(middle) == "the Coach" && at(bar) == "the bar" }
            XCTAssertTrue(up, "\(from): and then they are the owner's again")
            r.tap("log")
            r.tap("coach")
            XCTAssertEqual([at(middle), at(bar)], ["the Coach", "the bar"], "\(from): no rest after a tap on the tab")
            r.tap("log")
            r.root.setSheets(open: true)
            r.root.setSheets(open: false)
            r.root.select("coach", source: .page(intent: nil))
            XCTAssertEqual([at(middle), at(bar)], ["RestView", "RestView"], "\(from): the sheet's call first, then the tab")
            checkInWindow(r, "\(from): after it")
        }
    }

    /// A native tab's own card (Progress' day) takes the bar down as a sheet of the page's does: the list keeps its room, the
    /// page is told the numbers and nothing else, a visit begins and ends over it with the bar down throughout, and what
    /// comes up or comes back rests. The card of a tab that is not on screen is nothing until it is.
    func test15ATabsOwnCardTakesTheBarDownAndRestsAsItComesAndGoes() async throws {
        let r = rig(settings: .native, rest: nil)
        r.root.rest = 0.6
        r.tap("settings")
        r.root.view.layoutIfNeeded()
        let middle = CGPoint(x: 195, y: 400), room = r.settings.view.safeAreaInsets.bottom
        func rests() -> Bool { r.root.view.hitTest(middle, with: nil) is RestView }
        r.clear()
        XCTAssertFalse(rests())
        r.root.setCard(true, for: "settings")
        XCTAssertTrue(r.root.isTabBarHidden)
        XCTAssertEqual(r.root.barTaken, 0)
        XCTAssertTrue(r.root.covers, "the list and its card still cover the page")
        XCTAssertFalse(r.root.visit)
        XCTAssertEqual(r.settings.view.safeAreaInsets.bottom, room, accuracy: 0.5, "the list stands still")
        XCTAssertTrue(rests(), "the second of two quick taps on a day")
        XCTAssertEqual(r.bars.map(\.h), [0])
        let over = try await until { !rests() }
        XCTAssertTrue(over)
        r.root.setSheets(open: true)
        XCTAssertTrue(r.root.visit)
        XCTAssertFalse(rests())
        r.root.setSheets(open: false)
        XCTAssertTrue(r.root.isTabBarHidden, "back at the card")
        XCTAssertTrue(rests())
        let again = try await until { !rests() }
        XCTAssertTrue(again)
        r.root.setCard(false, for: "settings")
        XCTAssertFalse(r.root.isTabBarHidden)
        XCTAssertTrue(rests(), "the second of two quick taps on the cross")
        XCTAssertEqual(r.bars.last?.h, 83)
        r.root.setCard(true, for: "settings")
        r.tap("log")
        XCTAssertFalse(r.root.isTabBarHidden, "the card is its tab's")
        r.root.setCard(false, for: "settings")
        r.root.setCard(true, for: "settings")
        XCTAssertFalse(r.root.isTabBarHidden)
        checkInWindow(r, "after the cards")
    }

    /// The glass reads a scroll view in the room's ground under the native list (TabBarGroundTests says why).
    func test15TheListStandsOnTheRoomsGround() throws {
        let r = rig(settings: .native, look: Self.lime)
        r.tap("settings")
        let slot = try XCTUnwrap(r.root.native["settings"]).slot
        XCTAssertTrue(slot.ground.superview === slot.view)
        XCTAssertEqual(slot.view.subviews, [r.webView, slot.ground, r.settings.view])
        XCTAssertEqual(css(slot.ground.backgroundColor), css(TabBarLook.background(Self.lime)))
        XCTAssertEqual(r.settings.overrideUserInterfaceStyle, .dark)
        r.root.apply(Self.heavy)
        XCTAssertEqual(css(slot.ground.backgroundColor), css(TabBarLook.background(Self.heavy)))
        XCTAssertEqual(r.settings.overrideUserInterfaceStyle, .light)
        XCTAssertEqual(slot.overrideUserInterfaceStyle, .unspecified, "never the slot: the page's traits are the phone's")
    }

    // MARK: 16. Two native tabs over the page

    /// The second native tab of these cases: Progress' slot under a stand-in stack of the test's own. The app's table has
    /// Settings alone.
    private static let two = "progress"

    /// A root whose table has two rows, both NATIVE, its web view as Capacitor leaves it.
    private func twoTabs(mode: Mode = .waiting, look: TabsModel = RootTabControllerTests.heavy) -> RootRig {
        let r = rig(mode: mode, settings: .native, look: look, native: [Self.two, "settings"])
        dress(r)
        r.root.install(r.other, for: Self.two)
        r.root.setMode(.native, for: Self.two)
        r.root.view.layoutIfNeeded()
        r.clear()
        return r
    }

    private func stack(_ r: RootRig, _ tab: String) -> UINavigationController { tab == Self.two ? r.other : r.settings }

    /// What the owner sees and touches in the middle of the screen: this tab's stack, or (nil) the page.
    private func assertFront(_ r: RootRig, _ tab: String?, _ what: String, line: UInt = #line) {
        let hit = r.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)
        XCTAssertTrue(hit?.isDescendant(of: tab.map { stack(r, $0).view } ?? r.webView) == true,
                      "\(what): a touch reaches \(tab ?? "the page"), not \(String(describing: hit))", line: line)
        XCTAssertEqual(r.webView.isHidden, tab != nil, "\(what): the page hidden", line: line)
        XCTAssertEqual(r.root.covers, tab != nil, "\(what): the page covered", line: line)
    }

    /// The app's table: Log, Progress and Settings. A tab without a row stays the page's.
    func test16ATabWithoutARowInTheTableIsThePages() throws {
        XCTAssertEqual(rig().root.native.keys.sorted(), ["log", "progress", "settings"])
        let r = rig(native: ["settings"])
        XCTAssertTrue(r.slot(Self.two) is WebSlotController)
        XCTAssertNil(r.root.describe()[Self.two])
        r.root.install(r.other, for: Self.two)
        r.root.setMode(.native, for: Self.two)
        XCTAssertEqual(r.root.mode(of: Self.two), .web, "no row, no native tab")
        r.tap(Self.two)
        assertFront(r, nil, "the page's own")
        XCTAssertTrue(r.told.isEmpty)
    }

    /// From one native tab straight to the other and back: the page is covered throughout, nothing waits for a drawing of
    /// it, the clock stays the room's, and the one that leaves hears all of it before the other hears a thing.
    func test16FromOneNativeTabToTheOtherThePageNeverShows() throws {
        let r = twoTabs(look: Self.lime)
        r.tap("settings")
        assertFront(r, "settings", "the first")
        r.root.view.layoutIfNeeded()
        let place = r.settings.view.frame, inset = r.settings.view.safeAreaInsets
        var seen: [Bool] = []
        let watch = r.webView.observe(\.isHidden, options: [.new]) { v, _ in MainActor.assumeIsolated { seen.append(v.isHidden) } }
        for (from, to) in [("settings", Self.two), (Self.two, "settings")] {
            let what = "\(from) to \(to)"
            r.clear()
            r.tap(to)
            assertFront(r, to, what)
            XCTAssertEqual(r.covered, [], "\(what): covered was said once, at the first")
            XCTAssertEqual(r.told, ["\(from) off", "\(to) on"], what)
            XCTAssertEqual(r.openSections, 0, what)
            XCTAssertTrue(r.posts.last === (to == Self.two ? r.otherList.view : r.list.view), "\(what): VoiceOver hears the new list")
            XCTAssertFalse(r.root.awaitsPage, "\(what): nothing to wait for")
            assertClear(r, what)
            r.root.webDrawn(seq: r.root.seq)
            assertClear(r, "\(what), the page's answer")
            XCTAssertTrue(r.statusController() === r.root, "\(what): the clock is the room's")
            XCTAssertNil(stack(r, from).view.window, "\(what): the other is off the screen")
            checkInWindow(r, what)
        }
        watch.invalidate()
        XCTAssertFalse(seen.contains(false), "the page was never shown in between")
        XCTAssertEqual(r.settings.view.frame, place)
        XCTAssertEqual(r.settings.view.safeAreaInsets, inset, "and the first stands where it stood")
        r.clear()
        r.tap(Self.two)
        r.tap("log")
        XCTAssertEqual(r.covered, [false], "the page's own tab")
        XCTAssertTrue(r.root.awaitsPage)
        assertClear(r, "Log, not drawn yet")
        r.root.webDrawn(seq: r.root.seq)
        assertOwnGround(r, "Log")
    }

    /// A tab that waits for the page's drawing goes native again on the other tab: the late answer changes nothing.
    func test16ALateDrawingFindsTheOtherNativeTab() throws {
        let r = twoTabs()
        r.tap("settings")
        r.tap("log")
        let left = r.root.seq
        r.tap(Self.two)
        r.root.webDrawn(seq: left)
        assertClear(r, "the late answer of the run before")
        assertFront(r, Self.two, "the other native tab")
    }

    /// The page's sheet over the second tab, and a change of tab with it open: each tab's visit, room and VoiceOver are its
    /// own.
    func test16AVisitIsTheTabsItLiesOver() throws {
        let r = twoTabs()
        r.tap(Self.two)
        r.root.view.layoutIfNeeded()
        let kept = r.other.view.safeAreaInsets.bottom
        XCTAssertEqual(kept, CGFloat(r.cover()), "the list keeps clear of the bar")
        r.clear()
        XCTAssertEqual(r.root.setSheets(open: true).h, 0)
        XCTAssertTrue(r.root.visit)
        assertFront(r, nil, "a visit over the second")
        XCTAssertFalse(r.other.view.isHidden, "the list stays drawn")
        XCTAssertEqual(r.other.view.safeAreaInsets.bottom, kept, "and does not move as the bar goes")
        XCTAssertTrue(r.other.view.accessibilityElementsHidden)
        XCTAssertFalse(r.settings.view.accessibilityElementsHidden, "the other's list is not in it")
        XCTAssertEqual(r.told, ["\(Self.two) visit on"])
        let said = try XCTUnwrap(r.root.describe()[Self.two] as? [String: Any]), none = try XCTUnwrap(r.root.describe()["settings"] as? [String: Any])
        XCTAssertEqual(said["visit"] as? Bool, true)
        XCTAssertEqual(none["visit"] as? Bool, false)
        r.clear()
        r.root.select("settings", source: .page(intent: nil))
        XCTAssertEqual(r.told, ["\(Self.two) off", "\(Self.two) visit off", "settings on", "settings visit on"], "the sheet is still open")
        XCTAssertEqual(r.covered, [])
        XCTAssertFalse(r.other.view.accessibilityElementsHidden)
        XCTAssertTrue(r.settings.view.accessibilityElementsHidden)
        assertClear(r, "the visit goes on")
        r.clear()
        r.root.setSheets(open: false)
        XCTAssertEqual(r.told, ["settings visit off"])
        assertFront(r, "settings", "after the visit")
        r.tap(Self.two)
        r.root.view.layoutIfNeeded()
        assertFront(r, Self.two, "and back")
        XCTAssertEqual(r.other.view.safeAreaInsets.bottom, CGFloat(r.cover()), "with the bar's own room, no more")
        checkInWindow(r, "a visit over two tabs")
    }

    func test16QuietIsTheTabsOwn() throws {
        let r = twoTabs()
        r.tap(Self.two)
        r.root.quiet(true, for: Self.two)
        XCTAssertTrue(r.other.view.accessibilityElementsHidden, "a question is over it")
        XCTAssertFalse(r.settings.view.accessibilityElementsHidden)
        r.tap("settings")
        XCTAssertFalse(r.settings.view.accessibilityElementsHidden, "it is not this one's")
        XCTAssertTrue(r.other.view.accessibilityElementsHidden)
        r.root.quiet(false, for: Self.two)
        XCTAssertFalse(r.other.view.accessibilityElementsHidden)
    }

    func test16TheRetapOfTheSecondTab() throws {
        let r = twoTabs()
        r.tap(Self.two)
        r.clear()
        r.tap(Self.two)
        XCTAssertEqual(r.selections.map(\.tab), [Self.two])
        XCTAssertEqual(r.selections.map(\.again), [true])
        XCTAssertTrue(r.told.isEmpty && r.covered.isEmpty, "nothing came or went")
        assertFront(r, Self.two, "tapped again")
    }

    /// One of the two turned off while the other is on screen, then while itself is.
    func test16OneTurnedOffLeavesTheOther() throws {
        for (off, stays) in [("settings", Self.two), (Self.two, "settings")] {
            let what = "\(off) off"
            let r = twoTabs()
            r.tap(stays)
            r.clear()
            r.root.setMode(.web, for: off)
            XCTAssertTrue(r.events.isEmpty && r.told.isEmpty, "\(what), the other on screen: \(r.events) \(r.told)")
            assertFront(r, stays, what)
            assertClear(r, what)
            r.tap(off)
            assertFront(r, nil, "\(what): the page's own")
            XCTAssertEqual(r.told, ["\(stays) off"], what)
            r.root.webDrawn(seq: r.root.seq)
            assertOwnGround(r, "\(what): its page drawn")
            r.root.setMode(.native, for: off)
            r.clear()
            r.root.setMode(.web, for: off)
            XCTAssertEqual(r.covered, [false], "\(what) while on screen")
            XCTAssertEqual(r.told, ["\(off) off"], what)
            XCTAssertTrue(r.posts.last === r.webView, "\(what): VoiceOver hears the page")
            assertFront(r, nil, "\(what) while on screen")
            assertClear(r, "\(what), the page not yet drawn")
            r.root.webDrawn(seq: r.root.seq)
            assertOwnGround(r, "\(what), drawn")
            XCTAssertEqual(r.root.mode(of: stays), .native)
            r.tap(stays)
            assertFront(r, stays, "\(what): the other as before")
            checkInWindow(r, what)
        }
    }

    func test16TheRoomAndTheFallbackTakeBoth() throws {
        let r = twoTabs(look: Self.lime)
        r.tap(Self.two)
        for look in [Self.heavy, Self.lime] {
            r.root.apply(look)
            for tab in [Self.two, "settings"] {
                let slot = try XCTUnwrap(r.root.native[tab]).slot
                XCTAssertEqual(css(slot.ground.backgroundColor), css(TabBarLook.background(look)), tab)
                XCTAssertEqual(stack(r, tab).overrideUserInterfaceStyle, look.paper ? .light : .dark, tab)
            }
        }
        r.root.fallBack(why: .failures, at: Date())
        for tab in [Self.two, "settings"] {
            XCTAssertEqual(r.root.mode(of: tab), .web, tab)
            XCTAssertTrue(stack(r, tab).view.isHidden, tab)
        }
        XCTAssertEqual(r.told, ["\(Self.two) on", "\(Self.two) off"])
        assertFront(r, nil, "after the fallback")
        r.root.webDrawn(seq: r.root.seq)
        assertOwnGround(r, "after the fallback")
    }

    // MARK: 17. The workout: full over the Log, small over the bar

    /// The native Log and the workout's two sizes, installed and nowhere yet; nothing moves unless a case asks for it.
    private func giveWorkout(_ r: RootRig) {
        r.root.slide = 0
        r.root.install(r.log, for: "log")
        r.root.setMode(.native, for: "log")
        r.root.installWorkout(full: r.full, small: r.small)
        r.root.view.layoutIfNeeded()
    }

    private func workout(_ place: RootTabController.WorkoutPlace = .web, on tab: String = "log", mode: Mode = .native, look: TabsModel = RootTabControllerTests.heavy,
                         rest: TimeInterval? = 0) -> RootRig {
        let r = rig(mode: mode, settings: .native, look: look, rest: rest)
        dress(r)
        giveWorkout(r)
        if tab != "log" { r.root.select(tab, source: .page(intent: nil)) }
        if place != .web { r.root.setWorkout(place) }
        r.root.view.layoutIfNeeded()
        r.root.endRest()
        r.clear()
        return r
    }

    /// What the owner sees and touches in the middle of the screen: "workout", a native tab by its name, or (nil) the page.
    private func assertInFront(_ r: RootRig, _ name: String?, _ what: String, line: UInt = #line) {
        let views: [String: UIView] = ["workout": r.full.view, "log": r.log.view, "settings": r.settings.view, "coach": r.home.view]
        let hit = r.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)
        XCTAssertTrue(hit?.isDescendant(of: name.flatMap { views[$0] } ?? r.webView) == true, "\(what): a touch reaches \(name ?? "the page"), not \(String(describing: hit))", line: line)
        XCTAssertEqual(r.webView.isHidden, name != nil, "\(what): the page hidden", line: line)
        XCTAssertEqual(r.root.covers, name != nil, "\(what): the page covered", line: line)
    }

    /// Full: over the native Log, under a sheet of the page's, the bar down. The page is covered all along, the Log leaves the
    /// screen for the workout and comes back after it, and the page hears the size last of all.
    func test17FullLiesOverTheLogAndUnderAVisit() throws {
        let r = workout(), slot = try XCTUnwrap(r.root.native["log"]).slot
        assertInFront(r, "log", "none yet")
        XCTAssertTrue(r.full.view.isHidden)
        let place = r.log.view.safeAreaInsets.bottom
        r.root.setWorkout(.full)
        r.root.view.layoutIfNeeded()
        assertInFront(r, "workout", "full")
        XCTAssertEqual(slot.view.subviews, [r.webView, slot.ground, r.log.view, r.full.view])
        XCTAssertTrue(slot.webChild === r.web, "the web controller is still the one the page is in")
        XCTAssertEqual(r.events, ["section on", "section off", "bar 0 \(Int(r.window.safeAreaInsets.bottom)) \(r.bars.last?.rev ?? -1)", "post", "workout full"])
        XCTAssertEqual(r.told, ["log off", "workout on"])
        XCTAssertEqual(r.covered, [], "the page was covered all along")
        XCTAssertTrue(r.root.isTabBarHidden)
        XCTAssertNil(r.root.bottomAccessory)
        XCTAssertTrue(r.posts.last === r.full.view, "VoiceOver hears the workout")
        XCTAssertTrue(r.log.view.accessibilityElementsHidden, "and finds no list behind it")
        XCTAssertFalse(r.full.view.accessibilityElementsHidden)
        XCTAssertEqual(r.full.view.safeAreaInsets.bottom, r.window.safeAreaInsets.bottom, "the phone's own edge, with no room for a bar")
        XCTAssertEqual(r.log.view.safeAreaInsets.bottom, place, accuracy: 0.5, "the list behind it stands still")
        XCTAssertTrue(r.statusController() === r.root, "the clock is the room's")
        assertClear(r, "the page can lie over it")
        // a sheet of the page's
        r.clear()
        r.root.setSheets(open: true)
        assertInFront(r, nil, "a visit")
        XCTAssertEqual(slot.view.subviews, [slot.ground, r.log.view, r.full.view, r.webView])
        XCTAssertFalse(r.full.view.isHidden, "the workout stays drawn behind it")
        XCTAssertTrue(r.full.view.accessibilityElementsHidden)
        XCTAssertTrue(r.log.view.accessibilityElementsHidden)
        XCTAssertEqual(r.told, ["workout visit on"])
        XCTAssertEqual(r.covered, [false])
        XCTAssertTrue(r.root.isTabBarHidden)
        XCTAssertTrue(r.places.isEmpty, "no other size")
        r.clear()
        r.root.setSheets(open: false)
        assertInFront(r, "workout", "after the visit")
        XCTAssertEqual(r.told, ["workout visit off"])
        XCTAssertEqual(r.covered, [true])
        XCTAssertEqual(r.bars.map(\.h), [], "the bar stays down")
        // small
        r.clear()
        r.root.setWorkout(.small)
        r.root.view.layoutIfNeeded()
        assertInFront(r, "log", "small")
        XCTAssertTrue(r.full.view.isHidden)
        XCTAssertFalse(r.log.view.accessibilityElementsHidden)
        XCTAssertEqual(r.told, ["workout off", "log on"])
        XCTAssertEqual(r.covered, [])
        XCTAssertEqual(r.events.last, "workout small", "last of all: \(r.events)")
        XCTAssertFalse(r.root.isTabBarHidden)
        XCTAssertTrue(r.root.bottomAccessory?.contentView === r.small)
        XCTAssertTrue(r.posts.last === r.logList.view, "VoiceOver hears the list: \(r.posts)")
        // and gone
        r.clear()
        r.root.setWorkout(.web)
        XCTAssertNil(r.root.bottomAccessory)
        XCTAssertEqual(r.places, [], "the page took it away itself")
        assertInFront(r, "log", "gone")
        checkInWindow(r, "after the workout")
    }

    /// Small it stands over the tab bar on every tab, wherever the bar stands, and the page is told the height of both. It is
    /// UIKit's own, 48 high, 8 over the bar.
    func test17SmallStandsOverTheBarOnEveryTab() throws {
        let r = workout()
        let bar = r.root.barMetrics().h, room = r.log.view.safeAreaInsets.bottom
        r.root.setWorkout(.small)
        r.root.view.layoutIfNeeded()
        let both = r.root.barMetrics().h
        print("RootTabControllerTests: the small bar here: h \(both) for \(bar), frame \(r.small.convert(r.small.bounds, to: nil))")
        XCTAssertEqual(both, r.cover())
        XCTAssertEqual(both, bar + 56)
        XCTAssertEqual(r.bars.map(\.h), [both], "the shell's own change goes out as tabs.bar")
        XCTAssertEqual(r.log.view.safeAreaInsets.bottom, room + 56, accuracy: 0.5, "the list keeps clear of it")
        for tab in ["progress", "coach", "settings", "log"] {
            r.clear()
            r.tap(tab)
            r.root.view.layoutIfNeeded()
            XCTAssertTrue(r.root.bottomAccessory?.contentView === r.small, tab)
            XCTAssertEqual(r.root.barMetrics().h, both, tab)
            XCTAssertEqual(r.bars.map(\.h), [], "\(tab): nothing new to tell")
            XCTAssertEqual(r.places, [], tab)
            checkInWindow(r, "\(tab) under the small bar")
        }
        // it goes and comes with the tab bar
        r.tap("progress")
        r.root.view.layoutIfNeeded()
        r.clear()
        r.root.setSheets(open: true)
        XCTAssertNil(r.root.bottomAccessory)
        XCTAssertEqual(r.root.barMetrics().h, 0)
        r.root.setSheets(open: false)
        XCTAssertNotNil(r.root.bottomAccessory)
        XCTAssertEqual(r.root.barMetrics().h, both)
        XCTAssertEqual(r.root.workout, .small)
        XCTAssertEqual(r.places, [])
        r.tap("settings")
        r.root.setCard(true, for: "settings")
        XCTAssertNil(r.root.bottomAccessory, "under a tab's own card")
        r.root.setCard(false, for: "settings")
        XCTAssertNotNil(r.root.bottomAccessory)
        r.clear()
        r.root.setWorkout(.web)
        XCTAssertEqual(r.bars.map(\.h), [bar], "and gone the bar is as high as it was")
    }

    /// A tap on the small bar from another tab: the Log is selected first, under the workout, and the arrow leads back.
    func test17FullFromAnotherTabAndBackToIt() throws {
        for (tab, front) in [("progress", nil), ("settings", "settings"), ("coach", "coach")] as [(String, String?)] {
            let r = workout(.small, on: tab), native = front != nil
            r.root.setWorkout(.full, owner: true)
            XCTAssertEqual(r.root.selected, "log", tab)
            assertInFront(r, "workout", "from \(tab)")
            XCTAssertEqual(r.covered, native ? [] : [true], tab)
            XCTAssertEqual(r.selections.map(\.tab), ["log"], tab)
            XCTAssertEqual(r.told, (tab == "settings" ? ["settings off"] : []) + ["workout on"], "\(tab): the Log's list was never on screen")
            let order = r.events.filter { !$0.hasPrefix("section") && !$0.hasPrefix("coachShown") && $0 != "post" }.map { String($0.prefix { $0 != " " }) }
            XCTAssertEqual(order, (native ? [] : ["covered"]) + ["selected", "bar", "workout"], "\(tab): \(r.events)")
            r.clear()
            r.root.setWorkout(.small, owner: true)
            XCTAssertEqual(r.root.selected, tab, "\(tab): back")
            assertInFront(r, front, "back on \(tab)")
            XCTAssertEqual(r.places, ["small"], tab)
            XCTAssertEqual(r.events.last, "workout small", "\(tab): \(r.events)")
            XCTAssertEqual(r.covered, native ? [] : [false], tab)
            XCTAssertNotNil(r.root.bottomAccessory, tab)
            checkInWindow(r, "to the workout and back to \(tab)")
        }
    }

    /// The tab is remembered for the arrow alone, and only until something else is in front.
    func test17TheTabItCameFromIsForgotten() throws {
        let r = workout(.small, on: "progress")
        func from() -> String? { (r.root.describe()["workout"] as? [String: Any])?["from"] as? String }
        r.root.setWorkout(.full, owner: true)
        XCTAssertEqual(from(), "progress")
        r.clear()
        r.root.select("coach", source: .page(intent: nil))
        XCTAssertEqual(r.root.workout, .small, "another tab in front makes it small")
        XCTAssertNil(from(), "forgotten")
        assertInFront(r, "coach", "the Coach")
        XCTAssertEqual(r.told, ["workout off"])
        XCTAssertEqual(r.events.last, "workout small", "\(r.events)")
        XCTAssertNotNil(r.root.bottomAccessory)
        r.root.select("log", source: .tap)
        r.root.setWorkout(.full, owner: true)
        r.root.setWorkout(.small, owner: true)
        XCTAssertEqual(r.root.selected, "log", "made full from the Log it goes back to the Log")
        r.tap("progress")
        r.root.setWorkout(.full, owner: true)
        r.root.setWorkout(.small)
        XCTAssertEqual(r.root.selected, "log", "made small by the page it stays where it is")
        r.tap("settings")
        r.root.setWorkout(.full, owner: true)
        r.root.setWorkout(.web)
        r.root.setWorkout(.full)
        r.root.setWorkout(.small, owner: true)
        XCTAssertEqual(r.root.selected, "log", "another workout")
    }

    /// A filed workout has no small size: left for another tab nothing stands over the bar, and the page, told so, takes it away.
    func test17TheSummaryIsNeverSmall() throws {
        let r = workout(.small), both = r.root.barMetrics().h
        r.root.workoutFiled = true
        XCTAssertNil(r.root.bottomAccessory)
        XCTAssertEqual(r.bars.map(\.h), [both - 56])
        r.root.workoutFiled = false
        XCTAssertNotNil(r.root.bottomAccessory)
        XCTAssertEqual(r.root.barMetrics().h, both)
        r.root.setWorkout(.full)
        r.root.workoutFiled = true
        assertInFront(r, "workout", "the summary")
        r.clear()
        r.root.select("progress", source: .page(intent: nil))
        XCTAssertEqual(r.places, ["small"])
        XCTAssertNil(r.root.bottomAccessory)
        XCTAssertFalse(r.root.isTabBarHidden)
        r.root.setWorkout(.web)
        XCTAssertEqual(r.root.workout, .web)
    }

    /// It is full over the native Log and nowhere else, and before it is installed there is none.
    func test17OnlyOverTheNativeLog() throws {
        let r = rig(mode: .native, settings: .native)
        r.root.setWorkout(.full)
        r.root.setWorkout(.small)
        XCTAssertEqual(r.root.workout, .web, "nothing installed")
        giveWorkout(r)
        r.root.setMode(.web, for: "log")
        r.clear()
        r.root.setWorkout(.full)
        XCTAssertEqual(r.root.workout, .web, "the Log is the page's")
        XCTAssertTrue(r.events.isEmpty, "\(r.events)")
        r.root.setMode(.native, for: "log")
        r.root.setWorkout(.full)
        r.clear()
        r.root.setMode(.web, for: "log")
        assertInFront(r, nil, "the Log went back to the page")
        XCTAssertTrue(r.full.view.isHidden)
        XCTAssertFalse(r.root.isTabBarHidden)
        XCTAssertEqual(r.told, ["workout off"])
        r.root.setWorkout(.web)
        // the fallback takes it whatever its size
        for place in [RootTabController.WorkoutPlace.full, .small] {
            let f = workout(place)
            f.root.fallBack(why: .policy, at: Date())
            XCTAssertEqual(f.root.workout, .web)
            XCTAssertNil(f.root.bottomAccessory)
            XCTAssertTrue(f.full.view.isHidden)
            assertInFront(f, nil, "after the fallback, \(place.rawValue)")
            f.root.setWorkout(.full)
            XCTAssertEqual(f.root.workout, .web, "for the rest of the scene")
        }
    }

    /// What comes up under the finger takes no touch for a moment, both ways and on another tab too.
    func test17BothWaysRest() async throws {
        let r = workout(.small, on: "progress", rest: 0.6), middle = CGPoint(x: 195, y: 400), bar = CGPoint(x: 150, y: r.root.view.bounds.maxY - 50)
        func rests(_ p: CGPoint) -> Bool { r.root.view.hitTest(p, with: nil) is RestView }
        XCTAssertFalse(rests(middle))
        r.root.setWorkout(.full, owner: true)
        XCTAssertTrue(rests(middle), "up")
        let up = try await until { !rests(middle) }
        XCTAssertTrue(up)
        assertInFront(r, "workout", "and then it is the workout's")
        r.root.setWorkout(.small, owner: true)
        XCTAssertTrue(rests(middle), "down")
        XCTAssertTrue(rests(bar))
        let down = try await until { !rests(middle) && !rests(bar) }
        XCTAssertTrue(down)
    }

    /// The keys go with what had them, whichever way it is covered.
    func test17TheKeysGo() throws {
        let r = workout(.full)
        XCTAssertTrue(r.field.becomeFirstResponder())
        r.root.setWorkout(.small)
        XCTAssertFalse(r.field.isFirstResponder)
        r.root.setWorkout(.full)
        XCTAssertTrue(r.field.becomeFirstResponder())
        r.root.quiet(true, for: "workout")
        XCTAssertFalse(r.field.isFirstResponder, "a question over it")
        XCTAssertTrue(r.full.view.accessibilityElementsHidden)
        r.root.quiet(false, for: "workout")
        XCTAssertFalse(r.full.view.accessibilityElementsHidden)
        let other = UITextField(frame: CGRect(x: 0, y: 0, width: 100, height: 44))
        r.root.setWorkout(.small)
        r.logList.view.addSubview(other)
        XCTAssertTrue(other.becomeFirstResponder())
        r.root.setWorkout(.full)
        XCTAssertFalse(other.isFirstResponder)
    }

    /// Only pictures move: where things stand has changed when the call returns, the picture takes no touch, VoiceOver never
    /// meets it, and it is gone when it is done. Less motion: a fade.
    func test17OnlyPicturesMove() async throws {
        for still in [false, true] {
            let r = workout(.small, on: "progress"), what = still ? "less motion" : "motion"
            r.reduceMotion = still
            let drawn = try await until { r.root.view.snapshotView(afterScreenUpdates: false) != nil }
            XCTAssertTrue(drawn, "a picture can be made of what stands there")
            r.root.slide = 0.3
            r.root.setWorkout(.full, owner: true)
            let under = try XCTUnwrap(r.root.moving, what), slot = try XCTUnwrap(r.root.native["log"]).slot
            XCTAssertTrue(under.superview === slot.view)
            XCTAssertTrue(slot.view.subviews.last === r.full.view, "\(what): what stood there lies under it")
            let slides = try XCTUnwrap(r.full.view.layer.animation(forKey: "workout") as? CABasicAnimation, what)
            XCTAssertEqual(slides.keyPath, still ? "opacity" : "transform.translation.y", what)
            XCTAssertEqual([slides.fromValue, slides.toValue].map { ($0 as? NSNumber)?.doubleValue }, still ? [0, 1] : [Double(slot.view.bounds.height), 0], what)
            XCTAssertEqual(slides.duration, still ? 0.15 : 0.3, accuracy: 0.001, what)
            assertInFront(r, "workout", "\(what): on its way up")
            XCTAssertTrue(under.accessibilityElementsHidden)
            let up = try await until { under.superview == nil && r.root.moving == nil }
            XCTAssertTrue(up, "\(what): up")
            r.root.setWorkout(.small, owner: true)
            let gone = try XCTUnwrap(r.root.moving, what)
            XCTAssertTrue(gone.superview === r.slot("progress").view, "\(what): over the tab it goes back to")
            assertInFront(r, nil, "\(what): on its way down")
            XCTAssertTrue(gone.accessibilityElementsHidden)
            // back again before it is down: nothing of the first way is left
            r.root.setWorkout(.full, owner: true)
            XCTAssertNil(gone.superview, what)
            let again = try await until { r.root.moving == nil }
            XCTAssertTrue(again, what)
            assertInFront(r, "workout", "\(what): at the end")
            checkInWindow(r, what)
        }
    }

    /// Under a sheet of the page's nobody sees it move: no picture is made, and nothing slides.
    func test17NothingSlidesUnderAVisit() async throws {
        for tab in ["log", "progress"] {
            let r = workout(.small, on: tab)
            let drawn = try await until { r.root.view.snapshotView(afterScreenUpdates: false) != nil }
            XCTAssertTrue(drawn, "a picture could be made of what stands there")
            r.root.slide = 0.3
            r.root.setSheets(open: true)
            r.root.setWorkout(.full, owner: true)
            XCTAssertNil(r.root.moving, "up, from \(tab)")
            XCTAssertNil(r.full.view.layer.animation(forKey: "workout"), "up, from \(tab)")
            r.root.setWorkout(.small, owner: true)
            XCTAssertNil(r.root.moving, "down, to \(tab)")
        }
    }

    /// The small bar comes and goes at once: with an animation UIKit gives its room back while its glass still fades.
    func test17TheSmallBarComesAndGoesAtOnce() throws {
        let r = workout(.small)
        func moves() -> [String] { sequence(first: r.small as UIView, next: \.superview).flatMap { v in (v.layer.animationKeys() ?? []).map { "\(type(of: v)): \($0)" } } }
        XCTAssertNotNil(r.small.window)
        r.root.workoutFiled = true
        XCTAssertNil(r.small.window, "gone")
        r.root.workoutFiled = false
        XCTAssertNotNil(r.small.window, "there")
        XCTAssertEqual(moves(), [])
    }

    func test17TheRoom() throws {
        let r = workout(.small, look: Self.lime)
        XCTAssertEqual([r.full.overrideUserInterfaceStyle, r.small.overrideUserInterfaceStyle], [.dark, .dark])
        r.root.apply(Self.heavy)
        XCTAssertEqual([r.full.overrideUserInterfaceStyle, r.small.overrideUserInterfaceStyle], [.light, .light])
        let said = try XCTUnwrap(r.root.describe()["workout"] as? [String: Any])
        XCTAssertEqual(said["place"] as? String, "small")
        XCTAssertEqual(said["small"] as? Bool, true)
        XCTAssertEqual(said["visit"] as? Bool, false)
    }

    /// 400 changes at random, each against what the rules say of the state it leads to, written down here anew: what is in
    /// front, the bar, the small bar, what the page was told and what each native screen was.
    func test17AnyOrder() throws {
        let r = workout()
        r.reduceMotion = true
        var dice = SplitMix(seed: 68), place = "web", tab = "log", sheets = false, log = true, card = false, filed = false, back: String?, on: String? = "log", visit: String?
        for n in 0..<400 {
            let roll = dice.next() % 12, pick = ShellTabs.ids[Int(dice.next() % 4)]
            r.clear()
            var what = "\(n): "
            let was = (place, tab)
            switch roll {
            case 0, 1, 2:
                what += "tab \(pick)"
                if roll == 0 { r.tap(pick) } else { r.root.select(pick, source: .page(intent: nil)) }
                if pick != tab, place == "full" { place = "small"; back = nil }
                tab = pick
            case 3, 4:
                sheets.toggle()
                what += "sheets \(sheets)"
                r.root.setSheets(open: sheets)
            case 5, 6, 7, 8:
                let to = ["web", "small", "full", "full"][Int(dice.next() % 4)], owner = dice.next() % 2 == 0
                what += "workout \(to) owner \(owner)"
                r.root.setWorkout(.init(rawValue: to)!, owner: owner)
                if to == place || (to == "full" && !log) { break }
                if to == "full" { back = tab == "log" ? nil : tab; tab = "log" } else { if to == "small", owner, let b = back { tab = b }; back = nil }
                place = to
            case 9:
                log.toggle()
                what += "log \(log)"
                r.root.setMode(log ? .native : .web, for: "log")
            case 10:
                card.toggle()
                what += "card \(card)"
                r.root.setCard(card, for: "settings")
            default:
                filed.toggle()
                what += "filed \(filed)"
                r.root.workoutFiled = filed
            }
            r.root.view.layoutIfNeeded()
            what += " -> \(place) on \(tab), sheets \(sheets), log \(log), card \(card), filed \(filed)"
            let full = place == "full" && tab == "log" && log, native = tab == "settings" || (tab == "log" && log)
            let hidden = (sheets && tab != "coach") || full || (card && tab == "settings"), small = place == "small" && !filed && !hidden
            XCTAssertEqual([r.root.selected, r.root.workout.rawValue], [tab, place], what)
            if r.root.visitWaits {   // the page has not drawn since a native tab came back over it: until then that stays in front
                let hit = r.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)
                XCTAssertTrue(sheets && native && hit?.isDescendant(of: full ? r.full.view : tab == "log" ? r.log.view : r.settings.view) == true, "\(what): while the page draws, \(String(describing: hit))")
                r.root.pageFresh()
            }
            assertInFront(r, tab == "coach" ? "coach" : sheets || !native ? nil : full ? "workout" : tab, what)
            XCTAssertEqual(r.root.isTabBarHidden, hidden, what)
            XCTAssertEqual(r.root.bottomAccessory != nil, small, what)
            XCTAssertEqual(r.root.barMetrics().h, hidden ? 0 : small ? 139 : 83, what)
            XCTAssertEqual(r.places, was.0 != place && place != "web" ? [place] : [], what)
            XCTAssertEqual(r.selections.map(\.tab), was.1 != tab || roll == 0 ? [tab] : [], what)
            XCTAssertEqual(r.openSections, 0, what)
            for t in r.told {
                let w = t.split(separator: " ").map(String.init)
                if w[1] == "visit" { visit = w[2] == "on" ? w[0] : nil } else { on = w[1] == "on" ? w[0] : nil }
            }
            XCTAssertEqual(on, full ? "workout" : native ? tab : nil, "\(what): who is on screen, told \(r.told)")
            XCTAssertEqual(visit, native && sheets ? on : nil, "\(what): whose visit, told \(r.told)")
        }
        checkInWindow(r, "after 400 changes")
    }

    // MARK: 99. The class's last word

    /// One wait at the end of the class: a move out of the window that came late from any rig still counts (I1).
    func test99NoLateMoveOutOfTheWindow() async throws {
        try await Task.sleep(nanoseconds: 1_000_000_000)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(), 0, "no live web view of the class left its window, late or not")
    }
}

/// A small seeded generator, so the stress case runs the same 500 runs every time.
struct SplitMix {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

private extension RGBA {
    /// The sRGB colour a UIColor holds (nil for a pattern or another space it cannot give).
    init?(uiColor c: UIColor) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard c.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        self.init(red: Double(r), green: Double(g), blue: Double(b), alpha: Double(a))
    }
}
#endif
