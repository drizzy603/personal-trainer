#if os(iOS)
import Foundation
import UIKit
import WebKit
import os.log
import FPCore

/// The shell's side of contract v1 (plan task C5; decision.md sections 6 and 7): the page's TrovoShell messages in, the
/// native screens up and down, intents out.
///
/// - **One page at a time.** Everything is bound to the web view instance by weak reference (`install` from
///   `capacitorDidLoad`): its LinkState (FPCore: the hello deadline, negotiation, the breaker), its PageLink (intents)
///   and its ScreenHost (presentation). A newer web view (a scene that connected again) takes the binding over and the
///   older one's screens go; nothing here keeps a web view alive.
/// - **Documents.** A document-start script posts `fpShell` at every main-frame document (the first load, a reload, a
///   WebContent restart): LinkState starts the document's 15 s hello deadline (foreground time only), and the document
///   before it is gone: its pending intents end unsent or unanswered (never resent), its open confirm closes as stale,
///   and a screen it had up stays up for the next document's hello.
/// - **hello** negotiates through LinkState with ScreenGate's screens for the hello's page build (the policy file, a
///   crash verdict for this shell and page, the native breaker); the answer also names the screens still up from the
///   document before (`up`), which the page takes over; the shell then resyncs them (`shell.covered`, `coach.snapshot`)
///   and never resends anything.
/// - **The breaker book** (FPCore BreakerBook: the native breaker per screen and page build, and the screens' crash
///   verdicts) lives in the link; every change goes through it (`editBook` for crash markers and the launch's clears)
///   and is written to `Application Support/FPShell/breakers.json` (a copy in UserDefaults) when the link says
///   `bookChanged`. The store keeps its own (FPHost StoreAttach, `FPStore/breakers.json`).
/// - **Crash markers.** ScreenHost keeps `presenting <screen>@<page> shell <shell>` on disk while a screen is up and
///   the app is active; the next launch finds a marker only after a death on screen, records the verdict (that screen
///   is off for that shell and page build: the page shows its web screen) and removes the file, so it acts once.
///   Build 61 adds the short sections (SectionMarker, contract 10.2), written whatever the app's state, except that from
///   build 64 a `stream` or `model <screen>` section entered while the app is not active writes none (S2): `section(_:_:)`
///   around the tab root's construction and its own sections (`tabs@<page> shell <n>`: a verdict gives the classic
///   root), and every model's decode and apply inside `model <screen>@<page> shell <n>` (a verdict turns that piece off
///   for the pair). The launch reads and removes them with the screen markers.
/// - **The device switches** the shell keeps itself (ShellSwitches, `FPShell/switches.json`: the tab bar's, contract
///   3.5) reach the gate as `deviceOff`; the native chat's stays the page's `kt_native_off`.
/// - **The tab root** (build 61, contract 1.3, 2.2, 3.3-3.7, 4.3, 8, 9): `install(..., launch:)` decides the root before
///   the page loads (a tab root iff SceneDelegate allows one and `tabs` passes its own checks, so the flag and the root
///   agree), and `adopt(root:)` binds the RootTabController SceneDelegate built: the link negotiates on the tab root's
///   rule, ScreenHost pushes the chat in the Coach tab's stack, and the root's hooks reach the page (`shell.covered`,
///   `tabs.select` for the owner's taps, deep links and strays but never for a page selection, `tabs.bar` for the
///   shell's own bar changes, the `tabs` section, strays counted). `selectTab` and `sheets` drive the root;
///   `tabs.select` and `tabs.bar` are state, never replayed: after a failed one the current state goes once the link is
///   idle, with a new seq or rev. Warm deep links go through `deepLink(_:)`, which selects first under a live tab root
///   and hands the URL to `_trovoOpen` as an argument, never inside a script's source. Nothing here holds the root, its
///   slots, the web controller or the web view strongly: a scene's teardown frees them.
/// - **Hello under the tab root** (H8, contract 3.2): the reply carries `tabs {selected, seq, bar}` iff `tabs` is
///   negotiated; a page build that leaves `tabs` out (or names `tabs` without `coachHome`) declines it, and so does a
///   version refusal. The Coach tab's modes are the scene's (contract 1.4, I13): WEB at once when a reply leaves
///   `coachHome` out, WAITING only before the scene's first declaration with a 3 s net after each hello's answer, a NATIVE
///   tab named in `up` and taken over by the new document; `dismiss coachHome` (the declaration's WEB half) and
///   `coachHome` going off turn it WEB, the chat popped without animation and the page uncovered while Coach is selected.
/// - **The native Coach tab** (H10, contract 3.6, 3.7, 15.2): `present coachHome` under a live tab root puts ScreenHost's
///   home (N's hub or connect screen on its CoachHomeStore) at the Coach stack's root and turns the tab NATIVE, the root
///   covering the page while Coach is selected; every `coachHome` model decodes as a CoachHomeModel inside `model
///   coachHome@` (one that does not counts against `coachHome`), and a NATIVE tab's resync asks for `coachHome.snapshot`.
/// - **The fallback** (contract 10.3, D7, I14), once per scene, on the link's `fellBack`: the root's half, ScreenHost out
///   of the Coach tab's stack, `screens.off` for the pieces the tab root's rule had negotiated (`tabs` too unless the page
///   itself asked with `dismiss tabs`), `shell.covered {on:false}` when the Coach tab covered the page, `selectTab` and
///   `sheets` refused `off`, every later hello classic, and a document-start script deleting the flag's `tabs`. Its
///   triggers: a hello without `tabs` (`page`, `refused`, `policy`), `dismiss tabs` (`page`), no hello (`no-hello`), a
///   `tabs` trip (`failures`), the policy file (`policy`), the owner's `setSwitch` (`switch`).
/// - **The composer's words** (contract 4.2, D21): every `screens.off {screen:'coach'}` carries the native composer's
///   unsent words, which go from the native composer only once the page answers `took: true`.
///
/// - **Settings > About** asks `status` (FPCore ScreenStatus: every screen of this binary, on or off and why, whether the
///   owner can try it again; the root, the fallback, the shell's switches and the policy file's last check), `status
///   {refresh: true}` (a forced policy fetch first, at most once a minute), `setSwitch` (the tab bar's switch) and `reset`
///   ("Try the native chat again": the screen's crash verdicts, breaker record and decline go through the link's book,
///   for the next document). The counters the owner cannot see in os_log are kept across
///   launches (FPCore ShellCounters, UserDefaults `fp.shell.counters`): the web view leaving its window while the app is
///   active, and in any app state (ShellWebView), the page going hidden under a native screen while the app is in use
///   (the page's `visibility`), breaker trips and crash markers.
///
/// FPHost's policy fetch and the store's bootDone reach this through `environment` (the App target sets it: FPUI does
/// not import FPHost).
@MainActor
public final class ShellBridge: NSObject {
    public static let shared = ShellBridge()

    static let log = Logger(subsystem: "app.kt.trainer", category: "shell")
    static let pageLog = Logger(subsystem: "app.kt.trainer", category: "page")
    nonisolated static let handlerName = "fpShell"
    nonisolated static let bookFileName = "breakers.json"
    nonisolated static let bookKey = "fp.shell.breakers"
    nonisolated static let countersKey = "fp.shell.counters"

    /// What the App target supplies.
    public struct Environment {
        /// The policy file's switches in force (FPHost FPPolicy).
        public var policy: () -> Policy = { .defaults }
        /// The policy file's state, for the status's last check (`policy {at, result}`, contract 10.5): FPHost FPPolicy's
        /// `state`; nil when the host keeps none.
        public var policyState: () -> PolicyState? = { nil }
        /// A forced fetch of the policy file now, for `status {refresh: true}` (About's "Check the switches now", contract
        /// 3.10, D43): FPHost `FPPolicy.shared.fetchIfDue(force: true, done:)`, in every configuration (H9). `done` once
        /// the fetch has ended, after what it changed has reached `policyChanged` (FPPolicy posts `changed` first).
        public var fetchPolicy: (_ done: @escaping () -> Void) -> Void = { done in done() }
        /// The page's bootDone, for the store breaker (FPHost StoreAttach).
        public var bootDone: (_ page: String, _ webView: WKWebView?) -> Void = { _, _ in }
        /// The room of a TabsModel the tab root has drawn (FPHost StoreAttach keeps it for a later start's first frame).
        public var roomShown: (_ room: String) -> Void = { _ in }
        /// The native stream transport (build 63, typing replies): the default sends nothing, so the flag offers no
        /// `features` and every coachFetch is refused `off` (fail closed); the App installs `URLStreamTransport`.
        public var coachTransport: CoachTransport = NoTransport()
        public init() {}
    }

    /// Why a page message was rejected. The plugin rejects with `String(describing:)`, so the page reads the text; every
    /// refusal new in 61 is worded `<code>: <words>` and the page reads the code before the first `:` (contract 3.1, D31).
    /// Build 60's four keep their words.
    public enum Refusal: Error, CustomStringConvertible {
        case notThisPage
        case badMessage(String)
        case notLive(String)
        case noModel(String)
        /// `selectTab` or `sheets` with no live tab root (classic or fallen back).
        case off
        /// `selectTab` with an id outside the four.
        case badTab(String)
        /// `setSwitch` for a piece this binary keeps no switch for (any but `tabs`).
        case noSwitch(String)
        /// `present tabs` (never presented), or `present coachHome` or a native tab without a live tab root.
        case notPresentable(String)
        /// `present coach` under a live tab root while the Coach tab is not NATIVE.
        case notNative
        /// `present` of a native tab over the page (build 65) when it is not on for this document, or before its first
        /// model: `notLive` and `noModel` with a code the page can read.
        case tabOff(String)
        case tabNoModel(String)

        /// The code the page reads (nil for build 60's refusals, which carry none).
        public var code: String? {
            switch self {
            case .notThisPage, .badMessage, .notLive, .noModel: return nil
            case .off, .tabOff: return "off"
            case .tabNoModel: return "no-model"
            case .badTab: return "bad-tab"
            case .noSwitch: return "no-switch"
            case .notPresentable: return "not-presentable"
            case .notNative: return "not-native"
            }
        }

        public var description: String {
            switch self {
            case .notThisPage: return "not the page the shell is bound to"
            case .badMessage(let why): return "bad message: " + why
            case .notLive(let s): return "the \(s) screen is not on for this document"
            case .noModel(let s): return "no \(s) model to open on"
            case .off: return "off: no live tab root"
            case .badTab(let t): return "bad-tab: \(t) is not one of " + ShellTabs.ids.joined(separator: ", ")
            case .noSwitch(let s): return "no-switch: this binary keeps no switch for \(s)"
            case .notPresentable(let s):
                return s == "tabs" || ShellTabs.pages.contains(s) ? "not-presentable: \(s) is never presented" : "not-presentable: \(s) needs a live tab root"
            case .notNative: return "not-native: the Coach tab is not native"
            case .tabOff(let s): return "off: \(s) is not on for this document"
            case .tabNoModel(let s): return "no-model: no \(s) model to open on"
            }
        }
    }

    public var environment = Environment()
    public let shell: ShellContract
    /// `Application Support/FPShell`: the breaker book and the screens' crash markers.
    public let folder: URL
    let defaults: UserDefaults

    /// The binding to one web view.
    final class Binding {
        weak var webView: WKWebView?
        let pageBuild: String?
        var link: LinkState
        let pageLink: PageLink
        let screens: ScreenHost
        /// The native tabs over the page by their ids (build 65; `tabHosts`), whatever the root: only a live tab root ever
        /// shows one. What a tab is now is asked where it is kept: its mode the root's row, whether it is on for this
        /// document the link's.
        let tabs: [String: any NativeTabHost]
        let handler: DocumentHandler
        var helloTimer: DispatchWorkItem?
        var documents = 0
        var bootDones = 0
        /// SceneDelegate's launch values (nil: a controller made any other way, which never builds a tab root).
        let launch: ShellLaunch?
        /// `install`'s decision (contract 2.2): this scene's root is a tab root, and the flag carries `tabs`. Kept for the
        /// scene; a fallback leaves it as it was (the link's `tabsRoot` says whether the root is still live).
        let tabsRootDecided: Bool
        /// The adopted RootTabController (iOS 26+; `RootTabController` cannot be a stored property's type here), weakly:
        /// the window holds it, and a scene's teardown must free it with the web view (H7, maps/lessons.md:29).
        weak var tabRoot: UIViewController?
        /// A `tabs.select` or `tabs.bar` failed (contract 4.3, D12): the current selection or bar goes once the link is
        /// idle, never the failed one again. Per document: a document start clears both (hello's reply carries both).
        var restateSelect = false
        var restateBar = false
        /// Restates of each sent since the page last answered one of that kind: at most `ShellBridge.restateLimit` go in
        /// a row. Per document, as the flags.
        var selectRestates = 0
        var barRestates = 0
        /// The scene's fallback (contract 10.3, 10.5), at most once: why and when, for the status.
        var fellBack: FellBack?
        /// A WAITING Coach tab's net (contract 1.4, D17): it turns WEB 3 s after a hello's answer that negotiated
        /// `coachHome` unless the page declared it (a `present` or `dismiss` of `coachHome`) first.
        var coachNet: DispatchWorkItem?
        /// Build 63: whether the scene's next documents find `features: ['stream']` in the flag (install's decision, then
        /// each document-start script `flagFeaturesScript` added since: a policy file turning `screens.stream` off drops
        /// it, a reset or the policy turning it back on puts it back).
        var flagStreams = false
        /// Build 63: the coachFetch attempts open now, by key (the document's boot and the attempt's id). A document
        /// that goes, a new page asked of the web view (F1), a new document's start and the binding's end cancel theirs
        /// and answer nothing more (D7), each stored call released.
        var attempts: [String: StreamCall] = [:]
        /// Build 63: the coachLive pushes dropped unread or unapplied (said in the log at the first and every 200th: a
        /// page can send twenty a second).
        var liveDrops = 0
        /// The Log as the scene's first tab while it may still turn native: the page draws only a stand-in there, and the web view stays
        /// clear over the room's ground until its `present`, its `dismiss` or a hello without it (build 67).
        var standIn: String?
        /// While a visit ends because its page is being replaced: that page is told nothing.
        var replacing = false

        init(webView: WKWebView, pageBuild: String?, link: LinkState, pageLink: PageLink, screens: ScreenHost, tabs: [String: any NativeTabHost],
             handler: DocumentHandler,
             launch: ShellLaunch?, tabsRoot: Bool) {
            self.webView = webView
            self.pageBuild = pageBuild
            self.link = link
            self.pageLink = pageLink
            self.screens = screens
            self.tabs = tabs
            self.handler = handler
            self.launch = launch
            tabsRootDecided = tabsRoot
        }
    }

