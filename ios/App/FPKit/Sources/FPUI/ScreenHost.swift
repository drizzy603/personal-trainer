#if os(iOS)
import SwiftUI
import UIKit
import WebKit
import os.log
import FPCore

/// What the Coach tab's navigation stack needs from the tab root, as closures (H7 fills them from RootTabController,
/// capturing it weakly), so ScreenHost needs none of the root's types: whether Coach is the selected tab; whether the
/// Coach tab is NATIVE (WAITING and WEB have no visible stack to push onto, contract 1.4); whether the root keeps the
/// tab blank for a push on its way (the hold, contract 8.1); and how to end that hold. For the native Coach tab's home
/// (H10, contract 15.2): how to put it at the stack's bottom (the tab NATIVE), how to turn the tab WEB, where the
/// newest home model's `resume` goes, and the first frame's room for the home's ground.
public struct StackState {
    public var selected: @MainActor () -> Bool
    public var native: @MainActor () -> Bool
    public var held: @MainActor () -> Bool
    /// Ends the hold. ScreenHost calls it right after a held push, so no frame of the home shows between the hold and
    /// the chat. The root posts no `.screenChanged` for a hold ended this way: ScreenHost posts the chat once UIKit has
    /// shown it, so VoiceOver hears the change once, when it is done (probe61: one post per change, on the op's
    /// completion). A hold the root ends itself (its 0.5 s) is the root's to announce.
    public var releaseHold: @MainActor () -> Void
    /// Puts ScreenHost's home (N's hub or connect screen) at the bottom of the stack, keeping whatever is pushed on it,
    /// and turns the tab NATIVE (`RootTabController.setHome`). The root covers the page itself when that happens while
    /// Coach is selected (contract 8.4), so ScreenHost sends no covered of its own for it.
    public var setHome: @MainActor (UIViewController) -> Void
    /// Turns the Coach tab WEB: the page draws its own Coach there (`dismiss coachHome`, contract 3.6). The root shows the
    /// web view and uncovers the page while Coach is selected.
    public var setWeb: @MainActor () -> Void
    /// The newest home model's `resume` (contract 6.2): the root holds the home blank on any entry into the tab while it
    /// is true (8.1, D34).
    public var setResume: @MainActor (Bool) -> Void
    /// The first frame's room and paper (contract 6.1): the home's ground until the page's first model.
    public var room: Room
    public var paper: Bool

    public init(selected: @escaping @MainActor () -> Bool, native: @escaping @MainActor () -> Bool,
                held: @escaping @MainActor () -> Bool, releaseHold: @escaping @MainActor () -> Void,
                setHome: @escaping @MainActor (UIViewController) -> Void = { _ in },
                setWeb: @escaping @MainActor () -> Void = {},
                setResume: @escaping @MainActor (Bool) -> Void = { _ in },
                room: Room = .heavyweight, paper: Bool = true) {
        self.selected = selected
        self.native = native
        self.held = held
        self.releaseHold = releaseHold
        self.setHome = setHome
        self.setWeb = setWeb
        self.setResume = setResume
        self.room = room
        self.paper = paper
    }
}

/// Where native screens go up and come down again (plan task C5; decision.md section 7), in one of two hosts: the Coach
/// tab's navigation stack while a live tab root has attached it (`attachStack`; build 61, contract 3.6 and 6.3), else
/// build 60's overlay over the page, unchanged (the classic root, and a tab root after its fallback, `detachStack`).
///
/// - **The overlay: `.overFullScreen` only**, with a push-like slide (ScreenSlideTransition) and the owner's edge pan
///   back: the page's web view never leaves its window under a screen, so the page stays visible to itself (no
///   `visibilitychange`, no leave and return path, `_wristLive`'s window untouched). A `.fullScreen` presentation, a push
///   of the bridge controller or a second bridge would hide it; none is ever made here.
/// - **The stack**: the chat is pushed on the Coach tab's UINavigationController (its system bar hidden: the chat draws
///   its own header) whether or not Coach is selected, never changing the selection (D18), with the tab bar left over it
///   (D9). A push or pop animates only while Coach is selected, the tab NATIVE, the root not held and nothing is
///   presented over the tab, up or on its way (UIKit drops an animated one asked during a presentation, without a word,
///   and takes a still one at once; the stack's own push or pop under way is no such transition), and a held push
///   releases the hold. A pop UIKit leaves undone all the same takes the chat off without animation at its end, and a
///   push UIKit never took is refused (the page shows its own), never the owner's Back. A pop takes along what the chat
///   presented (its photo picker, which UIKit presents from the tab root). Nothing here
///   presents, covers or uncovers: the root owns the web view, its accessibility and `shell.covered` (contract 8.4), so a
///   pop never uncovers. While attached, ScreenHost is the stack's navigation delegate and its interactive pop's
///   delegate (the pop begins only where the edge pan would); iOS 26's content pop (a pan anywhere in the chat, which
///   would pop it in setup too) is off meanwhile, so the edge is the one interactive pop. UIKit's `didShow` comes late
///   (only once the Coach tab is in the window again), can come twice, and comes on every return to Coach with no push
///   or pop (H0 question 6): a push or pop is done at the first `didShow` of the controller it shows, at once while the
///   stack is out of the window once UIKit took it (the stack's array says so) or when `selectionChanged()` finds it
///   left, or after `stackOpTimeout` with a log line, and everything hung on `didShow` is idempotent. An animated op
///   whose slot left the window in its own turn, before UIKit began it, waits for a layout UIKit makes only in a window,
///   and UIKit holds every later op behind it until the tab is back: ScreenHost ends that transition out of the window
///   with a layout pass first (`settle`), and an op UIKit holds all the same waits for UIKit's word once the tab is back,
///   with no wait running out, no take-off and no refusal while away. Only ScreenHost pushes or pops the chat: a pop it
///   did not make (the owner's interactive pop, anyone else's) is the owner's Back once it has finished, and nothing
///   when it is cancelled.
/// - **The native Coach tab's home** (H10, contract 1.4, 3.6, 8.3, 15.2): one CoachHomeStore per binding (`home`, beside
///   the chat's store), its presses through `hooks.ask` and its toast in the overlay window; every hub model the bridge
///   decodes goes to it (`update(_:model:)`) and its `resume` to the root's hold. `present("coachHome")` needs the stack
///   and a model: ScreenHost's own controller of N's `CoachHomeRoot` (made once, reused; the first frame's room for its
///   ground) goes at the stack's bottom and the tab turns NATIVE (the root covers the page). `dismiss("coachHome")` turns
///   the tab WEB, then pops a pushed chat (without animation: the stack is hidden by then). `coachHome` is up while that
///   home is the bottom of a NATIVE stack (hello's `up` names it then, I13; `describe()`'s `screens` gives its host), and
///   a document going keeps its model only then. N's views never see the root, the bridge or the web view; ScreenHost
///   draws no hub string.
/// - **One transition at a time**: present and dismiss requests (pushes and pops in the stack) queue and run in order,
///   each after the one before has finished (UIKit refuses a presentation while another is under way); a dismissal
///   queued right behind a present that has not started cancels both. In the stack the next one runs a turn after the
///   one before ended, never inside UIKit's word on it nor in the turn of a still change of the stack: UIKit puts off an
///   animated push or pop asked inside `didShow`, and drops one asked in the turn of a still change, without a word.
/// - **The owner's dismissal is latched**: Back or the edge pan (the interactive pop) takes the screen down at once and
///   the page hears `coach.back`. The page's own dismiss that follows finds it gone. If the page did not leave the
///   screen (Back refused, or the bridge failed), it goes up again, since the page still shows its placeholder under it.
/// - **The shell owns focus**: before a screen covers the page, the page's focused field is blurred through the bridge
///   (`shell.covered {on:true}`) and editing ends in the web view, so UIKit has no keyboard to bring back when it hands
///   first responder to the web view after the dismissal; the descriptor's `hasInitialFocus` is false (AppDelegate). In
///   the stack, editing ends in the stack's view before a push (a focused native field on the hub).
/// - **VoiceOver** reads an overlay alone: the web view is hidden from it while covered, and the screen is modal. The
///   pushed chat is not modal (the tab bar stays reachable); VoiceOver hears `.screenChanged` with the stack's new top
///   after each push and pop while Coach is selected and NATIVE (entering the tab, turning it WEB and ending a hold by
///   its own time, the root posts its own; a hold a push ends, ScreenHost's post is the one).
/// - **The room, not the phone**: every hosting controller and the toast window take `overrideUserInterfaceStyle` from
///   the model's `paper` (light for Heavyweight, dark for Lime), so the keyboard, the photo picker and menus match.
/// - **Crash markers**: while an overlay is up and the app is active, `presenting <screen>@<page build> shell <shell
///   build>` sits in its marker file, removed when the screen goes and whenever the app stops being active or enters the
///   background (written again when it comes back with the screen still up; a screen that goes up while the app is away
///   writes none), so only a death on screen leaves one. ShellBridge reads them at launch. In the stack: at most one
///   Coach-tab marker, for the screen on top of the stack (`coach` for the pushed chat, `coachHome` for the home), only
///   while the app is active, Coach is selected and the tab is NATIVE (contract 10.2, D20).
/// - **A refused presentation** (UIKit's silence while another controller's presentation is delayed) is noticed by a
///   watchdog: the screen is not up, the page shows its own, and the queue goes on.
/// - **VoiceOver's escape** goes back (Cancel during setup), and the toast window follows the phone's text size live.
/// - **A hardware keyboard's Cmd+Return** sends from the chat (the controller's key command, ahead of the text view's
///   Return), as the web composer's Cmd/Ctrl+Enter does.
/// - **Toasts and confirms** the page forwards while covered show in a window above every screen (`ShellOverlay`), so
///   one outlives the screen it was shown over. A toast sits under the chat's header while the chat is up (in the stack:
///   on top of the selected Coach tab, not held), under the hub's meta row while the home is on top of it instead (its
///   last report kept: the root reports it once per hub), else under the status bar; the window draws in the room of the
///   newest model, the chat's, the hub's or a native tab's. Over a native tab (`overNativeTab`) they are those tabs' own:
///   a pill above the bar and a card in the middle of the screen (SettingsOverlays.swift).
@MainActor
public final class ScreenHost: NSObject {
    /// What ScreenHost needs from the shell (ShellBridge).
    public struct Hooks {
        /// The owner's answer to a confirm, a toast's Undo. Back and the edge pan arrive as `userDismissed`.
        public var send: (Intent) -> Void = { _ in }
        /// An intent from a screen's control (Send, Undo, the model switch, ...) and how it ended: the chat's store
        /// follows what became of each message the owner sent (plan task C7).
        public var ask: (Intent, @escaping (PageLink.Outcome) -> Void) -> Void = { _, done in done(.notLinked) }
        /// The page is about to be covered: blur its field through the bridge (`shell.covered {on:true}`). Overlay only:
        /// in the stack the root sends covered.
        public var willCover: () -> Void = {}
        /// Nothing native covers the page any more (`shell.covered {on:false}`). Overlay only: a pop never uncovers.
        public var didUncover: () -> Void = {}
        /// The owner took the screen down (Back or the edge pan): tell the page (`coach.back`).
        public var userDismissed: (String) -> Void = { _ in }
        /// A screen could not be presented: the page shows its own (`screens.off`).
        public var failed: (String, String) -> Void = { _, _ in }
        public init() {}
    }

    static let log = Logger(subsystem: "app.kt.trainer", category: "screens")

    public private(set) weak var presenter: UIViewController?
    public private(set) weak var webView: WKWebView?
    public var hooks = Hooks()
    /// Shell and page builds for the crash marker line.
    public let shellBuild: String
    public var pageBuild: String? {
        // a pushed chat outlives its document (I13): its marker names the page build of the newest one
        didSet { if stack != nil, pageBuild != oldValue { refreshStackMarker() } }
    }
    let markers: ScreenMarkers
    let overlay = ShellOverlay()

    /// A screen up or going up: presented over the page, or pushed in the Coach tab's stack.
    final class Up {
        enum Kind { case overlay, stack }
        let name: String
        let host: ScreenHostingController
        let kind: Kind
        /// Presented, or pushed (the push done).
        var presented = false
        init(name: String, host: ScreenHostingController, kind: Kind = .overlay) {
            self.name = name
            self.host = host
            self.kind = kind
        }
    }

    /// An `Up` a closure can name before it exists (the chat's header reports into its own screen only).
    private final class UpRef {
        weak var up: Up?
    }

    private enum Op: Equatable {
        case present(String)
        case dismiss(String, user: Bool)
    }

