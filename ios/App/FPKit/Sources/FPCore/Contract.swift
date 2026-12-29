import Foundation

// Shell contract v1 and its negotiation (plan task C4; decision.md section 6, "Shell contract v1").
//
// - The shell injects `window.__FP_SHELL = {v:1, min:1, shell:'60', screens:['coach'], dev:{nav, theme}}`
//   at document start. `screens` is this binary's screens less those the device switch, the policy
//   file, a stale crash marker or the native breaker turned off for the page build being served
//   (ScreenGate). Later builds only add keys (`tabs` in 61; 62 adds none to the flag, only hello's `doc`; 63 adds
//   `features: ['stream']`, typing replies, on iOS 18 and later when its transport is installed, the policy file's
//   `screens.stream` is not "off" and no stream verdict stands for the pair; 65 adds `settings: {kinds}` exactly when
//   `settings` is in `screens`: the row kinds this binary draws; 66 `progress: {kinds}` the same way, its block kinds;
//   67 `log: {kinds, fields}`, the block kinds and the kinds of a form's fields).
// - The page answers with the TrovoShell plugin: `hello {v, page, screens, boot?}` gets the
//   negotiated `{v, screens, up?}` (`up`: a native screen still showing from the document before, which
//   the page takes over; 61 adds `tabs`, 62 `doc`, the document's number among its web view's documents
//   that said hello, on every reply, refusals included); then `bootDone`, `present`/`dismiss`, `model`,
//   `toast`, `confirm` and `log` (PageMessage); 63 adds `coachFetch` (a callback method, never rejected),
//   `coachCancel` and `coachLive` (Stream/CoachFetch.swift). Plugin calls arrive off main; the plugin hops to main.
// - Native behaviour comes from this flag and the plugin's presence, never from build stamps: an
//   older binary serves a newer staged page.
// - Within a version, only additions; the page speaks every contract an installable shell speaks.

/// What this binary speaks.
public struct ShellContract: Equatable, Sendable {
    /// The newest contract version this binary speaks.
    public var v: Int
    /// The oldest it still speaks.
    public var min: Int
    /// This binary's build number (CFBundleVersion), "60".
    public var shell: String
    /// The native screens compiled into this binary.
    public var screens: [String]

    public init(v: Int = ShellContract.current, min: Int = 1, shell: String, screens: [String] = ShellContract.binaryScreens) {
        self.v = v
        self.min = min
        self.shell = shell
        self.screens = screens
    }

    /// Contract v1.
    public static let current = 1
    /// The native pieces compiled into this binary: the chat, the native Coach tab, the native Log tab (build 67), the
    /// native programme (build 69), the native Progress tab (build 66), the native Settings tab (build 65), the native tab bar
    /// root and the native workout (build 68). Build 68 had no `programme`, build 67 no `workout` either, build 66 no `log`, build 65 no `progress`, builds 61 to 64 no
    /// `settings`, build 60 only `["coach"]` (their tests pass `screens:`).
    public static let binaryScreens = ["coach", "coachHome", "log", "programme", "progress", "settings", "tabs", "workout"]
}

/// The tab ids (contract 1.2): exactly the page's `currentTab` values, in the bar's order.
public enum ShellTabs {
    public static let ids = ["log", "progress", "coach", "settings"]

    /// The tabs a native screen can take over the page, each a piece of its own that needs `tabs` alone (ShellPieces). The
    /// Coach tab is none of them: it has its own stack, and its two pieces go together.
    public static let overPage = ["log", "progress", "settings"]

    /// The native screens over the page that are no tab (build 68): the workout, a layer over the Log or a small bar over the
    /// tab bar on every tab. Each needs `log` alone (ShellPieces).
    public static let layers = ["workout"]

    /// The native screens that are pages of the native tabs (build 69): the programme, held by whichever tab it was asked from,
    /// in that tab's own stack. The page presents and dismisses none of them and sends them no model. Each needs `tabs` alone.
    public static let pages = ["programme"]

    public static func isTab(_ id: String) -> Bool { ids.contains(id) }

