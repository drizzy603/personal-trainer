#if os(iOS)
import UIKit
import WebKit
import os.log
import FPCore

/// The tab root (build 61; contract 1.3, 1.4, 6.1, 7, 8; 11-shell.md H4 as delta section 14 changed it): the iPhone's
/// glass tab bar over Log, Progress, Coach and Settings, with one web view (the SuperoViewController's, one page, one
/// bridge per scene) moved between the slots and never out of the window.
///
/// - **One funnel** (contract 8.1, I2): `select(_:source:)` is the only thing that changes the selected tab. A tap reaches
///   it through `tabBarController(_:shouldSelect:)`, which answers false; a set of `selectedIndex` or
///   `selectedViewController` from anywhere else is a stray: counted, logged as a fault and redirected through the funnel
///   (every route H0 found goes through `shouldSelect`, so no stray is ever the owner's).
/// - **Park, select, place** (M1, delta 14.4): in one turn the web view goes into the parking view (in the window for the
///   root's whole life), the index changes inside `performWithoutAnimation`, the view goes into the destination's
///   container, and only then does the web controller's containment move (the other order traps in UIKit's hierarchy
///   check). `addSubview` only, never `removeFromSuperview`. Under M1 the web controller gets a lone `viewDidAppear` per
///   switch and no other appearance callback: nothing here relies on any (Capacitor's `hasInitialFocus` stays false).
/// - **Behind the native Coach tab** (contract 8.2): while Coach is selected and WAITING or NATIVE the web view waits in
///   the Coach slot, in the window, hidden and hidden from VoiceOver; the page still counts as visible. `covered` goes
///   to the page before the move into such a tab and after the move out of it (contract 8.4); editing ends first (8.5).
/// - **The hold** (contract 8.1, D34): entering a NATIVE Coach tab whose chat is not pushed, for a page selection that
///   will show the chat or setup, a warm share, or while the newest hub model says the chat resumes, keeps the home at
///   alpha 0 (the room's ground shows) until the chat's push ends it (`releaseHold()`, which posts nothing: ScreenHost
///   announces the chat) or 0.5 s pass (the home shows and VoiceOver hears it).
/// - **The bar** (contract 3.4, 7.1, 7.4; delta 14.1, 14.3, 14.5): hidden while a sheet is open on a web tab (a native
///   Coach tab keeps it) and for good after the fallback; `h` is 0 while hidden, else the bar frame's cover of the web
///   view's bottom edge (83 under the iOS 26+ glass bar), `safe` the window's bottom inset. No safe-area hold: nothing
///   touches the web controller's insets (UIKit ignores a negative one), and the Coach stack keeps the bar's cover as its
///   bottom inset. `tabBarMinimizeBehavior` is `.never` (the hub's scroll view would minimize the bar), and the web view's
///   bottom scroll-edge effect is hidden (it dimmed the page above the bar on iOS 26.5).
/// - **The room** (contract 6.1, D16): TabBarLook paints the bar and the Coach stack, never the window, this controller or
///   a slot; the stack stands on its ground in the room's background (CoachSlotController's `ground`), which iOS 26.x's
///   glass bar reads under every Coach screen (H9 fix-1).
/// - **The native tabs over the page** (build 65): a table, one row a tab (`nativeTabs`: Log, Progress, Settings), each
///   with its slot, its mode and its quiet state. Such a tab is WEB until its native stack is installed (`install(_:for:)`) and its mode set.
///   While it is NATIVE and selected the web view waits behind the stack as behind the Coach's, except in a visit: a
///   sheet of the page's open there, the web view over the stack and clear where the page draws nothing.
/// - **One rule each** (`Rules`): whether a native screen covers the page, the web view's hiding, the bar's, a visit and
///   the clear web view are worked out from the selected tab, the tabs' modes, the sheets and the fallback, and put
///   on screen by `applyShown()` after every change of those; nothing sets one of them by itself.
/// - **The workout** (build 68): a layer and no tab. Full it lies in the Log's slot over the native Log and under a visit, the
///   bar down; small it is UIKit's own bar over the tab bar (`bottomAccessory`), on every tab, up and down with the tab bar.
///   `setWorkout(_:owner:)` is the one way to a size; another tab in front makes a full one small.
/// - **The fallback** (contract 10.3): the bar hidden for good, the Coach tab and the native tabs WEB where they stand, and every
///   later selection answered with the current state.
///
/// It sends nothing to the page itself: everything goes out through `hooks`, which ShellBridge fills (H7). The web
/// controller stays the controller Capacitor presents from, always in the selected slot, so its presentations work on
/// every tab. iOS 26 and later only (H2's gate builds it nowhere else, D39).
@available(iOS 26.0, *)
@MainActor
public final class RootTabController: UITabBarController, UITabBarControllerDelegate {
    /// Where a selection came from (contract 8.1).
    public enum Source: Equatable, Sendable {
        /// The owner's tap (and every route UIKit takes through `shouldSelect`).
        case tap
        /// The page's `selectTab {tab, intent?}`.
        case page(intent: String?)
        /// `trovo://start` (`share: false`) or `trovo://share` (held).
        case deepLink(share: Bool)
        /// The first frame.
        case initial
        /// A set of the selection outside the funnel, redirected.
        case stray
        /// The scene's fallback: for completeness only, it changes no selection.
        case fallback

        public var word: String {
            switch self {
            case .tap: return "tap"
            case .page: return "page"
            case .deepLink: return "deepLink"
            case .initial: return "initial"
            case .stray: return "stray"
            case .fallback: return "fallback"
            }
        }
    }

    /// The Coach tab's modes, per scene (contract 1.4, I13): WAITING only from the scene's start until its first
    /// declaration; NATIVE with the home at the stack's root; WEB with the web view showing in the Coach slot.
    public enum CoachMode: String, Sendable {
        case waiting, native, web
    }

    /// The modes of a tab that is the page's or a native stack over it (Settings, build 65; Progress, build 66; Log, build 67), per scene: WEB until the
    /// page asks for the native one.
    public enum NativeMode: String, Sendable {
        case web, native
    }

    /// Where the native workout stands (build 68): nowhere (there is none, or it is the page's own), over the whole of the
    /// native Log, or in the small bar over the tab bar.
    public enum WorkoutPlace: String, Sendable {
        case web, full, small
    }

    /// The tabs the app makes native over the page: the table's rows.
    nonisolated static let nativeTabs = ["log", "progress", "settings"]

    /// One row of the table: a tab that is the page's or a native stack over it.
    @MainActor
    struct NativeTab {
        let slot = NativeSlotController()
        var mode: NativeMode = .web
        /// The shell's question is open over it: the list has given up its keys and VoiceOver leaves it.
        var quiet = false
        /// The tab's own card lies over its list (Progress' day): the bar is down as under a sheet of the page's.
        var card = false
    }

    /// What is on screen, worked out from the state and from nothing else. Every question of the kind "is the page
    /// covered" is asked here; a second copy of a rule would differ from it one day.
    struct Rules: Equatable {
        var selected: String
        var coach: CoachMode
        /// The tabs over the page that are NATIVE.
        var native: Set<String>
        var sheets: Bool
        var fellBack: Bool
        /// The native tabs with a card of their own up.
        var cards: Set<String> = []
        var workout: WorkoutPlace = .web
        /// The workout is filed: its summary has no small size.
        var filed = false

        /// The Coach tab's own stack is on screen (its WAITING ground included).
        var coachUp: Bool { selected == "coach" && coach != .web }
        /// The tab over the page whose native stack is on screen, whether or not a sheet of the page's lies over it.
        var nativeUp: String? { native.contains(selected) && !fellBack ? selected : nil }
        /// The full workout lies over the native Log.
        var fullUp: Bool { workout == .full && nativeUp == "log" }
        /// The workout's small bar stands over the tab bar.
        var smallUp: Bool { workout == .small && !filed && !barHidden }
        /// The native screen in front, by the name of its crash marker: the full workout, else the tab's.
        var front: String? { fullUp ? "workout" : nativeUp }
        /// A sheet of the page's is open over a native tab.
        var visit: Bool { nativeUp != nil && sheets }
        /// A native screen covers the page: the web view is hidden, and the page is told (`shell.covered`).
        var covers: Bool { coachUp || (nativeUp != nil && !visit) }
        /// `Fixtures/shell/bar.json`: hidden after the fallback, and while a sheet is open on anything but the Coach stack; and
        /// under a native tab's own card and the full workout.
        var barHidden: Bool { fellBack || (sheets && !coachUp) || fullUp || nativeUp.map(cards.contains) == true }
        /// The change to `after` puts what a sheet of the page's covered back under the finger: the bar, or a native list.
        func uncovers(_ after: Rules) -> Bool { (visit && !after.visit) || (barHidden && !after.barHidden) }
    }