    private var up: [String: Up] = [:]
    /// The live chat (plan task C7): the page's newest model (the chat opens on it), the owner's messages on their way,
    /// the composer. It outlives each presentation.
    public let coach: CoachStore
    /// The native Coach tab's home (N8's store, contract 15.2): the page's newest hub model and where the hub's presses
    /// go. One per binding, beside `coach`; it outlives every document and every visit to the tab.
    public let home = CoachHomeStore()
    /// ScreenHost's controller of N's `CoachHomeRoot` on `home`, made at the first `present("coachHome")` and reused: the
    /// Coach stack's root while the tab is NATIVE.
    private var homeHost: ScreenHostingController?
    /// Where the hub's meta row ends, as it last reported (the toast's anchor while the home is on top of the selected
    /// tab). Kept across a push and pop of the chat: the root reports it once per hub (N8's probe), not again after a pop.
    private var homeMetaBottom: CGFloat?
    /// The room and paper N's root draws the home's ground in (the first frame's, contract 6.1), as handed to it when the
    /// controller was made; nil before. `describe()`'s stack reports it.
    private var homeGround: (room: Room, paper: Bool)?
    /// How the overlay's room is made from the newest model, the chat's or the hub's, at a system text size.
    private var overlayRoom: ((DynamicTypeSize) -> RoomTheme)?
    private var ops: [Op] = []
    private var busy = false
    /// Screens the owner took down whose page has not yet said dismiss.
    public private(set) var latched: Set<String> = []
    /// The page's dismiss came while the owner's back was still queued: nothing to latch when it runs.
    private var acked: Set<String> = []
    private let slide = ScreenSlideTransition()
    private var interactive: (screen: String, transition: UIPercentDrivenInteractiveTransition)?
    /// Presentations and dismissals made (for the probe), pushes and pops in the stack under the same words: `present`,
    /// `dismiss` (the page's), `back` (the owner's), `edge back` and `edge back cancelled` (the edge pan, the interactive
    /// pop), `refused` (UIKit did not present or push it), `drop` (the stack left with the chat on it).
    public private(set) var transitions: [String] = []
    /// Slides in and out (the edge pan always animates). In the stack, pushes and pops animate only while Coach is selected
    /// and NATIVE, the root not held and nothing presented over the tab.
    var animated = true
    /// VoiceOver's screen change (tests record it).
    var postScreenChanged: (Any?) -> Void = { UIAccessibility.post(notification: .screenChanged, argument: $0) }

    /// The Coach tab's stack while attached, with the root's answers and the delegates the stack had before.
    private final class Stack {
        weak var nav: UINavigationController?
        let state: StackState
        weak var navDelegateWas: UINavigationControllerDelegate?
        weak var popDelegateWas: UIGestureRecognizerDelegate?
        /// Whether iOS 26's content pop was on before ScreenHost turned it off (nil below iOS 26).
        var contentPopWas: Bool?
        init(nav: UINavigationController, state: StackState, navDelegateWas: UINavigationControllerDelegate?,
             popDelegateWas: UIGestureRecognizerDelegate?) {
            self.nav = nav
            self.state = state
            self.navDelegateWas = navDelegateWas
            self.popDelegateWas = popDelegateWas
        }
    }

    /// A push or pop of the stack under way: done at the first `didShow` of `expect`, at once while the stack is out of
    /// the window once UIKit took it, or after `stackOpTimeout`.
    private struct StackWait {
        let token: Int
        weak var expect: UIViewController?
        let what: String
        let done: () -> Void
        /// Asked out of the window, UIKit did not take it but holds it behind a transition it ends only with the stack in
        /// a window: no wait runs out until the stack is back, and the ops behind it wait too.
        var heldByUIKit = false
    }

    /// A pop of the chat ScreenHost did not make (the owner's interactive pop, or another's), followed to its end.
    private struct ForeignPop {
        let token: Int
        let interactive: Bool
        /// It took the queue (nothing else was under way): the queue goes on when it ends.
        let holdsQueue: Bool
        /// The transition's coordinator (a let-go put back after the stack is left is taken off at its end).
        weak var coordinator: UIViewControllerTransitionCoordinator?
    }

    /// The marker the stack keeps: the screen on top and the page build its line names.
    private struct MarkerKey: Equatable {
        let screen: String
        let page: String
    }

    private var stack: Stack?
    private var stackWait: StackWait?
    private var stackTimer: DispatchWorkItem?
    private var foreignPop: ForeignPop?
    private var stackToken = 0
    /// The turn the next queued op waits for after a push or pop of the stack ended (its token), nil when none is due.
    private var stackNext: Int?
    private var stackMarker: MarkerKey?
    /// Where the pushed chat's header ends, as it last reported (the toast's anchor while it is on top of the selected tab).
    private var chatHeaderBottom: CGFloat?
    /// The stack stands down for VoiceOver under a forwarded confirm.
    private var stackStoodDown = false
    /// The app stopped being active or went to the background (`willResignActive` comes while it still reads active).
    private var away = false
    /// How long a push or pop waits for UIKit's `didShow` before it counts as done (a stack whose slot left the window
    /// mid-push hears nothing until the tab is back, H0 question 6, and the queue must not stall on it).
    var stackOpTimeout: TimeInterval = 1
    /// How a screen's controller goes up and comes down: UIKit's presentation (tests without a window scene, where UIKit
    /// never finishes one, put a stand-in).
    var presenting: ScreenPresenting = UIKitPresenting()
    /// Whether the app is in use now (tests set their own). A crash marker is written only then: a present made while the
    /// app is not active (a background launch, the app sent away right after launch) wrote one, and a kill in the
    /// background (jetsam) then read as a crash at the next launch.
    var isActive: () -> Bool = { UIApplication.shared.applicationState == .active }
    /// How long a presentation may go without UIKit's completion while no controller presents the screen before it counts
    /// as refused (UIKit refuses one it cannot make now, a share sheet's delayed presentation under way, without a word).
    var refusalWatchdog: TimeInterval = 2
    /// The system text size the overlay's toasts are drawn at, as the last change of it said (nil: the trait collection's).
    private var textSize: DynamicTypeSize?

    /// `coach`: the chat's store (tests pass one with its own defaults; the app's keeps the composer in `fpDraft.coach`).
    public init(presenter: UIViewController, webView: WKWebView, shellBuild: String, pageBuild: String?, markerFolder: URL,
                coach: CoachStore? = nil) {
        self.presenter = presenter
        self.webView = webView
        self.shellBuild = shellBuild
        self.pageBuild = pageBuild
        markers = ScreenMarkers(folder: markerFolder)
        self.coach = coach ?? CoachStore()
        super.init()
        slide.ended = { [weak self] presenting, completed in self?.transitionEnded(presenting: presenting, completed: completed) }
        overlay.answer = { [weak self] confirm, yes in self?.answer(confirm, yes: yes) }
        overlay.undo = { [weak self] id in self?.hooks.send(.toastUndo(id: id)) }
        self.coach.hooks.ask = { [weak self] intent, done in
            guard let self else { return done(.notLinked) }
            self.hooks.ask(intent, done)
        }
        self.coach.hooks.back = { [weak self] in self?.userBack("coach") }
        self.coach.hooks.toast = { [weak self] t in self?.overlay.show(toast: t) }
        // the hub's presses go where the chat's go; its own toast (a key that never reached the page) where the page's do
        home.hooks.ask = { [weak self] intent, done in
            guard let self else { return done(.notLinked) }
            self.hooks.ask(intent, done)
        }
        home.hooks.toast = { [weak self] t in self?.overlay.show(toast: t) }
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(willResignActive), name: UIApplication.willResignActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(willResignActive), name: UIApplication.didEnterBackgroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(didBecomeActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(textSizeChanged(_:)), name: UIContentSizeCategory.didChangeNotification, object: nil)
    }

    /// The screens up now (presented or going up, and `coachHome` while its home is the bottom of a NATIVE stack), in name
    /// order.
    public var shown: [String] { (homeUp ? up.keys + ["coachHome"] : Array(up.keys)).sorted() }

    public func isUp(_ screen: String) -> Bool { screen == "coachHome" ? homeUp : up[screen] != nil }

    /// The model a screen shows (the page's newest).
    public func model(_ screen: String) -> CoachModel? { screen == "coach" ? coach.model : nil }

    /// `coachHome` is up (contract 1.4, I13): ScreenHost's home is the bottom of the Coach stack and the tab is NATIVE, so a
    /// new document's hello names it in `up` and the page takes it over with no present.
    private var homeUp: Bool {
        guard let s = stack, let h = homeHost, s.nav?.viewControllers.first === h else { return false }
        return s.state.native()
    }

    // MARK: Requests from the page (through ShellBridge)

    /// The page's `present`. The model must have come first (the page pushes it before presenting). In the stack only onto
    /// a NATIVE Coach tab: WAITING and WEB have no visible stack to push onto (the bridge words that `not-native`).
    /// `coachHome` turns the tab NATIVE on the home's newest model instead (`presentHome`).
    @discardableResult
    public func present(_ screen: String) -> Bool {
        if screen == "coachHome" { return presentHome() }
        guard model(screen) != nil else { return false }
        if let s = stack, !s.state.native() { return false }
        latched.remove(screen)   // the page went through its dismiss before asking again
        if let i = ops.lastIndex(of: .dismiss(screen, user: false)), i == ops.count - 1, up[screen] != nil {
            ops.remove(at: i)   // a dismissal that has not started, then this: the screen just stays
            return true
        }
        enqueue(.present(screen))
        return true
    }

    /// The page's `dismiss` (or the shell's own: the screen went off). `coachHome`: the tab turns WEB (`dismissHome`).
    public func dismiss(_ screen: String) {
        if screen == "coachHome" { return dismissHome() }
        if up[screen] == nil, latched.remove(screen) != nil {
            Self.log.info("screens: \(screen, privacy: .public) already taken down by the owner; the page's dismiss closes the latch")
            return
        }
        if ops.contains(.dismiss(screen, user: true)) {
            acked.insert(screen)   // the owner's back is on its way down: the page has heard it already
            return
        }
        if let i = ops.lastIndex(of: .present(screen)), i == ops.count - 1 {
            ops.remove(at: i)   // a present that has not started: neither happens
            return
        }
        enqueue(.dismiss(screen, user: false))
    }

    /// A model the link accepted (newer, of this document, or the next document's resync): the chat's store draws it
    /// unless it is stale there too.
    public func update(_ screen: String, model: CoachModel) {
        guard screen == "coach", coach.apply(model) else { return }
        setOverlayRoom { RoomTheme(model: model, system: $0) }
        if let u = up[screen] {
            u.host.paper = model.paper
            u.host.overrideUserInterfaceStyle = model.paper ? .light : .dark
        }
    }

    /// A `coachLive` entry for the chat (build 63, DESIGN section 2): the reply being written, as the page built it over
    /// the text so far. The chat's store takes it by its own rules (the drawn model's boot, a newer rev, the model's
    /// `liveId`); nothing else of the screen changes, and only the chat's live row is drawn again.
    @discardableResult
    public func live(_ screen: String, message: Message, rev: Int, boot: String) -> CoachStore.LiveVerdict? {
        guard screen == "coach" else { return nil }
        return coach.applyLive(message, rev: rev, boot: boot)
    }

    /// A hub model the link accepted (H10, contract 3.7, 6.2): the home's store draws it unless it is stale there too (a
    /// newer rev of its boot, or any rev of a new boot); the home's controller and the overlay take its room, and the
    /// root's hold its `resume` (contract 8.1).
    public func update(_ screen: String, model: CoachHomeModel) {
        guard screen == "coachHome", home.apply(model) else { return }
        setOverlayRoom { RoomTheme(home: model, system: $0) }
        if let h = homeHost {
            h.paper = model.paper
            h.overrideUserInterfaceStyle = model.paper ? .light : .dark
        }
        stack?.state.setResume(model.resume)
    }