    private(set) var binding: Binding?
    private var launched = false
    /// The book while no link holds it (between launches, before the first install).
    private var storedBook = BreakerBook()
    /// Markers the last launch left, read at launch and recorded through the first link.
    private var foundMarkers: [CrashMarker] = []
    /// Their lines, for Settings and the probe.
    public private(set) var markersFound: [String] = []
    /// This launch's short-section markers (contract 10.2), by file name, each opened at its kind's first section.
    private var sections: [String: SectionMarker] = [:]
    /// The kinds whose marker file could not be written this launch (said once in the log).
    private var sectionsUnwritten: Set<String> = []
    /// The shell's own device switches (`FPShell/switches.json`, contract 3.5), read at their first use: the launch's
    /// first gate.
    private(set) lazy var switches = ShellSwitches(folder: folder, defaults: defaults)
    /// Settings > About's counters: the totals kept across launches, and this launch's.
    public private(set) var counters = ShellCounters()
    public private(set) var launchCounts = LaunchCounts()
    /// Since when the app has been active without a break (nil while it is not): a page hidden before that moment was the
    /// app leaving the screen, not a native screen hiding the page.
    var activeSince: Date?
    /// Whether the app is in use now (tests set their own).
    var appActive: () -> Bool = { UIApplication.shared.applicationState == .active }
    /// The hosts of a binding's native tabs, one for every row of the tab root's table, and of the layer over them, the
    /// workout, which is a tab to this bridge by its name: the one place that makes them (tests add their own).
    var tabHosts: (_ shellBuild: String, _ pageBuild: String?, _ folder: URL, _ isActive: @escaping () -> Bool) -> [String: any NativeTabHost] = {
        ["log": LogHost(shellBuild: $0, pageBuild: $1, folder: $2, isActive: $3),
         "progress": ProgressHost(shellBuild: $0, pageBuild: $1, folder: $2, isActive: $3),
         "settings": SettingsHost(shellBuild: $0, pageBuild: $1, folder: $2, isActive: $3),
         "workout": WorkoutHost(shellBuild: $0, pageBuild: $1, folder: $2, isActive: $3)]
    }
    /// The system's major version, for the gate's iOS 26 floor of `tabs` (contract 2.2, D39; tests set their own).
    var osMajor: () -> Int = { ProcessInfo.processInfo.operatingSystemVersion.majorVersion }
    /// Every link's hello deadline and failure limit (contract 2.3, 4.4; tests shorten the deadline).
    let linkConfig: LinkState.Config
    /// How long a WAITING Coach tab waits for the page's declaration after a hello's answer (contract 1.4: 3 s).
    nonisolated static let coachNetSeconds: TimeInterval = 3
    var coachNetSeconds = ShellBridge.coachNetSeconds
    /// `status {refresh: true}` forces a policy fetch at most once in `refreshEvery` (a refresh inside it reads the status
    /// as it stands) and answers once the fetch has ended or after `refreshWait`, whichever comes first (contract 3.10).
    nonisolated static let refreshEvery: TimeInterval = 60
    nonisolated static let refreshWait: TimeInterval = 10
    var refreshEvery = ShellBridge.refreshEvery
    var refreshWait = ShellBridge.refreshWait
    /// When `status {refresh}` last forced a fetch.
    private var lastRefresh: Date?
    #if DEBUG
    var debug = ShellDebug()
    /// The launch arguments the launch reads (tests set their own).
    var launchArguments: () -> [String] = { ProcessInfo.processInfo.arguments }
    /// Debug builds: what the App target lets the scenario runner do that FPUI cannot reach itself (ShellProbe's `hook`
    /// step, and its steps of the same names; contract 15.3), by name, each given the step and answering the fields of
    /// its probe event (never a typed text, a comment or a secret): "policy" writes a local policy file and fetches it
    /// (FPHost FPPolicy); "openURL" opens a URL through the App delegate's `application(_:open:options:)`, a real open's
    /// path (the URL parked, then `.trovoDeepLink`); "openURLOnActive" arms the same for when the scene next enters the
    /// foreground, as a widget tap delivers it; "share" writes the App Group's share as the share extension does (build
    /// 62's `pendingShare.json` then `pendingShare.jpg`, or build 61's jpg and `pendingShareComment`), opening nothing;
    /// "sceneCycle" replays the scene's connection (the closure `StoreProbe.sceneReplay` runs).
    public static var debugHooks: [String: ([String: Any]) -> [String: Any]] = [:]

    /// Debug builds: an event in the shell probe's log, while one runs (a hook of the App's that acts after its step,
    /// `openURLOnActive`'s open).
    public static func probeEvent(_ ev: String, _ fields: [String: Any] = [:]) {
        ShellProbe.shared?.event(ev, fields)
    }
    #endif