    /// The tab the shell shows when the web view's first document starts (contract 2.4, 9): Coach for a cold
    /// `trovo://share`; else the `-devNav` route's head when it names Progress, Coach or Settings; else Log (`log/*`,
    /// `runner/*`, `modal/*`, `overlay/*`, `demo/*`, an unknown head or no route).
    public static func firstTab(share: Bool, devNav: String?) -> String {
        if share { return "coach" }
        guard let nav = devNav else { return "log" }
        let head = nav.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        return ["progress", "coach", "settings"].contains(head) ? head : "log"
    }
}

/// The tab bar's geometry in whole points (contract 7.1): `h` how far the bar covers the web view's bottom edge, `safe`
/// the window's bottom inset without the bar, `rev` its revision (the flag's prediction is rev 0).
public struct BarMetrics: Equatable, Sendable {
    public var h: Int
    public var safe: Int
    public var rev: Int

    public init(h: Int, safe: Int, rev: Int) {
        self.h = h
        self.safe = safe
        self.rev = rev
    }

    public var json: JSONValue {
        .object(["h": .number(Double(h)), "safe": .number(Double(safe)), "rev": .number(Double(rev))])
    }
}

/// The flag's `tabs` (contract 2.2): present iff the web view's root is a live tab root.
public struct TabsFlag: Equatable, Sendable {
    /// The tab the shell shows when the web view's first document starts.
    public var selected: String
    /// The first-frame prediction of the bar's cover and the bottom inset without it.
    public var h: Int
    public var safe: Int

    public init(selected: String, h: Int, safe: Int) {
        self.selected = selected
        self.h = h
        self.safe = safe
    }

    public var json: JSONValue {
        .object(["selected": .string(selected), "bar": .object(["h": .number(Double(h)), "safe": .number(Double(safe))])])
    }
}

/// hello's `tabs` (contract 3.2): present iff `tabs` is negotiated.
public struct TabsReply: Equatable, Sendable {
    /// The tab the shell shows now.
    public var selected: String
    /// The scene's selection counter.
    public var seq: Int
    /// The measured bar.
    public var bar: BarMetrics

    public init(selected: String, seq: Int, bar: BarMetrics) {
        self.selected = selected
        self.seq = seq
        self.bar = bar
    }

    public var json: JSONValue {
        .object(["selected": .string(selected), "seq": .number(Double(seq)), "bar": bar.json])
    }
}

/// Why a tab root fell back (contract 10.3, 10.5): the fixed words of `status.fellBack.why` and of
/// `screens.off {screen: 'tabs', why}`.
public enum FellBackWhy: String, CaseIterable, Equatable, Sendable {
    /// A hello that did not name `tabs`, or the page's `dismiss {screen: 'tabs'}`.
    case page
    /// A version refusal.
    case refused
    /// No hello within the deadline.
    case noHello = "no-hello"
    /// A `tabs` breaker trip.
    case failures
    /// The policy file turned `tabs` off.
    case policy
    /// The shell's device switch turned off.
    case `switch`
}

/// `window.__FP_SHELL`, injected at document start.
public struct ShellFlag: Equatable, Sendable {
    public var v: Int
    public var min: Int
    public var shell: String
    /// The screens the page may hand to Swift this document (ScreenGate's `on`).
    public var screens: [String]
    /// The native screens this binary has, on or off (`binary`, additive within v1): Settings > About keeps the row of
    /// every screen the binary offers and says why one is off (a crash verdict, the native breaker, the policy file),
    /// where a row shown only for a negotiated screen vanished exactly when it had something to say.
    public var binary: [String]
    /// Test tooling from launch arguments (-devNav, -devTheme, -fpApiBase); nil keys are left out.
    public var devNav: String?
    public var devTheme: String?
    /// `dev.api`: where the page sends its coach calls in a test launch (a stand-in for the Messages API on this device's
    /// loopback; the page takes nothing else).
    public var devAPI: String?
    /// `tabs`: only under a live tab root (contract 2.2); left out otherwise.
    public var tabs: TabsFlag?
    /// `features` (build 63, DESIGN section 2): the shell's features the page may use this document, `["stream"]` for
    /// typing replies; left out when none, so every flag before 63's (and every exact string of them) stays as it was.
    public var features: [String]