    /// A native tab's model the bridge decoded: its store is that tab's host's; the overlay takes its room, as from a hub
    /// model.
    func room(of m: some NativeTabModel) {
        setOverlayRoom { RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp($0, dynTypeOn: m.dynTypeOn).size) }
    }

    /// Where a toast or question shown now belongs, and the height the bar takes at the screen's bottom: asked when one is
    /// shown and at each layout (the bridge answers from the root).
    var overNativeTab: () -> Bool {
        get { overlay.overNativeTab }
        set { overlay.overNativeTab = newValue }
    }
    var barHeight: () -> CGFloat {
        get { overlay.barHeight }
        set { overlay.barHeight = newValue }
    }
    /// A native tab takes VoiceOver back to the row that asked when its question goes.
    var tabReturnsFocus: () -> Bool {
        get { overlay.returnsFocus }
        set { overlay.returnsFocus = newValue }
    }
    /// The native tab under a question stands down for VoiceOver, and gives up its keys, until it is answered.
    var tabStandsDown: (Bool) -> Void = { _ in }

    /// The bar came, went or changed its height: a pill up moves with it.
    func barMoved() { overlay.barMoved() }

    /// The overlay draws in the room of the newest model, the chat's or the hub's (a toast forwarded over the hub before
    /// any chat model came, the store's own toast), at the system text size; `textSizeChanged` makes it again.
    private func setOverlayRoom(_ make: @escaping (DynamicTypeSize) -> RoomTheme) {
        overlayRoom = make
        overlay.setRoom(make(textSize ?? Self.systemTextSize))
    }

    /// `present("coachHome")` (H10, contract 1.4, 3.6, 15.2): with the Coach tab's stack attached and the home's model in
    /// (the page pushes it first), ScreenHost's controller of `CoachHomeRoot` (made once, reused) goes at the stack's
    /// bottom and the tab turns NATIVE through the root, which covers the page while Coach is selected and tells VoiceOver;
    /// a pushed chat stays on it. Putting it there is a still change of the stack, so the queue's next op (the chat the
    /// page presents in the same pass) waits for the next turn (`afterStillChange`). False without the stack (no live tab
    /// root: the bridge words it `not-presentable`) or without a model.
    private func presentHome() -> Bool {
        guard let s = stack, let nav = s.nav, home.model != nil else { return false }
        let h = homeController(s)
        let replacing = nav.viewControllers.first !== h
        s.state.setHome(h)
        if replacing, nav.viewControllers.first === h { afterStillChange() }
        refreshStack()
        let route = home.model.map { CoachHomeStore.word($0.route) } ?? "none"
        Self.log.info("screens: the Coach tab's home is up (\(route, privacy: .public), rev \(self.home.model?.rev ?? 0))")
        return true
    }

    /// A still change of the stack made outside the queue (the home put at its bottom): UIKit drops an animated push or pop
    /// asked in the same turn, without a word, and the page presents the chat right after the home in one pass (its
    /// `_fpSync`, the two messages handed over back to back). So the queue is busy until the next turn of the main queue,
    /// as after each of its own ops (`stackOpDone`). An op under way already ends a turn later on its own.
    private func afterStillChange() {
        guard !busy else { return }
        busy = true
        stackToken += 1
        let token = stackToken
        stackNext = token
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.stackNext == token else { return }   // the stack was left meanwhile
                self.stackNext = nil
                self.opDone()
            }
        }
    }

    /// ScreenHost's controller of N's `CoachHomeRoot` on `home` (made once per binding, then reused): the first frame's
    /// room for its ground, the newest model's paper for the status bar and the style (as the chat's controller), a clear
    /// background (the root draws the ground, and the hold shows the stack's own while it is at alpha 0), and where the
    /// hub's meta row ends to the toast's anchor. No escape of its own: it is the stack's root, with nothing to go back to.
    private func homeController(_ s: Stack) -> ScreenHostingController {
        if let h = homeHost { return h }
        let root = CoachHomeScreenRoot(store: home, room: s.state.room, paper: s.state.paper) { [weak self] y in
            self?.homeMetaReported(y)
        }
        homeGround = (root.room, root.paper)
        let h = ScreenHostingController(rootView: AnyView(root))
        h.paper = home.model?.paper ?? s.state.paper
        h.overrideUserInterfaceStyle = h.paper ? .light : .dark
        h.view.backgroundColor = .clear
        homeHost = h
        return h
    }

    /// `dismiss("coachHome")` (contract 3.6, 8.3): the Coach tab turns WEB (the root shows the web view, uncovers the page
    /// while Coach is selected and tells VoiceOver), then a pushed chat comes off, without animation since the stack is
    /// hidden by then: VoiceOver hears the page once and no hub marker is written on the way. The page's own dismiss of
    /// the chat that follows finds it gone. Nothing without the stack.
    private func dismissHome() {
        guard let s = stack else { return }
        s.state.setWeb()
        if up["coach"]?.kind == .stack { dismiss("coach") }
        refreshStack()
    }

    /// The hub's meta row reported where it ends (0: no row, or under the status bar).
    private func homeMetaReported(_ y: CGFloat) {
        homeMetaBottom = y > 0 ? y : nil
        refreshStackAnchor()
    }

    /// ScreenHost's home is the bottom of a navigation stack (the Coach tab's, where `presentHome` put it; it stays there
    /// after the fallback, hidden with the stack).
    private var homeAtBottom: Bool {
        guard let h = homeHost, let nav = h.navigationController else { return false }
        return nav.viewControllers.first === h
    }

    /// The home's route for the root's `describe()` (`coach.root`): the newest model's (`hub`, `connect`, a newer page's
    /// own), `ground` with none (before the first, or once the store was torn down), `home` while ScreenHost's home is not
    /// a stack's bottom.
    public var homeRoute: String {
        guard homeAtBottom else { return "home" }
        return home.model.map { CoachHomeStore.word($0.route) } ?? "ground"
    }

    /// A toast the page forwarded while covered.
    public func toast(_ t: ToastRequest) {
        overlay.show(toast: t)
    }

    /// A confirm the page forwarded while covered: over everything; the screen under it ends editing and stands down
    /// for VoiceOver until it is answered. In the stack, the stack's views do (the pushed chat, the hub): a confirm is
    /// forwarded only while a native tab covers the page, so it is the stack or a native tab under it.
    public func confirm(_ c: ConfirmRequest) {
        for u in up.values where u.kind == .overlay {
            u.host.view.endEditing(true)
            u.host.view.accessibilityElementsHidden = true
        }
        if let nav = stack?.nav {
            nav.view.endEditing(true)
            nav.view.accessibilityElementsHidden = true
            stackStoodDown = true
        }
        overlay.show(confirm: c)
        if overlay.confirmStyle == .tab { tabStandsDown(true) }
    }

    /// The document the open confirm came from is gone: it closes unanswered (the page would answer stale).
    public func closeConfirmAsStale() {
        guard let c = overlay.confirm else { return }
        Self.log.info("screens: confirm \(c.id, privacy: .public) closed: its document is gone (stale)")
        overlay.show(confirm: nil)
        standUp()
    }

    /// The open confirm's id, if one is open.
    public var openConfirm: String? { overlay.confirm?.id }
    public var shownToast: ToastRequest? { overlay.toast }

    private func answer(_ c: ConfirmRequest, yes: Bool) {
        overlay.show(confirm: nil)
        standUp()
        hooks.send(c.answer(yes))
    }

    /// The confirm went: the screens under it are read again.
    private func standUp() {
        for u in up.values where u.kind == .overlay { u.host.view.accessibilityElementsHidden = false }
        if stackStoodDown {
            stack?.nav?.view.accessibilityElementsHidden = false
            stackStoodDown = false
        }
        tabStandsDown(false)
    }

    /// The owner's Back (the header's button): the screen goes now, latched until the page has heard it.
    public func userBack(_ screen: String) {
        guard up[screen] != nil, !latched.contains(screen), !ops.contains(.dismiss(screen, user: true)) else { return }
        enqueue(.dismiss(screen, user: true))
    }

    /// The page did not leave the screen the owner took down (coach.back refused or failed): put it back, since the
    /// page still shows its placeholder.
    public func userBackRefused(_ screen: String) {
        guard latched.remove(screen) != nil, up[screen] == nil, model(screen) != nil else { return }
        Self.log.info("screens: the page kept \(screen, privacy: .public) after the owner's back: it goes up again")
        enqueue(.present(screen))
    }

    /// The messages put back in the chat's composer this launch (for the probe): the owner's words that never reached
    /// the page (its document went, no page was linked, the page refused them), never resent (CoachStore).
    public var restored: [String] { coach.restored }

    /// A document went: the model of a screen that is not up belongs to it and goes (a screen opens on its own
    /// document's model); a screen up keeps its model until the next document's resync, and the owner's messages on
    /// their way wait for that model (CoachStore). The home's model stays drawn while `coachHome` is up (the tab NATIVE,
    /// contract 1.4, 8.3: until the next document's takeover and snapshot); otherwise it goes, and the hold's `resume`
    /// with it.
    public func forgetModels(exceptUp: Bool) {
        coach.documentGone(chatUp: exceptUp && up["coach"] != nil)
        let keep = exceptUp && homeUp
        home.documentGone(keep: keep)
        if !keep { stack?.state.setResume(false) }
    }

    /// Every screen down at once, with no animation (the scene is going; the link is gone for good). The owner's
    /// messages still on their way go back in the composer, kept for the next chat, but one the page took (answered
    /// with its id, CoachStore's .sent) goes with its words and pick (build 62's review, F-S4). In the stack the chat is popped and
    /// its marker removed first, and the web view's accessibility is left to the root (contract 8.4). The home's store
    /// is torn down (its model, a key on its way, the key field).
    public func tearDown() {
        let stacked = stack != nil
        leaveStack(why: "teardown")
        ops.removeAll()
        for u in up.values {
            markers.remove(u.name)
            u.host.presentingViewController?.dismiss(animated: false)
        }
        up.removeAll()
        latched.removeAll()
        overlay.close()
        if !stacked { webView?.accessibilityElementsHidden = false }
        coach.tearDown()
        home.tearDown()
    }

    // MARK: The queue

    private func enqueue(_ op: Op) {
        ops.append(op)
        runNext()
    }

    private func runNext() {
        guard !busy, !ops.isEmpty else { return }
        let op = ops.removeFirst()
        busy = true
        switch op {
        case .present(let s):
            if stack != nil { runPush(s) } else { runPresent(s) }
        case .dismiss(let s, let user):
            if up[s]?.kind == .stack { runPop(s, user: user) } else { runDismiss(s, user: user) }
        }
    }

    private func opDone() {
        busy = false
        runNext()
    }

    // MARK: Present

    private func runPresent(_ screen: String) {
        guard up[screen] == nil else { return opDone() }
        guard let model = model(screen) else { return opDone() }
        guard let presenter, presenter.view.window != nil, presenter.isViewLoaded else {
            Self.log.error("screens: \(screen, privacy: .public) not presented: no window")
            hooks.failed(screen, "no window")
            return opDone()
        }
        // The shell owns focus: the page's field is blurred through the bridge and editing ends before anything covers
        // it, so the dismissal has no keyboard to bring back.
        hooks.willCover()
        webView?.endEditing(true)
        presenter.view.window?.endEditing(true)
        // only while the app is in use: didBecomeActive writes it for a screen that went up while the app was away
        if isActive() { markers.write(screen, page: pageBuild ?? "unknown", shell: shellBuild) }
        let u = makeUp(screen, model: model, kind: .overlay)
        let host = u.host
        host.modalPresentationStyle = .overFullScreen   // never .fullScreen: the page stays in its window
        host.modalPresentationCapturesStatusBarAppearance = true
        host.transitioningDelegate = slide
        host.view.accessibilityViewIsModal = true
        let pan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(edgePan(_:)))
        pan.edges = .left
        host.view.addGestureRecognizer(pan)
        up[screen] = u
        precondition(host.modalPresentationStyle == .overFullScreen, "a native screen is presented over the page, never instead of it")
        transitions.append("present " + screen)
        Self.log.info("screens: presenting \(screen, privacy: .public) (rev \(model.rev), \(model.paper ? "paper" : "dark", privacy: .public))")
        presenting.present(host, from: presenter, animated: animated) { [weak self, weak u] in
            guard let self, let u else { return }
            guard self.up[screen] === u else {
                // counted as refused already, and UIKit went on after all: nothing native is meant to be up
                u.host.presentingViewController?.dismiss(animated: false)
                return
            }
            u.presented = true
            self.webView?.accessibilityElementsHidden = true
            self.postScreenChanged(nil)
            self.opDone()
        }
        // UIKit refuses a presentation it cannot make now (another controller's delayed presentation, a share sheet's)
        // without a word: no completion ever comes, and the queue stopped for the rest of the process with the page
        // covered by nothing (a blank chat). A screen no controller presents when the watchdog fires was refused.
        DispatchQueue.main.asyncAfter(deadline: .now() + refusalWatchdog) { [weak self, weak u] in
            MainActor.assumeIsolated {
                guard let self, let u, self.up[screen] === u, !u.presented, u.host.presentingViewController == nil else { return }
                self.refused(screen)
            }
        }
    }

    /// A screen's controller and its record: the chat on the live store, VoiceOver's escape, Cmd+Return, the room. The
    /// chat's header reports where it ends: the toast's anchor (in the stack only while it is the screen up).
    private func makeUp(_ screen: String, model: CoachModel, kind: Up.Kind) -> Up {
        let ref = UpRef()
        let root = CoachScreenRoot(store: coach, overlay: overlay) { [weak self] y in
            guard let self else { return }
            switch kind {
            case .overlay: self.overlay.setAnchor(y > 0 ? y : nil)
            case .stack: self.stackHeaderBottom(y, from: ref.up)
            }
        }
        let host = ScreenHostingController(rootView: AnyView(root))
        host.escape = { [weak self] in
            guard let self else { return false }
            let took = self.escape(screen)
            // in the stack an escape the chat does not take goes no further: the navigation controller's own escape
            // would pop the chat where it offers no Back (setup), a pop the owner's Back rule forbids
            return took || kind == .stack
        }
        if screen == "coach" { host.commandReturn = { [weak self] in self?.coach.draft.sendAsked.send() } }
        host.paper = model.paper
        host.overrideUserInterfaceStyle = model.paper ? .light : .dark
        host.view.backgroundColor = .clear
        let u = Up(name: screen, host: host, kind: kind)
        ref.up = u
        return u
    }

    /// UIKit did not present the screen: it is not up, its marker goes, the page is uncovered and shows its own (the
    /// bridge's `screens.off`), and the queue goes on.
    private func refused(_ screen: String) {
        guard up.removeValue(forKey: screen) != nil else { return }
        markers.remove(screen)
        transitions.append("refused " + screen)
        Self.log.error("screens: UIKit refused to present \(screen, privacy: .public): the page shows its own")
        if up.isEmpty {
            webView?.accessibilityElementsHidden = false
            hooks.didUncover()
        }
        hooks.failed(screen, "UIKit refused the presentation")
        opDone()
    }

    // MARK: Dismiss

    private func runDismiss(_ screen: String, user: Bool) {
        guard let u = up[screen] else {
            if !user { latched.remove(screen) }   // the page's dismiss of a screen the owner already took down
            return opDone()
        }
        if user, acked.remove(screen) == nil { latched.insert(screen) }
        u.host.view.endEditing(true)   // the native composer's keys go down with the screen
        transitions.append((user ? "back " : "dismiss ") + screen)
        presenting.dismiss(u.host, animated: animated) { [weak self] in
            self?.removed(screen, user: user)
            self?.opDone()
        }
    }

    /// The screen is gone: its marker, the page uncovered once nothing covers it, the owner's back told to the page. A
    /// pop in the stack never uncovers and never touches the web view: the root owns both (contract 8.4), and the hub may
    /// still hide the page.
    private func removed(_ screen: String, user: Bool) {
        guard let u = up.removeValue(forKey: screen) else { return }
        if u.kind == .stack { return chatPopped(u, user: user) }
        markers.remove(screen)
        // a toast forwarded just before the chat went leaves the chat header's place (it sat over the next screen's
        // content there): under the status bar, where the overlay puts toasts with no chat up
        if screen == "coach" { overlay.setAnchor(nil) }
        if up.isEmpty {
            webView?.accessibilityElementsHidden = false
            hooks.didUncover()
        }
        postScreenChanged(nil)
        Self.log.info("screens: \(screen, privacy: .public) down (\(user ? "the owner's back" : "the page's dismiss", privacy: .public))")
        if user { hooks.userDismissed(screen) }
    }

    /// The pushed chat is off the stack and its record gone: what it presented goes with it, the toast's anchor resets,
    /// the marker follows the new top, VoiceOver hears it, and the page hears the owner's back.
    private func chatPopped(_ u: Up, user: Bool) {
        dismissWhatItPresented(u, animated: animated)
        chatHeaderBottom = nil   // the toast's anchor resets with the pop (contract 8.3)
        refreshStack()
        announceStackTop()
        Self.log.info("screens: \(u.name, privacy: .public) popped (\(user ? "the owner's back" : "the page's dismiss", privacy: .public))")
        if user { hooks.userDismissed(u.name) }
    }

    // MARK: The Coach tab's stack (build 61)

    /// Under a live tab root (H7 calls it when it adopts the root): the chat goes in the Coach tab's navigation stack from
    /// now on. ScreenHost becomes the stack's navigation delegate and its interactive pop's delegate, and turns iOS 26's
    /// content pop off (a leading pan anywhere in the content pops the top: in setup, with no Back, and mid-transition,
    /// where the edge pan's rule allows none); the delegates it had and the content pop's state come back when the stack
    /// is left. `state` answers for the root and must not keep it alive.
    public func attachStack(_ nav: UINavigationController, state: StackState) {
        if stack != nil { leaveStack(why: "another stack attached") }
        let pop = nav.interactivePopGestureRecognizer
        let s = Stack(nav: nav, state: state, navDelegateWas: nav.delegate === self ? nil : nav.delegate,
                      popDelegateWas: pop?.delegate === self ? nil : pop?.delegate)
        if #available(iOS 26.0, *), let content = nav.interactiveContentPopGestureRecognizer {
            s.contentPopWas = content.isEnabled
            content.isEnabled = false
        }
        stack = s
        nav.delegate = self
        pop?.delegate = self
        Self.log.info("screens: the chat goes in the Coach tab's stack (depth \(nav.viewControllers.count))")
        refreshStack()
    }

    /// The tab root fell back (contract 10.3): the chat is popped without animation, the pushes and pops still queued go
    /// (the fallback turns the chat off for this document: a queued push must not come back as the overlay), the marker
    /// goes, the stack gets its delegates back, and every later present is build 60's `.overFullScreen` overlay. The
    /// home's store is torn down (the fallback's drop, contract 15.2): the Coach tab is WEB for the rest of the scene, and
    /// its hidden home draws the ground.
    public func detachStack() {
        leaveStack(why: "the tab root fell back")
        home.tearDown()
    }

    /// Whether the chat goes in the Coach tab's stack rather than over the page.
    public var stackAttached: Bool { stack != nil }

    /// The root's selection or the Coach tab's mode changed (the bridge calls it from the root's `coachShown`): the marker
    /// and the toast's anchor follow, and a push or pop still waiting for UIKit is done now if the stack left the window
    /// (UIKit says nothing until the tab is back, H0 question 6), its transition ended there (`settle`). One UIKit holds
    /// (asked out of the window, not taken) waits on while the tab is away, and its wait starts when the tab is back.
    public func selectionChanged() {
        guard let s = stack else { return }
        if let nav = s.nav { settle(nav) }   // a push or pop the tab left before UIKit began it ends now
        if let w = stackWait {
            if w.heldByUIKit {
                if stackShown(s) { resumeHeldWait() }   // UIKit makes it now: its wait starts
            } else if !stackShown(s) {
                finishStackWait(w.token, why: "the Coach tab left the window")
            }
        }
        refreshStack()
    }

    /// The stack is on screen: Coach selected and its slot in the window.
    private func stackShown(_ s: Stack) -> Bool {
        guard let nav = s.nav else { return false }
        return s.state.selected() && nav.view.window != nil
    }

    private func runPush(_ screen: String) {
        guard up[screen] == nil else { return opDone() }
        guard let model = model(screen) else { return opDone() }
        guard let s = stack, let nav = s.nav else {
            Self.log.error("screens: \(screen, privacy: .public) not pushed: the Coach tab's stack is gone")
            hooks.failed(screen, "no stack")
            return opDone()
        }
        guard s.state.native() else {
            // accepted while the tab was NATIVE; it turned WAITING or WEB before the push could run
            Self.log.error("screens: \(screen, privacy: .public) not pushed: the Coach tab is not native")
            hooks.failed(screen, "the Coach tab is not native")
            return opDone()
        }
        let held = s.state.held(), shown = stackShown(s)
        nav.view.endEditing(true)   // a focused native field on the hub: its keys go before the chat covers it
        settle(nav)   // a transition the tab left before UIKit began it ends first: UIKit takes this push at once then
        let u = makeUp(screen, model: model, kind: .stack)
        u.host.hidesBottomBarWhenPushed = false   // D9: the tab bar stays over the chat
        up[screen] = u
        // no animation while something is presented over the tab (the chat's photo picker, a share sheet): UIKit drops an
        // animated push then, without a word, and takes a still one at once
        let animate = animated && shown && !held && !presentationOverTheTab(nav)
        transitions.append("present " + screen)
        Self.log.info("screens: pushing \(screen, privacy: .public) (rev \(model.rev), \(model.paper ? "paper" : "dark", privacy: .public), \(animate ? "animated" : "without animation", privacy: .public)\(shown ? "" : ", Coach not shown", privacy: .public)\(held ? ", held" : "", privacy: .public))")
        var entered = false   // UIKit took the push: the chat was in the stack's array once the call returned
        let token = waitForStack(expect: u.host, what: "push " + screen) { [weak self, weak u] in
            guard let self else { return }
            if let u, self.up[screen] === u {
                if self.inStack(u) {
                    u.presented = true
                    self.announceStackTop()
                } else if entered {
                    // another pop took the chat before UIKit showed it (no willShow counts while a push waits): as every
                    // pop ScreenHost did not make, the owner's Back, so the page never thinks a chat is up that is gone
                    self.foreignPopped(u, interactive: false)
                } else {
                    self.pushRefused(u)
                }
            }
            self.refreshStack()
            self.stackOpDone()
        }
        nav.pushViewController(u.host, animated: animate)
        entered = inStack(u)
        if held { s.state.releaseHold() }   // after the push: no frame of the home between the hold and the chat
        refreshStack()
        if !shown { awayOpAsked(token, taken: entered, nav: nav) }   // out of the window UIKit says nothing until the tab is back
    }

    private func runPop(_ screen: String, user: Bool, edge: Bool = false) {
        guard let u = up[screen] else {
            if !user { latched.remove(screen) }
            return opDone()
        }
        if user, acked.remove(screen) == nil { latched.insert(screen) }
        u.host.view.endEditing(true)   // the native composer's keys go down with the chat
        transitions.append((edge ? "edge back " : user ? "back " : "dismiss ") + screen)
        if let nav = stack?.nav { settle(nav) }   // a transition the tab left before UIKit began it ends first
        guard let s = stack, let nav = s.nav, let i = nav.viewControllers.firstIndex(where: { $0 === u.host }) else {
            removed(screen, user: user)   // it left its stack another way: gone already
            return opDone()
        }
        let onTop = i == nav.viewControllers.count - 1, shown = stackShown(s)
        let below = i > 0 ? nav.viewControllers[i - 1] : nil
        // animated only where the owner sees the stack (a WEB tab hides it: coachHome off with the chat up pops it) and
        // nothing is presented over the tab: UIKit drops an animated pop then, without a word, and takes a still one at once
        let animate = animated && shown && onTop && s.state.native() && !presentationOverTheTab(nav)
        Self.log.info("screens: popping \(screen, privacy: .public) (\(animate ? "animated" : "without animation", privacy: .public)\(shown ? "" : ", Coach not shown", privacy: .public))")
        let token = waitForStack(expect: below, what: "pop " + screen) { [weak self, weak u] in
            guard let self else { return }
            if let u, self.up[screen] === u, self.inStack(u) {
                self.takeOff(u, user: user)   // UIKit left the pop undone
            } else {
                self.removed(screen, user: user)
            }
            self.stackOpDone()
        }
        if onTop, below != nil {
            nav.popViewController(animated: animate)
        } else {
            var vcs = nav.viewControllers
            vcs.remove(at: i)
            nav.setViewControllers(vcs, animated: false)
        }
        refreshStack()
        // UIKit shows nothing new out of the window, or when the chat was not on top
        if !shown || !onTop || below == nil { awayOpAsked(token, taken: !inStack(u), nav: nav) }
    }

    /// Starts waiting for UIKit to show `expect` (its `didShow`); `stackOpTimeout` at most.
    private func waitForStack(expect: UIViewController?, what: String, done: @escaping () -> Void) -> Int {
        stackToken += 1
        let token = stackToken
        stackWait = StackWait(token: token, expect: expect, what: what, done: done)
        startStackTimer(token)
        return token
    }

    /// The wait for the op `token` runs out after `stackOpTimeout` (a stack whose slot left the window mid-transition
    /// hears nothing until the tab is back, H0 question 6, and the queue must not stall on it).
    private func startStackTimer(_ token: Int) {
        let seconds = stackOpTimeout
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.finishStackWait(token, why: "UIKit said nothing in \(seconds) s") }
        }
        stackTimer?.cancel()
        stackTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// An op asked where UIKit shows nothing new (the stack out of the window, or the chat not on top) is done at once
    /// when UIKit took it, as the stack's array says. Out of the window with a transition of UIKit's still under way, one
    /// it did not take is held behind that transition (UIKit makes it once the stack is in a window again, then says
    /// `didShow`): it waits for that, with no wait running out, no take-off and no refusal while away, and the ops behind
    /// it wait too. Otherwise UIKit took nothing and holds nothing, and its end decides now (the take-off, the refusal).
    private func awayOpAsked(_ token: Int, taken: Bool, nav: UINavigationController) {
        guard !taken, nav.view.window == nil, nav.transitionCoordinator != nil else { return finishStackWait(token, why: nil) }
        guard var w = stackWait, w.token == token else { return }
        stackTimer?.cancel()
        stackTimer = nil
        w.heldByUIKit = true
        stackWait = w
        Self.log.notice("screens: \(w.what, privacy: .public) held by UIKit until the Coach tab is in the window again")
    }

    /// The stack is in a window again with an op UIKit held: its wait for UIKit's word starts now.
    private func resumeHeldWait() {
        guard var w = stackWait, w.heldByUIKit, stack?.nav?.view.window != nil else { return }
        w.heldByUIKit = false
        stackWait = w
        startStackTimer(w.token)
    }

    /// UIKit begins a push or pop asked in the window at the stack's next layout. When the slot leaves the window before
    /// that (a tab switch or a deep link handled in the op's own turn), the transition waits for a layout UIKit makes only
    /// in a window, and UIKit holds every later push, pop or replacement of the stack behind it until the tab is back,
    /// where it plays that transition first (a chat the page dismissed meanwhile on screen for half a second; a chat
    /// pushed meanwhile left out of the array until then). A layout pass out of the window ends that transition now,
    /// without animation and without a word, so the next op is taken at once. Nothing happens in the window, during the
    /// owner's interactive pop or with no transition under way.
    private func settle(_ nav: UINavigationController) {
        guard nav.view.window == nil, let c = nav.transitionCoordinator, !c.isInteractive else { return }
        nav.view.setNeedsLayout()
        nav.view.layoutIfNeeded()
    }

    /// The push or pop `token` is done (once: a second `didShow`, the timer after it, find nothing).
    private func finishStackWait(_ token: Int, why: String?) {
        guard let w = stackWait, w.token == token else { return }
        stackWait = nil
        stackTimer?.cancel()
        stackTimer = nil
        if let why { Self.log.notice("screens: \(w.what, privacy: .public) taken as done (\(why, privacy: .public))") }
        w.done()
    }

    /// A push or pop of the stack is over (UIKit showed it, its wait ran out, the stack left the window, the owner's pop
    /// that held the queue ended): the next queued op runs on the next turn of the main queue, the queue busy until then.
    /// Never at once: inside UIKit's `didShow` UIKit puts an animated push or pop off until after it (the chat is not in
    /// the stack's array when the call returns), and in the turn of a still change of the stack (the take-off, a
    /// replacement) it drops an animated one without a word. A turn later it takes either at once.
    private func stackOpDone() {
        guard !ops.isEmpty else { return opDone() }
        stackToken += 1
        let token = stackToken
        stackNext = token
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.stackNext == token else { return }   // the stack was left meanwhile
                self.stackNext = nil
                self.opDone()
            }
        }
    }

    /// Whether something is presented over the Coach tab, up or on its way (the chat's photo picker, a share sheet, a
    /// plugin's alert: UIKit presents each from the tab root, whichever controller asks), or a transition other than the
    /// stack's own reaches it. UIKit drops an animated push or pop asked during a presentation, without a word, and takes
    /// a still one at once. The stack's own push or pop (no presentation style, the controller it shows the stack's own) is
    /// no such transition, as it runs or as UIKit keeps its coordinator after a push cut out of the window: UIKit takes an
    /// animated op asked during it at once, ending the one under way.
    private func presentationOverTheTab(_ nav: UINavigationController) -> Bool {
        if nav.presentedViewController != nil { return true }
        guard let c = nav.transitionCoordinator else { return false }
        return c.presentationStyle != .none || c.viewController(forKey: .to)?.parent !== nav
    }

    /// A pop UIKit left undone (it drops an animated one asked during a presentation over the tab or in the turn of a
    /// still change of the stack, without a word; the still rule and the next op's turn keep both away, so this is the
    /// last resort): the chat comes off now without animation, so ScreenHost never counts down a chat the owner still sees
    /// (no marker, a dead Back, no edge pop, a second chat pushed over it later). Its record goes first, as at the stack's
    /// leaving: UIKit's word on this change, inside the call or after it, finds no chat to call the owner's.
    private func takeOff(_ u: Up, user: Bool) {
        guard up[u.name] === u else { return }
        up.removeValue(forKey: u.name)
        if let nav = stack?.nav, nav.viewControllers.contains(where: { $0 === u.host }) {
            Self.log.error("screens: UIKit left \(u.name, privacy: .public) in the Coach tab's stack after its pop: taken off without animation")
            nav.setViewControllers(nav.viewControllers.filter { $0 !== u.host }, animated: false)
        }
        chatPopped(u, user: user)
    }

    /// A screen leaves the stack: what it presented goes with it (the chat's photo picker: UIKit presents it from the tab
    /// root, whichever controller asks, so a pop alone leaves it over the next screen, where a photo picked would reach no
    /// chat), as the overlay's dismissal takes it along.
    private func dismissWhatItPresented(_ u: Up, animated: Bool) {
        guard let p = u.host.presentedByScreen, p.presentingViewController != nil, !p.isBeingDismissed else { return }
        Self.log.info("screens: \(u.name, privacy: .public) left the stack with \(String(describing: type(of: p)), privacy: .public) up: dismissed with it")
        presenting.dismiss(p, animated: animated) {}
    }

    /// The owner's pop of the chat under way as the stack is left (the chat out of the array): when the owner lets go,
    /// UIKit puts the chat back at the transition's end, after ScreenHost forgot it. It comes off again then, without
    /// animation, so the stack is emptied (contract 10.3) and no chat ScreenHost no longer knows stays on the Coach tab.
    private static func dropIfPutBack(_ host: UIViewController, in nav: UINavigationController,
                                      after c: UIViewControllerTransitionCoordinator) {
        let hung = c.animate(alongsideTransition: nil) { [weak nav, weak host] _ in
            MainActor.assumeIsolated {
                guard let nav, let host, nav.viewControllers.contains(where: { $0 === host }) else { return }
                Self.log.notice("screens: the owner let go of the chat's pop after the Coach tab's stack was left: taken off without animation")
                nav.setViewControllers(nav.viewControllers.filter { $0 !== host }, animated: false)
            }
        }
        if !hung, nav.viewControllers.contains(where: { $0 === host }) {
            nav.setViewControllers(nav.viewControllers.filter { $0 !== host }, animated: false)
        }
    }

    /// UIKit never took the push (as a pop UIKit leaves undone, the last resort): the chat is not up and the page shows its
    /// own (the bridge's `screens.off`), as for a presentation UIKit refused. Nobody pressed Back, so the page never hears
    /// `coach.back` for it.
    private func pushRefused(_ u: Up) {
        guard up[u.name] === u else { return }
        up.removeValue(forKey: u.name)
        chatHeaderBottom = nil
        transitions.append("refused " + u.name)
        Self.log.error("screens: UIKit did not push \(u.name, privacy: .public): the page shows its own")
        hooks.failed(u.name, "UIKit refused the push")
    }

    /// VoiceOver hears the stack's new top after a push or pop, while the owner sees the stack: Coach selected, its slot
    /// in the window and the tab NATIVE (a WEB tab hides the stack and the root shows the web view; entering the tab, the
    /// root posts its own).
    private func announceStackTop() {
        guard let s = stack, stackShown(s), s.state.native(), let top = s.nav?.topViewController?.viewIfLoaded else { return }
        postScreenChanged(top)
    }

    /// The screen on top of the stack, when it is one of ScreenHost's: `coach` (the pushed chat) or `coachHome` (the
    /// home, ScreenHost's controller of N's root). Nil for anyone else's (the WAITING ground).
    private func stackTop() -> String? {
        guard let top = stack?.nav?.topViewController else { return nil }
        if let u = up["coach"], u.kind == .stack, top === u.host { return "coach" }
        if let h = homeHost, top === h { return "coachHome" }
        return nil
    }

    /// The marker and the toast's anchor from the stack as it stands (idempotent: a repeated `didShow` changes nothing).
    private func refreshStack() {
        refreshStackMarker()
        refreshStackAnchor()
    }

    /// At most one Coach-tab marker, for the screen on top of the stack, while the app is in use, Coach is selected and the
    /// tab is NATIVE (contract 10.2, D20): none in WAITING or WEB, while Coach is not selected, while the app is away, and
    /// once the stack is left.
    private func refreshStackMarker() {
        var want: MarkerKey?
        if let s = stack, !away, isActive(), s.state.selected(), s.state.native(), let top = stackTop() {
            want = MarkerKey(screen: top, page: pageBuild ?? "unknown")
        }
        guard want != stackMarker else { return }
        if let old = stackMarker, old.screen != want?.screen { markers.remove(old.screen) }
        if let want { markers.write(want.screen, page: want.page, shell: shellBuild) }
        stackMarker = want
    }

    /// The toast's anchor (contract 8.3): on the selected NATIVE Coach tab, the root not held, under the chat's header
    /// while the chat is on top and under the hub's meta row while the home is (the hub or the connect screen); else under
    /// the status bar (WAITING and WEB show no stack; held; Coach not selected). A pop resets the chat's, and the hub's
    /// last report stands again.
    private func refreshStackAnchor() {
        guard let s = stack else { return }
        let seen = s.state.selected() && s.state.native() && !s.state.held()
        switch seen ? stackTop() : nil {
        case "coach"?: overlay.setAnchor(chatHeaderBottom)
        case "coachHome"?: overlay.setAnchor(homeMetaBottom)
        default: overlay.setAnchor(nil)
        }
    }

    /// The pushed chat's header reported where it ends.
    private func stackHeaderBottom(_ y: CGFloat, from u: Up?) {
        guard let u, up[u.name] === u else { return }   // a chat already popped reports nothing any more
        chatHeaderBottom = y > 0 ? y : nil
        refreshStackAnchor()
    }

    /// Whether the owner's interactive pop may begin now (the edge pan's rule): the chat on top and pushed, offering Back,
    /// not in setup, and nothing else under way. Never at the stack's root.
    func stackPopAllowed() -> Bool {
        guard let nav = stack?.nav, !busy, stackWait == nil, foreignPop == nil, nav.viewControllers.count > 1,
              let u = up["coach"], u.kind == .stack, u.presented, nav.topViewController === u.host,
              let m = model("coach"), m.header.back, !m.intake else { return false }
        return true
    }

    /// UIKit is about to show a controller: a pop of the chat that ScreenHost did not make starts here (the owner's
    /// finger, or another's pop); it is the owner's Back once it has finished, nothing if it is cancelled.
    fileprivate func stackWillShow(_ nav: UINavigationController) {
        guard let s = stack, nav === s.nav, stackWait == nil, foreignPop == nil,
              let u = up["coach"], u.kind == .stack, u.presented,
              !nav.viewControllers.contains(where: { $0 === u.host }) else { return }
        u.host.view.endEditing(true)   // the native composer's keys go down with the chat
        guard let coord = nav.transitionCoordinator else { return foreignPopped(u, interactive: false) }
        stackToken += 1
        let token = stackToken, holds = !busy
        if holds { busy = true }   // one transition at a time: the queue waits for the owner's finger
        foreignPop = ForeignPop(token: token, interactive: coord.isInteractive, holdsQueue: holds, coordinator: coord)
        let followed = coord.animate(alongsideTransition: nil) { [weak self] context in
            let cancelled = context.isCancelled
            MainActor.assumeIsolated { self?.foreignPopEnded(token, cancelled: cancelled) }
        }
        if !followed, !coord.isInteractive {
            // no word from the coordinator: didShow, or the wait every push and pop has
            let seconds = stackOpTimeout
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
                MainActor.assumeIsolated { self?.foreignPopEnded(token, cancelled: !(self?.chatLeftStack() ?? true)) }
            }
        }
    }

    /// UIKit showed a controller: the push or pop under way is done when it is the one it shows; a pop ScreenHost did not
    /// make ends; the marker and anchor follow. It comes late, twice, and with no push or pop at all: nothing here counts.
    fileprivate func stackDidShow(_ nav: UINavigationController, _ vc: UIViewController) {
        guard let s = stack, nav === s.nav else { return }
        if let w = stackWait {
            if w.expect === vc {
                finishStackWait(w.token, why: nil)
            } else if w.heldByUIKit {
                resumeHeldWait()   // UIKit speaks only in a window: the op it held is on its way
            }
        } else if let f = foreignPop {
            // the chat shown again is a cancelled pop, whatever the stack's array says by then (UIKit puts the chat back
            // as the cancel ends); another controller shown with the chat gone is a finished one
            let chatAgain = up["coach"].map { $0.host === vc } ?? false
            foreignPopEnded(f.token, cancelled: chatAgain || !chatLeftStack())
        } else if let u = up["coach"], u.kind == .stack, u.presented, chatLeftStack() {
            foreignPopped(u, interactive: false)
        }
        refreshStack()
    }

    /// Whether a screen's controller is in the stack now.
    private func inStack(_ u: Up) -> Bool {
        stack?.nav?.viewControllers.contains { $0 === u.host } ?? false
    }

    /// The pushed chat is no longer in the stack (or none is up).
    private func chatLeftStack() -> Bool {
        guard let u = up["coach"], u.kind == .stack else { return true }
        return !inStack(u)
    }

    private func foreignPopEnded(_ token: Int, cancelled: Bool) {
        guard let f = foreignPop, f.token == token else { return }
        foreignPop = nil
        if cancelled {
            transitions.append("edge back cancelled coach")
            Self.log.info("screens: the owner let go of the chat's pop: it stays")
        } else if let u = up["coach"] {
            foreignPopped(u, interactive: f.interactive)
        }
        refreshStack()
        if f.holdsQueue { stackOpDone() }   // a turn after UIKit's word on the pop's end, as after every push and pop
    }

    /// The chat left the stack and ScreenHost did not take it: the owner's Back, latched.
    private func foreignPopped(_ u: Up, interactive: Bool) {
        guard up[u.name] === u else { return }
        if acked.remove(u.name) == nil { latched.insert(u.name) }
        transitions.append((interactive ? "edge back " : "back ") + u.name)
        Self.log.info("screens: \(u.name, privacy: .public) popped by the owner (\(interactive ? "the interactive pop" : "a pop ScreenHost did not make", privacy: .public))")
        removed(u.name, user: true)
    }

    /// The stack is left (the fallback, the teardown): the chat popped without animation (one the owner's pop has taken
    /// out of the array comes off again if a let-go puts it back), what it presented dismissed, the queue emptied, the
    /// latch gone (a refused Back must not bring the chat back as the overlay), the marker removed, the delegates and the
    /// content pop's state given back.
    private func leaveStack(why: String) {
        guard let s = stack else { return }
        if stackWait != nil || foreignPop?.holdsQueue == true || stackNext != nil { busy = false }
        let popping = foreignPop?.coordinator   // the owner's pop under way
        stackWait = nil
        stackTimer?.cancel()
        stackTimer = nil
        foreignPop = nil
        stackNext = nil   // the next op's turn goes with the queue
        ops.removeAll()
        latched.removeAll()
        acked.removeAll()
        let nav = s.nav
        if let nav { settle(nav) }   // UIKit takes the replacement below at once out of the window
        for (name, u) in up where u.kind == .stack {
            up.removeValue(forKey: name)   // first: UIKit's word on this pop finds no chat to call the owner's
            u.host.view.endEditing(true)
            if let nav {
                if nav.viewControllers.contains(where: { $0 === u.host }) {
                    nav.setViewControllers(nav.viewControllers.filter { $0 !== u.host }, animated: false)
                } else if let c = popping ?? nav.transitionCoordinator {
                    Self.dropIfPutBack(u.host, in: nav, after: c)
                }
            }
            dismissWhatItPresented(u, animated: false)
            transitions.append("drop " + name)
        }
        if let nav {
            if nav.delegate === self { nav.delegate = s.navDelegateWas }
            if let pop = nav.interactivePopGestureRecognizer, pop.delegate === self { pop.delegate = s.popDelegateWas }
            if #available(iOS 26.0, *), let was = s.contentPopWas, let content = nav.interactiveContentPopGestureRecognizer {
                content.isEnabled = was
            }
            if stackStoodDown { nav.view.accessibilityElementsHidden = false }
        }
        stackStoodDown = false
        if let m = stackMarker { markers.remove(m.screen) }
        stackMarker = nil
        chatHeaderBottom = nil
        stack = nil
        overlay.setAnchor(nil)
        Self.log.info("screens: the Coach tab's stack left (\(why, privacy: .public)): a later screen goes up over the page")
    }

    // MARK: The edge pan

    @objc private func edgePan(_ g: UIScreenEdgePanGestureRecognizer) {
        guard let view = g.view else { return }
        let width = max(view.bounds.width, 1)
        let x = g.translation(in: view).x
        switch g.state {
        case .began:
            beginInteractiveBack(from: view)
        case .changed:
            interactive?.transition.update(min(max(x / width, 0), 1))
        case .ended:
            let p = x / width, v = g.velocity(in: view).x
            endInteractiveBack(finish: (p > 0.35 && v > -200) || v > 700)
        default:
            endInteractiveBack(finish: false)
        }
    }

    /// The owner's finger starts taking the screen down: only where the screen offers Back (not during setup) and no
    /// other transition is under way.
    @discardableResult
    func beginInteractiveBack(from view: UIView) -> Bool {
        guard !busy, interactive == nil, let u = up.values.first(where: { $0.host.view === view }), u.kind == .overlay,
              u.presented, let m = model(u.name), m.header.back, !m.intake else { return false }
        busy = true
        let t = UIPercentDrivenInteractiveTransition()
        t.completionCurve = .easeOut
        interactive = (u.name, t)
        slide.interaction = t
        u.host.view.endEditing(true)
        u.host.presentingViewController?.dismiss(animated: true)
        return true
    }

    func updateInteractiveBack(_ progress: CGFloat) {
        interactive?.transition.update(min(max(progress, 0), 1))
    }

    func endInteractiveBack(finish: Bool) {
        guard let i = interactive else { return }
        if finish { i.transition.finish() } else { i.transition.cancel() }
    }

    /// The probe's edge pan, without a finger: begin, follow to `progress`, then let go. In the stack it runs the finished
    /// interactive pop's path (the owner's Back, latched) or, let go early, nothing, where the interactive pop would begin.
    public func simulateEdgeBack(_ screen: String, progress: CGFloat, finish: Bool, done: @escaping (Bool) -> Void) {
        if let u = up[screen], u.kind == .stack {
            guard screen == "coach", stackPopAllowed() else { return done(false) }
            if finish {
                busy = true
                runPop(screen, user: true, edge: true)
            } else {
                transitions.append("edge back cancelled " + screen)
            }
            return done(true)
        }
        guard let u = up[screen], beginInteractiveBack(from: u.host.view) else { done(false); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            MainActor.assumeIsolated {
                self.updateInteractiveBack(progress)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    MainActor.assumeIsolated {
                        self.endInteractiveBack(finish: finish)
                        done(true)
                    }
                }
            }
        }
    }

    private func transitionEnded(presenting: Bool, completed: Bool) {
        guard !presenting, let i = interactive else { return }
        interactive = nil
        slide.interaction = nil
        if completed {
            if acked.remove(i.screen) == nil { latched.insert(i.screen) }
            transitions.append("edge back " + i.screen)
            removed(i.screen, user: true)
        } else {
            transitions.append("edge back cancelled " + i.screen)
        }
        opDone()
    }

    // MARK: Markers follow the app's activity

    /// The app stops being active, or goes to the background: no marker while it is away (a kill there is no crash).
    @objc private func willResignActive() {
        away = true
        for (name, u) in up where u.kind == .overlay { markers.remove(name) }
        refreshStackMarker()
    }

    @objc private func didBecomeActive() {
        away = false
        for (name, u) in up where u.kind == .overlay { markers.write(name, page: pageBuild ?? "unknown", shell: shellBuild) }
        refreshStackMarker()
    }

    // MARK: VoiceOver's escape

    /// VoiceOver's escape (a two-finger scrub) on a native screen goes back, as a navigation stack's pops: Back where the
    /// screen offers it, Cancel during setup (the page asks first, its confirm forwarded). False where it offers neither.
    func escape(_ screen: String) -> Bool {
        guard let u = up[screen], u.presented, let m = model(screen) else { return false }
        if m.intake {
            guard m.header.cancel else { return false }
            hooks.send(.coachCancelIntake)
            return true
        }
        guard m.header.back else { return false }
        userBack(screen)
        return true
    }

    // MARK: The system text size

    /// The phone's text size changed with a screen or a toast up: the overlay's toasts follow it at once (the chat and the
    /// hub themselves follow their traits), clamped by the newest model's toggle as the chat's are.
    @objc private func textSizeChanged(_ note: Notification) {
        let raw = note.userInfo?[UIContentSizeCategory.newValueUserInfoKey]
        let category = (raw as? UIContentSizeCategory) ?? (raw as? String).map(UIContentSizeCategory.init(rawValue:))
            ?? UIApplication.shared.preferredContentSizeCategory
        textSize = DynamicTypeSize(category) ?? .large
        if let make = overlayRoom { overlay.setRoom(make(textSize ?? Self.systemTextSize)) }
    }

    /// The system text size the screens draw at (clamped by the model's toggle in RoomTheme).
    static var systemTextSize: DynamicTypeSize {
        DynamicTypeSize(UITraitCollection.current.preferredContentSizeCategory) ?? .large
    }

    // MARK: For the probe

    /// The view of a screen that is up (the probe's presses find its controls there); for `coachHome` the stack's root
    /// view while it is ScreenHost's home (the hub or the connect screen, H11's `press {where: "hub"}`).
    func hostView(_ screen: String) -> UIView? {
        if screen == "coachHome" { return homeAtBottom ? homeHost?.viewIfLoaded : nil }
        return up[screen]?.host.view
    }

    /// The first text field or view of the screen up (the probe's tap into the native composer); in the stack, of the
    /// screen on top of it (the pushed chat's composer, the hub's key field).
    func firstTextInput() -> UIView? {
        if let nav = stack?.nav { return nav.topViewController?.viewIfLoaded.flatMap(Self.textInput(in:)) }
        return up.values.first.flatMap { Self.textInput(in: $0.host.view) }
    }

    static func textInput(in v: UIView) -> UIView? {
        if v is UITextView || v is UITextField { return v }
        for s in v.subviews { if let f = textInput(in: s) { return f } }
        return nil
    }

    /// The chat's conversation (SwiftUI's ScrollView is a UIScrollView): the tallest scroll view of the screen up that is
    /// not a text view (the composer) and scrolls up and down (a table's own scrolls sideways).
    func conversationScroll() -> UIScrollView? {
        var best: UIScrollView?
        func walk(_ v: UIView) {
            if let s = v as? UIScrollView, !(s is UITextView), s.contentSize.width <= s.bounds.width + 1,
               s.bounds.height > (best?.bounds.height ?? 0) { best = s }
            v.subviews.forEach(walk)
        }
        if let u = up["coach"] { walk(u.host.view) }
        return best
    }

    /// Where the conversation is scrolled: from its top, and how far its end is below the visible part (0 at the end).
    func conversationScrollState() -> [String: Any]? {
        guard let s = conversationScroll() else { return nil }
        let inset = s.adjustedContentInset
        let visible = s.bounds.height - inset.top - inset.bottom
        let top = s.contentOffset.y + inset.top
        return ["offset": Double(top), "content": Double(s.contentSize.height), "visible": Double(visible),
                "fromEnd": Double(max(0, s.contentSize.height - visible - top)), "dragging": s.isDragging || s.isDecelerating]
    }

    /// What a state check reports: each screen up with its `host` (`stack` or `overlay`, contract 15.3), `coachHome` too
    /// while it is up (the home at the bottom of a NATIVE stack: its route and rev, never the key field's text; the rest
    /// of the home's state is the stack's and the store's), and the stack's state.
    public func describe() -> [String: Any] {
        var screens: [String: Any] = [:]
        if homeUp, let h = homeHost {
            screens["coachHome"] = [
                "host": "stack", "presented": true, "inWindow": h.viewIfLoaded?.window != nil,
                "route": home.model.map { CoachHomeStore.word($0.route) } ?? "ground",
                "rev": home.model?.rev ?? NSNull(), "boot": home.model?.boot ?? NSNull(),
            ] as [String: Any]
        }
        for (name, u) in up {
            guard let m = name == "coach" ? coach.display : nil else { continue }
            let traits = u.host.view.traitCollection
            let input = Self.textInput(in: u.host.view)
            screens[name] = [
                "host": u.kind == .stack ? "stack" : "overlay",
                "presented": u.presented,
                "hidesBar": u.host.hidesBottomBarWhenPushed,
                "style": u.host.modalPresentationStyle.rawValue,
                "overFullScreen": u.host.modalPresentationStyle == .overFullScreen,
                "interfaceStyle": u.host.overrideUserInterfaceStyle.rawValue,
                "drawnStyle": traits.userInterfaceStyle.rawValue,
                "contentSize": traits.preferredContentSizeCategory.rawValue,
                "rev": m.rev,
                "boot": m.boot,
                "room": m.room.id,
                "dynTypeOn": m.dynTypeOn,
                "messages": m.messages.count,
                "loading": m.loading,
                "draft": coach.draft.text,
                "modelLabel": m.header.model?.label ?? NSNull(),
                "last": m.messages.last.map { $0.role == .user ? "user" : "coach" } ?? NSNull(),
                "modal": u.host.view.accessibilityViewIsModal,
                "inWindow": u.host.view.window != nil,
                "composerFrame": input.map { NSCoder.string(for: $0.convert($0.bounds, to: nil)) } ?? NSNull(),
                "composerFocused": input?.isFirstResponder ?? false,
                "scroll": conversationScrollState() ?? NSNull(),
            ] as [String: Any]
        }
        return [
            "up": shown, "screens": screens, "latched": latched.sorted(), "ops": ops.count, "busy": busy,
            "webViewInWindow": webView?.window != nil, "webViewA11yHidden": webView?.accessibilityElementsHidden ?? NSNull(),
            "overlay": overlay.describe(), "markers": markers.lines(), "transitions": transitions, "restored": restored,
            "coach": coach.describe(), "home": home.describe(), "mode": stack != nil ? "stack" : "overlay",
            "stack": describeStack(),
        ]
    }

    /// The stack's state for the probe: `selected`, `held`, `depth`, `top` (`coach` with the chat on top, `coachHome` with
    /// the home, `root` for anyone else's root), `interactivePop` (whether it would begin now), `contentPop` (iOS 26's
    /// content pop on: false while attached, null below iOS 26), what is under way (`waitHeldByUIKit`: an op UIKit holds
    /// until the tab is back), and the home's (H10): `homeRoute` and `homeRev` of its newest model, `connecting` (a key on
    /// its way), `keyField` (`empty` or `typed`, never the field's text, contract 5) and `homeGround` (the room and paper
    /// N's root draws its ground in: the first frame's, contract 6.1; null before the home is made).
    private func describeStack() -> Any {
        guard let s = stack else { return NSNull() }
        let nav = s.nav
        var top: Any = NSNull()
        if let t = stackTop() { top = t } else if nav?.topViewController != nil { top = "root" }
        var contentPop: Any = NSNull()
        if #available(iOS 26.0, *), let content = nav?.interactiveContentPopGestureRecognizer { contentPop = content.isEnabled }
        return [
            "selected": s.state.selected(), "native": s.state.native(), "held": s.state.held(),
            "depth": nav?.viewControllers.count ?? 0, "top": top, "interactivePop": stackPopAllowed(),
            "contentPop": contentPop,
            "inWindow": nav?.view.window != nil, "waiting": stackWait?.what ?? NSNull(),
            "waitHeldByUIKit": stackWait?.heldByUIKit ?? false,
            "foreignPop": foreignPop.map { $0.interactive ? "interactive" : "pop" } ?? NSNull(),
            "standingDown": stackStoodDown,
            "homeRoute": home.model.map { CoachHomeStore.word($0.route) } ?? NSNull(),
            "homeRev": home.model?.rev ?? NSNull(),
            "connecting": home.connecting,
            "keyField": home.keyFieldTyped ? "typed" : "empty",
            "homeGround": homeGround.map { ["room": $0.room.id, "paper": $0.paper] as [String: Any] } ?? NSNull(),
        ] as [String: Any]
    }
}