    /// What the root tells the shell (ShellBridge, H7); it sends nothing to the page itself.
    public struct Hooks {
        /// `shell.covered {on}`: before a native screen covers the page (a move into a WAITING or NATIVE Coach tab or
        /// another NATIVE tab, the selected tab turning NATIVE, a visit's end) and after it no longer does; never from
        /// one native tab to the other.
        public var covered: (Bool) -> Void = { _ in }
        /// A selection ran: the tab, its seq, the source, and whether it was the owner's re-tap (`again`).
        public var selected: (String, Int, Source, Bool) -> Void = { _, _, _, _ in }
        /// A stray was counted (the tab it asked for, or "index n" for none).
        public var stray: (String) -> Void = { _ in }
        /// The shell's own change of the bar's numbers (`tabs.bar`): a selection that hides or shows it, a safe-area or
        /// trait change that moves it. Not for `setSheets`, whose answer carries the numbers.
        public var barChanged: (BarMetrics) -> Void = { _ in }
        /// The `tabs` short section (contract 10.2): true as a funnel run, a bar hide or show, a mode change of the
        /// selected tab or the fallback begins, false when it is done (a show when its animation is, `showSection` at
        /// most), or, when a native tab over the page comes on screen, before its list draws (`handToList`).
        public var section: (Bool) -> Void = { _ in }
        /// Whether Coach is selected and not WEB, after every selection, mode change and hold that ends by its time
        /// (ScreenHost's `selectionChanged()` follows it: markers, the toast's anchor, ops waiting on the stack).
        public var coachShown: (Bool) -> Void = { _ in }
        /// A visit to this native tab began (the page's sheet is on screen over it, the bar down) or ended. Last in the turn,
        /// after the bar; when the tab was left, after `selected`.
        public var visitChanged: (String, Bool) -> Void = { _, _ in }
        /// This native tab came on the screen (told before it draws, unless a visit begins with it), or left it: another
        /// tab, WEB, the fallback. Told with `visitChanged`: as it leaves, before the visit's end. From one native tab
        /// straight to the other, all of the one that leaves comes first.
        /// The full workout is one of these too, by its own name, and what it lies over has then left the screen.
        public var nativeShown: (String, Bool) -> Void = { _, _ in }
        /// The workout's small bar comes up in the closure it is given. That one is the workout's alone: whatever part of the
        /// `tabs` section is open stands aside for it.
        public var smallComes: (() -> Void) -> Void = { $0() }
        /// The workout went to this size (never `web`): last in the turn, after `selected` and `barChanged`.
        public var workoutPlaced: (WorkoutPlace) -> Void = { _ in }
        public init() {}
    }

    /// One selection (contract 15.3): `moved` is false for the owner's re-tap.
    public struct FunnelRun: Equatable, Sendable {
        public let source: Source
        public let from: String?
        public let to: String
        public let seq: Int
        public let moved: Bool
        /// Epoch milliseconds at the run's start and end.
        public let t0: Double
        public let t1: Double

        public var json: [String: Any] {
            var o: [String: Any] = ["source": source.word, "from": from ?? NSNull(), "to": to, "seq": seq, "moved": moved,
                                    "t0": t0, "t1": t1]
            switch source {
            case .page(let intent): o["intent"] = intent ?? NSNull()
            case .deepLink(let share): o["share"] = share
            default: break
            }
            if !moved { o["again"] = true }
            return o
        }
    }

    private struct BarNumbers: Equatable {
        let h: Int
        let safe: Int
    }

    /// The end of an animated show's section, said once by whichever comes first.
    @MainActor
    private final class SectionEnd {
        private var hooks: Hooks?
        init(_ hooks: Hooks) { self.hooks = hooks }
        func fire() {
            guard let h = hooks else { return }
            hooks = nil
            h.section(false)
        }
    }

    static let log = Logger(subsystem: "app.kt.trainer", category: "tabs")

    /// The SuperoViewController (FPUI cannot name its type). Its view is the web view.
    public let web: UIViewController
    public let webView: WKWebView
    public var hooks: Hooks
    public private(set) var look: TabsModel
    /// The room the root was built with: the first frame's, before any TabsModel (contract 6.1: SceneDelegate's Debug
    /// `-devTheme`, else the owner's room as the store holds it or, where it cannot say, as it was last drawn, else
    /// Heavyweight), as the page's room id.
    public let firstRoom: String
    /// The slots in the bar's order (contract 1.2): the CoachSlotController, a NativeSlotController for every row of the
    /// table and a WebSlotController for every other tab.
    let slots: [UIViewController]
    let coachSlot: CoachSlotController
    /// The table, by the tab's id. Its rows are set at the init and stay.
    private(set) var native: [String: NativeTab]
    /// Where the web view passes through during a selection: full-bleed at index 0 of this controller's view, in the
    /// window for the root's whole life.
    let parking = UIView()

    /// The scene's selection counter (contract 8.1).
    public private(set) var seq = 0
    /// Selections made outside the funnel (counted and redirected).
    public private(set) var strays = 0
    /// The page's sheets state (contract 3.4): per document, reset at each document start.
    public private(set) var sheetsOpen = false
    /// Set once by `fallBack(why:at:)` (contract 10.3).
    public private(set) var fellBack: (why: FellBackWhy, at: Date)?
    public private(set) var coachMode: CoachMode = .waiting
    /// The newest hub model's `resume` (contract 6.2; H10 sets it, false until then): the hold for any entry.
    public var coachResume = false
    /// The home is kept blank for a push on its way (contract 8.1).
    public private(set) var held = false
    /// The revision of the bar's numbers: it rises with every change the root measures (the flag's guess is rev 0).
    public private(set) var barRev = 0
    /// The home's route for `describe()` (H10 sets it from the hub's model).
    public var homeRoute: () -> String = { "home" }
#if DEBUG
    /// Every funnel run, for the probe's `funnel` event (H11).
    public var onFunnelRun: ((FunnelRun) -> Void)?
    /// Every VoiceOver screen change the root posts, for the probe's `screenChanged` event (contract 15.3: a funnel run's
    /// event with when its `.screenChanged` was posted): the argument, the seq of the funnel run whose step 7 it is (nil
    /// when no run made it: the Coach tab's mode changing under the owner, the fallback), and why: `run` (the run's own,
    /// at once or once its page has drawn the tab), `hold` (the run's hold ran out), `mode`, `fallback`. Never the
    /// root's seq at the post: a re-tap takes the next seq and posts nothing of its own (8.1 step 7), so a web tab heard
    /// after a re-tap is still its move's.
    public var onScreenChanged: ((_ argument: Any?, _ run: Int?, _ why: String) -> Void)?
#endif

    /// The hold's budget (tests shorten it).
    var holdBudget: TimeInterval = 0.5
    /// How long what a sheet of the page's covered takes no touch once the sheet is gone (`beginRest`): as long as the
    /// page's own guard of two quick taps and ShellOverlay's `linger`. 0 is none (tests that ask by a touch what is in front).
    var rest: TimeInterval = 0.35
    /// VoiceOver's screen change (tests record it).
    var postScreenChanged: (Any?) -> Void = { UIAccessibility.post(notification: .screenChanged, argument: $0) }
    /// Reduce Motion (tests inject it).
    var reduceMotion: () -> Bool = { UIAccessibility.isReduceMotionEnabled }
    /// Every hide and show the root asked of the bar, with its animation (tests read it).
    private(set) var barCalls: [(hidden: Bool, animated: Bool)] = []