    public init(contract: ShellContract, screens: [String], devNav: String? = nil, devTheme: String? = nil, devAPI: String? = nil,
                tabs: TabsFlag? = nil, features: [String] = []) {
        self.tabs = tabs
        self.features = features
        v = contract.v
        min = contract.min
        shell = contract.shell
        self.screens = screens
        binary = contract.screens
        self.devNav = devNav
        self.devTheme = devTheme
        self.devAPI = devAPI
    }

    public var json: JSONValue {
        var o: [String: JSONValue] = [
            "v": .number(Double(v)), "min": .number(Double(min)), "shell": .string(shell),
            "screens": .array(screens.map(JSONValue.string)), "binary": .array(binary.map(JSONValue.string)),
        ]
        var dev: [String: JSONValue] = [:]
        if let devNav { dev["nav"] = .string(devNav) }
        if let devTheme { dev["theme"] = .string(devTheme) }
        if let devAPI { dev["api"] = .string(devAPI) }
        if !dev.isEmpty { o["dev"] = .object(dev) }
        if let tabs { o["tabs"] = tabs.json }
        if !features.isEmpty { o["features"] = .array(features.map(JSONValue.string)) }
        // build 65: the row kinds this binary draws, so the page sends a newer kind as `web` or `info`; no key without
        // the piece, so every older flag's exact string stays
        if screens.contains("settings") { o["settings"] = .object(["kinds": .array(SettingsModel.kinds.map(JSONValue.string))]) }
        // build 66, by the same rule: the block kinds. A binary with the native Log draws all of the Log's on either tab
        let blocks = JSONValue.array((binary.contains("log") ? LogModel.kinds : ProgressModel.kinds).map(JSONValue.string))
        if screens.contains("progress") { o["progress"] = .object(["kinds": blocks]) }
        // build 67: and the kinds of a form's fields
        if screens.contains("log") { o["log"] = .object(["kinds": blocks, "fields": .array(LogForm.fields.map(JSONValue.string))]) }
        return .object(o)
    }

    /// The user script's source: `window.__FP_SHELL = {...};`. JSON with U+2028/U+2029 escaped, so it is
    /// a valid script whatever a dev argument holds.
    public var script: String {
        let text = json.jsonText
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
        return "window.__FP_SHELL = \(text);"
    }
}

/// The page's `hello`.
public struct HelloRequest: Equatable, Sendable {
    /// The newest contract the page speaks (it speaks every older one an installable shell speaks).
    public var v: Int
    /// The page's build stamp (`<meta build>`), "20261012-1".
    public var page: String
    /// The screens the page can hand to Swift.
    public var screens: [String]
    /// The page's boot id, when it sends one (one per document).
    public var boot: String?

    public init(v: Int, page: String, screens: [String], boot: String? = nil) {
        self.v = v
        self.page = page
        self.screens = screens
        self.boot = boot
    }

    public init(json: JSONValue) {
        v = json["v"]?.int ?? 0
        page = json["page"]?.string ?? ""
        screens = (json["screens"]?.array ?? []).compactMap(\.string)
        boot = json["boot"]?.string.flatMap { $0.isEmpty ? nil : $0 }
    }
}

/// The shell's answer to `hello`.
public struct HelloReply: Equatable, Sendable {
    /// The negotiated version; 0 when refused.
    public var v: Int
    /// The screens the page may present this document.
    public var screens: [String]
    /// The screens the shell shows now from an earlier document of this web view (the page reloaded under a native
    /// screen: WebContent died, a Put back reload): the page takes each over where it can show it (the screen is up,
    /// with no present; its models follow from this boot) and dismisses the others. Always among `screens`; left out
    /// of the JSON when none (plan task C5, additive within v1).
    public var up: [String]
    /// Why the shell refused (refused replies only).
    public var why: String?
    /// The selection and the measured bar, iff `tabs` is negotiated (contract 3.2); left out of the JSON otherwise.
    public var tabs: TabsReply?
    /// This document's number among the documents of its web view (one scene connection's) that said hello, this one
    /// included: 1 for the first to say hello, whatever starts ended before their hello (LinkState's
    /// `documentsSaidHello`: each boot once, so a new boot whose document start the shell missed counts too, and a
    /// second hello of the same boot counts nothing more). Build 62's shell sets it on every reply, refusals included;
    /// left out of the JSON when nil (additive within v1). It tells a later document of the scene that finds none of the
    /// scene's marks in its sessionStorage (WebKit's Networking process, where they live, restarted while the scene
    /// lived; every counted document wrote its mark before its hello) from the scene's first, which has none by
    /// construction.
    public var doc: Int?