// MARK: - The stack's delegates

/// While attached, ScreenHost is the Coach tab's navigation delegate (UIKit's word on pushes and pops) and its interactive
/// pop's delegate (where the owner's finger may begin).
extension ScreenHost: UINavigationControllerDelegate, UIGestureRecognizerDelegate {
    public func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController,
                                     animated: Bool) {
        stackWillShow(navigationController)
    }

    public func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController,
                                     animated: Bool) {
        stackDidShow(navigationController, viewController)
    }

    /// The interactive pop begins only where the edge pan's rule allows it (never at the stack's root).
    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let nav = stack?.nav, gestureRecognizer === nav.interactivePopGestureRecognizer else { return true }
        return stackPopAllowed()
    }
}

// MARK: - Presenting

/// How a native screen's controller goes over the page and comes off it.
@MainActor
protocol ScreenPresenting: AnyObject {
    func present(_ screen: UIViewController, from presenter: UIViewController, animated: Bool, completion: @escaping () -> Void)
    func dismiss(_ screen: UIViewController, animated: Bool, completion: @escaping () -> Void)
}

/// UIKit's presentation, from the top of whatever the page's controller already presents (a share sheet, say).
@MainActor
final class UIKitPresenting: ScreenPresenting {
    func present(_ screen: UIViewController, from presenter: UIViewController, animated: Bool, completion: @escaping () -> Void) {
        var top = presenter
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        top.present(screen, animated: animated, completion: completion)
    }