    /// `binary`: the pieces this binary has (tests that model build 60 pass `["coach"]`); `linkConfig`: every link's
    /// (tests pass a short hello deadline).
    init(defaults: UserDefaults = .standard, folder: URL? = nil, shellBuild: String? = nil, binary: [String] = ShellContract.binaryScreens,
         linkConfig: LinkState.Config = LinkState.Config()) {
        self.defaults = defaults
        self.linkConfig = linkConfig
        let build = shellBuild ?? (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "0"
        shell = ShellContract(shell: build, screens: binary)
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.folder = folder ?? support.appendingPathComponent("FPShell", isDirectory: true)
        super.init()
    }

    // MARK: Launch

    /// Once per process, before the first web view binds and before this launch's first short section: the Debug
    /// options, the book, the markers the last launch left (the screens', then the short sections' left at `1`).
    private func launch() {
        guard !launched else { return }
        launched = true
        #if DEBUG
        debug = ShellDebug(arguments: launchArguments())
        #endif
        storedBook = Self.loadBook(folder: folder, defaults: defaults)
        counters = ShellCounters.decoded(defaults.data(forKey: Self.countersKey))
        if counters.since == nil {
            counters.since = Date()
            saveCounters()
        }
        let markers = ScreenMarkers(folder: folder)
        for (url, marker) in markers.found(defaultShell: shell.shell) {
            try? FileManager.default.removeItem(at: url)   // a marker acts once
            guard let marker else { continue }
            markersFound.append(marker.line)
            #if DEBUG
            if debug.ignoreMarker {
                Self.log.error("shell: crash marker found (\(marker.line, privacy: .public)), ignored (-fpIgnoreMarker)")
                continue
            }
            #endif
            Self.log.error("shell: crash marker found (\(marker.line, privacy: .public)): that screen is off for this shell and page build")
            foundMarkers.append(marker)
        }
        // the short sections (contract 10.2): a file left at 1 is a death inside one; one at 0 says nothing and is
        // rewritten by this launch's first section of its kind
        for (url, marker) in SectionMarker.stale(folder: folder) {
            try? FileManager.default.removeItem(at: url)   // a marker acts once
            markersFound.append(marker.line)
            #if DEBUG
            if debug.ignoreMarker {
                Self.log.error("shell: crash marker found (\(marker.line, privacy: .public)), ignored (-fpIgnoreMarker)")
                continue
            }
            #endif
            let what = marker.piece == .tabs ? "the classic root" : "\(marker.piece.name) off"
            Self.log.error("shell: crash marker found (\(marker.line, privacy: .public)): \(what, privacy: .public) for this shell and page build")
            foundMarkers.append(marker)
        }
        launchCounts.markersFound = markersFound
        activeSince = appActive() ? Date() : nil
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(didEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(willEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(didBecomeActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(willResignActive), name: UIApplication.willResignActiveNotification, object: nil)
        #if DEBUG
        ShellProbe.startIfAsked(bridge: self, arguments: launchArguments())
        ShellProbe.shared?.event("launch", ["shell": shell.shell, "markersFound": markersFound, "ignored": debug.ignoreMarker,
                                            "book": Self.bookJSON(storedBook)])
        #endif
    }

    // MARK: Install and rebind

    /// Binds to a new web view (`capacitorDidLoad`) and returns the screens its first document may present (ScreenGate
    /// for the page build being served), for the flag the App injects at document start. Call before the page loads.
    /// No launch values: a classic root (build 60's call, kept until the App passes them, H9).
    @discardableResult
    public func install(webView: WKWebView, presenter: UIViewController, pageBuild: String?) -> [String] {
        install(webView: webView, presenter: presenter, pageBuild: pageBuild, launch: nil).screens
    }

    /// Binds to a new web view (`capacitorDidLoad`, inside SceneDelegate's `loadViewIfNeeded`) and decides the scene's
    /// root (contract 2.2): a tab root iff `scene` allows one and `tabs` passes its own checks for the page build being
    /// served (the OS, the shell's switch, the policy, a crash verdict, the breaker, a decline), so the flag and the root
    /// always agree. `screens` is the gate under that root, for the flag; the App adds `tabs` to the flag iff `tabsRoot`,
    /// and SceneDelegate then builds that root and hands a tab root to `adopt(root:)`. Call before the page loads.
    @discardableResult
    public func install(webView: WKWebView, presenter: UIViewController, pageBuild: String?, launch scene: ShellLaunch?) -> ShellInstall {
        launch()
        if let b = binding, b.webView === webView {
            return ShellInstall(screens: gate(page: pageBuild, book: b.link.book, tabsRoot: b.tabsRootDecided).on, tabsRoot: b.tabsRootDecided,
                                features: b.flagStreams ? [StreamFeature.name] : [])
        }
        if let old = binding { detach(old, why: "a newer web view") }
        var link = LinkState(shell: shell, config: linkConfig, book: storedBook, foreground: UIApplication.shared.applicationState != .background)
        let now = Date()
        var fx: [LinkEffect] = []
        if !foundMarkers.isEmpty {
            let markers = foundMarkers
            foundMarkers = []
            fx += link.editBook { $0.recordStaleMarkers(markers, at: now) }
            for _ in markers { counters.markers.add(at: now) }
            launchCounts.markers += markers.count
            saveCounters()
        }
        #if DEBUG
        if debug.clearVerdicts { fx += link.editBook { book in for s in self.shell.screens { book.clearDisabled(piece: s) } } }
        if debug.clearBreaker { fx += link.editBook { $0.screens = [:] } }
        #endif
        let pageLink = PageLink(webView: webView)
        // the live chat's store (plan task C7), its composer kept in these defaults (fpDraft.coach) and a picked photo in the
        // shell's folder (draft-photo, build 62): the next binding (a scene's reconnect, a relaunch) opens on both
        let screens = ScreenHost(presenter: presenter, webView: webView, shellBuild: shell.shell, pageBuild: pageBuild, markerFolder: folder,
                                 coach: CoachStore(draft: CoachComposerDraft(defaults: defaults, folder: folder)))
        let tabs = tabHosts(shell.shell, pageBuild, folder) { [weak self] in self?.appActive() ?? false }
        let handler = DocumentHandler(self)
        let ucc = webView.configuration.userContentController
        ucc.removeScriptMessageHandler(forName: Self.handlerName)
        ucc.add(handler, name: Self.handlerName)
        ucc.addUserScript(WKUserScript(source: Self.documentStartScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        // build 66: the page's own line to the shell (PageLine); the App adds `lineScript` once TrovoShell is registered
        let line = PageLine { [weak self] method, options, from, done in
            guard let self else { return done(.failure(Refusal.notThisPage)) }
            if method == "hello" { Self.log.notice("shell: hello came by the page's own line") }
            self.pageMessage(method, options: options, webView: from, done: done)
        }
        ucc.removeScriptMessageHandler(forName: PageLine.name, contentWorld: .page)
        ucc.addScriptMessageHandler(line, contentWorld: .page, name: PageLine.name)
        #if DEBUG
        for s in ShellProbe.shared?.documentStartScripts ?? [] {
            ucc.addUserScript(WKUserScript(source: s, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        relayScreensToProbe(screens, webView: webView)
        #endif
        // the root (contract 2.2): the tab root iff the scene allows one and the bar's own checks pass for this page build,
        // read after this launch's markers reached the book (a `tabs@` verdict gives the classic root)
        let own = ownChecks(page: pageBuild, book: link.book)
        let tabsRoot = scene?.tabRootAllowed == true && own.on.contains("tabs")
        let b = Binding(webView: webView, pageBuild: pageBuild, link: link, pageLink: pageLink, screens: screens, tabs: tabs, handler: handler,
                        launch: scene, tabsRoot: tabsRoot)
        binding = b
        wire(b)
        // build 63 (F1): a new page asked of the web view ends the document's coachFetch attempts at that moment
        (webView as? ShellWebView)?.willLoad = { [weak self, weak b] form in
            guard let self, let b, self.binding === b else { return }
            self.newLoad(form, b)
        }
        apply(fx, b)
        if fx.contains(.bookChanged) == false { saveBook(b.link.book) }
        let on = gate(page: pageBuild, book: b.link.book, tabsRoot: tabsRoot)
        // typing replies (build 63, DESIGN section 2): the flag offers `features: ['stream']` on iOS 18 and later (F-G)
        // when the transport is installed, the policy's `screens.stream` is not off and no stream verdict stands for the pair
        let streamOff = self.streamOff(page: pageBuild, book: b.link.book)
        b.flagStreams = streamOff == nil
        let root = tabsRoot ? "tab root (first \(scene?.first ?? "log"))"
            : "classic root" + (scene?.tabRootAllowed == true ? " (tabs: \(own.off["tabs"].map(Self.describe) ?? "off"))" : "")
        Self.log.info("shell: bound to the web view (page \(pageBuild ?? "?", privacy: .public), shell \(self.shell.shell, privacy: .public)), \(root, privacy: .public); screens on: \(on.on.joined(separator: ","), privacy: .public)\(on.off.isEmpty ? "" : "; off: " + on.off.keys.sorted().map { "\($0) (\(Self.describe(on.off[$0]!)))" }.joined(separator: ", "), privacy: .public); typing replies \(self.describeStream(streamOff), privacy: .public)")
        #if DEBUG
        ShellProbe.shared?.installed(webView: webView)
        #endif
        // the tab a launch begins on; one that begins on another (a share, a tool's route) finds it as builds 65 and 66 left it
        if tabsRoot, scene?.first == "log", tabs["log"] != nil, on.on.contains("log") { b.standIn = "log" }
        return ShellInstall(screens: on.on, tabsRoot: tabsRoot, features: b.flagStreams ? [StreamFeature.name] : [])
    }

    /// Binds the tab root SceneDelegate built for this scene's web view (H9, inside the `tabs` section, before the page's
    /// first hello): the link negotiates on the tab root's rule (`adoptTabRoot`), the chat goes in the Coach tab's stack
    /// (ScreenHost's stack mode, its state read from the root through weak captures), and the root's hooks reach the page.
    /// Only for the web view `install` bound with a tab-root decision: a classic decision's flag has no `tabs`, so the page
    /// runs classic and a native bar over it would make two bars. Nothing here keeps the root alive.
    @available(iOS 26.0, *)
    public func adopt(root: RootTabController) {
        guard let b = binding, let wv = b.webView, root.webView === wv else {
            Self.log.fault("shell: a tab root for a web view the shell is not bound to: not adopted")
            return
        }
        guard b.tabsRootDecided else {
            Self.log.fault("shell: a tab root for a web view whose root was decided classic (its flag has no tabs): not adopted")
            return
        }
        guard b.tabRoot == nil else {
            if b.tabRoot !== root { Self.log.fault("shell: a second tab root for one web view: not adopted") }
            return
        }
        b.link.adoptTabRoot()
        guard b.link.tabsRoot else {
            Self.log.fault("shell: the tab root came after the page linked (or after a fallback): not adopted")
            return
        }
        b.tabRoot = root
        // the home's ground takes the first frame's room (contract 6.1): the root's look before any TabsModel, read here,
        // inside SceneDelegate's build, before the page can link
        let first = root.look
        b.screens.attachStack(root.coachSlot.nav, state: StackState(
            selected: { [weak root] in root?.selected == "coach" },
            native: { [weak root] in root?.coachMode == .native },
            held: { [weak root] in root?.held ?? false },
            releaseHold: { [weak root] in root?.releaseHold() },
            setHome: { [weak root] home in root?.setHome(home) },
            setWeb: { [weak root] in root?.setCoachMode(.web) },
            setResume: { [weak root] on in root?.coachResume = on },
            room: first.room, paper: first.paper))
        root.homeRoute = { [weak screens = b.screens] in screens?.homeRoute ?? "home" }
        root.hooks = rootHooks(b, root)
        if b.standIn == root.selected { root.awaitNative() }
        // the shell's toasts and questions ask where they stand (CoachOverlays, SettingsOverlays)
        b.screens.overNativeTab = { [weak root] in root?.rules.nativeUp != nil }
        b.screens.barHeight = { [weak root, weak b] in
            guard let root else { return 0 }
            let tab = root.visit ? nil : root.rules.front.flatMap { b?.tabs[$0] }
            return max(root.barTaken + (tab?.over ?? 0), tab?.sheet ?? 0)
        }
        for store in [b.log?.store, b.progress?.store] { store?.hooks.floated = { [weak b] in b?.screens.barMoved() } }
        b.settings?.store.hooks.floated = { [weak b] in b?.screens.barMoved() }
        b.workout?.store.hooks.floated = { [weak b] in b?.screens.barMoved() }
        // a question stays the tab's it was asked over, whatever tab comes under it; its list is read again before
        // VoiceOver is told where to go on it
        var asked: String?
        func stand(_ id: String, down on: Bool, _ root: RootTabController?, _ b: Binding?) {
            root?.quiet(on, for: id)
            b?.tabs[id]?.question(on)
        }
        b.screens.tabStandsDown = { [weak root, weak b] on in
            let now = on ? root?.rules.front : nil
            if let was = asked, was != now { stand(was, down: false, root, b) }
            asked = now
            if let now { stand(now, down: true, root, b) }
        }
        b.screens.tabReturnsFocus = { [weak b] in asked.flatMap { b?.tabs[$0]?.returnsFocus } ?? false }
        #if DEBUG
        relayToProbe(root)
        #endif
        Self.log.info("shell: the tab root is adopted (\(root.selected, privacy: .public) selected, Coach \(root.coachMode.rawValue, privacy: .public), room \(root.firstRoom, privacy: .public))")
    }

    #if DEBUG
    /// The probe's view of the tab root (contract 15.3; 11-shell.md H11), while a probe runs (the tests set their own): a
    /// `funnel` event per funnel run, the root's Debug `onFunnelRun` (the runs it made before this adoption, the first
    /// frame's among them, logged here once, marked `atAdopt`), and a `screenChanged` event per VoiceOver screen change it
    /// posts (8.1 step 7, the root's Debug `onScreenChanged`): `seq` the funnel run whose post it is (null for the Coach
    /// tab's mode and the fallback, which no run made), `why`, and the root's own `rootSeq`, selection and Coach mode then.
    @available(iOS 26.0, *)
    private func relayToProbe(_ root: RootTabController) {
        guard let probe = ShellProbe.shared else { return }
        for run in root.funnelRuns { probe.event("funnel", run.json.merging(["atAdopt": true]) { a, _ in a }) }
        root.onFunnelRun = { run in ShellProbe.shared?.event("funnel", run.json) }
        root.onScreenChanged = { [weak root] argument, run, why in
            var o = Self.probeScreenChange(argument, web: root?.webView, root: root)
            o["by"] = "root"
            o["seq"] = run ?? NSNull()
            o["why"] = why
            ShellProbe.shared?.event("screenChanged", o)
        }
    }

    /// What a `screenChanged` event says of a post: its target (`web`, `native`, `none`) and the tab root's state then.
    @available(iOS 26.0, *)
    private static func probeScreenChange(_ argument: Any?, web: WKWebView?, root: RootTabController?) -> [String: Any] {
        var target = "native"
        if argument == nil { target = "none" } else if let w = web, (argument as AnyObject?) === w { target = "web" }
        return ["target": target, "selected": root?.selected ?? NSNull(), "rootSeq": root?.seq ?? NSNull(),
                "coachMode": root?.coachMode.rawValue ?? NSNull()]
    }

    /// ScreenHost's own VoiceOver screen changes (a native screen up or down, the stack's new top after a push or pop, the
    /// chat that ended a hold), while a probe runs: `screenChanged` events `by: "screens"`, with no run of the funnel.
    private func relayScreensToProbe(_ screens: ScreenHost, webView: WKWebView) {
        guard ShellProbe.shared != nil else { return }
        let post = screens.postScreenChanged
        screens.postScreenChanged = { [weak self, weak webView] argument in
            post(argument)
            var o: [String: Any] = ["target": argument == nil ? "none" : "native"]
            if #available(iOS 26.0, *) {
                o = Self.probeScreenChange(argument, web: webView, root: self?.binding?.tabRoot as? RootTabController)
            }
            o["by"] = "screens"
            o["seq"] = NSNull()
            o["why"] = "screens"
            ShellProbe.shared?.event("screenChanged", o)
        }
    }
    #endif

    /// The root's hooks (contract 8.1, 8.4, 10.2): each captures the bridge, the binding and the root weakly, as `wire`'s do.
    @available(iOS 26.0, *)
    private func rootHooks(_ b: Binding, _ root: RootTabController) -> RootTabController.Hooks {
        var h = RootTabController.Hooks()
        h.covered = { [weak self, weak b] on in
            guard let self, let b else { return }
            guard !b.replacing else { return }
            self.send(.shellCovered(on: on), b)
        }
        h.selected = { [weak self, weak b, weak root] tab, seq, source, again in
            guard let self, let b else { return }
            switch source {
            case .tap, .deepLink, .stray:
                // the page draws the tab when it runs this intent: VoiceOver hears the move once it has (or once it failed),
                // and the web view a native tab had made clear gets its ground back
                self.sendSelect(tab: tab, seq: seq, again: again, b) { [weak b, weak root] in
                    root?.announceWeb(seq: seq)
                    if b?.standIn != tab { root?.webDrawn(seq: seq) }
                }
                if b.standIn == tab { root?.awaitNative() }
                // a second tap on a native tab; in a visit the page's sheet is the owner's, as on any web tab
                if again, let root, root.rules.nativeUp == tab, !root.visit { b.tabs[tab]?.retap() }
            case .page, .initial, .fallback:
                break   // no echo (contract 4.3, I3): the page asked, or nothing is linked yet
            }
        }
        h.stray = { [weak self] tab in self?.noteStray(tab) }
        h.barChanged = { [weak self, weak b] bar in
            guard let self, let b else { return }
            b.screens.barMoved()
            self.sendBar(bar, b)
        }
        h.section = { [weak self] entering in self?.section("tabs", entering: entering) }
        h.coachShown = { [weak b] _ in b?.screens.selectionChanged() }
        h.nativeShown = { [weak b] tab, on in
            b?.tabs[tab]?.shown(on)
            b?.screens.barMoved()   // another screen's own button may stand over the bar, or none
        }
        h.visitChanged = { [weak b] tab, on in
            b?.tabs[tab]?.visit(on)
            b?.screens.barMoved()   // the bar goes for the page's sheet, and is back after it
        }
        h.smallComes = { [weak self, weak b] comes in
            guard let self, let own = b?.workout else { return comes() }
            self.aside("tabs") { own.smallComes(comes) }
        }
        h.workoutPlaced = { [weak self, weak b] place in
            guard let self, let b else { return }
            b.workout?.placed()
            // last in the turn: the page has heard of the tab and of the bar by now
            self.send(.workoutAt(size: place.rawValue), b)
        }
        return h
    }

    /// The live tab root: adopted, and neither the link (a hello's decline, a trip, the policy) nor the root has fallen
    /// back. Nil under a classic root.
    @available(iOS 26.0, *)
    private func liveRoot(_ b: Binding) -> RootTabController? {
        guard b.link.tabsRoot, let root = b.tabRoot as? RootTabController, root.fellBack == nil else { return nil }
        return root
    }

    /// A scene went (`sceneDidDisconnect`): its web view lets go now, its screens with it.
    public func sceneDisconnected(webView: WKWebView?) {
        if let b = binding, webView == nil || b.webView === webView || b.webView == nil {
            detach(b, why: "scene disconnected")
        }
    }

    private func detach(_ b: Binding, why: String) {
        cancelAttempts(b, boot: nil, why: why)
        (b.webView as? ShellWebView)?.willLoad = nil
        b.helloTimer?.cancel()
        b.coachNet?.cancel()
        b.coachNet = nil
        b.pageLink.setBoot(nil)
        b.screens.tearDown()
        b.tabs.values.forEach { $0.tearDown() }
        // a root that outlives its binding (a newer web view's scene) tells this bridge nothing more
        if #available(iOS 26.0, *), let root = b.tabRoot as? RootTabController {
            root.hooks = RootTabController.Hooks()
            root.homeRoute = { "home" }
        }
        b.tabRoot = nil
        b.restateSelect = false
        b.restateBar = false
        b.selectRestates = 0
        b.barRestates = 0
        b.webView?.configuration.userContentController.removeScriptMessageHandler(forName: Self.handlerName)
        b.webView?.configuration.userContentController.removeScriptMessageHandler(forName: PageLine.name, contentWorld: .page)
        storedBook = b.link.book
        if binding === b { binding = nil }
        Self.log.info("shell: detached from a web view (\(why, privacy: .public))")
    }

    private func wire(_ b: Binding) {
        var hooks = ScreenHost.Hooks()
        hooks.send = { [weak self, weak b] intent in
            guard let self, let b else { return }
            self.screenIntent(intent, b, nil)
        }
        hooks.ask = { [weak self, weak b] intent, done in
            guard let self, let b else { return done(.notLinked) }
            self.screenIntent(intent, b, done)
        }
        hooks.willCover = { [weak self, weak b] in
            guard let self, let b else { return }
            self.send(.shellCovered(on: true), b)
        }
        hooks.didUncover = { [weak self, weak b] in
            guard let self, let b else { return }
            self.send(.shellCovered(on: false), b)
        }
        hooks.userDismissed = { [weak self, weak b] screen in
            guard let self, let b else { return }
            self.userDismissed(screen, b)
        }
        hooks.failed = { [weak self, weak b] screen, why in
            guard let self, let b else { return }
            Self.log.error("shell: \(screen, privacy: .public) could not go up (\(why, privacy: .public)): the page shows its own")
            self.apply(b.link.withdraw([screen]), b)
        }
        b.screens.hooks = hooks
        for host in b.tabs.values {
            host.connect(ask: { [weak self, weak b] intent, done in
                guard let self, let b else { return done(.notLinked) }
                self.screenIntent(intent, b, done)
            }, toast: { [weak b] t in b?.screens.toast(t) })
            host.connect(said: { [weak self, weak b] intent, done in
                guard let self, let b else { return done(.notLinked, nil) }
                b.pageLink.send(intent) { [weak self, weak b] outcome, said in
                    guard let self, let b else { return }
                    self.finished(intent, outcome, b)
                    done(outcome, said)
                }
            })
        }
        #if DEBUG
        b.pageLink.onRecord = { r in ShellProbe.shared?.intentRecord(r) }
        #endif
    }

    // MARK: Documents

    /// The page's TrovoShell calls on the shell's own line, never behind another plugin (build 66, PageLine): the App adds
    /// it at document start AFTER it registered the TrovoShell plugin, whose own script makes the methods this one points
    /// at the line. Without it everything goes the plugin's way, as in build 65.
    nonisolated public static let lineScript = PageLine.script

    /// Runs at every main-frame document start, before the page's own scripts.
    static let documentStartScript = "(function () { try { window.webkit.messageHandlers.\(handlerName).postMessage({ doc: 'start' }); } catch (e) {} })();"

    final class DocumentHandler: NSObject, WKScriptMessageHandler {
        weak var bridge: ShellBridge?
        init(_ bridge: ShellBridge) { self.bridge = bridge }

        func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
            MainActor.assumeIsolated { bridge?.documentStarted(message) }
        }
    }

    fileprivate func documentStarted(_ message: WKScriptMessage) {
        guard let b = binding, let wv = b.webView, message.webView === wv, message.frameInfo.isMainFrame else { return }
        // the document before is gone (D7): its coachFetch attempts end here, unanswered, whatever its hello said
        cancelAttempts(b, boot: nil, why: "a new document started")
        b.documents += 1
        let fx = b.link.documentStarted(pageBuild: b.pageBuild, at: Date())
        Self.log.info("shell: document #\(b.documents) started (page \(b.pageBuild ?? "?", privacy: .public))")
        apply(fx, b)
        // per document (contract 3.4, 4.3): the page's sheets state starts closed (the bar shows again on a web tab; the
        // page sends its baseline at _bootDone), and nothing failed is restated to the new document (hello carries both)
        b.restateSelect = false
        b.restateBar = false
        b.selectRestates = 0
        b.barRestates = 0
        if #available(iOS 26.0, *), let root = liveRoot(b) { root.resetSheets() }
        scheduleHelloDeadline(b)
        #if DEBUG
        ShellProbe.shared?.event("document", ["n": b.documents, "effects": fx.map(Self.describe)])
        #endif
    }

    private func scheduleHelloDeadline(_ b: Binding) {
        b.helloTimer?.cancel()
        b.helloTimer = nil
        guard let at = b.link.helloDeadline(from: Date()) else { return }
        let work = DispatchWorkItem { [weak self, weak b] in
            MainActor.assumeIsolated {
                guard let self, let b else { return }
                let fx = b.link.tick(at: Date())
                if !fx.isEmpty { Self.log.error("shell: no hello from the page within the deadline") }
                self.apply(fx, b)
            }
        }
        b.helloTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, at.timeIntervalSinceNow) + 0.05, execute: work)
    }

    @objc private func didEnterBackground() {
        guard let b = binding else { return }
        apply(b.link.setForeground(false, at: Date()), b)
        b.helloTimer?.cancel()
        b.tabs.values.forEach { $0.appLeft() }
    }

    @objc private func willEnterForeground() {
        guard let b = binding else { return }
        apply(b.link.setForeground(true, at: Date()), b)
        scheduleHelloDeadline(b)
    }

    @objc private func didBecomeActive() {
        activeSince = Date()
        binding?.tabs.values.forEach { $0.appActive(true) }
    }

    @objc private func willResignActive() {
        activeSince = nil
        binding?.tabs.values.forEach { $0.appActive(false) }
    }

    // MARK: Page to Swift (the TrovoShell plugin, on the main thread)

    /// Build 63: a callback method's call, coachFetch (DESIGN section 2), from the page in `webView`. Never rejected: each
    /// answer is a success, the last one `final`, and every failure before or during dispatch is a final `{t:'fail',
    /// reason:'refused', code}` (the page then sends that attempt down its own fetch and stops asking): `bad` for what does
    /// not read (or another method), `off` while streaming is off (the policy file's `screens.stream`, read at every call;
    /// a stream verdict; no transport), `stale` for another web view or a boot that is not the linked document's, `url`
    /// for a URL off the allowlist and, in a Debug launch with `-fpOffline`, `offline` for the API's own. The transport's
    /// answers reach the page only while the attempt is open in this binding and its document linked: never into
    /// another document (D7). An attempt the shell ends for a document that went or is being replaced is answered
    /// nothing: `answer(.failure(CancellationError()), true)` tells the plugin to release the stored call unanswered.
    public func pageCallback(_ method: String, options: [String: Any], webView: WKWebView?,
                             answer: @escaping (Result<[String: Any], Error>, Bool) -> Void) {
        var reply: (CoachFetchAnswer) -> Void = { a in answer(.success(a.foundation), a.isFinal) }
        let release: () -> Void = { answer(.failure(CancellationError()), true) }
        let request = CoachFetchRequest(json: (try? JSONValue(foundation: options)) ?? .object([:]))
        #if DEBUG
        // the probe hears the call once, at its final answer, with its safe fields only (never the headers or the body)
        let heard = Date()
        let answerAll = reply
        reply = { a in
            if a.isFinal { ShellProbe.shared?.pageMessage(method, .coachFetch(request), received: heard, reply: a.foundation) }
            answerAll(a)
        }
        #endif
        guard method == "coachFetch" else { return reply(.refused(.bad)) }
        guard let b = binding, let wv = b.webView, webView == nil || webView === wv else {
            Self.log.error("shell: coachFetch from a web view the shell is not bound to: refused stale")
            return reply(.refused(.stale, id: request.id))
        }
        let call: CoachFetchCall
        switch request.validated() {
        case .failure(let code):
            Self.log.error("shell: coachFetch \(request.id ?? "-", privacy: .public) does not read: refused \(code.rawValue, privacy: .public)")
            return reply(.refused(code, id: request.id))
        case .success(let c):
            call = c
        }
        if let off = streamOff(page: b.link.pageBuild ?? b.pageBuild, book: b.link.book) {
            Self.log.info("shell: coachFetch \(call.id, privacy: .public) refused off (typing replies \(self.describeStream(off), privacy: .public))")
            return reply(.refused(.off, id: call.id))
        }
        guard let linked = b.link.link?.boot, linked == call.boot else {
            Self.log.error("shell: coachFetch \(call.id, privacy: .public) from boot \(call.boot, privacy: .public), not the linked document's: refused stale")
            return reply(.refused(.stale, id: call.id))
        }
        var debugBuild = false, offline = false
        #if DEBUG
        debugBuild = true
        offline = debug.offline
        #endif
        if let code = CoachFetchCall.urlRefusal(call.url, debug: debugBuild, offline: offline) {
            Self.log.error("shell: coachFetch \(call.id, privacy: .public) to a URL the transport does not send to: refused \(code.rawValue, privacy: .public)")
            return reply(.refused(code, id: call.id))
        }
        let key = call.boot + "/" + call.id
        guard b.attempts[key] == nil else {
            Self.log.error("shell: coachFetch \(call.id, privacy: .public) is already in flight: refused bad")
            return reply(.refused(.bad, id: call.id))
        }
        let record = StreamCall(id: call.id, boot: call.boot, key: key, reply: reply, release: release)
        b.attempts[key] = record
        Self.log.info("shell: coachFetch \(call.id, privacy: .public) on boot \(call.boot, privacy: .public): streamed natively")
        environment.coachTransport.start(call, key: key, mark: { [weak self] body in
            guard let self else { return body() }
            self.section(StreamFeature.name) { body() }
        }, answer: { [weak self, weak b, weak record] a in
            // never into another document: only while this attempt is open in the binding that started it
            guard let self, let b, let record, self.binding === b, b.attempts[key] === record else { return }
            if a.isFinal { b.attempts[key] = nil }
            record.reply(a)
        })
    }

    /// The attempts of a document that went (D7: `boot`), or every one (a new page asked of the web view, a new document,
    /// the binding's end): their requests cancelled, nothing more answered (Capacitor drops a gone document's calls; an
    /// answer would only reach the next document, or a document being replaced, which could only start work it cannot
    /// finish), and their stored plugin calls released (N-R4: none outlives its attempt). How many went; nothing is said
    /// when none was open.
    @discardableResult
    private func cancelAttempts(_ b: Binding, boot: String?, why: String) -> Int {
        let gone = b.attempts.values.filter { boot == nil || $0.boot == boot }
        guard !gone.isEmpty else { return 0 }
        for r in gone {
            b.attempts[r.key] = nil
            environment.coachTransport.cancel(r.key)
            r.release()
        }
        Self.log.info("shell: \(gone.count) coachFetch attempt(s) cancelled, unanswered (\(why, privacy: .public))")
        return gone.count
    }

    /// Build 63 (F1; DESIGN section 8, round D, D7's fourth trigger): the web view was asked for a new main-frame load
    /// through its API (ShellWebView's `willLoad`, before WebKit starts it): Capacitor's `reload()` at a WebContent's
    /// death, the store's Put back, the launch's first load. The document on screen is being replaced, so every attempt
    /// in flight goes now, unanswered, its stored call released: the stream is not left running, billed, into a dead
    /// document until the next one starts. Nothing else of the link changes here: the document's end (`documentGone`),
    /// hello, the models and the root keep to their own moments (but a visit of a native tab, whose sheet is that
    /// document's, ends), and the next document's start finds nothing to cancel.
    /// Where it differs from `documentStarted`'s cancel: only the attempts go (no document count, no link event, no
    /// hello deadline), and it comes before WebKit starts the load, where that one comes at the next document's start.
    private func newLoad(_ form: String, _ b: Binding) {
        let n = cancelAttempts(b, boot: nil, why: "a new page was asked of the web view (\(form))")
        // the page's sheet over a native tab goes with its page: the list and the bar are the owner's at once, not
        // at the next document's start, which may be seconds away. Nothing is said to the page that is going
        if #available(iOS 26.0, *), let root = liveRoot(b), root.visit {
            b.replacing = true
            root.resetSheets()
            b.replacing = false
        }
        #if DEBUG
        ShellProbe.shared?.event("newLoad", ["form": form, "cancelled": n])
        #endif
    }

    /// A TrovoShell call from the page in `webView`; `done` resolves or rejects it.
    public func pageMessage(_ method: String, options: [String: Any], webView: WKWebView?,
                            done: @escaping (Result<[String: Any], Error>) -> Void) {
        guard let b = binding, let wv = b.webView, webView == nil || webView === wv else {
            done(.failure(Refusal.notThisPage))
            return
        }
        let message: PageMessage
        do {
            message = try PageMessage(method: method, options: try JSONValue(foundation: options))
        } catch {
            Self.log.error("shell: \(method, privacy: .public) did not decode: \(String(describing: error), privacy: .public)")
            done(.failure(Refusal.badMessage("\(method): \(error)")))
            return
        }
        let now = Date()
        #if DEBUG
        // the probe hears every message the shell handled, with the moment it came in (contract 15.3), at its answer: a
        // message answered later (`status {refresh}`, after the forced fetch) when that answer goes, and a refusal as
        // `pageRefused` whenever it comes, so `page` events are the messages the shell took
        var heard = false
        let answer = done
        let done: (Result<[String: Any], Error>) -> Void = { r in
            if !heard {
                heard = true
                var refused: Error?
                if case .failure(let e) = r { refused = e }
                ShellProbe.shared?.pageMessage(method, message, received: now, refused: refused, reply: try? r.get())
            }
            answer(r)
        }
        #endif
        switch message {
        case .hello(let h):
            let (reply, after) = hello(h, b, at: now)
            done(.success(reply))
            after()   // the resync goes after the answer: the page takes its screens over first
        case .bootDone(let page):
            b.bootDones += 1
            done(.success([:]))
            environment.bootDone(page, wv)
            #if DEBUG
            ShellProbe.shared?.bootDone(page: page)
            #endif
        case .present(let s):
            // contract 3.1, 3.6, in this order: the bar is never presented, nor what stands in a tab's own stack (the native
            // programme); the native Coach tab needs a live tab root;
            // then build 60's checks (a piece not live, the model first), with the chat pushed only onto a NATIVE Coach tab
            if s == "tabs" || ShellTabs.pages.contains(s) || ((s == "coachHome" || b.tabs[s] != nil) && !hasLiveRoot(b)) {
                let refusal = Refusal.notPresentable(s)
                Self.log.error("shell: present \(s, privacy: .public) refused: \(String(describing: refusal), privacy: .public)")
                done(.failure(refusal))
                return
            }
            guard b.link.isLive(s) else {
                Self.log.error("shell: present \(s, privacy: .public) refused: not on for this document")
                done(.failure(b.tabs[s] != nil ? Refusal.tabOff(s) : Refusal.notLive(s)))
                return
            }
            if let tab = b.tabs[s] {
                // WEB until here: no waiting state and no net. The root covers the page itself if the tab is selected
                if b.standIn == s { b.standIn = nil }
                guard #available(iOS 26.0, *), let root = liveRoot(b), tab.present(in: root) else {
                    Self.log.error("shell: present \(s, privacy: .public) refused: no model")
                    done(.failure(Refusal.tabNoModel(s)))
                    if selected(b) == s { pageDrew(b) }   // it draws its own tab at the refusal
                    return
                }
                Self.log.info("shell: the \(s.capitalized, privacy: .public) tab is native")
                done(.success([:]))
                return
            }
            if s == "coach", let mode = liveCoachMode(b), mode != "native" {
                // WAITING and WEB have no visible stack to push onto (contract 3.6, H-G9): the page draws its own chat
                Self.log.error("shell: present coach refused: the Coach tab is \(mode, privacy: .public)")
                done(.failure(Refusal.notNative))
                return
            }
            guard b.screens.present(s) else {
                Self.log.error("shell: present \(s, privacy: .public) refused: no model")
                done(.failure(Refusal.noModel(s)))
                return
            }
            if s == "coachHome" {
                // the declaration's NATIVE half (contract 1.4, 3.6, D17): the home is the Coach stack's root and the tab
                // NATIVE, and a WAITING tab's net goes. The root covered the page itself if Coach is selected (contract 8.4,
                // RootTabController.setHome), so no covered goes from here.
                b.coachNet?.cancel()
                b.coachNet = nil
                Self.log.info("shell: the Coach tab is native (present coachHome)")
            }
            done(.success([:]))
        case .dismiss(let s):
            switch s {
            case "tabs":
                // this document left tabs mode (contract 2.3, 3.6, D32, I14): under a live tab root the scene falls back
                // (`page`), the page build declines `tabs`, and the page hears `screens.off` for its live pieces but none
                // for `tabs` (it knows); under any other root (classic, fallen back) it is answered and changes nothing
                apply(b.link.fallBack(.page, pageAsked: true), b)
            case "coachHome":
                // the declaration's WEB half (contract 3.6): the page draws its own Coach in the Coach tab
                coachTurnsWeb(b, why: "the page dismissed coachHome", popChat: true)
            case let tab where b.tabs[tab] != nil:
                if b.standIn == tab { b.standIn = nil }
                tabTurnsWeb(tab, b, why: "the page dismissed \(tab)")
                done(.success([:]))
                // it draws its own tab as it runs this answer; of a tab that is not on screen it draws nothing, and a ground
                // that waits is for another tab, whose own answer gives it back
                if selected(b) == tab { pageDrew(b) }
                return
            default:
                b.screens.dismiss(s)
            }
            done(.success([:]))
        case .model(let push):
            done(.success([:]))
            model(push, b, at: now)
        case .toast(let t):
            b.screens.toast(t)
            done(.success([:]))
        case .confirm(let c):
            b.screens.confirm(c)
            done(.success([:]))
        case .log(let line):
            switch line.level {
            case "error"?: Self.pageLog.error("\(line.text, privacy: .public)")
            case "debug"?: Self.pageLog.debug("\(line.text, privacy: .public)")
            default: Self.pageLog.notice("\(line.text, privacy: .public)")
            }
            done(.success([:]))
        case .status(let refresh):
            guard refresh else {
                done(.success(status(b)))
                break
            }
            // About's "Check the switches now" (contract 3.10, D43): a forced policy fetch (at most once a minute), whose
            // changes act as any fetch's do (`policyChanged`: a `tabs` off falls back at once), then the status
            refreshPolicy { [weak self, weak b] in
                guard let self, let b else { return done(.failure(Refusal.notThisPage)) }
                done(.success(self.status(b)))
            }
        case .reset(let s):
            guard shell.screens.contains(s) || s == StreamFeature.name else {
                done(.failure(Refusal.badMessage("reset: this binary has no \(s) screen")))
                return
            }
            // through the link, so the book is saved and nothing of this document changes: a screen that went off stays
            // off for it, and the next document's hello finds the screen on. Typing replies (build 63) are reset by their
            // own name and by About's Try again for the Coach (its reset of `coach`); their flag follows for the scene's
            // next documents
            let page = b.link.pageBuild ?? b.pageBuild
            let streamVerdict = { (book: BreakerBook) in book.disabled(piece: StreamFeature.name, shell: self.shell.shell, page: page) != nil }
            let hadStreamVerdict = streamVerdict(b.link.book)
            apply(b.link.editBook { book in
                book.turnBackOn(screen: s)
                if s == "coach" { book.turnBackOn(screen: StreamFeature.name) }
            }, b)
            refreshFlagFeatures(b, why: "reset \(s)")
            // typing replies off for the OS (round C, C-N3) or with no transport: nothing a reset clears beside a verdict,
            // answered with the status as it stands (the page offers no Try again for them: canReset false). The line
            // says what the reset did (round D, C-5): a stream verdict cleared or nothing, and how typing replies stand
            let line: String
            if s == StreamFeature.name || s == "coach" {
                line = Self.streamResetLine(screen: s, clearedVerdict: hadStreamVerdict && !streamVerdict(b.link.book),
                                            after: streamOff(page: page, book: b.link.book), os: osMajor())
            } else {
                line = "shell: the owner turned \(s) back on (Settings > About): from the next document"
            }
            lastResetLine = line
            Self.log.notice("\(line, privacy: .public)")
            done(.success(status(b)))
        case .visibility(let v):
            done(.success(["counted": noteVisibility(v, at: now)]))
        case .selectTab(let tab, let intent):
            // contract 3.3: from the document's start, before hello; the funnel runs at once and the answer is the shell's
            // selection after it (the asked tab unless a newer selection crossed it). No tabs.select goes back (I3).
            guard #available(iOS 26.0, *), let root = liveRoot(b) else {
                done(.failure(Refusal.off))
                return
            }
            guard ShellTabs.isTab(tab) else {
                done(.failure(Refusal.badTab(tab)))
                return
            }
            let now = root.select(tab, source: .page(intent: intent))
            done(.success(["tab": now.tab, "seq": now.seq]))
            pageDrew(b)
        case .sheets(let open):
            // contract 3.4: the bar hides at once for a web overlay (a native Coach tab keeps it) and its numbers are
            // measured and answered in the same turn; before hello too
            guard #available(iOS 26.0, *), let root = liveRoot(b) else {
                done(.failure(Refusal.off))
                return
            }
            let bar = root.setSheets(open: open)
            let answer = { done(.success(["bar": ["h": bar.h, "safe": bar.safe, "rev": bar.rev]])) }
            guard root.visitWaits, let wv = b.webView else { answer(); return }
            // the page holds its sheet for the answer, at its first keyframe
            afterThirdFrame(wv) { [weak root] in
                root?.pageFresh()
                answer()
            }
        case .coachFetch:
            // a callback method: the plugin sends it to `pageCallback`; one that came here anyway is answered as that
            // path answers what does not read (a final refusal, never a rejection)
            done(.success(CoachFetchAnswer.refused(.bad).foundation))
        case .coachCancel(let id):
            // Stop, Clear chat, the page's backstop (DESIGN D5, D6): the attempt's request goes at once; the page hears
            // `{ok, known}`, then the attempt's own final `cancelled`
            let boot = b.link.link?.boot
            guard let id, let r = b.attempts.values.first(where: { $0.id == id && $0.boot == boot }) else {
                done(.success(["ok": true, "known": false]))
                return
            }
            b.attempts[r.key] = nil
            environment.coachTransport.cancel(r.key)
            Self.log.info("shell: coachCancel \(id, privacy: .public): the request is cancelled")
            done(.success(["ok": true, "known": true]))
            r.reply(.fail(id: id, reason: .cancelled, code: nil))
        case .coachLive(let push):
            // the reply being written (DESIGN section 2): answered first, as a model push is, then decoded and applied
            done(.success(["ok": true]))
            coachLive(push, b)
        case .setSwitch(let s, let on):
            // the shell's own device switch (contract 3.5, D5): `tabs` alone in 61, under every root of a binary that has
            // the bar (a classic root is where the owner turns it back on). Off falls back now under a live tab root and
            // holds at every later launch (the gate's `deviceOff`); on acts from the next launch. Answered with the status.
            guard ShellSwitches.pieces.contains(s), shell.screens.contains(s) else {
                done(.failure(Refusal.noSwitch(s)))
                return
            }
            if !switches.set(s, on: on) {
                Self.log.error("shell: \(ShellSwitches.fileName, privacy: .public) could not be written (UserDefaults keeps the switch)")
            }
            Self.log.notice("shell: the owner turned \(s, privacy: .public) \(on ? "on: from the next launch" : "off", privacy: .public) (Settings > About)")
            if !on { apply(b.link.fallBack(.switch), b) }
            done(.success(status(b)))
        }
    }

    /// The page's hello (contract 3.2). The link negotiates from the pieces' own checks for the hello's page build and
    /// applies the dependency rule for the root as this hello leaves it: under a live tab root a reply that leaves `tabs`
    /// out falls the scene back first (the page's decline, a version refusal, the policy) and is negotiated on the classic
    /// rule, so `coach` alone may come back (60's overlay at once), and the page build's declines are recorded (`tabs`
    /// for a hello without it or a version refusal, `coachHome` for a hello naming `tabs` without it). The fallback runs
    /// before the reply is formed, so `up` names only what still shows. Under a live tab root the reply carries `tabs
    /// {selected, seq, bar}` and the Coach tab follows (contract 1.4, D17, I13): WEB at once when the reply leaves
    /// `coachHome` out, whatever its mode; a WAITING tab (only before the scene's first declaration) starts its 3 s net; a
    /// NATIVE tab is named in `up` and taken over by the new document (its declaration: no present, no timer); a WEB tab
    /// stays WEB. Every reply, refusals included, numbers the document in its scene (`doc`, build 62: the link's count of
    /// this web view's documents that said hello, this one included, 1 for the scene's first to say it). After the
    /// answer, the resync.
    private func hello(_ h: HelloRequest, _ b: Binding, at now: Date) -> (reply: [String: Any], after: () -> Void) {
        let answer = b.link.hello(h, ownChecks: ownChecks(page: h.page, book: b.link.book), at: now)
        apply(answer.effects, b)
        var reply = answer.reply.takingOver(shownForUp(b))
        // the document's number in its scene (build 62), on every reply, refusals included: the link counts the documents
        // of this web view, one scene connection's, that said hello (each boot once, this one included), never a start
        // that ended before its hello (build 62's review, F-R1), so 1 is the first to say hello; the page reads a later
        // one that finds none of the scene's marks, which every document counted wrote before its hello
        reply.doc = b.link.documentsSaidHello
        if #available(iOS 26.0, *), let root = liveRoot(b), reply.screens.contains("tabs") {
            if !reply.screens.contains("coachHome") {
                coachTurnsWeb(b, why: "the hello's answer leaves coachHome out")
            } else if root.coachMode == .waiting {
                startCoachNet(b)
            }
            for id in Self.layersFirst(b.tabs.keys) where !reply.screens.contains(id) { tabTurnsWeb(id, b, why: "the hello's answer leaves \(id) out") }
            reply.tabs = TabsReply(selected: root.selected, seq: root.seq, bar: root.barMetrics())
        }
        // a screen still up that this document may not have goes down (the page never had it)
        for s in b.screens.shown where !reply.up.contains(s) {
            Self.log.info("shell: \(s, privacy: .public) is not this document's: down")
            b.screens.dismiss(s)
        }
        let linked = b.link.link
        Self.log.notice("fp: hello page \(h.page, privacy: .public) boot \(h.boot ?? "-", privacy: .public) doc \(reply.doc ?? 0): v\(reply.v) \(reply.screens.joined(separator: ","), privacy: .public)\(reply.up.isEmpty ? "" : " (up " + reply.up.joined(separator: ",") + ")", privacy: .public)\(reply.tabs.map { " tabs " + $0.selected + " seq \($0.seq)" } ?? "", privacy: .public)\(reply.why.map { " refused: " + $0 } ?? "", privacy: .public)")
        let up = reply.up, screens = reply.screens
        let after: () -> Void = { [weak self, weak b] in
            guard let self, let b, let linked, b.link.link == linked else { return }
            if self.hasLiveRoot(b) {
                // contract 3.2: covered for the selected tab's mode (a WAITING or NATIVE Coach tab covers the page), the
                // hub's snapshot when the Coach tab is NATIVE, the chat's when it is pushed; never `tabs.select` (the reply
                // carries the selection)
                if self.covers(b) { self.send(.shellCovered(on: true), b) }
                if up.contains("coachHome") { self.resync("coachHome", b, covered: false) }
                if up.contains("coach") { self.resync("coach", b, covered: false) }
                // the tab on screen first: the page answers one at a time, and a silence about another must not hold it up
                let front = self.front(b)
                for id in up.filter({ $0 == front }) + up.filter({ $0 != front }) { if let tab = b.tabs[id] { self.resyncTab(id, tab, b) } }
                if #available(iOS 26.0, *) { self.announceAfterHello(b) }
            } else {
                for s in up { self.resync(s, b) }
            }
            if let s = b.standIn, !screens.contains(s) { b.standIn = nil }
            self.pageDrew(b)
            #if DEBUG
            if self.debug.smoke { self.smoke(b) }
            #endif
        }
        return ((reply.json.foundation as? [String: Any]) ?? [:], after)
    }

    /// VoiceOver for a move into a web tab whose `tabs.select` no document answered (contract 8.1 step 7, I17, D45): sent
    /// before this hello linked its document, it ended unlinked (a tap at a cold launch or during a reload) or gone with
    /// its document. This hello's answer carries the selection, and the page draws that tab as it runs the answer
    /// (`afterPageTurn` says when it has). A newer move by then is heard on its own (`announceWeb(seq:)` posts only for
    /// the newest).
    @available(iOS 26.0, *)
    private func announceAfterHello(_ b: Binding) {
        guard let root = liveRoot(b), let seq = root.pendingWebAnnounce, let wv = b.webView else { return }
        afterPageTurn(wv) { [weak root] in root?.announceWeb(seq: seq) }
    }

    /// `then` once the page has run what the shell handed it last, or once it is known that it never will. An answer goes
    /// to the page at once, as its message's reply (PageLine), or a turn later by the plugin's way. A script sent after
    /// that turn can start before the page's own handler does, but its COMPLETION comes when the handler has run (300 of
    /// 300 on iOS 26.5 and on 27.0, 24 Dec 2026): rely on nothing earlier.
    private func afterPageTurn(_ wv: WKWebView, _ then: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async { [weak wv] in
            MainActor.assumeIsolated {
                wv?.evaluateJavaScript("0") { _, _ in MainActor.assumeIsolated { then() } }
            }
        }
    }

    /// Lets go of the clear web view a native tab left behind once the page has run the answer it has just been given
    /// (its own selection, its dismiss, a hello): it has drawn the ordinary page by then. Nothing when none waits, or while
    /// it draws only a stand-in there.
    private func pageDrew(_ b: Binding) {
        guard b.standIn == nil || b.standIn != selected(b) else { return }
        guard #available(iOS 26.0, *), let root = b.tabRoot as? RootTabController, root.awaitsPage, let wv = b.webView else { return }
        let seq = root.seq
        afterPageTurn(wv) { [weak root, weak wv] in
            guard let root, let wv, root.leftBehind != nil else { root?.webDrawn(seq: seq); return }
            // the list stands behind the page's sheet: not before what the page has drawn is on the glass
            self.afterThirdFrame(wv) { [weak root] in root?.webDrawn(seq: seq) }
        }
    }

    /// `then` once the page has drawn three frames more, as its own answers wait; 1 s at most, for one that draws none.
    private func afterThirdFrame(_ wv: WKWebView, _ then: @escaping @MainActor () -> Void) {
        let js = """
            await new Promise(function (ok) {
              var n = 0; setTimeout(ok, 1000);
              (function f() { if (n++ < 3) requestAnimationFrame(f); else ok(); })();
            });
            """
        wv.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { _ in MainActor.assumeIsolated { then() } }
    }

    /// What a new document takes over (`up`, contract 3.2): the screens ScreenHost shows, and under a live tab root the
    /// Coach tab while it is NATIVE (`coachHome`) and every native tab over the page, in the binary's order.
    private func shownForUp(_ b: Binding) -> [String] {
        var shown = Set(b.screens.shown)
        if #available(iOS 26.0, *), let root = liveRoot(b) {
            if root.coachMode == .native { shown.insert("coachHome") }
            shown.formUnion(b.tabs.keys.filter { root.mode(of: $0) == .native })
        }
        return shell.screens.filter(shown.contains) + shown.subtracting(shell.screens).sorted()
    }

    /// A screen still up from the document before: the page has taken it over; it hears it is covered again (60's overlay;
    /// under a tab root the resync covers the page for the Coach tab's mode instead) and the screen draws this document's
    /// model (a snapshot, decoded and applied inside its model marker, as a push is). Nothing from the document before is
    /// sent again. `coachHome` (a NATIVE Coach tab, H10): `coachHome.snapshot` (5 s), applied as the chat's is.
    private func resync(_ screen: String, _ b: Binding, covered: Bool = true) {
        if covered { send(.shellCovered(on: true), b) }
        if screen == "coachHome" { return resyncHome(b) }
        guard screen == "coach" else { return }
        b.pageLink.send(.coachSnapshot) { [weak self, weak b] outcome in
            guard let self, let b else { return }
            self.finished(.coachSnapshot, outcome, b)
            guard case .answered(.done(let reply)) = outcome, let json = reply.value["json"]?.string else { return }
            let (boot, verdict, fx) = self.modelSection(screen, b) { () -> (String?, ModelVerdict, [LinkEffect]) in
                let model = try? CoachModel.decode(json)
                let (verdict, fx) = b.link.modelReceived(screen: screen, rev: model?.rev ?? 0, boot: model?.boot, decoded: model != nil, at: Date())
                if verdict == .apply, let model { b.screens.update(screen, model: model) }
                return (model?.boot, verdict, fx)
            }
            self.apply(fx, b)
            Self.log.info("shell: \(screen, privacy: .public) resynced on boot \(boot ?? "?", privacy: .public) (\(String(describing: verdict), privacy: .public))")
        }
    }

    /// The NATIVE Coach tab's resync (contract 3.2, I13): the new document's hub model, asked for once (the page answers
    /// only while it has taken the tab over) and decoded and applied inside `model coachHome@`, as a push is; until it
    /// comes the home keeps drawing the document before's model (`forgetModels`).
    private func resyncHome(_ b: Binding) {
        b.pageLink.send(.coachHomeSnapshot) { [weak self, weak b] outcome in
            guard let self, let b else { return }
            self.finished(.coachHomeSnapshot, outcome, b)
            guard case .answered(.done(let reply)) = outcome, let json = reply.value["json"]?.string else { return }
            let (boot, verdict, fx) = self.modelSection("coachHome", b) {
                self.homeReceived(json, rev: nil, b, at: Date())
            }
            self.apply(fx, b)
            Self.log.info("shell: coachHome resynced on boot \(boot ?? "?", privacy: .public) (\(String(describing: verdict), privacy: .public))")
        }
    }

    /// A native tab's resync (build 65), as the Coach tab's: the new document's model, then the open page said again
    /// (`linked()`), once the store knows whether that page is still there.
    private func resyncTab(_ id: String, _ tab: any NativeTabHost, _ b: Binding) {
        let ask = tab.snapshot
        b.pageLink.send(ask) { [weak self, weak b, weak tab] outcome in
            guard let self, let b, let tab else { return }
            self.finished(ask, outcome, b)
            guard case .answered(let o) = outcome else { return }
            if case .done(let reply) = o, let json = reply.value["json"]?.string {
                let (boot, verdict, fx) = self.modelSection(id, b) { self.tabReceived(id, tab, json, rev: nil, b, at: Date()) }
                self.apply(fx, b)
                Self.log.info("shell: \(id, privacy: .public) resynced on boot \(boot ?? "?", privacy: .public) (\(String(describing: verdict), privacy: .public))")
            }
            if self.tabNative(id, b) { tab.linked() }
        }
    }

    /// One native tab's model through the link and into its store, inside its caller's `model <id>` section: a push names its
    /// rev, a snapshot's is its model's own. One that does not decode counts against that tab (the link's breaker).
    private func tabReceived<Host: NativeTabHost>(_ id: String, _ tab: Host, _ json: String, rev: Int?, _ b: Binding,
                                                  at now: Date) -> (boot: String?, verdict: ModelVerdict, effects: [LinkEffect]) {
        let decoded: Host.Model?
        do {
            decoded = try Host.Model.decode(json: json)
        } catch {
            decoded = nil
            Self.log.error("shell: \(id, privacy: .public) model rev \(rev ?? 0) did not decode: \(String(describing: error), privacy: .public)")
        }
        let (verdict, fx) = b.link.modelReceived(screen: id, rev: rev ?? decoded?.rev ?? 0, boot: decoded?.boot,
                                                 decoded: decoded != nil, at: now)
        if verdict == .apply, let decoded {
            if decoded.leftOut > 0 { Self.log.info("shell: \(id, privacy: .public) model rev \(rev ?? decoded.rev): \(decoded.leftOut) entries left out") }
            if tab.update(decoded) { b.screens.room(of: decoded) }
        }
        return (decoded?.boot, verdict, fx)
    }

    /// A model the page pushed, decoded and applied inside `model <screen>` (contract 3.7, 10.2): a crash there leaves
    /// the marker at `1` and the next launch turns that piece off for its pair, where build 60 caught none and a model
    /// pushed after every hello would crash every launch. Only this binary's screens: any other can never be live (the
    /// link drops it unread), and its name never reaches a file. The link's effects go after the section.
    private func model(_ push: ModelPush, _ b: Binding, at now: Date) {
        guard shell.screens.contains(push.screen) else {
            Self.log.error("shell: a \(push.screen, privacy: .public) model (rev \(push.rev)) for no screen of this binary: dropped")
            return
        }
        switch push.screen {
        case "coachHome":
            homeModel(push, b, at: now)
            return
        case "tabs":
            tabsModel(push, b, at: now)
            return
        default:
            break
        }
        if let tab = b.tabs[push.screen] {
            let fx = modelSection(push.screen, b) { tabReceived(push.screen, tab, push.json, rev: push.rev, b, at: now).effects }
            apply(fx, b)
            return
        }
        let fx = modelSection(push.screen, b) { () -> [LinkEffect] in
            let decoded: CoachModel?
            do {
                decoded = try CoachModel.decode(push.json)
            } catch {
                decoded = nil
                Self.log.error("shell: \(push.screen, privacy: .public) model rev \(push.rev) did not decode: \(String(describing: error), privacy: .public)")
            }
            let (verdict, fx) = b.link.modelReceived(screen: push.screen, rev: push.rev, boot: decoded?.boot, decoded: decoded != nil, at: now)
            if verdict == .apply, let decoded { b.screens.update(push.screen, model: decoded) }
            return fx
        }
        apply(fx, b)
    }

    /// A `coachLive` push (build 63, DESIGN section 2, D8): the reply being written as the page built it over the text so
    /// far (`{boot, rev, json: {live}}`, the entry the finished message's own builder gives). Only the linked document's
    /// (never one of a boot that went), only while the chat is this document's, and never null: what does not read (no
    /// boot, no rev, JSON with no `live` entry or one with no id) is dropped with a line and counts against nothing (the
    /// landing model is what the breaker judges). Decoded and applied inside the `stream` short section, itself inside
    /// `model coach` as a model's decode and apply is: a death there turns typing replies off for the pair, and the chat
    /// with them, as a death in a model's decode does. Nothing goes back to the page.
    private func coachLive(_ push: CoachLivePush, _ b: Binding) {
        func dropped(_ why: String) {
            b.liveDrops += 1
            guard b.liveDrops == 1 || b.liveDrops % 200 == 0 else { return }
            Self.log.error("shell: coachLive \(push.description, privacy: .public) dropped: \(why, privacy: .public) (\(b.liveDrops) so far)")
        }
        guard let boot = push.boot, let rev = push.rev else { return dropped("no boot or no rev") }
        guard let linked = b.link.link?.boot, linked == boot else { return dropped("not the linked document's") }
        guard b.link.isLive("coach") else { return dropped("the chat is not this document's") }
        modelSection("coach", b) {
            section(StreamFeature.name) {
                guard let message = push.message() else { return dropped("no live entry in it") }
                b.screens.live("coach", message: message, rev: rev, boot: boot)
            }
        }
    }

    /// A TabsModel (contract 3.7, 6.1), decoded and applied to the live root inside `model tabs@<page> shell <n>`: the
    /// bar's tint, idle colour, titles, labels and style. One that does not decode counts against `tabs` (the link's
    /// model breaker, `LinkState.modelReceived`); a stale or other-boot one is dropped.
    private func tabsModel(_ push: ModelPush, _ b: Binding, at now: Date) {
        let fx = modelSection(push.screen, b) { () -> [LinkEffect] in
            let decoded: TabsModel?
            do {
                decoded = try TabsModel.decode(push.json)
            } catch {
                decoded = nil
                Self.log.error("shell: tabs model rev \(push.rev) did not decode: \(String(describing: error), privacy: .public)")
            }
            let (verdict, fx) = b.link.modelReceived(screen: push.screen, rev: push.rev, boot: decoded?.boot, decoded: decoded != nil, at: now)
            if verdict == .apply, let decoded {
                if let r = decoded.rejected.first {
                    Self.log.info("shell: tabs model rev \(push.rev): \(decoded.rejected.count) part(s) left out or replaced, first \(r, privacy: .public)")
                }
                if #available(iOS 26.0, *), let root = liveRoot(b) {
                    root.apply(decoded)
                    environment.roomShown(decoded.room.id)
                }
            }
            return fx
        }
        apply(fx, b)
    }

    /// A CoachHomeModel (contract 3.7, 6.2), decoded by N's decoder and applied inside `model coachHome@<page> shell <n>`
    /// (N writes no marker, N-G11): the home's store draws it (a newer rev of its boot, or any rev of a new boot, whether
    /// or not Coach is selected, so a tap opens on a current hub) and the root's hold follows its `resume`. One that does
    /// not decode counts against `coachHome` (the link's model breaker): enough in a row trip it for the page build, and
    /// `coach` goes with it (`needs`) while the Coach tab turns WEB (`applyEvent`). A stale or other-boot one is dropped.
    private func homeModel(_ push: ModelPush, _ b: Binding, at now: Date) {
        let fx = modelSection(push.screen, b) { () -> [LinkEffect] in
            homeReceived(push.json, rev: push.rev, b, at: now).effects
        }
        apply(fx, b)
    }

    /// One hub model through the link and into ScreenHost, inside its caller's `model coachHome` section: a push names its
    /// rev, a snapshot's is its model's own.
    private func homeReceived(_ json: String, rev: Int?, _ b: Binding, at now: Date) -> (boot: String?, verdict: ModelVerdict, effects: [LinkEffect]) {
        let decoded: CoachHomeModel?
        do {
            decoded = try CoachHomeModel.decode(json)
        } catch {
            decoded = nil
            Self.log.error("shell: coachHome model rev \(rev ?? 0) did not decode: \(String(describing: error), privacy: .public)")
        }
        let (verdict, fx) = b.link.modelReceived(screen: "coachHome", rev: rev ?? decoded?.rev ?? 0, boot: decoded?.boot,
                                                 decoded: decoded != nil, at: now)
        if verdict == .apply, let decoded { b.screens.update("coachHome", model: decoded) }
        return (decoded?.boot, verdict, fx)
    }

    // MARK: Swift to page

    /// An intent from a native screen; `done` hears how it ended (the chat's store follows each message the owner sent:
    /// one that never reached the page goes back in the composer, never resent).
    private func screenIntent(_ intent: Intent, _ b: Binding, _ done: ((PageLink.Outcome) -> Void)?) {
        b.pageLink.send(intent) { [weak self, weak b] outcome in
            guard let self, let b else { return }
            self.finished(intent, outcome, b)
            done?(outcome)
        }
    }

    /// An intent from the shell's own tools (ShellProbe): through the link like any other, its outcome counted.
    func sendCounted(_ intent: Intent, done: @escaping (PageLink.Outcome) -> Void) {
        guard let b = binding else {
            DispatchQueue.main.async { done(.notLinked) }
            return
        }
        send(intent, b, then: done)
    }

    private func send(_ intent: Intent, _ b: Binding, then: ((PageLink.Outcome) -> Void)? = nil) {
        b.pageLink.send(intent) { [weak self, weak b] outcome in
            guard let self, let b else { return }
            self.finished(intent, outcome, b)
            then?(outcome)
        }
    }

    /// Every answered intent goes to the link (the breaker); one from a gone document or none linked counts for nothing.
    /// After each outcome a failed `tabs.select` or `tabs.bar` is restated once the link is idle (contract 4.3).
    private func finished(_ intent: Intent, _ outcome: PageLink.Outcome, _ b: Binding) {
        noteState(intent, outcome, b)
        if case .answered(let o) = outcome, let boot = b.link.link?.boot {
            apply(b.link.intentFinished(intent, boot: boot, outcome: o, at: Date()), b)
        }
        restateIfIdle(b)
    }

    // MARK: The tab root's state (contract 4.3, D12)

    /// `tabs.select {tab, seq, again?}` for a run the page did not ask for (the owner's tap or re-tap, a deep link, a
    /// stray); `answered` runs once the page answered or the intent failed (VoiceOver's screen change, contract 8.1 step 7).
    /// One that reached no page (unlinked, or its document went) is heard after the next hello (`announceAfterHello`).
    private func sendSelect(tab: String, seq: Int, again: Bool, _ b: Binding, answered: (() -> Void)? = nil) {
        send(.tabsSelect(tab: tab, seq: seq, again: again ? true : nil), b) { outcome in
            if case .answered = outcome { answered?() }
        }
    }

    /// `tabs.bar {h, safe, rev}`: the shell's own change of the bar (a selection back to a web tab with a sheet open, a
    /// trait or safe-area change). `sheets` answers carry theirs.
    private func sendBar(_ bar: BarMetrics, _ b: Binding) {
        send(.tabsBar(bar), b)
    }

    /// State, not replay: a `tabs.select` or `tabs.bar` that failed (a timeout, an error) marks its state for a restate,
    /// and an answer clears the mark (the page has the newest: outcomes come in the order the intents went) and starts
    /// that kind's count of restates again. Gone and unlinked outcomes change nothing: the next hello's reply carries the
    /// state.
    private func noteState(_ intent: Intent, _ outcome: PageLink.Outcome, _ b: Binding) {
        guard case .answered(let o) = outcome else { return }
        let failed = o.countsAsFailure
        switch intent {
        case .tabsSelect:
            b.restateSelect = failed
            if !failed { b.selectRestates = 0 }
        case .tabsBar:
            b.restateBar = failed
            if !failed { b.barRestates = 0 }
        default: break
        }
    }

    /// Restates of one kind that go in a row before the shell waits for the page to answer one (contract 4.3, D12).
    nonisolated static let restateLimit = 3

    /// Once the link is idle (nothing queued or in the page; after a held timeout that is once the confirming ping has
    /// ended, since the link queues it before this runs), the current selection goes with a new seq and the current bar
    /// with a new rev, once each. A restate that fails marks its state again, so a page that stays silent hears one per
    /// timeout while LinkState's held timeouts and their ping count it toward the breaker (contract 4.4): a dead page
    /// trips at the first restate's ping. At most `restateLimit` restates of a kind go in a row: a page whose handler for
    /// one never settles while it answers the rest, the ping included (each timeout held, then dropped uncounted), would
    /// otherwise hear one and a ping every timeout for the rest of the document. The next answer of that kind (the owner's
    /// next tap) or the next document (its hello's reply carries the state) starts the count again.
    private func restateIfIdle(_ b: Binding) {
        guard b.restateSelect || b.restateBar else { return }
        guard b.pageLink.pending == 0, b.link.link != nil, b.pageLink.boot != nil else { return }
        guard #available(iOS 26.0, *), let root = liveRoot(b) else {
            // no live tab root any more (a fallback): the page has left tabs mode, nothing to restate
            b.restateSelect = false
            b.restateBar = false
            return
        }
        if b.restateSelect {
            b.restateSelect = false
            if b.selectRestates < Self.restateLimit {
                b.selectRestates += 1
                let now = root.restate()
                Self.log.info("shell: a tabs.select failed: the selection goes again (\(now.tab, privacy: .public), seq \(now.seq))")
                sendSelect(tab: now.tab, seq: now.seq, again: false, b)
            } else {
                Self.log.error("shell: a tabs.select failed after \(Self.restateLimit) restates in a row: none more until the page answers one")
            }
        }
        if b.restateBar {
            b.restateBar = false
            if b.barRestates < Self.restateLimit {
                b.barRestates += 1
                let bar = root.restateBar()
                Self.log.info("shell: a tabs.bar failed: the bar goes again (h \(bar.h), safe \(bar.safe), rev \(bar.rev))")
                sendBar(bar, b)
            } else {
                Self.log.error("shell: a tabs.bar failed after \(Self.restateLimit) restates in a row: none more until the page answers one")
            }
        }
    }

    /// A stray (a selection set outside the funnel, redirected): About's counter, this launch's and in all (contract 10.5).
    private func noteStray(_ tab: String) {
        counters.strays.add(at: Date())
        launchCounts.strays += 1
        saveCounters()
        Self.log.fault("shell: a tab selection outside the funnel (\(tab, privacy: .public)), counted (\(self.launchCounts.strays) this launch)")
    }

    /// Whether the scene's root is a live tab root (never below iOS 26).
    private func hasLiveRoot(_ b: Binding) -> Bool {
        if #available(iOS 26.0, *) { return liveRoot(b) != nil }
        return false
    }

    /// The live tab root's Coach mode (`waiting`, `native`, `web`); nil under a classic or fallen-back root.
    private func liveCoachMode(_ b: Binding) -> String? {
        if #available(iOS 26.0, *), let root = liveRoot(b) { return root.coachMode.rawValue }
        return nil
    }

    // MARK: Deep links (contract 9, D24)

    /// What runs a warm deep link in the page (as build 60's `window._trovoOpen && window._trovoOpen(url)`): the URL is the
    /// function's argument, never part of its source; it answers whether the page had the handler (never undefined).
    static let trovoOpenSource = "var handler = window._trovoOpen; if (typeof handler !== 'function') { return false; } handler(url); return true;"

    /// The one entry for a warm `trovo://` URL, for either root (SceneDelegate's one `.trovoDeepLink` observer, H9). Under a
    /// live tab root the shell selects first: `trovo://start` Log, `trovo://share` Coach (held when the Coach tab is
    /// NATIVE, contract 8.1); then every URL goes to `window._trovoOpen(url)`, `share` included, so the page reads a shared
    /// image at once, inside the hold. Under a classic or fallen-back root only `_trovoOpen`, as build 60. The URL stays
    /// parked in UserDefaults (`pendingDeepLink`) for a page that is not up yet, which consumes it at boot.
    public func deepLink(_ url: URL) {
        guard let b = binding, let wv = b.webView else {
            Self.log.info("shell: a deep link with no page bound: parked for the page's boot")
            return
        }
        if #available(iOS 26.0, *), let root = liveRoot(b), url.scheme?.lowercased() == "trovo" {
            switch url.host?.lowercased() {
            case "start"?: root.select("log", source: .deepLink(share: false))
            case "share"?: root.select("coach", source: .deepLink(share: true))
            default: break
            }
        }
        wv.callAsyncJavaScript(Self.trovoOpenSource, arguments: ["url": url.absoluteString], in: nil, in: .page) { [weak self] result in
            if case .failure(let e) = result {
                Self.log.error("shell: _trovoOpen failed: \(String(describing: e), privacy: .public)")
            }
            #if DEBUG
            self?.probeTrovoOpen(url, result)
            #endif
        }
    }

    #if DEBUG
    /// The probe's `trovoOpen` event (contract 15.3): the page's `_trovoOpen` evaluation returned (the start of the bounds a
    /// share scenario sets, 8.1), whether the page had the handler, and the tab root's selection, seq and hold then.
    private func probeTrovoOpen(_ url: URL, _ result: Result<Any, Error>) {
        guard let probe = ShellProbe.shared else { return }
        var o: [String: Any] = ["url": "\(url.scheme ?? "")://\(url.host ?? "")\(url.path)"]
        switch result {
        case .success(let v): o["handled"] = (v as? Bool) ?? NSNull()
        case .failure(let e): o["error"] = String(describing: e)
        }
        if #available(iOS 26.0, *), let b = binding, let root = b.tabRoot as? RootTabController {
            o["root"] = ["selected": root.selected, "seq": root.seq, "held": root.held, "coachMode": root.coachMode.rawValue,
                         "fellBack": root.fellBack != nil] as [String: Any]
        }
        probe.event("trovoOpen", o)
    }
    #endif

    /// The owner took a screen down: the page hears coach.back. If it stays on the screen (Back refused, the bridge
    /// failed), the screen goes up again over its placeholder.
    private func userDismissed(_ screen: String, _ b: Binding) {
        guard screen == "coach" else { return }
        send(.coachBack, b) { [weak b] outcome in
            guard let b else { return }
            switch outcome {
            case .answered(.done), .documentGone, .notLinked: break
            default: b.screens.userBackRefused(screen)
            }
        }
    }

    // MARK: Effects

    /// The link's effects of one event, in order. A fallback's event runs whole inside one `tabs` short section (contract
    /// 10.2, 10.3): the root's half first (`fellBack` opens the event), then the `screens.off` it brings, then
    /// `shell.covered {on:false}` when a native screen had covered the page.
    private func apply(_ fx: [LinkEffect], _ b: Binding) {
        guard !fx.isEmpty else { return }
        if fx.contains(where: Self.isFallBack) {
            section("tabs") { applyEvent(fx, b) }
        } else {
            applyEvent(fx, b)
        }
    }

    private func applyEvent(_ fx: [LinkEffect], _ b: Binding) {
        var uncover = false
        // `coachHome` off under a live tab root (a trip, the policy, the chat's own off taking it along, contract 8.3,
        // 10.1): the Coach tab turns WEB before the event's offs pop the chat, so the pop is made without animation. A
        // fallback turns it WEB through the root's own half.
        if !fx.contains(where: Self.isFallBack), fx.contains(where: { Self.isOff($0, "coachHome") }) {
            coachTurnsWeb(b, why: "coachHome went off")
        }
        if !fx.contains(where: Self.isFallBack) {
            for id in Self.layersFirst(b.tabs.keys) where fx.contains(where: { Self.isOff($0, id) }) { tabTurnsWeb(id, b, why: "\(id) went off") }
        }
        for e in fx {
            switch e {
            case .linked(let l):
                b.pageLink.setBoot(l.boot)
                b.screens.pageBuild = l.page
                b.tabs.values.forEach { $0.pageBuild = l.page }
            case .documentGone(let boot):
                Self.log.info("shell: document \(boot, privacy: .public) gone: its pending intents end unsent, its confirm closes")
                cancelAttempts(b, boot: boot, why: "its document is gone")
                b.pageLink.setBoot(nil)
                b.screens.closeConfirmAsStale()
                b.screens.forgetModels(exceptUp: true)
                for (id, tab) in b.tabs { tab.forgetModels(keep: tabNative(id, b)) }
            case .screenOff(let screen, let reason):
                Self.log.error("shell: \(screen, privacy: .public) off for this document: \(reason.code, privacy: .public)")
                if case .tripped(let t) = reason {
                    counters.trips.add(at: t.at)
                    launchCounts.trips += 1
                    saveCounters()
                }
                if b.screens.isUp(screen) { b.screens.dismiss(screen) }
                if b.link.link != nil { sendOff(screen, why: reason.code, b) }
            case .breakersReset(let page):
                Self.log.info("shell: a new page build (\(page, privacy: .public)) starts the screens' breakers clean")
            case .bookChanged:
                saveBook(b.link.book)
            case .fellBack(let why):
                // first among the event's effects: the screenOffs after it find nothing native left and only tell the page
                if fallBackRoot(why, b) { uncover = true }
            case .pingWhenIdle:
                // a state intent's timeout is held (contract 4.4): the ping confirms it, at the end of the queue. An
                // answer or a failure reaches the link through finished(); a ping that ends with neither (its document
                // went, none linked) is told apart, so the next hold can ask again
                let boot = b.link.link?.boot
                send(.ping, b) { [weak b] outcome in
                    #if DEBUG
                    ShellProbe.shared?.event("ping", ["confirming": true, "outcome": outcome.word])
                    #endif
                    guard let b, let boot else { return }
                    if case .answered = outcome { return }
                    b.link.pingLost(boot: boot)
                }
            }
        }
        // after the event's screens.off (contract 10.3): the page a native screen covered is uncovered
        if uncover { send(.shellCovered(on: false), b) }
    }

    nonisolated private static func isFallBack(_ e: LinkEffect) -> Bool {
        if case .fellBack = e { return true }
        return false
    }

    nonisolated private static func isOff(_ e: LinkEffect, _ screen: String) -> Bool {
        if case .screenOff(let s, _) = e { return s == screen }
        return false
    }

    /// `screens.off {screen, why, draft?}` (contract 4.2, D21). For `coach`, whatever the reason and the root, the native
    /// composer's unsent words go along (`CoachStore.handOverDraft()`: trimmed, none when empty; a picked photo stays
    /// native), and the composer empties only when the page answers `took: true`: it says so once it holds them durably
    /// (`kt_coach_handover`, G18), and the native copy (`fpDraft.coach`) outlives a relaunch while the web composer does
    /// not. An answer without `took`, a refusal, an error or a timeout leaves them for the next native chat.
    private func sendOff(_ screen: String, why: String, _ b: Binding) {
        if b.standIn == screen { b.standIn = nil }
        if ShellTabs.pages.contains(screen) { for host in b.tabs.values { host.programmeOff() } }
        if b.tabs[screen] != nil, #available(iOS 26.0, *), let root = b.tabRoot as? RootTabController, root.selected == screen {
            // the page draws its own tab as it runs this; hearing of a tab that is not on screen it draws nothing, and is still
            // see-through if the one on screen is going too and it has not heard so yet
            let seq = root.seq
            return send(.screensOff(screen: screen, why: why), b) { [weak root] outcome in
                if case .answered = outcome { root?.webDrawn(seq: seq) }
            }
        }
        guard screen == "coach" else { return send(.screensOff(screen: screen, why: why), b) }
        let words = b.screens.coach.handOverDraft()
        send(.screensOff(screen: screen, why: why, draft: words), b) { [weak b] outcome in
            guard let b, let words else { return }
            var took = false
            if case .answered(.done(let reply)) = outcome { took = reply.value["took"]?.bool == true }
            b.screens.coach.handedOver(words, taken: took)
        }
    }

    // MARK: The fallback and the Coach tab's modes (contract 1.4, 3.6, 10.3)

    /// Added at the scene's fallback, after the flag's script (contract 10.3, H-G3): the scene's later documents find no
    /// `tabs` in `window.__FP_SHELL` and boot classic, never in tabs mode under no bar.
    nonisolated static let dropTabsScript =
        "(function () { try { var f = window.__FP_SHELL; if (f && typeof f === 'object') { delete f.tabs; } } catch (e) {} })();"

    /// The tab root falls back (contract 10.3, D7), once per scene, on the link's `fellBack` (it opens its event, inside
    /// the event's `tabs` section): the root's half (the bar hidden for good, the web view shown in its slot, the Coach
    /// tab WEB, any hold dropped), ScreenHost leaves the Coach tab's stack (the chat popped without animation; a later
    /// `present coach` is 60's overlay), a WAITING tab's net goes, nothing failed is restated, and a document-start script
    /// deletes the flag's `tabs` for the scene's later documents. The link has turned off what the tab root's rule had
    /// negotiated and refuses `tabs` and `coachHome` at every later hello of the scene; `selectTab` and `sheets` are
    /// refused `off` from now on (`liveRoot`). Answers whether the page should hear `shell.covered {on:false}` after the
    /// event's `screens.off`: a native screen had covered it (the root's rule) and a document is linked.
    private func fallBackRoot(_ why: FellBackWhy, _ b: Binding) -> Bool {
        guard b.fellBack == nil else { return false }
        let at = Date()
        b.fellBack = FellBack(why: why, at: at)
        b.standIn = nil
        b.coachNet?.cancel()
        b.coachNet = nil
        var covered = false
        if #available(iOS 26.0, *), let root = b.tabRoot as? RootTabController {
            covered = root.covers   // before the root's half: a native tab in front of the page
            root.fallBack(why: why, at: at)
            b.workout?.placed()   // the root says nothing of a workout that is the page's again
            if b.pageLink.boot == nil { root.webDrawn(seq: root.seq) }   // no page to wait for
        }
        b.screens.detachStack()
        b.restateSelect = false
        b.restateBar = false
        b.selectRestates = 0
        b.barRestates = 0
        b.webView?.configuration.userContentController.addUserScript(WKUserScript(source: Self.dropTabsScript,
                                                                                  injectionTime: .atDocumentStart, forMainFrameOnly: true))
        Self.log.error("shell: the tab root fell back (\(why.rawValue, privacy: .public)): the page's own bar from now on, classic for the rest of the scene")
        #if DEBUG
        ShellProbe.shared?.event("fellBack", ["why": why.rawValue])
        #endif
        return covered && b.pageLink.boot != nil
    }

    /// The Coach tab turns WEB (contract 1.4, 3.6, 8.3): the web view shows in the Coach slot, and while Coach is selected
    /// the root uncovers the page (`shell.covered {on:false}`) and VoiceOver hears it. It stays WEB until a `present
    /// coachHome`. A WAITING tab's net goes. `popChat` (the page's `dismiss coachHome`): ScreenHost's `dismiss("coachHome")`
    /// turns it WEB and then takes a pushed chat off too, without animation (the stack is hidden by then); the other
    /// reasons leave the chat to their own dismissal (the hello's, the offs'). Nothing under a classic or fallen-back root,
    /// or when the tab is WEB already.
    private func coachTurnsWeb(_ b: Binding, why: String, popChat: Bool = false) {
        b.coachNet?.cancel()
        b.coachNet = nil
        guard #available(iOS 26.0, *), let root = liveRoot(b), root.coachMode != .web else { return }
        Self.log.info("shell: the Coach tab turns WEB (\(why, privacy: .public))")
        if popChat {
            b.screens.dismiss("coachHome")
        } else {
            root.setCoachMode(.web)
        }
    }

    /// A WAITING Coach tab (only before the scene's first declaration) waits after a hello's answer that negotiated
    /// `coachHome` for the page's `present` or `dismiss` of it, then turns WEB (contract 1.4, D17): the timer decides only
    /// when a page fails to declare. A later hello's answer starts it again; WAITING never comes back once it has gone.
    private func startCoachNet(_ b: Binding) {
        b.coachNet?.cancel()
        let seconds = coachNetSeconds
        let work = DispatchWorkItem { [weak self, weak b] in
            MainActor.assumeIsolated {
                guard let self, let b else { return }
                b.coachNet = nil
                guard self.liveCoachMode(b) == "waiting" else { return }
                Self.log.error("shell: no declaration of coachHome within \(seconds) s of the hello's answer")
                self.coachTurnsWeb(b, why: "no declaration in \(seconds) s")
            }
        }
        b.coachNet = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// A native tab turns WEB (build 65): the page's own shows, its open sheet too, and the page is uncovered if the list
    /// covered it. Nothing under a classic or fallen-back root, or when the tab is WEB already.
    private func tabTurnsWeb(_ id: String, _ b: Binding, why: String) {
        guard #available(iOS 26.0, *), let root = liveRoot(b), root.mode(of: id) != .web else { return }
        Self.log.info("shell: the \(id.capitalized, privacy: .public) tab turns WEB (\(why, privacy: .public))")
        b.tabs[id]?.dismiss()
        if b.pageLink.boot == nil { root.webDrawn(seq: root.seq) }   // no page to wait for
    }

    /// A layer goes before the tab it lies over.
    nonisolated private static func layersFirst(_ ids: some Sequence<String>) -> [String] {
        ids.sorted { (ShellTabs.layers.contains($0) ? 0 : 1, $0) < (ShellTabs.layers.contains($1) ? 0 : 1, $1) }
    }

    /// What the owner looks at under the tab root, for the order of a new document's snapshots: the full workout, else the
    /// selected tab.
    private func front(_ b: Binding) -> String? {
        guard #available(iOS 26.0, *), let root = b.tabRoot as? RootTabController else { return nil }
        return root.rules.front ?? root.selected
    }

    /// The tab the tab root shows, fallen back or not; nil under the classic root.
    private func selected(_ b: Binding) -> String? {
        if #available(iOS 26.0, *) { return (b.tabRoot as? RootTabController)?.selected }
        return nil
    }

    /// Whether this tab is NATIVE under the live tab root.
    private func tabNative(_ id: String, _ b: Binding) -> Bool {
        if #available(iOS 26.0, *), let root = liveRoot(b) { return root.mode(of: id) == .native }
        return false
    }

    /// Whether a native screen of the live tab root covers the page now (the root's one rule).
    private func covers(_ b: Binding) -> Bool {
        if #available(iOS 26.0, *), let root = liveRoot(b) { return root.covers }
        return false
    }

    // MARK: The policy file (FPHost FPPolicy.changed, through the App)

    /// What `status {refresh: true}` does before it answers (contract 3.10, D43): a forced policy fetch through
    /// `environment.fetchPolicy`, at most once in `refreshEvery` (a refresh inside it reads the status as it stands);
    /// `then` runs once the fetch has ended (what it changed has reached `policyChanged` by then) or after `refreshWait`,
    /// whichever comes first.
    private func refreshPolicy(_ then: @escaping () -> Void) {
        let now = Date()
        if let last = lastRefresh, now >= last, now.timeIntervalSince(last) < refreshEvery {
            Self.log.info("shell: status refresh inside the minute: the switches as they stand")
            return then()
        }
        lastRefresh = now
        let once = AnswerOnce(then)
        Self.log.notice("shell: status refresh: the policy file is fetched now")
        environment.fetchPolicy { once.fire() }
        DispatchQueue.main.asyncAfter(deadline: .now() + refreshWait) { MainActor.assumeIsolated { once.fire() } }
    }

    /// The policy file moved these screens' switches: one turned off goes down now, for the rest of the document (the
    /// page shows its own); one turned on is back from the next document (`tabs`: from the next launch). `tabs` turned
    /// off under a live tab root falls the root back at once (LinkState's withdraw: `fellBack(.policy)` first, then
    /// `screens.off` for the pieces); `coachHome` turned off turns the Coach tab WEB at once (the chat popped, covered
    /// off while Coach is selected), a native tab over the page that tab, and `coach` off takes `coachHome` with it under a live tab root (joint, contract 10.1).
    public func policyChanged(screens: [String]) {
        guard let b = binding else { return }
        let policy = environment.policy()
        // typing replies (build 63, DESIGN D8): every coachFetch reads the policy anyway, and an attempt open at the flip
        // runs to its end; the scene's next documents find the flag's `features` as the policy now says
        if screens.contains(StreamFeature.name) { refreshFlagFeatures(b, why: "the policy file") }
        let off = screens.filter { !policy.screenOn($0) && $0 != StreamFeature.name }
        guard !off.isEmpty else { return }
        Self.log.notice("shell: the policy file turned off \(off.joined(separator: ","), privacy: .public)")
        apply(b.link.withdraw(off), b)
    }

    // MARK: Short sections (contract 10.2)

    /// Runs `body` as one short section of `kind`, whose marker file holds `1` until it returns. `tabs`, the only kind in
    /// 61: the tab root's construction in SceneDelegate's synchronous build (H9: from RootTabController's init to the end
    /// of its first layout pass, never until its first viewDidAppear, which a scene connected in the background can wait
    /// long for) and the root's own sections (H7). A death inside gives the classic root at the next launch for this
    /// shell and page build. `tabs` is written whatever the app's state; a `stream` section entered while the app is not
    /// active writes no marker (build 64, S2), as `modelSection` writes none then.
    public func section<T>(_ kind: String, _ body: () throws -> T) rethrows -> T {
        // Build 64, S2: decided at the enter, so its leave matches (the body is synchronous on the main thread).
        if kind == StreamFeature.name && !appActive() { return try body() }
        section(kind, entering: true)
        defer { section(kind, entering: false) }
        return try body()
    }

    /// The same section entered and left apart: the root's hook, whose animated bar show ends when its animation does.
    /// Every enter needs its leave; nested sections of a kind hold the byte until the last one leaves.
    public func section(_ kind: String, entering: Bool) {
        guard let piece = Self.sectionPiece(kind) else {
            Self.log.fault("shell: \(kind, privacy: .public) is no short section's kind: not marked")
            return
        }
        mark(piece, page: binding.flatMap { $0.link.pageBuild ?? $0.pageBuild }, entering: entering)
    }

    /// Runs `body`, which has a mark of its own, outside whatever sections of `kind` are open.
    private func aside(_ kind: String, _ body: () -> Void) {
        guard let open = Self.sectionPiece(kind).flatMap(SectionMarker.fileName).flatMap({ sections[$0] }) else { return body() }
        open.aside(body)
    }

    /// A short section's kind by its name: `tabs` (contract 10.2) and build 63's `stream` (DESIGN D8: the stream
    /// transport's synchronous work, a verdict turns typing replies off for the pair).
    nonisolated static func sectionPiece(_ kind: String) -> CrashMarker.Piece? {
        switch kind {
        case "tabs": return .tabs
        case StreamFeature.name: return .stream
        default: return nil
        }
    }

    /// `body` as a model's decode and apply for `screen`, inside `model <screen>@<page> shell <n>` (contract 3.7, 10.2):
    /// every decoder of the binary's screens runs in one (H7's TabsModel and H10's CoachHomeModel too; N writes none).
    func modelSection<T>(_ screen: String, _ b: Binding, _ body: () throws -> T) rethrows -> T {
        // Build 64, S2: no marker for a model applied while the app is not active, decided at the enter (synchronous body).
        guard appActive() else { return try body() }
        let piece = CrashMarker.Piece.model(screen)
        mark(piece, page: b.link.pageBuild ?? b.pageBuild, entering: true)
        defer { mark(piece, page: nil, entering: false) }
        return try body()
    }

    /// One kind's marker into or out of a section; the page build the line names is the one being served.
    private func mark(_ piece: CrashMarker.Piece, page: String?, entering: Bool) {
        launch()   // the last launch's markers are read (and removed) before this launch writes its own
        guard let name = SectionMarker.fileName(piece) else { return }
        guard entering else {
            sections[name]?.leave()
            return
        }
        let m: SectionMarker
        if let open = sections[name] {
            m = open
        } else {
            guard let made = SectionMarker(folder: folder, piece: piece) else { return }
            sections[name] = made
            m = made
        }
        if !m.begin(shell: shell.shell, page: page ?? "unknown"), sectionsUnwritten.insert(name).inserted {
            Self.log.error("shell: \(name, privacy: .public) could not be written: those sections go unmarked")
        }
        m.enter()
    }

    // MARK: Settings > About

    /// TrovoShell `status` (FPCore ScreenStatus; contract 3.10, 10.5): every screen of this binary for the page build being
    /// served, on or off and why (the gate on the root as it stands: after a fallback the bar's own reason, or `needs:
    /// ["root"]` when its checks pass again, and `page` for a decline), whether this document shows it, and the counters
    /// (this launch's and in all, the strays and `leftAny` among them); the root built at scene connect (a fallen-back tab
    /// root stays `tabs`), the fallback (`{why, at}`), the shell's own switches and the policy file's last check.
    func status(_ b: Binding) -> [String: Any] {
        let page = b.link.pageBuild ?? b.pageBuild
        var launch = launchCounts
        launch.leftWindow = ShellWebView.leftWindowWhileActive
        launch.leftAny = ShellWebView.leftWindowAny
        var own: [String: Bool] = [:]
        for p in ShellSwitches.pieces where shell.screens.contains(p) { own[p] = switches.isOn(p) }
        let json = ScreenStatus.json(shell: shell.shell, page: page, binary: shell.screens,
                                     gate: gate(page: page, book: b.link.book, tabsRoot: b.link.tabsRoot),
                                     live: b.link.liveScreens, book: b.link.book, counters: counters, launch: launch,
                                     root: b.tabsRootDecided ? .tabs : .classic, fellBack: b.fellBack, switches: own,
                                     policy: environment.policyState(),
                                     features: [StreamFeature.status(streamOff(page: page, book: b.link.book))])
        return (json.foundation as? [String: Any]) ?? [:]
    }

    /// The page went hidden (or visible) while a native screen covered it. Counted only when it went hidden while the app
    /// was in use: going to the background, or coming back, hides the page by design (and its report can arrive after
    /// the app is active again, so the page's own time must fall after the app became active).
    @discardableResult
    func noteVisibility(_ v: VisibilityReport, at now: Date) -> Bool {
        guard v.hidden, appActive(), let since = activeSince, (v.at ?? now) >= since else { return false }
        counters.hidden.add(at: v.at ?? now)
        launchCounts.hidden += 1
        saveCounters()
        Self.log.fault("shell: the page went hidden under a native screen while the app was active (\(self.launchCounts.hidden) this launch)")
        return true
    }

    /// ShellWebView left its window while the app was active (counted there for this launch): kept in the totals.
    func noteLeftWindow(at now: Date = Date()) {
        counters.leftWindow.add(at: now)
        saveCounters()
    }

    /// ShellWebView left its window in any app state outside a scene's teardown (counted there for this launch, G23):
    /// kept in the totals (`counters.leftAny`).
    func noteLeftAny(at now: Date = Date()) {
        counters.leftAny.add(at: now)
        saveCounters()
    }

    private func saveCounters() {
        defaults.set(counters.encoded(), forKey: Self.countersKey)
    }

    // MARK: Gate and book

    /// `tabsRoot`: the scene's root is a tab root (install's decision for the flag; the link's live root afterwards).
    func gate(page: String?, book: BreakerBook, tabsRoot: Bool = false) -> (on: [String], off: [String: ScreenGate.Off]) {
        // The device switch for the native chat (and the Coach tab) is the page's own (Settings > About, kt_native_off):
        // a page with it on never presents. The shell's own are the tab bar's (ShellSwitches, contract 3.5).
        ScreenGate.evaluate(binary: shell.screens, deviceOff: switches.deviceOff, policy: environment.policy(), book: book,
                            shellBuild: shell.shell, pageBuild: page, tabsRoot: tabsRoot, os: osMajor())
    }

    /// Why typing replies are off for a page build (DESIGN D8; nil: on): an iOS below 18 (`os`, F-G and round C's C-N3),
    /// the policy file's `screens.stream`, a stream verdict for the pair, no transport (`unavailable`). The flag's
    /// starting state, the status, and every coachFetch read it.
    func streamOff(page: String?, book: BreakerBook) -> StreamFeature.Off? {
        StreamFeature.off(transport: environment.coachTransport.sends, policy: environment.policy(), book: book,
                          shell: shell.shell, page: page, os: osMajor())
    }

    /// Typing replies' state as the shell's log lines name it, this iPhone's iOS read now.
    func describeStream(_ off: StreamFeature.Off?) -> String {
        Self.describeStream(off, os: osMajor())
    }

    /// Typing replies' state as the shell's log lines name it (round D, C-5: a pure function, held by a test): "on", or
    /// "off (<why>: <what it means>)", the why first as the status names it, the OS named with its version.
    nonisolated static func describeStream(_ off: StreamFeature.Off?, os: Int) -> String {
        switch off {
        case nil: return "on"
        case .os?: return "off (os: iOS \(os), needs \(StreamFeature.minimumOS) or later)"
        case .policy?: return "off (policy: the policy file's screens.stream is off)"
        case .crashes?: return "off (crashes: a crash verdict for this shell and page build)"
        case .unavailable?: return "off (unavailable: no stream transport in this binary)"
        }
    }

    /// The shell's line for About's Try again that reaches typing replies (round D, C-5): `reset` of `stream`, or of
    /// `coach` (which clears a stream verdict too). It says what happened: whether a stream crash verdict was cleared,
    /// and how typing replies stand for the next document (`after`, the reason they stay off, named as
    /// `describeStream` names it), or that there was nothing to reset.
    nonisolated static func streamResetLine(screen: String, clearedVerdict: Bool, after: StreamFeature.Off?, os: Int) -> String {
        let state = describeStream(after, os: os)
        if screen == StreamFeature.name {
            if clearedVerdict {
                return after == nil ? "shell: reset stream (Settings > About): the crash verdict is cleared; typing replies on from the next document"
                    : "shell: reset stream (Settings > About): the crash verdict is cleared; typing replies stay \(state)"
            }
            return "shell: reset stream (Settings > About): nothing to reset; typing replies stay \(state)"
        }
        let line = "shell: the owner turned \(screen) back on (Settings > About): from the next document"
        guard clearedVerdict else { return line }
        return line + "; typing replies' crash verdict is cleared too, typing replies " + (after == nil ? "on" : "stay " + state)
    }

    /// The last reset's line (`streamResetLine` or the plain one), for the tests.
    private(set) var lastResetLine: String?

    /// The flag's `features` for the scene's next documents (build 63): a document-start script after the flag's own,
    /// added whenever streaming's state for the next document changed (a policy file that turned `screens.stream` off
    /// drops it, as `dropTabsScript` drops `tabs`; a reset or the policy turning it back on puts it back). The document
    /// on screen keeps what it booted with; every coachFetch is checked again anyway.
    func refreshFlagFeatures(_ b: Binding, why: String) {
        let on = streamOff(page: b.link.pageBuild ?? b.pageBuild, book: b.link.book) == nil
        guard on != b.flagStreams else { return }
        b.flagStreams = on
        b.webView?.configuration.userContentController.addUserScript(WKUserScript(source: Self.flagFeaturesScript(streams: on),
                                                                                  injectionTime: .atDocumentStart, forMainFrameOnly: true))
        Self.log.notice("shell: typing replies \(on ? "back on" : "off", privacy: .public) for the scene's next documents (\(why, privacy: .public))")
    }

    /// Sets or deletes the flag's `features` (build 63), after the flag's own script.
    nonisolated static func flagFeaturesScript(streams: Bool) -> String {
        let set = streams ? "f.features = ['\(StreamFeature.name)'];" : "delete f.features;"
        return "(function () { try { var f = window.__FP_SHELL; if (f && typeof f === 'object') { \(set) } } catch (e) {} })();"
    }

    /// The pieces' own checks for a page build (ScreenGate.base, the OS and the shell's device switches included): what
    /// a hello is negotiated from, and what the root decision reads for `tabs`.
    func ownChecks(page: String?, book: BreakerBook) -> ScreenGate.Base {
        ScreenGate.base(binary: shell.screens, deviceOff: switches.deviceOff, policy: environment.policy(), book: book,
                        shellBuild: shell.shell, pageBuild: page, os: osMajor())
    }

    private func saveBook(_ book: BreakerBook) {
        storedBook = book
        let data = book.encoded()
        defaults.set(data, forKey: Self.bookKey)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: folder.appendingPathComponent(Self.bookFileName), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            Self.log.error("shell: the breaker book could not be written (UserDefaults keeps a copy)")
        }
    }

    /// The book: the file when it reads (UserDefaults reaches its disk later, through cfprefsd: an app killed and
    /// installed again soon after came back to an older copy there), else the UserDefaults copy.
    nonisolated static func loadBook(folder: URL, defaults: UserDefaults) -> BreakerBook {
        if let data = try? Data(contentsOf: folder.appendingPathComponent(bookFileName)),
           (try? JSONSerialization.jsonObject(with: data)) is [String: Any] {
            return BreakerBook.decoded(data)
        }
        return BreakerBook.decoded(defaults.data(forKey: bookKey))
    }

    nonisolated static func bookJSON(_ book: BreakerBook) -> Any {
        (try? JSONSerialization.jsonObject(with: book.encoded())) ?? [:]
    }

    nonisolated static func describe(_ off: ScreenGate.Off) -> String {
        switch off {
        case .deviceSwitch: return "device switch"
        case .policy: return "policy file"
        case .crashMarker(let d): return d.why
        case .breaker(let t): return "breaker: " + t.detail
        case .os: return "needs iOS \(ScreenGate.tabsMinOS) or later"
        case .declined(let page): return "declined by page build \(page)"
        case .needs(let pieces): return "needs " + pieces.joined(separator: ", ")
        }
    }

    nonisolated static func describe(_ e: LinkEffect) -> String {
        switch e {
        case .linked(let l): return "linked \(l.boot) v\(l.v) \(l.screens.joined(separator: ","))"
        case .documentGone(let boot): return "documentGone \(boot)"
        case .screenOff(let s, let r): return "screenOff \(s) \(r.code)"
        case .breakersReset(let p): return "breakersReset \(p)"
        case .bookChanged: return "bookChanged"
        case .fellBack(let why): return "fellBack \(why.rawValue)"
        case .pingWhenIdle: return "pingWhenIdle"
        }
    }

    // MARK: -fpSmoke

    #if DEBUG
    /// `-fpSmoke`: once the page has said hello, a ping through the real link; the log says "fp: ping ok v1".
    private func smoke(_ b: Binding) {
        send(.ping, b) { outcome in
            if case .answered(.done(let reply)) = outcome {
                Self.log.notice("fp: ping ok v\(reply.value["v"]?.int ?? 0)")
            } else {
                Self.log.error("fp: ping failed: \(outcome.word, privacy: .public)")
            }
            ShellProbe.shared?.event("smoke", ["outcome": outcome.word])
        }
    }
    #endif

    // MARK: For the probe

    /// The link and the screens now.
    func describe() -> [String: Any] {
        guard let b = binding else { return ["bound": false] }
        var phase: String
        switch b.link.phase {
        case .idle: phase = "idle"
        case .awaitingHello: phase = "awaiting hello"
        case .linked: phase = "linked"
        case .unlinked(.noHello): phase = "no hello"
        case .unlinked(.refused(let r)): phase = "refused " + r.rawValue
        }
        let o: [String: Any] = [
            "bound": true, "phase": phase, "boot": b.link.link?.boot ?? NSNull(), "linkedPage": b.link.link?.page ?? NSNull(),
            "negotiated": b.link.link?.screens ?? [], "live": b.link.liveScreens, "pageBuild": b.link.pageBuild ?? NSNull(),
            "documents": b.documents, "bootDones": b.bootDones, "pending": b.pageLink.pending,
            "book": Self.bookJSON(b.link.book), "screens": b.screens.describe(), "markersFound": markersFound,
            "leftWindow": ShellWebView.leftWindowWhileActive, "leftWindowAny": ShellWebView.leftWindowAny,
            "gate": gate(page: b.link.pageBuild ?? b.pageBuild, book: b.link.book, tabsRoot: b.link.tabsRoot).on,
            "status": status(b), "root": describeRoot(b),
        ]
        return o.merging(b.tabs.mapValues { $0.describe() }) { own, _ in own }
    }

    /// Contract 15.3's `root` block: the tab root's own `describe()` (a fallen-back one included: `kind` stays `tabs`), or
    /// `{kind: "classic"}`.
    private func describeRoot(_ b: Binding) -> [String: Any] {
        if #available(iOS 26.0, *), let root = b.tabRoot as? RootTabController { return root.describe() }
        return ["kind": "classic"]
    }
}