    public var json: JSONValue {
        var o: [String: JSONValue] = ["v": .number(Double(v)), "screens": .array(screens.map(JSONValue.string))]
        if !up.isEmpty { o["up"] = .array(up.map(JSONValue.string)) }
        if let why { o["why"] = .string(why) }
        if let tabs { o["tabs"] = tabs.json }
        if let doc { o["doc"] = .number(Double(doc)) }
        return .object(o)
    }

    public init(v: Int, screens: [String], up: [String] = [], why: String? = nil, tabs: TabsReply? = nil, doc: Int? = nil) {
        self.v = v
        self.screens = screens
        self.up = up
        self.why = why
        self.tabs = tabs
        self.doc = doc
    }

    public init(_ n: Negotiation) {
        switch n {
        case .linked(let v, let screens): self.init(v: v, screens: screens)
        case .refused(let r): self.init(v: 0, screens: [], why: r.rawValue)
        }
    }

    /// This reply naming the screens the shell still shows (`shown`, in its order) that the page may take over: those
    /// negotiated now. Refused replies take none. Everything else (`tabs`, `doc`) is kept.
    public func takingOver(_ shown: [String]) -> HelloReply {
        var r = self
        r.up = v >= 1 ? shown.filter { screens.contains($0) } : []
        return r
    }
}

/// The outcome of a hello.
public enum Negotiation: Equatable, Sendable {
    /// Both speak `v`; the page may present `screens` (possibly none).
    case linked(v: Int, screens: [String])
    case refused(Refusal)

    public enum Refusal: String, Equatable, Sendable {
        /// The hello names no contract version.
        case noVersion = "no-version"
        /// The page speaks only versions older than this binary's oldest.
        case pageTooOld = "page-too-old"
    }

    /// Negotiates a hello: the newest version both speak, and the screens both have that are on now.
    public static func negotiate(_ hello: HelloRequest, shell: ShellContract, available: [String]) -> Negotiation {
        guard hello.v >= 1 else { return .refused(.noVersion) }
        let v = Swift.min(hello.v, shell.v)
        guard v >= shell.min else { return .refused(.pageTooOld) }
        let screens = available.filter { shell.screens.contains($0) && hello.screens.contains($0) }
        return .linked(v: v, screens: screens)
    }
}

/// Which of this binary's screens are on for a page build, and why the others are off: each piece's own checks
/// (`base`, what a hello is negotiated from), then the pieces that depend on each other for the scene's root
/// (`evaluate`, ShellPieces: the flag, the root's screens, Settings > About).
public enum ScreenGate {
    public enum Off: Equatable, Sendable {
        /// The device switch (Settings > About).
        case deviceSwitch
        /// The policy file.
        case policy
        /// A crash marker turned it off for this (shell, page) pair.
        case crashMarker(DisabledPair)
        /// The native breaker tripped for this page build.
        case breaker(Trip)
        /// `tabs` below iOS 26 (contract 2.2, D39): the classic root on iOS 17 and 18.
        case os
        /// The page build being served declined the piece (it left `tabs` out of its hello although the flag offered
        /// it, a version refusal, a `dismiss {screen:'tabs'}`, or `coachHome` left out while naming `tabs`; 10.1).
        case declined(page: String)
        /// Off only because of another piece (ShellPieces): the pieces it needs, or `["root"]`.
        case needs([String])
    }

    /// The first OS major version that builds the tab root (contract 2.2, D39).
    public static let tabsMinOS = 26

    /// The pieces whose own checks pass for a page build (`base`), before the dependency rule, and why the others are
    /// off. A hello is negotiated from this, never from `evaluate`'s answer (LinkState.hello `ownChecks`): the rule is
    /// applied there for the root as the hello leaves it, so a fallback at that hello can still bring back what the tab
    /// root's rule kept off (contract 3.2, 10.3: 60's overlay chat at once). Its own type, so `evaluate`'s `on` cannot be
    /// handed in by mistake; an array literal makes one (tests, a hand-made list).
    public struct Base: Equatable, Sendable, ExpressibleByArrayLiteral {
        public var on: [String]
        public var off: [String: Off]