    func dismiss(_ screen: UIViewController, animated: Bool, completion: @escaping () -> Void) {
        guard let presenting = screen.presentingViewController else {
            completion()
            return
        }
        presenting.dismiss(animated: animated, completion: completion)
    }
}

// MARK: - The hosting controller

/// A native screen's controller: the room's status bar, VoiceOver's escape (ScreenHost: Back, or Cancel in setup), and
/// a hardware keyboard's Cmd+Return (the chat: Send).
final class ScreenHostingController: UIHostingController<AnyView> {
    var paper = true {
        didSet { if paper != oldValue { setNeedsStatusBarAppearanceUpdate() } }
    }
    /// What VoiceOver's escape does (UIKit asks the focused element, then its ancestors up to this controller).
    var escape: () -> Bool = { false }
    /// What a hardware keyboard's Cmd+Return does on this screen (the chat: Send, as the web composer's Cmd/Ctrl+Enter
    /// sends from anywhere); nil offers none.
    var commandReturn: (() -> Void)?
    /// What this screen presented last (the chat's photo picker: SwiftUI asks this controller, and UIKit presents it from
    /// the window's root), so it can go with the screen.
    private(set) weak var presentedByScreen: UIViewController?

    override func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        presentedByScreen = viewControllerToPresent
        super.present(viewControllerToPresent, animated: flag, completion: completion)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { paper ? .darkContent : .lightContent }