    private var guardDown = false
    private var inRun = false
    private var inBarChange = false
    private var runs: [FunnelRun] = []
    private var lastBar: BarNumbers?
    private var holdWork: DispatchWorkItem?
    private weak var heldView: UIView?
    /// A destination whose slot was not in the window when the web view should have gone in (see `place(in:)`).
    private weak var pendingPlace: UIViewController?
    /// The newest moving run into a web destination that VoiceOver has not heard yet (contract 8.1 step 7).
    private var announce: (seq: Int, tab: String)?
    /// The native tab `hooks.nativeShown` and the one `hooks.visitChanged` last said is on screen.
    private var shownTold: String?
    private var visitTold: String?
    /// The bar's height the last time it was up: the room a native tab keeps under its list while it is down.
    private var barUp: CGFloat = 83
    /// The web view was made clear, and has not got the room's ground back yet (`applyWebGround`).
    private var webClear = false
    /// Over everything while a rest runs (`beginRest`), else out of the tree.
    private let restView = RestView()
    private var restWork: DispatchWorkItem?
    /// The seq of the run (or mode change) that took the native tabs off the screen, until the page has drawn what is
    /// there now (`webDrawn(seq:)`): the web view stays clear, and the clock the room's.
    private var clearSince: Int? { didSet { if clearSince == nil { leftBehind?.removeFromSuperview(); leftBehind = nil } } }
    /// A picture of the native list that went from under a sheet of the page's, behind the clear web view until the page has
    /// drawn what takes its place (a workout begun on its overview): without it the sheet stood over the bare ground for the
    /// time the page needs, 0.28 s on a busy simulator.
    private(set) var leftBehind: UIView?
    /// A native list came back over the page's own tab, and nothing has shown yet that the page has drawn since: brought to
    /// the front it would stand there with its last frame from before (a workout just finished, for 0.09 s, before COMPLETE).
    private var pageStale = false
    /// So the first visit begun after that keeps the list in front until the page has drawn (`pageFresh`).
    private(set) var visitWaits = false
    /// The workout (build 68): where it stands, the tab the owner made it full from, and its small bar.
    public private(set) var workout: WorkoutPlace = .web
    private(set) var workoutFrom: String?
    private var smallBar: UITabAccessory?
    private var workoutQuiet = false
    /// The workout is filed: its summary is never small (the host says so with each model).
    public var workoutFiled = false { didSet { if workoutFiled != oldValue, workout == .small { settleSmall() } } }
    /// While the full workout moves, a picture of what stood there: of itself on its way down, over what is there by then, and
    /// of all it covers while it comes up, under it.
    private(set) var moving: UIView?
    /// How long the full workout takes to come up or to go down (0 in tests that look at what stands there).
    var slide: TimeInterval = 0.4
    /// The native tabs that have given their place back to the page's in this scene (the Log, for a workout).
    private var left: Set<String> = []
    private var loading: NSKeyValueObservation?

    /// The first frame (contract 2.4, 8.1 `initial`): the views load, `first` is selected with the stray guard down and the
    /// web controller placed in its slot (hidden in the Coach slot when `first` is Coach: WAITING), so the first document
    /// starts in the window in the turn the root becomes the window's root.
    public convenience init(web: UIViewController, webView: WKWebView, first: String, look: TabsModel, hooks: Hooks = Hooks()) {
        self.init(web: web, webView: webView, first: first, look: look, native: Self.nativeTabs, hooks: hooks)
    }