        public init(on: [String], off: [String: Off] = [:]) {
            self.on = on
            self.off = off
        }

        public init(arrayLiteral pieces: String...) {
            self.init(on: pieces)
        }
    }

    /// The piece's own checks, in the contract's order: the OS (for `tabs` alone), the device switch, the policy file,
    /// a crash verdict for the (shell, page) pair, the native breaker for the page build, a decline by the page build.
    /// The root decision reads `tabs` here (contract 2.2: the tab root iff base(`tabs`) is on). `os` is the system's
    /// major version (ProcessInfo's, passed by the host; tests choose it): there is no default, so no caller can leave
    /// the iOS 26 floor out (D39).
    public static func base(binary: [String], deviceOff: Set<String>, policy: Policy, book: BreakerBook,
                            shellBuild: String, pageBuild: String?, os: Int) -> Base {
        var on: [String] = []
        var off: [String: Off] = [:]
        for s in binary {
            if s == "tabs", os < tabsMinOS { off[s] = .os }
            else if deviceOff.contains(s) { off[s] = .deviceSwitch }
            else if !policy.screenOn(s) { off[s] = .policy }
            else if let d = book.disabled(piece: s, shell: shellBuild, page: pageBuild) { off[s] = .crashMarker(d) }
            else if let t = book.trip(screen: s, pageBuild: pageBuild) { off[s] = .breaker(t) }
            else if let p = pageBuild, book.declined(piece: s, page: p) { off[s] = .declined(page: p) }
            else { on.append(s) }
        }
        return Base(on: on, off: off)
    }

    /// `base`, then the dependencies (ShellPieces) for the scene's root: `tabsRoot` true for a live tab root (one that
    /// has not fallen back; below iOS 26, or for a binary without `tabs`, there is none). Only a piece whose own checks
    /// pass can be off `needs`. `tabsRoot` defaults to a classic root: build 60's semantics for `coach`, and `tabs`,
    /// whose checks pass, needs the root. `os` as in `base`, never defaulted.
    public static func evaluate(binary: [String], deviceOff: Set<String>, policy: Policy, book: BreakerBook,
                                shellBuild: String, pageBuild: String?, tabsRoot: Bool = false, os: Int) -> (on: [String], off: [String: Off]) {
        let b = base(binary: binary, deviceOff: deviceOff, policy: policy, book: book, shellBuild: shellBuild, pageBuild: pageBuild, os: os)
        let r = ShellPieces.resolve(b.on, tabsRoot: tabsRoot && os >= tabsMinOS && binary.contains("tabs"))
        var off = b.off
        for s in b.on where !r.on.contains(s) { off[s] = .needs(r.needs[s] ?? []) }
        return (r.on, off)
    }
}

/// Whether the store's facade attaches at a document start, and why not.
public enum StoreGate {
    public enum Off: Equatable, Sendable {
        /// Storage's Native copy switch.
        case deviceSwitch
        /// The policy file (`store.facade: "off"`).
        case policy
        /// A store crash marker for this (shell, page) pair.
        case crashMarker(DisabledPair)
        /// The last document never finished booting: this launch runs without the facade.
        case unfinishedBoot
    }

    /// Nil when the facade may attach. Call after `book.store.launch(at:)` for this process.
    public static func evaluate(deviceOff: Bool, policy: Policy, book: BreakerBook, shellBuild: String, pageBuild: String?) -> Off? {
        if deviceOff { return .deviceSwitch }
        if !policy.facadeOn { return .policy }
        if let d = book.disabled(piece: CrashMarker.Piece.store.name, shell: shellBuild, page: pageBuild) { return .crashMarker(d) }
        if book.store.skipping { return .unfinishedBoot }
        return nil
    }
}

// MARK: Page to Swift