    override func accessibilityPerformEscape() -> Bool { escape() }

    /// UIKit's own key command, on the controller the composer's text view answers to: it runs ahead of the text view's
    /// handling of Return (`wantsPriorityOverSystemBehavior`), so the words go rather than a new line.
    override var keyCommands: [UIKeyCommand]? {
        guard commandReturn != nil else { return super.keyCommands }
        let send = UIKeyCommand(title: "Send message", action: #selector(commandReturnPressed(_:)), input: "\r", modifierFlags: .command)
        send.wantsPriorityOverSystemBehavior = true
        return (super.keyCommands ?? []) + [send]
    }

    @objc func commandReturnPressed(_ sender: UIKeyCommand) { commandReturn?() }
}

// MARK: - The coach screen

/// The SwiftUI chat (FPUI Coach, plan task C6) on the live store (C7): the page's model with the owner's messages on
/// their way, the composer the store keeps; its toast and confirm go to ScreenHost's window, and where its header ends
/// goes to ScreenHost (the toast's anchor).
struct CoachScreenRoot: View {
    @ObservedObject var store: CoachStore
    let overlay: ShellOverlay
    /// Where the chat's header ends, in window coordinates, each time it changes (0: not laid out).
    let headerBottom: (CGFloat) -> Void

    var body: some View {
        if let model = store.display {
            CoachChatView(model: model, host: store.host,
                          toast: Binding(get: { overlay.toast }, set: { overlay.show(toast: $0) }),
                          confirm: .constant(nil), options: CoachChatOptions(hostDrawsOverlays: true))
                .onPreferenceChange(CoachHeaderBottomKey.self) { y in
                    MainActor.assumeIsolated { headerBottom(y) }
                }
        }
    }
}

// MARK: - The native Coach tab's home

/// N's `CoachHomeRoot` (contract 15.2: the hub or the connect screen on the store's newest model, the room's ground until
/// one) as ScreenHost hosts it, as the Coach stack's root: where the hub's meta row ends goes to ScreenHost (the toast's
/// anchor, contract 8.3), as the chat's header does from `CoachScreenRoot`. Nothing else is added: N draws, H hosts.
struct CoachHomeScreenRoot: View {
    let store: CoachHomeStore
    /// The first frame's room and paper (contract 6.1), for the ground.
    let room: Room
    let paper: Bool
    /// Where the meta row ends, in window coordinates, each time it changes (0: no row, or scrolled under the status bar).
    let metaBottom: (CGFloat) -> Void