    /// The same over a table of these rows (the tests' own).
    init(web: UIViewController, webView: WKWebView, first: String, look: TabsModel, native ids: [String], hooks: Hooks = Hooks()) {
        self.web = web
        self.webView = webView
        self.look = look
        firstRoom = look.room.id
        self.hooks = hooks
        let coach = CoachSlotController(background: TabBarLook.background(look), paper: look.paper)
        coachSlot = coach
        let table = Dictionary(uniqueKeysWithValues: ids.map { ($0, NativeTab()) })
        native = table
        slots = ShellTabs.ids.map { $0 == "coach" ? coach : table[$0]?.slot ?? WebSlotController(tabId: $0) }
        super.init(nibName: nil, bundle: nil)
        for (i, id) in ShellTabs.ids.enumerated() { slots[i].tabBarItem = TabBarLook.item(id, look: look) }
        delegate = self
        tabBarMinimizeBehavior = .never
        webView.scrollView.bottomEdgeEffect.isHidden = true
        guardDown = true
        setViewControllers(slots, animated: false)
        guardDown = false
        loadViewIfNeeded()
        coachSlot.loadViewIfNeeded()
        apply(look)
        placeFirst(ShellTabs.isTab(first) ? first : "log")
        // Capacitor saves `isOpaque` as its first load begins and puts it back as that load ends, a hello or two later
        loading = webView.observe(\.isLoading) { [weak self] _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.applyWebGround() } }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        parking.frame = view.bounds
        parking.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        parking.isUserInteractionEnabled = false
        view.insertSubview(parking, at: 0)
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        paintBarContainer()
        if !inRun, let dest = pendingPlace, dest === super.selectedViewController {
            place(in: dest)
            applyShown()
        }
        noteBarChange()
    }

    /// The bar's guess before the window exists (contract 2.2; delta 14.1): the glass bar is 83 pt on every iPhone the tab
    /// root runs on, over a 34 pt home inset on a screen taller than 2:1 (every Face ID iPhone) and none otherwise.
    public static func predicted(screen: CGSize) -> (h: Int, safe: Int) {
        let long = max(screen.width, screen.height), short = min(screen.width, screen.height)
        return (83, short > 0 && long / short > 2 ? 34 : 0)
    }

    // MARK: The selection

    /// The selected tab's id.
    public var selected: String { ShellTabIndex.tab(super.selectedIndex) ?? ShellTabs.ids[0] }

    /// The funnel (contract 8.1): selects `tab` and answers the selection and its seq after the run. A fallen-back root,
    /// an unknown id or the `fallback` source move nothing and answer the current state; so does a page or deep-link
    /// selection of the selected tab, while the owner's re-tap takes the next seq and says `again`.
    @discardableResult
    public func select(_ tab: String, source: Source) -> (tab: String, seq: Int) {
        let from = selected
        guard fellBack == nil, ShellTabs.isTab(tab), source != .fallback else { return (from, seq) }
        guard !inRun else {
            Self.log.error("tabs: a selection of \(tab, privacy: .public) asked inside a funnel run: not run")
            return (from, seq)
        }
        guard tab != from else {
            guard source == .tap else { return (from, seq) }
            let t0 = Self.now()
            seq += 1
            hooks.selected(tab, seq, .tap, true)
            record(FunnelRun(source: .tap, from: from, to: tab, seq: seq, moved: false, t0: t0, t1: Self.now()))
            return (tab, seq)
        }
        return move(from: from, to: tab, source: source)
    }

    /// `size`: where the workout stands after it; another tab in front makes a full one small.
    private func move(from: String, to tab: String, source: Source, workout size: WorkoutPlace? = nil) -> (tab: String, seq: Int) {
        guard let i = ShellTabIndex.of(tab) else { return (from, seq) }
        let t0 = Self.now()
        inRun = true
        hooks.section(true)
        endEditing()
        let before = rules
        var after = before
        after.selected = tab
        after.workout = size ?? (workout == .full ? .small : workout)
        if after.workout != workout { workoutFrom = nil }
        let picture = pictureOfMove(from: before, to: after)
        if after.covers, !before.covers { hooks.covered(true) }
        if from == "coach" { endHold(post: false) }
        // Park, select, place (delta 14.4): the web view never leaves the window.
        let v = web.view!
        v.frame = parking.bounds
        parking.addSubview(v)
        guardDown = true
        UIView.performWithoutAnimation { super.selectedIndex = i }
        guardDown = false
        workout = after.workout
        let list = handToList()
        place(in: slots[i])
        noteNative(from: before, to: after, seq: seq + 1)
        applyShown()
        if before.covers, !after.covers { hooks.covered(false) }
        if after.coachUp, coachMode == .native, !chatPushed, holdWanted(source) { startHold() }
        seq += 1
        hooks.selected(tab, seq, source, false)
        let barBefore = barRev
        applyBar(animated: false)
        settleBar()
        // a sheet's button that leads into the native Coach: the page selects the tab first, its sheet's call comes after
        if before.uncovers(after) { beginRest() }
        reportBar(since: barBefore)
        slideWorkout(from: before, to: after, picture)
        setNeedsStatusBarAppearanceUpdate()
        // VoiceOver (step 7): a WAITING or NATIVE Coach tab at once (a held one when its hold runs out); a web destination
        // once the page has drawn it, a page selection's at this run's end, never the first frame's
        let run = seq
        if after.covers {
            announce = nil
            if !held { post(nativeView, run: run, why: "run") }
        } else {
            announce = source == .initial ? nil : (run, tab)
            if case .page = source { announceWeb(seq: run) }
        }
        tellNative()
        hooks.coachShown(after.coachUp)
        record(FunnelRun(source: source, from: from, to: tab, seq: run, moved: true, t0: t0, t1: Self.now()))
        inRun = false
        if !list { hooks.section(false) }
        if before.workout != after.workout { hooks.workoutPlaced(after.workout) }
        return (tab, run)
    }

    /// The first frame: no hook (nothing is linked yet), no seq (the first run is 1).
    private func placeFirst(_ tab: String) {
        guard let i = ShellTabIndex.of(tab) else { return }
        let t0 = Self.now()
        guardDown = true
        UIView.performWithoutAnimation { super.selectedIndex = i }
        guardDown = false
        place(in: slots[i])
        applyShown()
        record(FunnelRun(source: .initial, from: nil, to: tab, seq: seq, moved: true, t0: t0, t1: Self.now()))
    }

    /// Puts the web view in the destination's container (it may come from the parking view, never from outside the
    /// window), then moves the web controller's containment: the view first, the order UIKit's hierarchy check allows.
    /// A destination UIKit has not put in the window yet (never seen: under `performWithoutAnimation` the selected slot
    /// is in the window when the set returns) keeps the web view parked until a layout pass has put it there.
    private func place(in dest: UIViewController) {
        let container: UIView = dest === coachSlot ? coachSlot.webArea : dest.view
        if view.window != nil, container.window == nil { view.layoutIfNeeded() }
        if view.window != nil, container.window == nil {
            Self.log.error("tabs: the selected slot is not in the window yet: the web view waits in the parking view")
            pendingPlace = dest
            return
        }
        pendingPlace = nil
        let v = web.view!
        if v.superview !== container {
            v.frame = container.bounds
            container.addSubview(v)
        } else if v.frame != container.bounds {
            v.frame = container.bounds
        }
        v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        if web.parent !== dest {
            if web.parent != nil {
                web.willMove(toParent: nil)
                web.removeFromParent()
            }
            dest.addChild(web)
            web.didMove(toParent: dest)
        }
    }

    // MARK: What is on screen

    var rules: Rules {
        Rules(selected: selected, coach: coachMode, native: Set(native.filter { $0.value.mode == .native }.keys), sheets: sheetsOpen,
              fellBack: fellBack != nil, cards: Set(native.filter(\.value.card).keys), workout: workout, filed: workoutFiled)
    }

    /// Whether a native screen covers the page now (`shell.covered`).
    public var covers: Bool { rules.covers }
    /// Whether the owner is on a sheet of the page's over a native tab.
    public var visit: Bool { rules.visit }

    /// Puts the rules on screen, all but the bar (`applyBar`, `changeBar`): the web view hidden, and from VoiceOver too,
    /// exactly while a native screen covers it (contract 8.2), the native stacks, and the web view's ground.
    private func applyShown() {
        let r = rules
        let v = web.view!
        if v.isHidden != r.covers { v.isHidden = r.covers }
        if v.accessibilityElementsHidden != r.covers { v.accessibilityElementsHidden = r.covers }
        coachSlot.showStack(coachMode != .web)
        for (id, tab) in native {
            let up = r.nativeUp == id
            tab.slot.show(native: r.native.contains(id) && !r.fellBack, visit: up && r.visit, waits: up && visitWaits, quiet: tab.quiet,
                          room: up ? barRoom : nil)
            if id == "log" { tab.slot.show(layer: r.fullUp, visit: r.visit, quiet: workoutQuiet) }
        }
        applyWebGround()
    }

    /// What the bottom safe area of the native tab on screen needs for the room the bar takes, while the bar is down over
    /// it: its list stands still through a visit. There before the bar goes (`applyShown`) and until it is back
    /// (`settleBar`): a list at its very end has no room to spare, and any less in between lets it slide down by the bar's
    /// height for good. nil while no native tab over the page is up; every other tab's is left as it is.
    private var barRoom: CGFloat? {
        guard rules.nativeUp != nil else { return nil }
        guard rules.barHidden || isTabBarHidden else { return 0 }
        return max(0, barUp - (view.window?.safeAreaInsets.bottom ?? view.safeAreaInsets.bottom))
    }

    /// The bar's height from the screen's bottom while it shows, else 0.
    public var barTaken: CGFloat { rules.barHidden ? 0 : barUp }

    /// The shell's question is open over the native tab `id`, or went (NativeTab's `quiet`).
    func quiet(_ on: Bool, for id: String) {
        if id == "workout" {
            guard on != workoutQuiet else { return }
            workoutQuiet = on
            if on { workoutLayer?.view.endEditing(true) }
            applyShown()
            return
        }
        guard let tab = native[id], on != tab.quiet else { return }
        native[id]?.quiet = on
        if on { tab.slot.content?.view.endEditing(true) }
        applyShown()
    }

    /// The card of the native tab `id` came up over its list, or went. The list keeps its room for the bar, and for a
    /// moment nothing takes a touch (`beginRest`): the second of two quick taps on a day would press the dimmed list, on the
    /// card's cross what comes back under it.
    func setCard(_ on: Bool, for id: String) {
        guard let tab = native[id], on != tab.card else { return }
        native[id]?.card = on
        guard rules.nativeUp == id else { return }
        // the card draws here, under its tab's own marker, before the bar's section begins and with none left open by a bar
        // still fading in: a death in it would be the bar's
        showEnd?.fire()
        applyShown()
        view.layoutIfNeeded()
        let barBefore = barRev
        changeBar(animated: true)
        reportBar(since: barBefore)
        if !rules.visit { beginRest() }
    }

    /// The native screen over the page that is in front: the full workout, else the tab's stack.
    private var contentUp: UIViewController? { rules.fullUp ? workoutLayer : rules.nativeUp.flatMap { native[$0]?.slot.content } }

    /// The native screen that covers the page, for VoiceOver.
    private var nativeView: UIView? {
        if rules.coachUp { return coachSlot.nav.topViewController?.view }
        let c = contentUp
        return (c as? any NativeTabFront)?.front ?? (c as? UINavigationController)?.topViewController?.view ?? c?.view
    }

    /// From `before` to `after` in the run or change of `seq`: the native tab leaves the screen, so the page still has to
    /// draw what comes after it; or one is on it, the same or the other, and nothing is waited for.
    private func noteNative(from before: Rules, to after: Rules, seq: Int) {
        if after.nativeUp != nil { clearSince = nil } else if before.nativeUp != nil { clearSince = seq }
    }

    /// The web view's own ground: what shows of it wherever the page has drawn nothing (a cold start, a reload, the next
    /// tab after a native one, and behind the keys once the page has moved up for them).
    /// - Clear while a native tab over the page is on screen (a visit shows the list through it) and after it until the page
    ///   has drawn the next tab: the page draws no ground of its own there.
    /// - Else the room's (build 66), from the first frame on. Capacitor gives it capacitor.config.json's one colour,
    ///   Heavyweight's paper, in every room, and Lime flashed that at every start and on every way out of native Settings.
    /// `isOpaque` is touched only for the clear web view: Capacitor turns it itself around its first load.
    private func applyWebGround() {
        let clear = rules.nativeUp != nil || clearSince != nil
        if clear != webClear {
            webClear = clear
            webView.underPageBackgroundColor = clear ? .clear : nil
            if !clear { webView.isOpaque = true }
        }
        if clear, webView.isOpaque { webView.isOpaque = false }
        let ground = clear ? UIColor.clear : TabBarLook.background(look)
        if webView.backgroundColor != ground { webView.backgroundColor = ground }
        if webView.scrollView.backgroundColor != ground { webView.scrollView.backgroundColor = ground }
    }

    /// The page has drawn the selection of `seq`, or never will (the bridge: that run's `tabs.select` answered or failed,
    /// the hello that carried it answered, a page selection's own task over, the page told that the tab is its own
    /// again): what waited for it since the native tab left the screen is put back.
    public func webDrawn(seq s: Int) {
        guard let since = clearSince, s >= since else { return }
        clearSince = nil
        applyWebGround()
        setNeedsStatusBarAppearanceUpdate()
    }

    /// The page has drawn since the native list came back over it: a visit has it in front.
    func pageFresh() {
        guard visitWaits else { return }
        (pageStale, visitWaits) = (false, false)
        applyShown()
    }

    /// Whether the page still has to draw what follows a native tab (`webDrawn(seq:)`).
    public var awaitsPage: Bool { clearSince != nil }

    /// The tab on screen is the page's, which draws only a stand-in there, with no ground, until the native stack comes: at a
    /// start on a tab that may be native (the Log, build 67). The web view is clear as after a native tab, so the room's bare
    /// ground shows through it from the first frame on, until the stack is there or the page has drawn a tab (`webDrawn(seq:)`).
    public func awaitNative() {
        guard native[selected] != nil, rules.nativeUp == nil, fellBack == nil else { return }
        clearSince = seq
        applyWebGround()
        setNeedsStatusBarAppearanceUpdate()
    }

    /// The native list is what this change puts on screen, and it draws before the change is over. A death in there is
    /// that tab's own: the marker of the tab just left goes (`coachShown`, which the end of the change says again, or
    /// `nativeShown`), its own is set (`nativeShown`, the bridge's), then the `tabs` section ends, so the next launch turns
    /// that tab off and leaves the bar and the others. Under one of the page's sheets the list has no marker of its own; the section ends
    /// all the same, or a death there would turn the bar off. True when it was so: the section has ended already.
    private func handToList() -> Bool {
        let r = rules
        guard r.nativeUp != nil else { return false }
        hooks.coachShown(false)
        if r.covers { tellNative() }
        hooks.section(false)
        return true
    }

    private func tellNative() {
        let up = rules.front, visited = rules.visit ? up : nil
        if let gone = shownTold, gone != up {
            shownTold = nil
            hooks.nativeShown(gone, false)
        }
        if let gone = visitTold, gone != visited {
            visitTold = nil
            hooks.visitChanged(gone, false)
        }
        if let up, up != shownTold {
            shownTold = up
            hooks.nativeShown(up, true)
        }
        if let visited, visited != visitTold {
            visitTold = visited
            hooks.visitChanged(visited, true)
        }
    }

    private var chatPushed: Bool { coachSlot.nav.viewControllers.count > 1 }

    /// Step 1 (contract 8.1, 8.5): editing ends in the window (the web view's keys and any native field's), then once more
    /// inside the web view: a native field inside it hands first responder to WebKit's content view as it resigns
    /// (measured in RootTabControllerTests 4), which would otherwise go on holding it behind the native Coach tab.
    private func endEditing() {
        guard let window = view.window else { return }
        window.endEditing(true)
        if web.view.window === window { web.view.endEditing(true) }
    }

    /// A new seq for the current selection, for the bridge's resend after a failed `tabs.select` (contract 4.3, D12).
    public func restate() -> (tab: String, seq: Int) {
        seq += 1
        return (selected, seq)
    }

    /// The seq of the newest move into a web destination that VoiceOver has not heard yet, nil when none waits: a move
    /// whose `tabs.select` no document answered (sent before a hello, or its document went) is heard once the next
    /// hello's answer, which carries the selection, has reached the page (the bridge, contract 8.1 step 7).
    public var pendingWebAnnounce: Int? { announce?.seq }

    /// VoiceOver's screen change for a run into a web destination (contract 8.1 step 7, I17): posted with the web view
    /// once the page has drawn that tab (the bridge calls it when the run's `tabs.select` is answered or has failed, or
    /// after the hello that carried it; a page run calls it at its end), only while that run is the newest move and its
    /// tab is still a web destination. After the fallback too: it changes no selection, and the page still draws the tab
    /// its `tabs.select` went for (sent before the fallback's `screens.off`).
    public func announceWeb(seq s: Int) {
        guard let a = announce, a.seq == s else { return }
        announce = nil
        guard selected == a.tab, !rules.covers, webView.window != nil else { return }
        post(webView, run: s, why: "run")
    }

    /// VoiceOver's screen change (contract 8.1 step 7, D45) for the funnel run `run` (nil: none made it), said by `why`
    /// (`onScreenChanged`'s words).
    private func post(_ argument: Any?, run: Int?, why: String) {
        postScreenChanged(argument)
#if DEBUG
        onScreenChanged?(argument, run, why)
#endif
    }

    // MARK: UIKit's routes in

    public func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        if let i = slots.firstIndex(where: { $0 === viewController }), let tab = ShellTabIndex.tab(i) {
            select(tab, source: .tap)
        }
        return false
    }

    public override var selectedIndex: Int {
        get { super.selectedIndex }
        set {
            if guardDown { super.selectedIndex = newValue } else { stray(index: newValue) }
        }
    }

    public override var selectedViewController: UIViewController? {
        get { super.selectedViewController }
        set {
            if guardDown {
                super.selectedViewController = newValue
            } else {
                stray(index: newValue.flatMap { v in slots.firstIndex { $0 === v } } ?? -1)
            }
        }
    }

    private func stray(index i: Int) {
        let tab = ShellTabIndex.tab(i)
        strays += 1
        let name = tab ?? "index \(i)"
        Self.log.fault("tabs: a selection outside the funnel (\(name, privacy: .public)): counted, redirected")
        hooks.stray(name)
        if let tab { select(tab, source: .stray) }
    }

    // MARK: The Coach tab

    /// The Coach tab's mode (contract 1.4, I13): WAITING only ever leaves, NATIVE needs a home (`setHome`), and after the
    /// fallback the tab stays WEB. On the selected tab editing ends first, the page is covered when the tab turns NATIVE
    /// (from WEB or WAITING: `coachHome` presented while Coach is selected, contract 8.4, so the bridge sends no covered of
    /// its own for it) and uncovered when it turns WEB, the bar follows, and VoiceOver hears the new content (the hub, or
    /// the page); turning WEB drops any hold.
    public func setCoachMode(_ m: CoachMode) {
        guard m != coachMode else { return }
        guard m != .waiting else {
            Self.log.error("tabs: the Coach tab never turns WAITING again (it is \(self.coachMode.rawValue, privacy: .public))")
            return
        }
        guard fellBack == nil else { return }
        guard m != .native || coachSlot.home != nil else {
            Self.log.error("tabs: the Coach tab turns NATIVE only on a home (setHome)")
            return
        }
        let shown = selected == "coach"
        if shown {
            hooks.section(true)
            endEditing()
        }
        if m == .web { endHold(post: false) }
        if shown, m == .native { hooks.covered(true) }
        coachMode = m
        applyShown()
        if shown {
            if m == .web { hooks.covered(false) }
            let barBefore = barRev
            inBarChange = true
            applyBar(animated: false)
            view.layoutIfNeeded()
            inBarChange = false
            reportBar(since: barBefore)
            setNeedsStatusBarAppearanceUpdate()
            announce = nil
            if m == .web {
                post(webView, run: nil, why: "mode")
            } else if !held {
                post(coachSlot.nav.topViewController?.view, run: nil, why: "mode")
            }
        }
        hooks.coachShown(shown && m != .web)
        if shown { hooks.section(false) }
    }

    /// The NATIVE root (H10: N's hub in ScreenHost's host, made once and reused): it replaces the WAITING ground or an
    /// earlier home at the stack's bottom, and the tab turns NATIVE (from WAITING or WEB, contract 1.4).
    public func setHome(_ home: UIViewController) {
        guard fellBack == nil else { return }
        if held, let old = heldView, old !== home.view {
            old.alpha = 1
            home.view.alpha = 0
            heldView = home.view
        }
        coachSlot.install(home: home)
        setCoachMode(.native)
    }

    // MARK: The native tabs over the page

    /// The mode of the tab `id`: WEB for one that is no row of the table. The workout, by its own name, is native while it
    /// stands at either size.
    public func mode(of id: String) -> NativeMode { id == "workout" ? (workout == .web ? .web : .native) : native[id]?.mode ?? .web }

    /// The native stack of the tab `id`, installed once and kept for the scene (build 65); the tab stays WEB until
    /// `setMode(.native, for:)`.
    public func install(_ content: UIViewController, for id: String) {
        guard fellBack == nil, let slot = native[id]?.slot else { return }
        slot.loadViewIfNeeded()
        slot.install(content)
        content.overrideUserInterfaceStyle = TabBarLook.style(look)
        applyShown()
    }

    /// The mode of the tab `id`: NATIVE needs its content, and after the fallback the tab stays WEB. On the selected tab, in
    /// one turn: editing ends, the page is told before the list covers it or after it is gone, the bar follows, and
    /// VoiceOver hears the new content. A sheet of the page's open at that moment stays on screen: turning NATIVE begins a
    /// visit, turning WEB ends one with the sheet over the page's own tab.
    public func setMode(_ m: NativeMode, for id: String) {
        guard m != mode(of: id), fellBack == nil else { return }
        guard m != .native || native[id]?.slot.content != nil else {
            Self.log.error("tabs: the \(id, privacy: .public) tab turns NATIVE only on its content (install)")
            return
        }
        let before = rules
        var after = before
        if m == .native { after.native.insert(id) } else { after.native.remove(id) }
        guard selected == id else {
            native[id]?.mode = m
            applyShown()
            return
        }
        hooks.section(true)
        if !after.visit, !before.visit { endEditing() }
        if after.covers, !before.covers { hooks.covered(true) }
        native[id]?.mode = m
        // the page's own tab was under the finger (its workout, closed), not its stand-in at a start
        let over = after.covers && !before.covers && !awaitsPage
        let list = handToList()
        let picture = before.visit && before.nativeUp == id && m == .web
            ? native[id]?.slot.content?.view.snapshotView(afterScreenUpdates: false) : nil
        noteNative(from: before, to: after, seq: seq)
        pageStale = m == .native && left.contains(id)
        visitWaits = false
        if m == .web { left.insert(id) }
        applyShown()
        if let picture, let slot = native[id]?.slot, awaitsPage {
            picture.isAccessibilityElement = false
            slot.view.insertSubview(picture, at: 0)
            leftBehind = picture
        }
        if over { beginRest() }
        if before.covers, !after.covers { hooks.covered(false) }
        let barBefore = barRev
        inBarChange = true
        applyBar(animated: false)
        settleBar()
        inBarChange = false
        reportBar(since: barBefore)
        setNeedsStatusBarAppearanceUpdate()
        if after.covers || before.covers {
            announce = nil
            post(after.covers ? nativeView : webView, run: nil, why: "mode")
        }
        tellNative()
        if !list { hooks.section(false) }
    }

    // MARK: The workout

    var workoutLayer: UIViewController? { native["log"]?.slot.layer }

    /// The workout's two sizes, installed once and kept for the scene: `full` over the native Log, `small` over the tab bar.
    /// It stays where it is, `web`, until `setWorkout(_:owner:)`.
    public func installWorkout(full: UIViewController, small: UIView) {
        guard fellBack == nil, smallBar == nil, let slot = native["log"]?.slot else { return }
        slot.loadViewIfNeeded()
        slot.install(layer: full)
        smallBar = UITabAccessory(contentView: small)
        full.overrideUserInterfaceStyle = TabBarLook.style(look)
        small.overrideUserInterfaceStyle = TabBarLook.style(look)
        applyShown()
    }

    /// The workout goes to `p`. Full from another tab selects the Log first; made small again by the owner (its arrow) it
    /// goes back to the tab it came from. What it changes under the finger takes no touch for a moment, and where everything
    /// stands has changed when this returns: only pictures move after it.
    public func setWorkout(_ p: WorkoutPlace, owner: Bool = false) {
        guard p != workout, fellBack == nil, !inRun, p == .web || smallBar != nil else { return }
        guard p != .full || mode(of: "log") == .native else {
            Self.log.error("tabs: the workout is full only over the native Log")
            return
        }
        let back = p == .small && owner ? workoutFrom : nil, from = selected
        if p == .full, from != "log" {
            _ = move(from: from, to: "log", source: .tap, workout: .full)
            workoutFrom = from
        } else if let back, back != from {
            _ = move(from: from, to: back, source: .tap, workout: .small)
        } else {
            resize(p)
        }
        beginRest(whole: true)
    }

    /// Another size on the same tab.
    private func resize(_ p: WorkoutPlace) {
        let before = rules
        var after = before
        after.workout = p
        if before.fullUp || after.fullUp, !before.visit { endEditing() }
        let picture = pictureOfMove(from: before, to: after)
        // as a card (`setCard`): what comes draws here, under its own marker, before the bar's section begins and with none
        // left open by a bar still fading in
        showEnd?.fire()
        (workout, workoutFrom) = (p, nil)
        if before.front != after.front { tellNative() }
        applyShown()
        view.layoutIfNeeded()
        let barBefore = barRev
        changeBar(animated: true)
        reportBar(since: barBefore)
        slideWorkout(from: before, to: after, picture)
        setNeedsStatusBarAppearanceUpdate()
        if before.front != after.front, !after.visit { post(nativeView, run: nil, why: "mode") }
        if p != .web { hooks.workoutPlaced(p) }
    }

    /// The small bar comes back or goes because the workout was filed or begun anew: the numbers follow.
    private func settleSmall() {
        let barBefore = barRev
        changeBar(animated: true)
        reportBar(since: barBefore)
    }

    /// What stands there before the full workout comes or goes: all of the screen, or itself. None where a sheet of the page's
    /// is in front, which covers the change.
    private func pictureOfMove(from before: Rules, to after: Rules) -> UIView? {
        guard before.fullUp != after.fullUp, slide > 0, !before.visit, !after.visit else { return nil }
        return (after.fullUp ? view : workoutLayer?.view)?.snapshotView(afterScreenUpdates: false)
    }

    /// The full workout comes up from below, and a picture of it goes down. Only what is drawn moves: the layer's own place
    /// (and so its safe area, and what a finger finds) is the last one from the start.
    private func slideWorkout(from before: Rules, to after: Rules, _ picture: UIView?) {
        guard before.fullUp != after.fullUp else { return }
        moving?.removeFromSuperview()
        moving = nil
        guard let picture, let slot = selectedViewController?.view, let layer = workoutLayer?.view else { return }
        let still = reduceMotion(), time = still ? slide / 2 : slide, down = CGAffineTransform(translationX: 0, y: slot.bounds.height)
        picture.accessibilityElementsHidden = true
        picture.isUserInteractionEnabled = false
        picture.frame = slot.bounds
        moving = picture
        let done: (Bool) -> Void = { [weak self] _ in
            picture.removeFromSuperview()
            if self?.moving === picture { self?.moving = nil }
        }
        if after.fullUp {
            slot.insertSubview(picture, belowSubview: layer)
            let a = CABasicAnimation(keyPath: still ? "opacity" : "transform.translation.y")
            (a.fromValue, a.toValue, a.duration) = still ? (0, 1, time) : (slot.bounds.height, 0, time)
            a.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            CATransaction.begin()
            CATransaction.setCompletionBlock { MainActor.assumeIsolated { done(true) } }
            layer.layer.add(a, forKey: "workout")
            CATransaction.commit()
        } else {
            slot.addSubview(picture)
            UIView.animate(withDuration: time, delay: 0, options: [.curveEaseIn, .allowUserInteraction], animations: {
                if still { picture.alpha = 0 } else { picture.transform = down }
            }, completion: done)
        }
    }

    // MARK: The hold

    private func holdWanted(_ source: Source) -> Bool {
        if coachResume { return true }
        switch source {
        case .page(let intent): return intent == "chat" || intent == "intake"
        case .deepLink(let share): return share
        default: return false
        }
    }

    private func startHold() {
        holdWork?.cancel()
        held = true
        heldView = coachSlot.nav.viewControllers.first?.view
        heldView?.alpha = 0
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.endHold(post: true) }
        }
        holdWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + holdBudget, execute: work)
    }

    /// Ends the hold now (ScreenHost's push calls it right after a held push, H5). It posts nothing: ScreenHost announces
    /// the chat once UIKit has shown it.
    public func releaseHold() {
        endHold(post: false)
    }

    private func endHold(post: Bool) {
        holdWork?.cancel()
        holdWork = nil
        guard held else { return }
        held = false
        heldView?.alpha = 1
        heldView = nil
        guard post, fellBack == nil, selected == "coach", coachMode == .native else { return }
        // the run that entered the tab and started the hold: every later move ends it first, unheard
        self.post(coachSlot.nav.topViewController?.view, run: runs.last(where: \.moved)?.seq, why: "hold")
        hooks.coachShown(true)
    }

    // MARK: The bar

    /// Brings the bar to its state; a show animates only when asked and Reduce Motion is off, a hide never.
    @discardableResult
    private func applyBar(animated: Bool) -> Bool {
        let hide = rules.barHidden
        guard hide != isTabBarHidden else {
            applySmall()
            return false
        }
        setBar(hidden: hide, animated: animated && !hide && !reduceMotion())
        return true
    }

    /// The bar and the workout's small one over it: that one goes before the bar does and comes after it, for left alone
    /// UIKit moves it down into the bar's place.
    private func setBar(hidden: Bool, animated: Bool) {
        if hidden { applySmall() }
        barCalls.append((hidden, animated))
        setTabBarHidden(hidden, animated: animated)
        if !hidden { applySmall() }
    }

    /// Never with an animation: UIKit gives the room for it back at once while its glass still fades, and what stands behind
    /// showed through (measured on iOS 26.5 to 27.2).
    private func applySmall() {
        let want = rules.smallUp ? smallBar : nil
        guard bottomAccessory !== want else { return }
        guard want != nil else { return setBottomAccessory(nil, animated: false) }
        hooks.smallComes {
            self.setBottomAccessory(want, animated: false)
            self.view.layoutIfNeeded()
        }
    }

    /// The layout after a change of the bar, and then the room for it of the native tab on screen, no sooner.
    private func settleBar() {
        view.layoutIfNeeded()
        if let up = rules.nativeUp { native[up]?.slot.keep(room: barRoom) }
    }

    /// The page's `sheets {open}` (contract 3.4): the state is kept; on a web tab (Coach WEB counts as one) open hides the
    /// bar at once and closed shows it (animated unless Reduce Motion is on); a WAITING or NATIVE Coach tab keeps its bar.
    /// The numbers are measured after a layout pass in the same turn and answered; the page hears them from the answer.
    @discardableResult
    public func setSheets(open: Bool) -> BarMetrics {
        sheets(open)
        return barMetrics()
    }

    /// Every document start (contract 3.4, P-5): the state back to closed, the bar shown on a web tab.
    @discardableResult
    public func resetSheets() -> BarMetrics {
        sheets(false)
        return barMetrics()
    }

    /// The sheets' state and all that follows it. Over a native tab a visit begins, the web view shown over the list
    /// before the bar goes, or ends, the page told before the list covers it again; the caller answers the page after this.
    private func sheets(_ open: Bool) {
        let before = rules
        var after = before
        after.sheets = open
        if before.visit != after.visit {
            // the keys of the side that goes behind: a field of the list, or of the page's sheet
            if after.visit { contentUp?.view.endEditing(true) } else { endEditing() }
        }
        if after.covers, !before.covers { hooks.covered(true) }
        sheetsOpen = open
        visitWaits = after.visit && (before.visit ? visitWaits : pageStale)
        applyShown()
        changeBar(animated: true)
        if before.uncovers(after) { beginRest() } else if open { endRest() }
        if before.covers, !after.covers { hooks.covered(false) }
        if before.visit != after.visit { setNeedsStatusBarAppearanceUpdate() }
        // VoiceOver goes to the page's sheet; at the visit's end the list puts it back on the row (visitChanged)
        if after.visit, !before.visit { post(webView, run: nil, why: "visit") }
        tellNative()
    }

    /// A sheet of the page's has gone, or a selection has left it behind (`Rules.uncovers`), and what it covered is back
    /// under the finger: the bar, and where a native screen covers the page the whole of it. For `rest` seconds they take no
    /// touch. The second of two quick taps on the sheet's own button pressed them up to build 65 ("Begin workout" tapped
    /// twice opened Progress over the workout). A touch that begins in the rest is lost
    /// as a whole; what the page draws it guards itself; the page's next sheet ends the rest. A native tab's own card asks for
    /// one as it comes and as it goes (`setCard`), and one runs when a native tab comes back over the page (`setMode`).
    /// `whole`: a button of a native tab's has brought another tab under the finger, so nothing on the screen takes one.
    func beginRest(whole: Bool = false) {
        endRest()
        guard rest > 0 else { return }
        restView.takes = { [weak self] p in
            guard let self else { return false }
            if whole || self.rules.covers { return true }
            return !self.isTabBarHidden && self.tabBar.convert(self.tabBar.bounds, to: self.restView).contains(p)
        }
        restView.frame = view.bounds
        view.addSubview(restView)
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.endRest() } }
        restWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + rest, execute: work)
    }

    func endRest() {
        restWork?.cancel()
        restWork = nil
        restView.removeFromSuperview()
    }

    /// How long an animated show keeps the `tabs` section open at most. UIKit's show is a fade of the bar's opacity, at
    /// 95 % after 0.25 s and whole after about 0.4 s on iOS 26.5 and 27.0 (measured on the simulators); the transaction
    /// that carries it completes after about 1 s on 27.0 and never on 26.5, where the glass lens adds an animation of
    /// infinite duration to it. A section must never stay open past its window (any later crash would be blamed on the
    /// bar), so it ends at the transaction's completion or after this, whichever comes first.
    static let showSection: TimeInterval = 0.5
    /// The end of the last show's section, while something still waits to say it.
    private weak var showEnd: SectionEnd?

    /// A hide or show of the bar inside the `tabs` section, a show until its animation is done (contract 10.2).
    private func changeBar(animated: Bool) {
        let hide = rules.barHidden
        guard hide != isTabBarHidden else { return changeSmall() }
        inBarChange = true
        defer { inBarChange = false }
        let animate = animated && !hide && !reduceMotion()
        hooks.section(true)
        if animate {
            let end = SectionEnd(hooks)
            showEnd = end
            CATransaction.begin()
            CATransaction.setCompletionBlock { MainActor.assumeIsolated { end.fire() } }
            setBar(hidden: false, animated: true)
            CATransaction.commit()
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.showSection) { MainActor.assumeIsolated { end.fire() } }
        } else {
            setBar(hidden: hide, animated: false)
        }
        settleBar()
        if !animate { hooks.section(false) }
    }

    /// The workout's small bar alone comes or goes, the tab bar staying where it is.
    private func changeSmall() {
        guard rules.smallUp != (bottomAccessory != nil) else { return }
        let nested = inBarChange
        inBarChange = true
        hooks.section(true)
        applySmall()
        settleBar()
        hooks.section(false)
        inBarChange = nested
    }

    /// The bar's numbers now (contract 7.1), whole points; `rev` rises when they differ from the last measured.
    public func barMetrics() -> BarMetrics {
        let n = measure()
        if n != lastBar {
            barRev += 1
            lastBar = n
        }
        return BarMetrics(h: n.h, safe: n.safe, rev: barRev)
    }

    /// The bar's numbers now with a new rev, for the bridge's resend after a failed `tabs.bar` (contract 4.3, D12): the
    /// page applies only a newer rev, and a restate is one.
    public func restateBar() -> BarMetrics {
        let n = measure()
        lastBar = n
        barRev += 1
        return BarMetrics(h: n.h, safe: n.safe, rev: barRev)
    }

    /// After the root's own change of the bar: `tabs.bar` when the numbers moved since `before`. The first measurement
    /// only sets the baseline (hello's answer carries it), and a fallen-back root tells nothing (the page has left tabs
    /// mode).
    private func reportBar(since before: Int) {
        let bar = barMetrics()
        if bar.rev != before, before > 0, fellBack == nil { hooks.barChanged(bar) }
    }

    private func measure() -> BarNumbers {
        let safe = view.window?.safeAreaInsets.bottom ?? view.safeAreaInsets.bottom
        var h: CGFloat = 0
        if !isTabBarHidden {
            var top = tabBar.convert(tabBar.bounds, to: webView).minY
            // the workout's small bar and the gap under it: the page keeps clear of both
            if let small = bottomAccessory?.contentView, small.window != nil { top = min(top, small.convert(small.bounds, to: webView).minY) }
            h = min(max(0, webView.bounds.maxY - top), webView.bounds.height)
            if h > 0, view.window != nil { barUp = h }
        }
        return BarNumbers(h: Int(h.rounded()), safe: Int(safe.rounded()))
    }

    /// A layout pass that moved the numbers outside the root's own changes (a safe-area or trait change) is the shell's
    /// own change: `tabs.bar`. The first measurement in a window sets the baseline quietly.
    private func noteBarChange() {
        guard !inRun, !inBarChange, view.window != nil else { return }
        reportBar(since: barRev)
    }

    // MARK: The room

    /// The page's TabsModel (contract 6.1): tint, idle, titles and labels on the bar, the style on the bar and the Coach
    /// stack only, the room's ground under the Coach stack (the slot's view, the stack's ground, the WAITING root), under
    /// the native tabs over the page and behind the web view on every web tab, where only a clear web view shows it, and
    /// the web view's own (`applyWebGround`).
    public func apply(_ look: TabsModel) {
        self.look = look
        TabBarLook.paint(tabBar, look: look)
        paintBarContainer()
        for (i, id) in ShellTabs.ids.enumerated() { TabBarLook.dress(slots[i].tabBarItem, tab: id, look: look) }
        let bg = TabBarLook.background(look)
        coachSlot.nav.overrideUserInterfaceStyle = TabBarLook.style(look)
        coachSlot.nav.view.backgroundColor = bg
        coachSlot.view.backgroundColor = bg
        coachSlot.ground.backgroundColor = bg
        coachSlot.waiting.background = bg
        coachSlot.waiting.paper = look.paper
        for case let slot as WebSlotController in slots { slot.view.backgroundColor = bg }
        for tab in native.values {
            tab.slot.view.backgroundColor = bg
            tab.slot.ground.backgroundColor = bg
            tab.slot.content?.overrideUserInterfaceStyle = TabBarLook.style(look)
        }
        workoutLayer?.overrideUserInterfaceStyle = TabBarLook.style(look)
        smallBar?.contentView.overrideUserInterfaceStyle = TabBarLook.style(look)
        applyWebGround()
        setNeedsStatusBarAppearanceUpdate()
    }

    /// The view UIKit draws the glass bar in: the bar's ancestor directly under this controller's view (iOS 26's tab
    /// container), or the bar itself when it sits there; nil while the bar is not under this view.
    var barContainer: UIView? {
        var v: UIView = tabBar
        while let s = v.superview {
            if s === view { return v }
            v = s
        }
        return nil
    }

    /// The room's style on the bar's container (delta 14.7; found by H9's by-hand run on iOS 27.0). The bar's own override
    /// reaches the bar but not its glass platter's content, which takes its style from the container: without this, Lime
    /// on a phone in light mode drew light glass with black items and its selected item all but unreadable, and
    /// Heavyweight on a phone in dark mode dark glass. The container never holds the web view or a slot (checked each time),
    /// so their traits, the web keyboards and the page's `prefers-color-scheme` stay the phone's. Again at every layout
    /// pass, in case UIKit hosts the bar anew; a container painted here that holds the web view or a slot by then, or no
    /// longer holds the bar, gets back the style it had.
    private func paintBarContainer() {
        let c = barContainer
        if let p = paintedContainer, p !== c || !mayPaint(p) {
            p.overrideUserInterfaceStyle = styleBeforePaint
            paintedContainer = nil
        }
        guard let c, mayPaint(c) else { return }
        if paintedContainer !== c {
            paintedContainer = c
            styleBeforePaint = c.overrideUserInterfaceStyle
        }
        let style = TabBarLook.style(look)
        if c.overrideUserInterfaceStyle != style { c.overrideUserInterfaceStyle = style }
    }

    /// The container painted with the room's style, and the style it had before.
    private weak var paintedContainer: UIView?
    private var styleBeforePaint: UIUserInterfaceStyle = .unspecified

    /// A container the room's style may go on: not the bar itself, and holding neither the web view nor a slot.
    private func mayPaint(_ c: UIView) -> Bool {
        c !== tabBar && !webView.isDescendant(of: c) && !slots.contains(where: { $0.viewIfLoaded?.isDescendant(of: c) == true })
    }

    // MARK: The fallback

    /// The UI half of the fallback (contract 10.3), once: the bar hidden for good without animation, any hold dropped, a
    /// WAITING or NATIVE Coach tab turned WEB for the rest of the scene with the web view shown where it is; from then on
    /// `select` moves nothing. When the selected Coach tab's stack hides, editing ends first, as when the tab turns WEB
    /// (contract 8.5, I5): a native field focused there (the connect screen's key field, a hub field, the pushed chat's)
    /// resigns, so no first responder stays in the hidden stack and no keys stay up over the page. The bridge does the rest
    /// (H8): ScreenHost's `detachStack()`, the cascade, `shell.covered {on:false}`. VoiceOver hears the web view when it
    /// replaced the selected Coach tab's stack; a move into a web tab that VoiceOver has not heard yet stays pending and
    /// is heard once the page has drawn it (`announceWeb(seq:)`).
    public func fallBack(why: FellBackWhy, at: Date) {
        guard fellBack == nil else { return }
        hooks.section(true)
        fellBack = (why, at)
        endHold(post: false)
        // with fellBack set, `rules` already leaves the native tabs out: what was on screen is read without it
        var before = rules
        before.fellBack = false
        let stackShown = before.covers
        if stackShown { endEditing() }
        coachMode = .web
        for id in native.keys { native[id]?.mode = .web }
        (workout, workoutFrom) = (.web, nil)
        noteNative(from: before, to: rules, seq: seq)
        applyShown()
        inBarChange = true
        applySmall()
        if !isTabBarHidden { setBar(hidden: true, animated: false) }
        view.layoutIfNeeded()
        inBarChange = false
        _ = barMetrics()
        setNeedsStatusBarAppearanceUpdate()
        if stackShown { post(webView, run: nil, why: "fallback") }
        tellNative()
        hooks.coachShown(false)
        hooks.section(false)
        Self.log.info("tabs: the tab root fell back (\(why.rawValue, privacy: .public)): the bar is hidden for this scene")
    }

    // MARK: Status bar

    /// The clock is the root's, in the room's style, while a native tab over the page is on screen, in a visit too (the page's
    /// style is its own room's, and a sheet is no reason to change the clock), and after it until the page has drawn the
    /// web tab that follows. Everywhere else the selected slot decides, as before.
    private var ownsStatusBar: Bool {
        let r = rules
        return r.nativeUp != nil || (clearSince != nil && !r.coachUp)
    }

    public override var childForStatusBarStyle: UIViewController? { ownsStatusBar ? nil : selectedViewController }
    public override var childForStatusBarHidden: UIViewController? { ownsStatusBar ? nil : selectedViewController }
    public override var preferredStatusBarStyle: UIStatusBarStyle { look.paper && !(rules.fullUp && (workoutLayer as? NativeTabFront)?.darkAtTheTop == true) ? .darkContent : .lightContent }
    public override var prefersStatusBarHidden: Bool { false }

    // MARK: Introspection

    private func record(_ run: FunnelRun) {
        runs.append(run)
        if runs.count > 50 { runs.removeFirst(runs.count - 50) }
#if DEBUG
        onFunnelRun?(run)
#endif
    }

    /// The last 50 funnel runs, oldest first.
    public var funnelRuns: [FunnelRun] { runs }

    private static func now() -> Double { (Date().timeIntervalSince1970 * 10_000).rounded() / 10 }

    private static func rect(_ r: CGRect) -> [String: Double] {
        ["x": Double(r.minX), "y": Double(r.minY), "w": Double(r.width), "h": Double(r.height)]
    }

    private var minimizeWord: String {
        switch tabBarMinimizeBehavior {
        case .never: return "never"
        case .automatic: return "automatic"
        case .onScrollDown: return "onScrollDown"
        case .onScrollUp: return "onScrollUp"
        @unknown default: return "unknown \(tabBarMinimizeBehavior.rawValue)"
        }
    }

    /// The tab whose slot holds the web controller, or "parking" between its moves.
    private var webSlot: String {
        if web.view.superview === parking { return "parking" }
        if let p = web.parent, let i = slots.firstIndex(where: { $0 === p }), let tab = ShellTabIndex.tab(i) { return tab }
        return "none"
    }

    /// Contract 15.3's `root` block (the probe's `describe().root`, H7 and H11), with a block for every row of the table
    /// under its tab's id. Reading it changes nothing.
    public func describe() -> [String: Any] {
        let n = measure()
        let nav = coachSlot.nav
        let pop = nav.interactivePopGestureRecognizer
        let popAllowed = pop.map { $0.isEnabled && ($0.delegate?.gestureRecognizerShouldBegin?($0) ?? true) } ?? false
        let wv = web.view!
        var o: [String: Any] = [
            "kind": "tabs",
            "fellBack": fellBack.map { ["why": $0.why.rawValue, "at": ($0.at.timeIntervalSince1970 * 1000).rounded()] as [String: Any] }
                ?? NSNull(),
            "selected": selected,
            "seq": seq,
            "firstRoom": firstRoom,
            "web": [
                "slot": webSlot,
                "inWindow": webView.window != nil,
                "hidden": wv.isHidden,
                "a11yHidden": wv.accessibilityElementsHidden,
                "frame": Self.rect(wv.convert(wv.bounds, to: nil)),
                "safeBottom": Double(webView.safeAreaInsets.bottom),
                "clear": webClear,
            ] as [String: Any],
            "bar": [
                "hidden": isTabBarHidden,
                "h": n.h,
                "safe": n.safe,
                "rev": barRev,
                "frame": Self.rect(tabBar.frame),
                "slotInset": Double(selectedViewController?.viewIfLoaded?.safeAreaInsets.bottom ?? 0),
                "tint": look.tint.css,
                "style": TabBarLook.word(tabBar.overrideUserInterfaceStyle),
                "containerStyle": barContainer.map { TabBarLook.word($0.overrideUserInterfaceStyle) } ?? NSNull(),
                "minimize": minimizeWord,
            ] as [String: Any],
            "coach": [
                "mode": coachMode.rawValue,
                "root": nav.viewControllers.first === coachSlot.waiting ? "waiting" : homeRoute(),
                "pushed": nav.viewControllers.count > 1,
                "depth": nav.viewControllers.count,
                "interactivePop": popAllowed,
                "held": held,
            ] as [String: Any],
            "sheetsOpen": sheetsOpen,
            "strays": strays,
            "runs": runs.map(\.json),
        ]
        o["workout"] = ["place": workout.rawValue, "visit": rules.fullUp && rules.visit, "small": bottomAccessory != nil, "from": workoutFrom ?? NSNull()] as [String: Any]
        for (id, tab) in native {
            o[id] = ["mode": tab.mode.rawValue, "visit": visit && selected == id,
                     "inset": Double(tab.slot.content?.viewIfLoaded?.safeAreaInsets.bottom ?? 0)] as [String: Any]
        }
        return o
    }
}
#endif