/// A call from the page through the TrovoShell plugin.
public enum PageMessage: Equatable, Sendable {
    case hello(HelloRequest)
    /// The end of boot, whatever painted: disarms the store breaker (and carries the OTA confirm).
    case bootDone(page: String)
    case present(screen: String)
    case dismiss(screen: String)
    case model(ModelPush)
    case toast(ToastRequest)
    case confirm(ConfirmRequest)
    case log(LogLine)
    /// Settings > About: every screen of this binary, on or off and why, and the shell's counters (`ScreenStatus`).
    /// `refresh` (contract 3.10, D43: About's "Check the switches now") asks for a forced policy fetch first; false when
    /// the page sends no option, as build 60's page does.
    case status(refresh: Bool)
    /// Settings > About's "Try the native chat again": the screen's crash verdicts and native breaker record go, so the
    /// next document may show it again (this one keeps what it negotiated). Answers the status after.
    case reset(screen: String)
    /// The page went hidden or visible while a native screen covered it (it sends nothing otherwise): the shell counts a
    /// hidden page while the app is in use, which a native screen over the page never causes by design.
    case visibility(VisibilityReport)
    /// Tabs mode (contract 3.3): the page's `switchTab` asks the shell to select `tab`; `intent` is what the page is about
    /// to show there (`chat`, `intake`), a hint for the hold.
    case selectTab(tab: String, intent: String?)
    /// Tabs mode (contract 3.4): whether an overlay that covers the page's own bar is open in this document.
    case sheets(open: Bool)
    /// The shell's own device switch for a piece the root decides (contract 3.5): only `tabs` in 61.
    case setSwitch(screen: String, on: Bool)
    /// Build 63 (typing replies, DESIGN section 2): one attempt of a native-chat coach turn through the native stream
    /// transport. A callback method, never rejected: read leniently here, validated by the handler, which answers every
    /// failure as a final refusal.
    case coachFetch(CoachFetchRequest)
    /// Build 63: cancel that attempt (Stop, Clear chat, the page's backstop) -> `{ok:true, known}`.
    case coachCancel(id: String?)
    /// Build 63: the live reply's message entry for the native chat (`{boot, rev, json}`, json = `_nativeJSON({live})`).
    case coachLive(CoachLivePush)

    /// The plugin's methods (contract 3.1), in its order: build 61's 14, then build 63's three.
    public static let methods = ["hello", "bootDone", "present", "dismiss", "model", "toast", "confirm", "log", "status", "reset", "visibility",
                                 "selectTab", "sheets", "setSwitch", "coachFetch", "coachCancel", "coachLive"]

    public enum DecodeError: Error, Equatable {
        case unknownMethod(String)
        case missing(String)
    }

    /// From a plugin method's name and its options (`JSONValue(foundation: call.options)`).
    public init(method: String, options o: JSONValue) throws {
        func str(_ k: String) throws -> String {
            guard let s = o[k]?.string else { throw DecodeError.missing(k) }
            return s
        }
        func bool(_ k: String) throws -> Bool {
            guard let b = o[k]?.bool else { throw DecodeError.missing(k) }
            return b
        }
        switch method {
        case "hello":
            guard o["v"]?.int != nil else { throw DecodeError.missing("v") }
            self = .hello(HelloRequest(json: o))
        case "bootDone": self = .bootDone(page: try str("page"))
        case "present": self = .present(screen: try str("screen"))
        case "dismiss": self = .dismiss(screen: try str("screen"))
        case "model":
            guard let rev = o["rev"]?.int else { throw DecodeError.missing("rev") }
            self = .model(ModelPush(screen: try str("screen"), rev: rev, json: try str("json")))
        case "toast": self = .toast(ToastRequest(text: try str("text"), style: o["style"]?.string, undo: o["undo"]?.string))
        case "confirm":
            self = .confirm(ConfirmRequest(id: try str("id"), title: try str("title"), body: o["body"]?.string,
                                           confirm: o["confirm"]?.string, cancel: o["cancel"]?.string, tone: o["tone"]?.string))
        case "log": self = .log(LogLine(text: try str("text"), level: o["level"]?.string))
        case "status": self = .status(refresh: o["refresh"]?.bool ?? false)
        case "reset": self = .reset(screen: try str("screen"))
        case "visibility":
            let at = o["at"]?.double.map { Date(timeIntervalSince1970: $0 / 1000) }
            self = .visibility(VisibilityReport(state: try str("state"), at: at))
        case "selectTab": self = .selectTab(tab: try str("tab"), intent: o["intent"]?.string.flatMap { $0.isEmpty ? nil : $0 })
        case "sheets": self = .sheets(open: try bool("open"))
        case "setSwitch": self = .setSwitch(screen: try str("screen"), on: try bool("on"))
        // build 63's: lenient, as HelloRequest is (never a throw: the handler validates and answers)
        case "coachFetch": self = .coachFetch(CoachFetchRequest(json: o))
        case "coachCancel": self = .coachCancel(id: o["id"]?.string.flatMap { $0.isEmpty ? nil : $0 })
        case "coachLive": self = .coachLive(CoachLivePush(json: o))
        default: throw DecodeError.unknownMethod(method)
        }
    }
}