// MARK: - The root decision

/// What SceneDelegate knows before the page loads (contract 2.2, 2.4; H9 sets it on the SuperoViewController, whose
/// `capacitorDidLoad` hands it to `ShellBridge.install(..., launch:)`). A controller made any other way passes none and
/// gets the classic root.
public struct ShellLaunch: Sendable {
    /// SceneDelegate builds a tab root if the gate leaves `tabs` on (false keeps the classic root whatever the gate says).
    public var tabRootAllowed: Bool
    /// The tab the first frame shows (`ShellTabs.firstTab`): the flag's `tabs.selected`.
    public var first: String
    /// The first frame's bar (`RootTabController.predicted(screen:)`, delta 14.1): the flag's `tabs.bar`, rev 0.
    public var barGuess: (h: Int, safe: Int)

    public init(tabRootAllowed: Bool, first: String, barGuess: (h: Int, safe: Int)) {
        self.tabRootAllowed = tabRootAllowed
        self.first = first
        self.barGuess = barGuess
    }

    /// The flag's `tabs` for a tab root (contract 2.2): the first frame's tab and the bar guess.
    public var flag: TabsFlag { TabsFlag(selected: first, h: barGuess.h, safe: barGuess.safe) }
}

/// One open coachFetch attempt (build 63): whose it is, where its answers go, and how its stored plugin call is let go
/// with no answer (`release`: an attempt the shell ended for a document that went or is being replaced).
@MainActor
final class StreamCall {
    let id: String
    let boot: String
    let key: String
    let reply: (CoachFetchAnswer) -> Void
    let release: () -> Void