    var body: some View {
        CoachHomeRoot(store: store, room: room, paper: paper)
            .onPreferenceChange(HubHeaderBottomKey.self) { y in
                MainActor.assumeIsolated { metaBottom(y) }
            }
    }
}

// MARK: - Crash markers

/// One file per screen up, `Application Support/FPShell/presenting.<screen>.marker`, holding the marker line.
struct ScreenMark: Equatable {
    let piece: String
    let page: String
}

struct ScreenMarkers {
    let folder: URL

    func url(_ screen: String) -> URL { folder.appendingPathComponent("presenting.\(screen).marker") }

    func write(_ screen: String, page: String, shell: String) {
        let line = CrashMarker(piece: .screen(screen), pageBuild: page, shellBuild: shell).line + "\n"
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? Data(line.utf8).write(to: url(screen), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func remove(_ screen: String) {
        try? FileManager.default.removeItem(at: url(screen))
    }

    /// A native tab's one mark: the piece that is on the glass, or none. The new one stands before the old one goes.
    func change(from mark: inout ScreenMark?, to next: ScreenMark?, shell: String) {
        guard next != mark else { return }
        let was = mark
        mark = next
        if let next { write(next.piece, page: next.page, shell: shell) }
        if let was, was.piece != next?.piece { remove(was.piece) }
    }

    /// The marker files there now (what the last launch left, read at launch).
    func found(defaultShell: String) -> [(url: URL, marker: CrashMarker?)] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasPrefix("presenting.") && $0.hasSuffix(".marker") }.sorted().map { name in
            let u = folder.appendingPathComponent(name)
            let text = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
            let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            return (u, CrashMarker(line: line, defaultShell: defaultShell))
        }
    }

    func lines() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasSuffix(".marker") }.sorted().compactMap {
            (try? String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

// MARK: - The toast window

/// The window above every screen where forwarded toasts and confirms show (decision.md section 7: "toasts and confirms
/// at window level"), in the room of the newest model, `overrideUserInterfaceStyle` from its `paper`. A toast sits 8 px
/// under the chat's header while the chat is up (the web chat's place), else under the status bar; the window is only
/// as big as the toast, so the rest of the screen takes touches as before. A confirm fills the screen (dimmed, a tap
/// outside cancels), and the window is key while it is open, so VoiceOver and the keyboard stay with it.
@MainActor
final class ShellOverlay {
    /// Which look a toast or question has: the Coach's (and any screen's before build 65), or a native tab's. It is
    /// taken when one is shown and stays with it, whatever tab comes under it. A report says build 65's word for it.
    enum Style: String { case coach, tab = "settings" }

    private(set) var toast: ToastRequest?
    private(set) var confirm: ConfirmRequest?
    private(set) var toastStyle = Style.coach
    private(set) var confirmStyle = Style.coach
    var overNativeTab: () -> Bool = { false }
    /// What is under a question takes VoiceOver back itself when it goes (a native tab, to the row that asked).
    var returnsFocus: () -> Bool = { false }
    /// Tells VoiceOver of another screen, and where to start on it (nil: at its top). Tests read it.
    var postScreen: (Any?) -> Void = { UIAccessibility.post(notification: .screenChanged, argument: $0) }
    /// How far what stands at the screen's bottom edge reaches up: the bar with what stands over it, or a sheet; 0 with none.
    var barHeight: () -> CGFloat = { 0 }
    /// The keyboard's height from the screen's bottom edge, 0 while it is down: a pill stands above it.
    private(set) var keys: CGFloat = 0
    /// Counts the toasts shown, so each pill comes in as a new one.
    private var serial = 0
    private(set) var theme = RoomTheme.defaults(.heavyweight)
    /// The chat header's bottom in window coordinates, while the chat is up.
    private(set) var anchor: CGFloat?
    /// The screen's bottom safe area (the home indicator's), as the window last read it (build 63): the confirm sheet's
    /// buttons stand clear of it, since the window's hosting controller lays out with no safe area.
    private(set) var bottomInset: CGFloat = 0
    /// VoiceOver is on (tests say so themselves).
    var voiceOver: () -> Bool = { UIAccessibility.isVoiceOverRunning }
    var answer: (ConfirmRequest, Bool) -> Void = { _, _ in }
    var undo: (String) -> Void = { _ in }

    private var window: OverlayWindow?
    private var host: UIHostingController<OverlayRoot>?
    /// Makes the window: in the foreground scene (nil with no scene). Tests make one of their own (the test host has no
    /// window scene), and so reach the confirm sheet through this same path.
    var makeWindow: () -> OverlayWindow? = { ShellOverlay.sceneWindow() }
    /// The scene's key window beside the overlay's own (nil while that is the key one, or with no scene). Tests hand one in.
    var beside: (UIWindow) -> UIWindow? = { w in w.windowScene?.windows.first { $0.isKeyWindow && $0 !== w } }
    /// The window while it shows something (the probe's presses find the confirm's buttons there).
    var windowView: UIView? { window.flatMap { $0.isHidden ? nil : $0 } }
    private(set) var hideToast: DispatchWorkItem?
    /// How long the window of a question that went keeps the screen and takes every touch, as the system's own does while
    /// it goes: the question goes with the press of its button, and the second tap of a double tap pressed what is behind
    /// it (a row of a native tab, the chat's Send, a tab). Not under VoiceOver, which goes on to what stands behind.
    var linger: TimeInterval = 0.35
    private var lingers: DispatchWorkItem?
    private weak var previousKey: UIWindow?
    private var keyboard: [NSObjectProtocol] = []

    init() {
        for name in [UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardWillHideNotification] {
            keyboard.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] n in
                let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
                MainActor.assumeIsolated { self?.keysMoved(name == UIResponder.keyboardWillHideNotification ? nil : end) }
            })
        }
    }

    deinit { keyboard.forEach(NotificationCenter.default.removeObserver) }

    /// The keyboard's frame on the screen (nil: down). One that does not reach the screen's bottom (floating, an iPad's)
    /// takes nothing.
    private func keysMoved(_ end: CGRect?) {
        let screen = (window?.windowScene?.screen ?? UIScreen.main).bounds
        let h = end.map { $0.maxY >= screen.maxY - 1 ? max(0, screen.maxY - $0.minY) : 0 } ?? 0
        guard h != keys else { return }
        keys = h
        barMoved()
    }

    func barMoved() {
        if toast != nil, toastStyle == .tab { layout() }
    }

    func setRoom(_ t: RoomTheme) {
        guard t != theme else { return }
        theme = t
        layout()
    }