/// `visibility {state, at?}`: what the page's visibilitychange said while a native screen covered it.
public struct VisibilityReport: Equatable, Sendable {
    /// `document.visibilityState`: "hidden" or "visible".
    public var state: String
    /// When the page saw it (its `Date.now()`); nil when it sent none.
    public var at: Date?

    public init(state: String, at: Date? = nil) {
        self.state = state
        self.at = at
    }

    public var hidden: Bool { state == "hidden" }
}

/// `model {screen, rev, json}`: json is `_nativeJSON(model)`.
public struct ModelPush: Equatable, Sendable {
    public var screen: String
    public var rev: Int
    public var json: String

    public init(screen: String, rev: Int, json: String) {
        self.screen = screen
        self.rev = rev
        self.json = json
    }
}

/// A page toast, forwarded while a native screen covers the page.
public struct ToastRequest: Equatable, Sendable {
    public enum Style: Equatable, Sendable {
        /// The default: done (green in Lime).
        case ok
        /// A record: gold, a beat longer.
        case pr
        /// A failure: red, longer, announced at once.
        case err
        case other(String)
    }

    public var text: String
    public var style: Style
    /// The id `toast.undo` answers with: the toast offers Undo.
    public var undo: String?

    public init(text: String, style: String?, undo: String?) {
        self.text = text
        switch style {
        case nil, "", "ok": self.style = .ok
        case "pr": self.style = .pr
        case "err": self.style = .err
        case let s?: self.style = .other(s)
        }
        self.undo = undo.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// How long it shows, as the page's showToast and showUndoToast time it.
    public var duration: TimeInterval {
        if undo != nil { return 6 }
        switch style {
        case .pr, .err: return 3.5
        case .ok, .other: return 2.2
        }
    }

    /// VoiceOver says it at once (assertive) rather than when idle.
    public var assertive: Bool { style == .err }
}

/// A page confirm (`_ktConfirm`), forwarded while a native screen covers the page.
public struct ConfirmRequest: Equatable, Sendable {
    public enum Tone: Equatable, Sendable {
        /// Red: the page's default confirm style.
        case danger
        case accent
        case neutral
        case other(String)
    }

    public var id: String
    public var title: String
    public var body: String?
    public var confirm: String
    public var cancel: String
    public var tone: Tone

    public init(id: String, title: String, body: String?, confirm: String?, cancel: String?, tone: String?) {
        self.id = id
        self.title = title
        self.body = body.flatMap { $0.isEmpty ? nil : $0 }
        self.confirm = confirm.flatMap { $0.isEmpty ? nil : $0 } ?? "Confirm"
        self.cancel = cancel.flatMap { $0.isEmpty ? nil : $0 } ?? "Cancel"
        switch tone {
        case nil, "", "danger": self.tone = .danger
        case "accent": self.tone = .accent
        case "neutral": self.tone = .neutral
        case let t?: self.tone = .other(t)
        }
    }

    public func answer(_ yes: Bool) -> Intent { .confirm(id: id, yes: yes) }
}

/// A line for the shell's log (subsystem app.kt.trainer).
public struct LogLine: Equatable, Sendable {
    public var text: String
    public var level: String?

    public init(text: String, level: String?) {
        self.text = text
        self.level = level
    }
}