    init(id: String, boot: String, key: String, reply: @escaping (CoachFetchAnswer) -> Void, release: @escaping () -> Void = {}) {
        self.id = id
        self.boot = boot
        self.key = key
        self.reply = reply
        self.release = release
    }
}

/// A callback run at most once, by whichever of its callers comes first (`status {refresh}`: the fetch's end or the
/// wait's).
@MainActor
private final class AnswerOnce {
    private var body: (() -> Void)?

    init(_ body: @escaping () -> Void) {
        self.body = body
    }

    func fire() {
        let b = body
        body = nil
        b?()
    }
}

/// What `install` decided for a web view: the screens its first document may present (the flag's `screens`) and whether
/// the scene's root is a tab root (the flag then carries `tabs`, and SceneDelegate builds the RootTabController).
public struct ShellInstall: Equatable, Sendable {
    public var screens: [String]
    public var tabsRoot: Bool
    /// The flag's `features` (build 63): `["stream"]` when typing replies may run for the page being served.
    public var features: [String]

    public init(screens: [String], tabsRoot: Bool, features: [String] = []) {
        self.screens = screens
        self.tabsRoot = tabsRoot
        self.features = features
    }
}

// MARK: - The web view

/// The shell's WKWebView (`SuperoViewController.webView(with:configuration:)`): it counts every time it leaves its
/// window, which nothing in the shell does by design (a native screen goes over it, never in its place; decision.md
/// section 4; contract 11 I1), and says so in the log. Two counts, this launch's here and in all in Settings > About's
/// counters: while the app is active (`leftWindowWhileActive`, build 60's), and in any app state (`leftWindowAny`,
/// build 61's: a move while the app is inactive or in the background, a deep link that foregrounds it included, G23).
/// A scene's teardown letting the page go counts in neither.
///
/// It also draws no scroll edge effect behind the status bar (`hideTopEdgeEffect`), under either root, and (build 63,
/// F1) says when a new main-frame load is asked through its API (`willLoad`), before WebKit is handed it.
public final class ShellWebView: WKWebView {
    public override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        hideTopEdgeEffect()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        hideTopEdgeEffect()
    }

    /// No scroll edge effect at the top of the page (the haze of 2026-11-10). From iOS 27.0 UIKit gives a scroll view that
    /// reaches under the status bar a top effect (iOS 26.5 keeps the same view at no size), and on a dark phone the
    /// effect replays the scroll view's background over the content through a fading mask. Capacitor sets that
    /// background to capacitor.config.json's `backgroundColor`, Heavyweight's paper, in every room
    /// (CAPBridgeViewController; from build 66 the tab root gives it the room's, a classic root keeps it), so on a dark
    /// phone Lime's web tabs wore a grey band behind the clock (112 of 255 on a ground of 11, gone by 57 pt; builds 60
    /// and 61, both roots) and Heavyweight a light one wherever a sheet's scrim
    /// reached the status bar, the clock black on it. The page masks the status bar itself (`body::before`), and
    /// nothing it draws or declares reaches the effect, so the web view has none: hidden as the view is made, through
    /// UIKit's own switch, which holds through documents, a WebContent restart and the phone's appearance changing.
    /// No style is set: the web view's traits, and with them the page's prefers-color-scheme and its keyboards, stay
    /// the phone's (contract 6.1). A colour would not do instead: one cannot serve two rooms (Lime's ground as the
    /// scroll background draws a dark band in Heavyweight), and a room's own (`RootTabController.applyWebGround`)
    /// leaves the band under a sheet. The bottom effect is the tab root's to hide (it lies under the glass bar).
    private func hideTopEdgeEffect() {
        if #available(iOS 26.0, *) { scrollView.topEdgeEffect.isHidden = true }
    }

    public private(set) static var leftWindowWhileActive = 0
    /// Every move out of its window this launch, whatever the app's state, outside a scene's teardown.
    public private(set) static var leftWindowAny = 0
    /// A scene's teardown is under way (SceneDelegate's `sceneDidDisconnect`, and the Debug replay of a reconnect, which
    /// runs while the app is active): the web view leaving its window then is the teardown letting the page go, never a
    /// fault. SceneDelegate sets it before it lets go of the window and the page, and clears it as the next connection's
    /// first step, so a later move counts again.
    public static var sceneEnding = false
    /// Whether the app is in use now (tests set their own).
    static var appActive: () -> Bool = { UIApplication.shared.applicationState == .active }
    /// Where a counted move goes besides this launch's count: Settings > About's totals, across launches (tests set their
    /// own, so the shared bridge's counters and their UserDefaults copy stay as they were).
    static var noteLeftWindow: () -> Void = { ShellBridge.shared.noteLeftWindow() }
    /// Where a move counted in any app state goes besides this launch's count: About's `leftAny` totals (tests set their
    /// own, as for `noteLeftWindow`).
    static var noteLeftAny: () -> Void = { ShellBridge.shared.noteLeftAny() }

    // MARK: New loads (build 63, F1)

    /// Told of every new main-frame load asked through WKWebView's API, with the form's name, before WebKit is handed
    /// it (DESIGN section 8, round D: F1). ShellBridge.install sets it for the web view it binds: the document on screen
    /// is being replaced, so its coachFetch attempts go then, unanswered, and not at the next document's start, which
    /// can come seconds later (Capacitor answers a WebContent's death with `reload()`; the store's Put back reloads a
    /// live page). The back and forward calls are not told: they can stay inside one document. A load WebKit starts by
    /// itself (a link, the page's own `location.reload()`) is not asked through the API: the next document's start ends
    /// its attempts, as before (D7).
    public var willLoad: (@MainActor (_ form: String) -> Void)?
    /// Inside a load already told: a form WebKit's implementation reaches through another (a deprecated form calling its
    /// replacement) is told once.
    private var inTold = false

    /// Tells `willLoad` (once per call from outside), then hands the load to WebKit and returns WebKit's answer.
    private func told<T>(_ form: String, _ load: () -> T) -> T {
        guard !inTold else { return load() }
        inTold = true
        defer { inTold = false }
        willLoad?(form)
        return load()
    }

    @discardableResult
    public override func load(_ request: URLRequest) -> WKNavigation? {
        told("load") { super.load(request) }
    }

    @discardableResult
    public override func loadFileURL(_ URL: URL, allowingReadAccessTo readAccessURL: URL) -> WKNavigation? {
        told("loadFileURL") { super.loadFileURL(URL, allowingReadAccessTo: readAccessURL) }
    }

    @discardableResult
    public override func loadHTMLString(_ string: String, baseURL: URL?) -> WKNavigation? {
        told("loadHTMLString") { super.loadHTMLString(string, baseURL: baseURL) }
    }

    @discardableResult
    public override func load(_ data: Data, mimeType MIMEType: String, characterEncodingName: String, baseURL: URL) -> WKNavigation? {
        told("loadData") { super.load(data, mimeType: MIMEType, characterEncodingName: characterEncodingName, baseURL: baseURL) }
    }

    @discardableResult
    public override func loadSimulatedRequest(_ request: URLRequest, response: URLResponse, responseData data: Data) -> WKNavigation {
        told("loadSimulatedRequest") { super.loadSimulatedRequest(request, response: response, responseData: data) }
    }

    @discardableResult
    public override func loadSimulatedRequest(_ request: URLRequest, responseHTML string: String) -> WKNavigation {
        told("loadSimulatedRequest") { super.loadSimulatedRequest(request, responseHTML: string) }
    }

    @discardableResult
    public override func loadFileRequest(_ request: URLRequest, allowingReadAccessTo readAccessURL: URL) -> WKNavigation {
        told("loadFileRequest") { super.loadFileRequest(request, allowingReadAccessTo: readAccessURL) }
    }

    @discardableResult
    public override func reload() -> WKNavigation? {
        told("reload") { super.reload() }
    }

    @discardableResult
    public override func reloadFromOrigin() -> WKNavigation? {
        told("reloadFromOrigin") { super.reloadFromOrigin() }
    }

    public override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil, window != nil, !Self.sceneEnding {
            Self.leftWindowAny += 1
            Self.noteLeftAny()   // Settings > About counts it (in all, across launches)
            if Self.appActive() {
                Self.leftWindowWhileActive += 1
                ShellBridge.log.fault("shell: the web view left its window while the app was active (\(Self.leftWindowWhileActive) this launch)")
                Self.noteLeftWindow()
            } else {
                ShellBridge.log.fault("shell: the web view left its window while the app was not active (\(Self.leftWindowAny) in any state this launch)")
            }
        }
        super.willMove(toWindow: newWindow)
    }
}

#if DEBUG
/// Launch arguments the shell reads in a Debug build (never in a Release build).
struct ShellDebug {
    /// `-fpSmoke`: ping after each hello and log "fp: ping ok v1".
    var smoke = false
    /// `-fpIgnoreMarker`: a screen crash marker the last launch left is reported but gives no verdict (the tools end
    /// the app with simctl terminate, which can land with a screen up).
    var ignoreMarker = false
    /// `-fpClearVerdicts`: the screens' crash verdicts go before the first document.
    var clearVerdicts = false
    /// `-fpClearBreaker`: the screens' native breaker records go before the first document.
    var clearBreaker = false
    /// `-fpOffline` (build 63): the stream transport refuses the API's own URL `offline`, so the page sends that attempt
    /// down its own fetch (a tool's page stub or `-fpApiBase` answers it, as before).
    var offline = false

    init(arguments a: [String] = []) {
        smoke = a.contains("-fpSmoke")
        ignoreMarker = a.contains("-fpIgnoreMarker")
        clearVerdicts = a.contains("-fpClearVerdicts")
        clearBreaker = a.contains("-fpClearBreaker")
        offline = a.contains("-fpOffline")
    }
}
#endif
#endif