    func setAnchor(_ y: CGFloat?) {
        guard y != anchor else { return }
        anchor = y
        layout()
    }

    func show(toast t: ToastRequest?) {
        hideToast?.cancel()
        hideToast = nil
        toast = t
        if let t {
            toastStyle = overNativeTab() ? .tab : .coach
            serial += 1
            if UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .announcement, argument: t.text)
            }
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated { if self?.toast == t { self?.show(toast: nil) } }
            }
            hideToast = work
            DispatchQueue.main.asyncAfter(deadline: .now() + t.duration, execute: work)
        }
        layout()
    }

    func show(confirm c: ConfirmRequest?) {
        let was = confirm
        confirm = c
        if c != nil {
            confirmStyle = overNativeTab() ? .tab : .coach
            keepScreen(false)
        } else if was != nil, !voiceOver() {
            keepScreen(true)
        }
        layout()
        if c != nil, was == nil, let window {
            previousKey = beside(window)
            window.makeKey()
            postScreen(host?.view)
        } else if c == nil, was != nil {
            previousKey?.makeKey()
            previousKey = nil
            // said after the row was, it would take VoiceOver from it to the top
            if confirmStyle != .tab || !returnsFocus() { postScreen(nil) }
        }
    }

    /// The binding is going: nothing stays, an answered question's window neither.
    func close() {
        show(confirm: nil)
        keepScreen(false)
        show(toast: nil)
    }

    /// The window keeps the screen and takes every touch for `linger`, or no longer does.
    private func keepScreen(_ on: Bool) {
        lingers?.cancel()
        lingers = nil
        window?.takesAll = on
        guard on else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.keepScreen(false)
                self?.layout()
            }
        }
        lingers = work
        DispatchQueue.main.asyncAfter(deadline: .now() + linger, execute: work)
    }

    /// A window in the foreground scene (else the first), nil with no window scene.
    static func sceneWindow() -> OverlayWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return nil }
        return OverlayWindow(windowScene: scene)
    }

    private func content(toast: ToastRequest?, confirm: ConfirmRequest?) -> OverlayRoot {
        OverlayRoot(toast: toast, confirm: confirm, theme: theme, anchor: anchor, bottomInset: bottomInset,
                    toastStyle: toastStyle, confirmStyle: confirmStyle, serial: serial, topInset: topInset, pillBottom: pillBottom(on: screen, clock: topInset),
                    lingers: lingers != nil,
                    answer: { [weak self] c, yes in self?.answer(c, yes) },
                    undo: { [weak self] t in
                        if let id = t.undo { self?.undo(id) }
                        self?.show(toast: nil)
                    })
    }

    /// The window: made on the first toast or confirm (in the foreground scene), drawing what it shows in the newest room,
    /// at `frame(screen:statusBottom:)`; hidden for neither. The toast is measured on a controller of its own, so the
    /// strip fits the toast being shown, not the one before it.
    private func layout() {
        guard toast != nil || confirm != nil || lingers != nil else {
            window?.isHidden = true
            return
        }
        if window == nil {
            guard let w = makeWindow() else { return }
            w.insetsChanged = { [weak self] in self?.insetsChanged() }
            w.windowLevel = .normal + 1
            w.backgroundColor = .clear
            let h = UIHostingController(rootView: content(toast: toast, confirm: confirm))
            h.view.backgroundColor = .clear
            h.safeAreaRegions = []
            w.rootViewController = h
            window = w
            host = h
        }
        guard let window, let host else { return }
        window.overrideUserInterfaceStyle = theme.interfaceStyle
        host.overrideUserInterfaceStyle = theme.interfaceStyle
        if toastStyle == .tab || confirmStyle == .tab { bottomInset = Self.homeInset(of: window) }
        topInset = statusBottom(beside: window)
        window.frame = frame(screen: screen, statusBottom: topInset)
        window.isHidden = false
        bottomInset = Self.homeInset(of: window)
        host.rootView = content(toast: toast, confirm: confirm)
    }

    /// The status bar's bottom, as `layout()` last read it.
    private(set) var topInset: CGFloat = 47

    /// How far above the screen's bottom a pill's own bottom is: 16 above the bar, a sheet, the keyboard or the home
    /// indicator, whichever is highest. Where that leaves it no room (a sheet as tall as the screen) it stands 8 under the
    /// iPhone's clock, over the sheet's title and not over its Save.
    private func pillBottom(on screen: CGRect, clock: CGFloat) -> CGFloat {
        let wanted = max(barHeight(), bottomInset, keys) + SettingsToastView.gap
        return toast.map { min(wanted, screen.height - clock - 8 - pillSize($0, width: screen.width).height) } ?? wanted
    }

    private var screen: CGRect { window?.windowScene?.screen.bounds ?? UIScreen.main.bounds }

    /// The window's safe area moved (it showed, the screen's own changed): the confirm sheet follows it.
    private func insetsChanged() {
        guard let window, let host, !window.isHidden else { return }
        let inset = Self.homeInset(of: window)
        guard inset != bottomInset else { return }
        bottomInset = inset
        host.rootView = content(toast: toast, confirm: confirm)
    }

    /// The screen's bottom safe area: the overlay window's own (a confirm's window is the screen), else, while it has
    /// none yet (a window that has just been made or shown), the scene's widest window's as tall as the screen.
    static func homeInset(of window: UIWindow) -> CGFloat {
        let own = window.safeAreaInsets.bottom
        if own > 0 { return own }
        let screen = window.windowScene?.screen.bounds.height ?? window.bounds.height
        return window.windowScene?.windows.first { $0 !== window && !$0.isHidden && $0.bounds.height >= screen - 1 }?.safeAreaInsets.bottom ?? 0
    }

    /// The status bar's bottom: the safe area's top of the key window beside the overlay's own, or, while a question's is
    /// the key one, of the one that was before it (47 with none).
    private func statusBottom(beside window: UIWindow) -> CGFloat {
        (beside(window) ?? previousKey)?.safeAreaInsets.top ?? 47
    }

    /// The window's frame for what it shows (`layout()` sets it; a test reads it with no window scene): the whole screen
    /// for a confirm and right after one (`linger`), else the toast's own strip 8 px under the anchor (the chat's header or
    /// the hub's meta row), or under the key window's status bar (`statusBottom`, read only then), its height measured once
    /// per toast, room and width (`stripHeight`): the strip only moves as the hub's meta row does.
    func frame(screen: CGRect, statusBottom: @autoclosure () -> CGFloat) -> CGRect {
        if confirm != nil || lingers != nil { return screen }
        if let toast, toastStyle == .tab {
            let s = pillSize(toast, width: screen.width)
            // as much on both sides, in whole points: its middle is the screen's, where a question's window has it
            let side = ((screen.width - s.width) / 2).rounded(.down)
            return CGRect(x: screen.minX + side, y: screen.maxY - pillBottom(on: screen, clock: statusBottom()) - s.height,
                          width: screen.width - 2 * side, height: s.height)
        }
        let top = anchor ?? statusBottom()
        let height = toast.map { stripHeight($0, width: screen.width) } ?? 0
        return CGRect(x: 0, y: top + theme.px(8), width: screen.width, height: height)
    }

    /// The toast measured last: its strip's height for that toast, room and width. The hub's meta row moves as the hub
    /// scrolls, each step a new anchor and a new layout (N7's review): the strip only moves then, measured once.
    private var measured: (toast: ToastRequest, theme: RoomTheme, width: CGFloat, height: CGFloat)?
    /// Toasts measured (tests read it).
    private(set) var measures = 0

    /// The strip's height for `t`: measured anew only for another toast, room or width.
    func stripHeight(_ t: ToastRequest, width: CGFloat) -> CGFloat {
        if let m = measured, m.toast == t, m.theme == theme, m.width == width { return m.height }
        let h = Self.toastHeight(t, theme: theme, width: width)
        measures += 1
        measured = (t, theme, width, h)
        return h
    }

    private var pill: (toast: ToastRequest, theme: RoomTheme, width: CGFloat, size: CGSize)?

    /// A pill's size, measured once as the strip's height is.
    func pillSize(_ t: ToastRequest, width: CGFloat) -> CGSize {
        if let p = pill, p.toast == t, p.theme == theme, p.width == width { return p.size }
        let s = SettingsToastView.size(t, theme: theme, width: width)
        pill = (t, theme, width, s)
        return s
    }

    /// The toast's strip at this width: the toast measured on a controller of its own, so it is the toast being shown
    /// (a hosting controller reused across toasts measured the one before it: a strip of no height once drew a toast
    /// centred on its top edge, over the chat's header).
    static func toastHeight(_ toast: ToastRequest, theme: RoomTheme, width: CGFloat) -> CGFloat {
        let measure = UIHostingController(rootView: CoachToastView(toast: toast) {}.padding(.horizontal, theme.px(20)).environment(\.roomTheme, theme))
        measure.safeAreaRegions = []
        return ceil(measure.sizeThatFits(in: CGSize(width: width, height: 2000)).height)
    }

    func describe() -> [String: Any] {
        [
            "toast": toast?.text ?? NSNull(), "toastUndo": toast?.undo ?? NSNull(), "confirm": confirm?.id ?? NSNull(),
            "interfaceStyle": window?.overrideUserInterfaceStyle.rawValue ?? NSNull(), "visible": window.map { !$0.isHidden } ?? false,
            "key": window?.isKeyWindow ?? false, "frame": window.map { NSCoder.string(for: $0.frame) } ?? NSNull(),
            "anchor": anchor.map { Double($0) } ?? NSNull(), "bottomInset": Double(bottomInset),
            "style": (confirm != nil ? confirmStyle : toast != nil ? toastStyle : nil).map(\.rawValue) ?? NSNull(),
        ]
    }

    /// The probe answers the open confirm as a tap would.
    func tapConfirm(_ yes: Bool) -> Bool {
        guard let c = confirm else { return false }
        answer(c, yes)
        return true
    }

    /// The probe taps the toast's Undo.
    func tapUndo() -> Bool {
        guard let t = toast, let id = t.undo else { return false }
        undo(id)
        show(toast: nil)
        return true
    }
}

/// The overlay's window: only its content takes touches (a confirm's whole screen, a toast's strip). It says when its
/// safe area moves (build 63: the confirm sheet keeps clear of the home indicator).
class OverlayWindow: UIWindow {
    var insetsChanged: (() -> Void)?
    /// Every touch ends here: the question this window showed has just been answered (`ShellOverlay.linger`).
    var takesAll = false

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        takesAll ? self : super.hitTest(point, with: event)
    }

    /// A touch it takes then does not take the keys from the window under it (the chat's composer).
    override var canBecomeKey: Bool { !takesAll && super.canBecomeKey }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        insetsChanged?()
    }
}

/// What the toast window draws: the confirm sheet over a dimmed screen, the toast in its strip (or over the confirm at
/// the toast's place), in the room.
struct OverlayRoot: View {
    let toast: ToastRequest?
    let confirm: ConfirmRequest?
    let theme: RoomTheme
    let anchor: CGFloat?
    /// The screen's bottom safe area, which this window's content does not see (its hosting controller has none).
    let bottomInset: CGFloat
    var toastStyle = ShellOverlay.Style.coach
    var confirmStyle = ShellOverlay.Style.coach
    var serial = 0
    /// The status bar's bottom: a toast over a question with no header to hang from stands under it, as it does alone.
    var topInset: CGFloat = 47
    /// How far above the screen's bottom a pill over a question ends.
    var pillBottom: CGFloat = 0
    /// A question went a moment ago, and the window still is the screen.
    var lingers = false
    let answer: (ConfirmRequest, Bool) -> Void
    let undo: (ToastRequest) -> Void

    private var full: Bool { confirm != nil || lingers }

    var body: some View {
        let t = theme
        ZStack(alignment: .top) {
            if let c = confirm {
                if confirmStyle == .tab {
                    SettingsQuestionView(confirm: c, edge: max(topInset, bottomInset)) { yes in answer(c, yes) }.id(c.id)
                } else {
                    CoachConfirmSheet(confirm: c, bottomInset: bottomInset) { yes in answer(c, yes) }
                }
            }
            if let toast, toastStyle == .tab {
                // alone, the window is the pill rounded up to whole points; over a question the window is the screen. In
                // both it stands on its bottom edge, or it would move by a pixel as the one takes the other's place
                SettingsToastView(toast: toast) { undo(toast) }
                    .id(serial)
                    .padding(.horizontal, full ? SettingsToastView.side : 0)
                    .padding(.bottom, full ? pillBottom : 0)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            } else if let toast {
                CoachToastView(toast: toast) { undo(toast) }
                    .padding(.horizontal, t.px(20))
                    .padding(.top, full ? (anchor ?? topInset) + t.px(8) : 0)
                    .frame(maxHeight: .infinity, alignment: .top)   // at the top of its own window too, whole points high
            }
        }
        .frame(maxWidth: .infinity, maxHeight: full ? .infinity : nil, alignment: .top)
        .environment(\.roomTheme, t)
        .environment(\.colorScheme, t.colorScheme)
    }
}
#endif
