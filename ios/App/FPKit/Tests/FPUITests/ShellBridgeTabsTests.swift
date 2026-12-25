#if os(iOS)
import Combine
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// One scene of the tab root's cases, built as SceneDelegate builds it (H9): a ShellBridge of its own (its own folder and
/// defaults), `install(..., launch:)` deciding the root, then, for a tab root, a real RootTabController made, adopted and
/// set as the window's root inside the `tabs` section; else the web controller as the window's root. The web view is a
/// RecordingWebView (it logs every move out of its window), and VoiceOver's screen changes are recorded by what they
/// name, never holding it.
@available(iOS 26.0, *)
@MainActor
final class TabsScene {
    let bridge: ShellBridge
    let webView: RecordingWebView
    let web: StandInWebController
    let window: UIWindow
    /// A stand-in home the cases about the root's own behaviour put on it (`setHome` turns the Coach tab NATIVE on it);
    /// the page's `present coachHome` puts N's hub there instead (H10, test 34 on).
    let home = UIViewController()
    var installed = ShellInstall(screens: [], tabsRoot: false)
    var root: RootTabController?
    /// VoiceOver's screen changes: "web" (the web view), "top" (the Coach stack's top view), "view" (another), "nil".
    var posts: [String] = []
    /// The stand-in page loaded in the web view (`load`).
    var pageUp = false

    init(bridge: ShellBridge) {
        self.bridge = bridge
        let frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        webView = RecordingWebView(frame: frame)
        web = StandInWebController(webView: webView)
        web.loadViewIfNeeded()
        window = UIWindow(frame: frame)
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        home.view.backgroundColor = .systemTeal
    }

    var binding: ShellBridge.Binding? { bridge.binding }

    func post(_ arg: Any?, root: RootTabController?) {
        guard let v = arg as? UIView else { return posts.append("nil") }
        if v === webView { return posts.append("web") }
        if let root, v === root.coachSlot.nav.topViewController?.view { return posts.append("top") }
        posts.append("view")
    }

    /// The scene goes (`sceneDidDisconnect`): the bridge lets go, then the window does. The web view's moves out of the
    /// window from here on are no fault.
    func letGo() {
        bridge.sceneDisconnected(webView: webView)
        webView.live = false
        window.isHidden = true
        window.rootViewController = nil
    }
}

/// A weak reference, for the teardown case.
private final class Weak {
    weak var object: AnyObject?
    init(_ o: AnyObject?) { object = o }
}

/// ShellBridge with a live tab root (11-shell.md H7; contract 3.1, 3.3, 3.4, 3.6, 3.7, 4.3, 4.4, 7.1, 8.1, 8.4, 9, 15.2,
/// 15.3; delta 14.1): a real window, a real RootTabController and a stand-in page whose `FPScreens.call` records every
/// intent and answers as each case sets (`window.__how`), and whose `window._trovoOpen` records its argument
/// (PageLinkTests' page is the model). The root decision, `selectTab` and its funnel (no echo, I3), the owner's taps,
/// re-taps and strays (one `tabs.select` each), the refusals, `sheets` per document, `tabs.select` and `tabs.bar` as
/// state (restated once the link is idle, never resent), the TabsModel, deep links (the URL an argument, never source),
/// covered, the breaker's attribution, a hidden page on a web tab, the teardown that frees the root and the web view,
/// VoiceOver's screen change after the page's answer, and a busy page against a dead one (held timeouts, contract 4.4).
/// From test 14 on, 11-shell.md H8 (contract 1.4, 2.3, 3.2, 3.5, 3.6, 3.10, 4.2, 10.1, 10.3, 10.5, D17, D21, D32, I13,
/// I14): hello with `tabs` and the declines, the fallback and each of its triggers, the Coach tab's modes per scene, the
/// shell's switch, the status, the composer's words handed over, `status {refresh}`. Most of those cases put a stand-in
/// home on the root themselves (`root.setHome`); from test 34 on, 11-shell.md H10 (contract 1.4, 3.2, 3.6, 3.7, 5, 8.1,
/// 8.3, 8.4, 10.2, 15.2, I13): the page's `present coachHome` puts N's hub (ScreenHost's home on its CoachHomeStore) at
/// the Coach stack's root, its models decode inside `model coachHome@`, a reload keeps it on its last model until the
/// snapshot, undecodable ones trip it with the chat, `resume` holds a tap, the chat goes over it and comes back to it
/// with the markers and the toast anchor following, the drop and the teardown empty its store, and the key field's text
/// is in no report. Tests 42-43 (delta 17.13): the probe's hub press is an error under the shell's confirm, and the
/// probe hears the root's mode change and fallback under no funnel run. Test 44: the hub's ground takes the first
/// frame's room (contract 6.1). Test 45: the page's one pass from a WEB Coach tab pushes the chat over the hub. Test
/// 46 (H10's review): a hub model and the resync's snapshot are applied inside `model coachHome@`. A read that says the
/// page heard nothing waits for the link to go idle first (`linkIdle`). A wait that runs out ends its case (`expect`,
/// `timeOut`, `runSteps`: `WaitRanOut`) and every read of the page has a bound of its own (`evaluate`), so a stand-in
/// page that dies or stops answering costs a case one bound. Before, a case went on and ran every later wait to its
/// bound (test05b with its page's WebKit process killed just after hello: failed after 202.6 s on the Mac's bounds, 26
/// failure lines; CI's bounds are ten times the Mac's), and a read that never came back held it for good (the same
/// case with the process stopped: no progress until a 2-minute time allowance). Now the two end after 20.5 s and
/// 27.5 s (168 s with the process stopped under CI's bounds), each naming its wait.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeTabsTests: XCTestCase {
    private var base: URL!
    private var suites: [String] = []
    private var scenes: [TabsScene] = []

    /// Every piece a page in tabs mode names (contract 3.2).
    nonisolated private static let all = ["coachHome", "coach", "tabs"]
    /// How much longer a bound on time is on CI (as ScreenHostTests).
    private static let slack: Double = ProcessInfo.processInfo.environment["CI"] == nil ? 1 : 10
    /// How long a case waits for the shell's answer to a page message (`message`), times the CI factor: 30 s covers the
    /// shell's own longest timer before an answer (a `status {refresh:true}` waits up to 10 s for the policy file,
    /// `ShellBridge.refreshWait`), and times the CI factor it is 300 s, inside CI's 900 s a case. On 1 Dec, under a load
    /// near 400 on an erased simulator, test06 waited 27 minutes in an unbounded `message` and the allowance did not end it.
    private static let messageBound: Double = 30

    /// The stand-in page. `FPScreens.call` records `{name, args}` in `window.__got` and keeps the page's view of the
    /// selection (`__tab`, `__seq`: a `tabs.select` with a newer seq switches it, contract 4.3); it answers as
    /// `window.__how[name]` says: `ok` (the default), `never`, `fail:<code>`, `refuse:<why>`, `late:<ms>`, `held`, or an
    /// array of those taken one per call (then `ok`); `window.__silent` leaves every call unanswered. `held` answers when
    /// the case says so and not before (`window.__release(name)` answers every call of that name the page holds, oldest
    /// first, and says how many; `window.__held[name]` is what it holds): the late answer of a case that reads "not yet"
    /// before it, on no clock (`late:<ms>` under such a read is a race with whatever stalls the case: CI's test12 on 17
    /// Nov). An unanswered call's promise
    /// is kept in `window.__pending`: WebKit fails a call whose promise the page's garbage collector took ("Completion
    /// handler for function call is no longer reachable", a script error), where a page that does not answer must time
    /// out. `throw` throws (a script error); `window.__took` makes `screens.off` with a `draft` answer `took: true`, as
    /// the page does once it holds the words durably; `window.__json[name]` (a string) is answered as `{ok: true, json}`,
    /// as the page answers a snapshot. `_trovoOpen` records its argument in `window.__opened`.
    static let page = """
        <!doctype html><meta charset="utf-8"><title>fp</title><script>
        window.__got = []; window.__opened = []; window.__how = {}; window.__silent = false; window.__pending = []; window.__took = false;
        window.__json = {}; window.__held = {};
        window.__never = function () { var p = new Promise(function () {}); window.__pending.push(p); return p; };
        window.__release = function (name) {
          var held = window.__held[name] || [];
          window.__held[name] = [];
          for (var i = 0; i < held.length; i++) held[i]();
          return held.length;
        };
        window.__tab = 'log'; window.__seq = 0;
        window.FPScreens = { v: 1, call: function (name, args) {
          args = args || {};
          window.__got.push({ name: name, args: JSON.parse(JSON.stringify(args)) });
          if (name === 'tabs.select' && typeof args.seq === 'number' && args.seq > window.__seq) {
            window.__seq = args.seq; window.__tab = args.tab;
          }
          if (window.__silent) return window.__never();
          var plan = window.__how[name], how = 'ok';
          if (Array.isArray(plan)) { how = plan.length ? plan.shift() : 'ok'; } else if (typeof plan === 'string') { how = plan; }
          var reply = name === 'tabs.select' ? { ok: true, tab: window.__tab } : name === 'ping' ? { ok: true, v: 1 }
            : name === 'screens.off' && args.draft != null && window.__took ? { ok: true, took: true }
            : typeof window.__json[name] === 'string' ? { ok: true, json: window.__json[name] } : { ok: true };
          if (how === 'never') return window.__never();
          if (how === 'throw') throw new Error('thrown by the stand-in page');
          if (how.indexOf('fail:') === 0) return Promise.resolve({ ok: false, error: how.slice(5) });
          if (how.indexOf('refuse:') === 0) return Promise.resolve({ ok: false, error: how.slice(7) });
          if (how.indexOf('late:') === 0) {
            var ms = Number(how.slice(5));
            return new Promise(function (resolve) { setTimeout(function () { resolve(reply); }, ms); });
          }
          if (how === 'held') {
            var waiting = new Promise(function (resolve) {
              (window.__held[name] = window.__held[name] || []).push(function () { resolve(reply); });
            });
            window.__pending.push(waiting);
            return waiting;
          }
          return Promise.resolve(reply);
        } };
        window._trovoOpen = function (url) { window.__opened.push(String(url)); return true; };
        </script>
        """

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
                          "the tab root exists only on iOS 26 and later (D39)")
        try await WebKitWarmUp.ensure()
        base = FileManager.default.temporaryDirectory.appendingPathComponent("fpshell-tabs-\(UUID().uuidString)", isDirectory: true)
        suites = []
        scenes = []
    }

    override func tearDown() async throws {
        #if DEBUG
        ShellProbe.shared = nil   // the tests' probe of the probe cases (29-33)
        #endif
        for s in scenes { s.letGo() }
        scenes = []
        for suite in suites { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        suites = []
        if let base { try? FileManager.default.removeItem(at: base) }
    }

    // MARK: Helpers

    /// Where a bridge keeps its book, switches, counters and the composer's words: a new bridge on the same home is the
    /// next launch.
    private struct Home {
        let folder: URL
        let defaults: UserDefaults
    }

    private func makeHome() -> Home {
        let suite = "fp.shell.tabs.tests.\(UUID().uuidString)"
        suites.append(suite)
        return Home(folder: base.appendingPathComponent(UUID().uuidString, isDirectory: true), defaults: UserDefaults(suiteName: suite)!)
    }

    /// A build 61 bridge (a new home unless one is given), on iOS 27, the app in use. `net`: the WAITING Coach tab's net;
    /// a minute (times the CI factor: a case on a shared runner can run past one) unless a case is about it
    /// (`ShellBridge.coachNetSeconds`, 3 s), since the stand-in page never declares `coachHome` and the cases before
    /// H8's would otherwise see the tab turn WEB under them. `linkConfig`: no hello
    /// deadline to speak of (`ShellBridgeTests.patient`) unless a case is about it (test 17): `load` gives the stand-in
    /// page up to 100 s on CI, and a hello said 15 s after its document started is late: every piece tripped, the root
    /// fallen back `no-hello`, no `tabs.select` for a tap and `selectTab` refused `off` (test 2's four lines in CI's run
    /// 42522381728; a hello said 16 s after the load gives the same four).
    private func makeBridge(home: Home? = nil, linkConfig: LinkState.Config = ShellBridgeTests.patient, net: TimeInterval? = nil,
                            binary: [String] = ShellBridgeTests.build61) -> ShellBridge {
        let h = home ?? makeHome()
        let b = ShellBridge(defaults: h.defaults, folder: h.folder, shellBuild: binary == ShellBridgeTests.build61 ? "61" : "65", binary: binary, linkConfig: linkConfig)
        b.osMajor = { 27 }
        b.appActive = { true }
        b.coachNetSeconds = net ?? 60 * Self.slack
        return b
    }

    /// The root decision a scene connect makes for `page` (H9's install, no page loaded): whether it builds a tab root.
    private func decidesTabRoot(_ bridge: ShellBridge, page: String = "P1") -> Bool {
        let s = TabsScene(bridge: bridge)
        scenes.append(s)
        return bridge.install(webView: s.webView, presenter: s.web, pageBuild: page,
                              launch: ShellLaunch(tabRootAllowed: true, first: "log", barGuess: (83, 34))).tabsRoot
    }

    /// A scene as SceneDelegate builds it (H9), its page loaded and, unless `hello` is nil, linked with those screens.
    /// `flag`: the App's `window.__FP_SHELL` script goes in after the install, as `capacitorDidLoad` adds it. `room`: the
    /// first frame's (the root's look before any TabsModel, contract 6.1). `built` runs once the root is the window's,
    /// before the page is asked for: a read there has no document's clock running under it (test 17's hello deadline
    /// runs from the document's start, through however long the load takes).
    private func scene(first: String = "log", allowed: Bool = true, hello screens: [String]? = ShellBridgeTabsTests.all,
                       bridge: ShellBridge? = nil, flag: Bool = false, room: Room = .heavyweight,
                       built: ((TabsScene) -> Void)? = nil) async throws -> TabsScene {
        let s = TabsScene(bridge: bridge ?? makeBridge())
        scenes.append(s)
        let launch = ShellLaunch(tabRootAllowed: allowed, first: first, barGuess: RootTabController.predicted(screen: s.window.bounds.size))
        s.installed = s.bridge.install(webView: s.webView, presenter: s.web, pageBuild: "P1", launch: launch)
        if flag {
            let f = ShellFlag(contract: s.bridge.shell, screens: s.installed.screens, tabs: s.installed.tabsRoot ? launch.flag : nil)
            s.webView.configuration.userContentController.addUserScript(WKUserScript(source: f.script, injectionTime: .atDocumentStart,
                                                                                     forMainFrameOnly: true))
        }
        if s.installed.tabsRoot {
            s.bridge.section("tabs") {
                let root = RootTabController(web: s.web, webView: s.webView, first: first, look: TabsModel.defaults(for: room))
                root.postScreenChanged = { [weak s, weak root] arg in s?.post(arg, root: root) }
                s.root = root
                s.bridge.adopt(root: root)
                s.window.rootViewController = root
                s.window.makeKeyAndVisible()
                root.view.layoutIfNeeded()
            }
        } else {
            s.window.rootViewController = s.web
            s.window.makeKeyAndVisible()
        }
        built?(s)
        try await load(s)
        if let screens { try await hello(s, screens) }
        return s
    }

    /// Loads the stand-in page as a new document (the one before it, if any, is marked, so its FPScreens is not taken for
    /// the new one's).
    private func load(_ s: TabsScene) async throws {
        _ = await evaluate(s, "window.__fpOld = true; 0")
        s.webView.loadHTMLString(Self.page, baseURL: URL(string: "https://fp.test/"))
        let deadline = Date().addingTimeInterval(10 * Self.slack)
        while Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
            let ready = "typeof window.FPScreens === 'object' && typeof window.__fpOld === 'undefined'"
            if !s.webView.isLoading, await evaluate(s, ready) as? Bool == true {
                s.pageUp = true
                return
            }
        }
        throw PageDidNotLoad()
    }

    /// A script's answer, out of WebKit's completion handler (the main thread's, as the case is).
    private final class Answer: @unchecked Sendable {
        let value: Any?
        init(_ value: Any?) { self.value = value }
    }

    /// Every script the case runs in a stand-in page goes through here, with a bound of its own: nil when the page has
    /// not answered within `seconds` (times the CI factor), as when the script fails. A page whose WebKit process is
    /// alive but never answers (stopped or stalled; `kill -STOP` on the simulator's WebContent stands for it) otherwise
    /// held the case for good: `until` checks its deadline only between reads, so one read that never came back outlived
    /// every bound, and only the CI job's own limit ended it (run 44197214428 on 17 Nov was cut at 40 minutes, the case
    /// not named; unproven that this was why). A script whose read ran out still runs once the page answers again, after
    /// whatever the case asked since: by then the case has failed (`expect`, `timeOut`) or is about to.
    private func evaluate(_ s: TabsScene, _ script: String, within seconds: Double = 5) async -> Any? {
        let answer = await withCheckedContinuation { (c: CheckedContinuation<Answer, Never>) in
            var open = true   // the main thread's alone: the answer and the timer both come there
            s.webView.evaluateJavaScript(script) { value, error in
                guard open else { return }
                open = false
                c.resume(returning: Answer(error == nil ? value : nil))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds * Self.slack) {
                guard open else { return }
                open = false
                c.resume(returning: Answer(nil))
            }
        }
        return answer.value
    }

    @discardableResult
    private func hello(_ s: TabsScene, _ screens: [String] = ShellBridgeTabsTests.all, boot: String = "b1") async throws -> [String: Any] {
        try await message(s, "hello", ["v": 1, "page": "P1", "screens": screens, "boot": boot]).get()
    }

    /// The shell's answer to a page message, a bounded wait (`messageBound`, times the CI factor, polled by `until`): an
    /// answer that never comes fails the case with `never: the shell's answer to <method>` and the waits' bracket, and
    /// answers `WaitRanOut`, so `.get()` throws and the case ends as a wait that ran out. Never call it inside a wait's
    /// condition: two polled waits at once share one watchdog.
    private func message(_ s: TabsScene, _ method: String, _ options: [String: Any],
                         file: StaticString = #filePath, line: UInt = #line) async -> Result<[String: Any], Error> {
        if let answer = await answered(method, within: Self.messageBound, line: line, {
            s.bridge.pageMessage(method, options: options, webView: s.webView, done: $0)
        }) { return answer }
        XCTFail(Self.unanswered(method) + (await silentPages()) + waitBracket, file: file, line: line)
        return .failure(WaitRanOut())
    }

    /// The answer `send` hands its completion, waited for by `until` for `seconds` (times the CI factor); nil when none
    /// came in time (or the wait was cancelled), `lastWait` then holding the wait's record. An answer after the bound
    /// fills a box nobody reads.
    private func answered(_ method: String, within seconds: Double, line: UInt,
                          _ send: (@escaping (Result<[String: Any], Error>) -> Void) -> Void) async -> Result<[String: Any], Error>? {
        final class Box { var result: Result<[String: Any], Error>? }   // the main thread's alone
        let box = Box()
        send { box.result = $0 }
        _ = try? await until(seconds, "the shell's answer to \(method)", line: line) { box.result != nil }
        return box.result
    }

    /// The failure line's words for a shell answer that never came (`message`).
    private static func unanswered(_ method: String) -> String { "never: the shell's answer to \(method)" }

    /// `sheets {open}`'s answered bar.
    private func sheets(_ s: TabsScene, open: Bool, file: StaticString = #filePath, line: UInt = #line) async throws -> [String: Int] {
        let answer = try await message(s, "sheets", ["open": open], file: file, line: line).get()
        return try XCTUnwrap(answer["bar"] as? [String: Int], "sheets' answer carries the bar", file: file, line: line)
    }

    /// Keeps the page's main thread busy until `end`, read on the clock the page and this process share, however late the
    /// page starts the script: it goes to the page before anything asked after this returns (sent at once), so the calls
    /// queued behind it run only once the page is free.
    private func busy(_ s: TabsScene, until end: Date) {
        let ms = Int((end.timeIntervalSince1970 * 1000).rounded())
        s.webView.evaluateJavaScript("(function () { while (Date.now() < \(ms)) {} })(); 0", completionHandler: nil)
    }

    /// The refusal's words, or nil when the message was answered.
    private func refusal(_ s: TabsScene, _ method: String, _ options: [String: Any]) async -> String? {
        if case .failure(let e) = await message(s, method, options) { return String(describing: e) }
        return nil
    }

    /// The code the page reads: the text before the first `:` (contract 3.1).
    private func code(_ refusal: String?) -> String? {
        refusal.flatMap { $0.split(separator: ":", maxSplits: 1).first.map(String.init) }
    }

    /// One `FPScreens.call` the page received.
    private struct Call {
        let name: String
        let args: [String: Any]
        var tab: String? { args["tab"] as? String }
        var seq: Int? { (args["seq"] as? NSNumber)?.intValue }
        var again: Bool? { args["again"] as? Bool }
        var on: Bool? { args["on"] as? Bool }
        var h: Int? { (args["h"] as? NSNumber)?.intValue }
        var safe: Int? { (args["safe"] as? NSNumber)?.intValue }
        var rev: Int? { (args["rev"] as? NSNumber)?.intValue }
    }

    private func got(_ s: TabsScene) async -> [Call] {
        guard let text = await evaluate(s, "JSON.stringify(window.__got || [])") as? String,
              let list = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [[String: Any]] else { return [] }
        return list.map { Call(name: $0["name"] as? String ?? "", args: $0["args"] as? [String: Any] ?? [:]) }
    }

    private func calls(_ s: TabsScene, _ name: String) async -> [Call] { await got(s).filter { $0.name == name } }

    private func opened(_ s: TabsScene) async -> [String] {
        (await evaluate(s, "window.__opened") as? [String]) ?? []
    }

    private func js(_ s: TabsScene, _ expression: String) async -> Any? {
        await evaluate(s, expression)
    }

    /// How the page answers `name` from now on: one word, or one per call.
    private func setHow(_ s: TabsScene, _ name: String, _ how: Any) async {
        let data = try! JSONSerialization.data(withJSONObject: [how])
        let json = String(decoding: data, as: UTF8.self).dropFirst().dropLast()
        _ = await js(s, "window.__how[\(Self.jsString(name))] = \(json); 0")
    }

    private static func jsString(_ s: String) -> String {
        String(decoding: try! JSONSerialization.data(withJSONObject: [s]), as: UTF8.self).dropFirst().dropLast().description
    }

    /// Waits until the page holds one `name` (`held`): it has the intent and has not answered it, and does not until
    /// `release`. A "not yet" read after this races no answer, however long the machine stalls the case (with the
    /// link's own clock out of the way: `noClock`).
    private func pageHolds(_ s: TabsScene, _ name: String, file: StaticString = #filePath, line: UInt = #line) async throws {
        let count = "(window.__held[\(Self.jsString(name))] || []).length"
        try await expect("\(name) in the page, held", within: 15, file: file, line: line) { await self.js(s, count) as? Int == 1 }
    }

    /// The page answers the `name` it holds, now (`window.__release`): the case's own late answer.
    private func release(_ s: TabsScene, _ name: String, file: StaticString = #filePath, line: UInt = #line) async {
        let answered = await js(s, "window.__release(\(Self.jsString(name)))") as? Int
        XCTAssertEqual(answered, 1, "the page held one \(name) to answer", file: file, line: line)
    }

    /// Polls every 20 ms until `ok` holds; false if it never did within `timeout` (times the CI factor). The loop is
    /// `WaitProbe.poll`'s (WaitDiagnostics.swift): the same reads, deadline (Date()) and sleep as before, with each poll
    /// stamped on three clocks and the main thread watched while it runs, so a wait that runs out can say what it saw
    /// (`lastWait.bracket`). `what` and `line` only name the wait in the watchdog's FPWATCH lines.
    private func until(_ timeout: Double = 4, _ what: String = "until", line: UInt = #line, _ ok: () async -> Bool) async throws -> Bool {
        let record = try await WaitProbe.poll(for: timeout * Self.slack, test: name, words: what, line: line,
                                              host: { [unowned self] in self.hostState() }, ok)
        lastWait = record
        return record.passed
    }

    /// What the newest wait saw (`until`): its bracket follows the words of a wait that ran out.
    private var lastWait: WaitRecord?
    private var waitBracket: String { lastWait.map { " " + $0.bracket } ?? "" }

    /// The screen host's state for a wait that ran out, read at its deadline: the newest scene with a binding.
    private func hostState() -> String {
        guard let b = scenes.last(where: { $0.binding != nil })?.binding else { return "host: none" }
        return WaitText.host(b.screens.describe(), pending: b.pageLink.pending, inFlight: b.pageLink.inFlightName)
    }

    private func sleep(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    /// The owner's tap as UIKit makes it: `shouldSelect` on the tab's slot, which answers false.
    private func tap(_ s: TabsScene, _ tab: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let root = s.root, let i = ShellTabs.ids.firstIndex(of: tab) else { return XCTFail("no tab root", file: file, line: line) }
        XCTAssertFalse(root.tabBarController(root, shouldSelect: root.slots[i]), "shouldSelect answers false", file: file, line: line)
    }

    /// The bar frame's cover of the web view's bottom edge, measured here (contract 7.1).
    private func cover(_ s: TabsScene) -> Int {
        guard let root = s.root else { return 0 }
        let f = root.tabBar.convert(root.tabBar.bounds, to: s.webView)
        return Int(max(0, s.webView.bounds.maxY - f.minY).rounded())
    }

    private func failures(_ s: TabsScene, _ piece: String) -> Int { s.binding?.link.book.screens[piece]?.failures ?? 0 }

    /// The coach fixture as this boot's model JSON.
    private func coachModelJSON(boot: String = "b1", rev: Int) throws -> String {
        let url = CoachFixtures.coachDir.appendingPathComponent("heavyweight-chat.json")
        var o = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        o["boot"] = boot
        o["rev"] = rev
        return String(decoding: try JSONSerialization.data(withJSONObject: o), as: UTF8.self)
    }

    /// A CoachHomeModel as the page builds it (contract 6.2): the hub, or the connect screen, with this boot, rev and
    /// `resume`.
    private func homeJSON(boot: String = "b1", rev: Int, resume: Bool = false, connect: Bool = false) throws -> String {
        let base = connect ? CoachHomeViewTests.connectJSON() : CoachHomeViewTests.hubJSON()
        var o = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(base.utf8)) as? [String: Any])
        o["boot"] = boot
        o["rev"] = rev
        o["resume"] = resume
        return String(decoding: try JSONSerialization.data(withJSONObject: o), as: UTF8.self)
    }

    /// The page's declaration of the native Coach tab as `_fpSync` makes it: the hub's model first, then `present
    /// coachHome`, each answered.
    private func presentHome(_ s: TabsScene, rev: Int, resume: Bool = false, connect: Bool = false) async throws {
        let json = try homeJSON(rev: rev, resume: resume, connect: connect)
        _ = try await message(s, "model", ["screen": "coachHome", "rev": rev, "json": json]).get()
        _ = try await message(s, "present", ["screen": "coachHome"]).get()
    }

    /// A marker file's state byte now (`SectionMarker.inside` or `.outside`; nil without the file), by its name.
    private func markerByte(_ s: TabsScene, _ name: String) -> UInt8? {
        (try? Data(contentsOf: s.bridge.folder.appendingPathComponent(name)))?.last
    }

    /// The screens' crash markers on disk now (`presenting.*.marker`), as lines.
    private func presenting(_ s: TabsScene) -> [String] {
        let folder = s.bridge.folder
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasPrefix("presenting.") }.sorted().compactMap {
            (try? String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// The first view of `type` under `v`, depth first.
    private static func find<T: UIView>(_ type: T.Type, in v: UIView) -> T? {
        if let t = v as? T { return t }
        for sub in v.subviews { if let t = find(type, in: sub) { return t } }
        return nil
    }

    /// A TabsModel as the page builds it (contract 6.1).
    private func tabsModelJSON(rev: Int, room: String, paper: Bool, tint: String, idle: String, titles: [String: String]) -> String {
        let items: [[String: Any]] = ShellTabs.ids.map { id in
            let t = titles[id] ?? id.capitalized
            return ["id": id, "title": t, "a11y": t + " tab"]
        }
        let o: [String: Any] = ["v": 1, "rev": rev, "boot": "b1", "room": room, "paper": paper, "tint": tint, "idle": idle, "items": items]
        return String(decoding: try! JSONSerialization.data(withJSONObject: o), as: UTF8.self)
    }

    /// A colour as the page writes it (`#rrggbb`).
    private func css(_ c: UIColor?) -> String? {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard let c, c.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        func hex(_ v: CGFloat) -> String { String(format: "%02x", Int((max(0, min(1, v)) * 255).rounded())) }
        return "#" + hex(r) + hex(g) + hex(b)
    }

    /// A wait that ran out: its case ends there (`expect`, `timeOut`). The failure line before it says which wait.
    private struct WaitRanOut: Error, CustomStringConvertible {
        var description: String { "a wait ran out and the case ends there (the failure line before this one says which)" }
    }

    /// Waits until `ok` holds; when it never did in time, fails the case with `what` (read then) and ends it
    /// (`WaitRanOut`). A case that went on had each later wait run to its own bound first, ten times the Mac's on CI,
    /// for a page or a link that was no longer where the case needed it.
    private func expect(_ what: @autoclosure () -> String, within timeout: Double = 4, file: StaticString = #filePath, line: UInt = #line,
                        _ ok: () async -> Bool) async throws {
        if try await until(timeout, what(), line: line, ok) { return }
        let bracket = waitBracket
        XCTFail("never: " + what() + (await silentPages()) + bracket, file: file, line: line)
        throw WaitRanOut()
    }

    /// For a wait that ran out: says so when a scene's stand-in page is no longer there to answer (its `FPScreens` gone
    /// with a web process WebKit started over, or no answer to a script in 5 s). The case fails either way (a page that
    /// stops answering is what `tabs` trips on, and the case cannot tell a machine that took the page's process from a
    /// shell that stalled it), but its line then names the likelier cause on a shared runner. CI run 42522381728's
    /// test02 was first read as such a page: it was a hello said after the link's deadline (`ShellBridgeTests.patient`),
    /// and "Client not entitled" only the last error the test host's throw hook had seen (ThrownErrors.swift).
    private func silentPages() async -> String {
        for s in scenes where s.pageUp && s.webView.live {
            if !(await pageAnswers(s)) {
                return " (the stand-in page is gone or no longer answers: its WebKit process ended or stalled, the machine's doing unless the case stalls it)"
            }
        }
        return ""
    }

    private func pageAnswers(_ s: TabsScene, within seconds: Double = 5) async -> Bool {
        await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            var open = true   // the main thread's alone: the answer and the timer both come there
            s.webView.evaluateJavaScript("typeof window.FPScreens === 'object'") { value, _ in
                guard open else { return }
                open = false
                c.resume(returning: value as? Bool == true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                guard open else { return }
                open = false
                c.resume(returning: false)
            }
        }
    }

    /// Before a read that says the page heard nothing (more): the link idle (nothing queued for the page and none on its
    /// way: PageLink sends one intent at a time, so one queued behind a slow one could reach the page after the read) and
    /// ScreenHost's queue idle. The fixed sleep in front of it stays as a lower bound for what is sent a turn later.
    private func linkIdle(_ s: TabsScene, file: StaticString = #filePath, line: UInt = #line) async throws {
        let b = try XCTUnwrap(s.binding, "a binding", file: file, line: line)
        try await expect("the link idle", within: 10, file: file, line: line) {
            b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false
        }
    }

    /// For a case that makes its timeouts by hand (`timeOut`): the link's own clock out of the way (2 s -> 2 min), so
    /// nothing times out but what the case times out. A clock scaled down instead (0.1: 0.2 s) is as short for every
    /// answer the case waits for, the confirming ping's and the answered restate's included, and a loaded machine lets
    /// those run out too: GitHub's runners did (a ping answered 130 ms after its 0.2 s, counted with its hold; two such
    /// trip `tabs`).
    private static let noClock: Double = 60

    /// The page lets the `name` now in the link time out. Once the page has it (sent, the newest of its kind in
    /// `window.__got`, unanswered) its timeout comes at once (`PageLink.timeOutInFlight`): no clock to wait for and
    /// none to race. Fails the case and ends it (`WaitRanOut`) when no intent of that name reaches the page in time.
    private func timeOut(_ s: TabsScene, _ name: String, file: StaticString = #filePath, line: UInt = #line) async throws {
        let link = try XCTUnwrap(s.binding, "a binding", file: file, line: line).pageLink
        var sent = 0, inPage = 0
        let ready = try await until(15, "\(name) in the page, unanswered", line: line) {
            inPage = await self.calls(s, name).count
            // read after the page's answer, in the turn the timeout is made in: the link as it is now
            guard link.inFlightName == name, let boot = link.boot else { return false }
            sent = link.records.filter { $0.name == name && $0.boot == boot && $0.sent }.count
            return inPage == sent
        }
        guard ready else {
            let bracket = waitBracket
            XCTFail("never: \(name) in the page, unanswered (in the link: \(link.inFlightName ?? "none"), sent \(sent), in the page \(inPage))"
                        + (await silentPages()) + bracket, file: file, line: line)
            throw WaitRanOut()
        }
        XCTAssertTrue(link.timeOutInFlight(name), "\(name) was in the page", file: file, line: line)
    }

    // MARK: 0. The root decision

    /// `install(..., launch:)` decides the root before the page loads (contract 2.2): a tab root iff the scene allows one
    /// and `tabs` passes its own checks (the OS, the shell's switch, the policy), with the tab root's screens; else the
    /// classic root and 60's overlay chat. `adopt` binds only a tab-root decision, attaches the Coach tab's stack and
    /// gives `describe()` the root.
    func test00InstallDecidesTheRootAndAdoptTakesOnlyATabRootDecision() async throws {
        let launch = ShellLaunch(tabRootAllowed: true, first: "progress", barGuess: (83, 34))
        XCTAssertEqual(launch.flag, TabsFlag(selected: "progress", h: 83, safe: 34), "the flag's tabs for H9")
        /// A new bridge (set up by `setUp`) installed on a scene's web view, no window root, no page.
        func decide(_ l: ShellLaunch?, _ setUp: (ShellBridge) throws -> Void) throws -> (ShellInstall, TabsScene) {
            let b = makeBridge()
            try setUp(b)
            let s = TabsScene(bridge: b)
            scenes.append(s)
            return (b.install(webView: s.webView, presenter: s.web, pageBuild: "P1", launch: l), s)
        }
        XCTAssertEqual(try decide(launch) { _ in }.0, ShellInstall(screens: ["coach", "coachHome", "tabs"], tabsRoot: true))
        let classic = ShellInstall(screens: ["coach"], tabsRoot: false)
        XCTAssertEqual(try decide(ShellLaunch(tabRootAllowed: false, first: "log", barGuess: (83, 34))) { _ in }.0, classic, "not allowed")
        XCTAssertEqual(try decide(nil) { _ in }.0, classic, "no launch values")
        XCTAssertEqual(try decide(launch) { $0.osMajor = { 18 } }.0, classic, "iOS 18 (D39)")
        XCTAssertEqual(try decide(launch) { b in
            try FileManager.default.createDirectory(at: b.folder, withIntermediateDirectories: true)
            try Data(#"{"tabs":false}"#.utf8).write(to: b.folder.appendingPathComponent("switches.json"))
        }.0, classic, "the shell's switch")
        XCTAssertEqual(try decide(launch) { $0.environment.policy = { Policy(screens: ["tabs": .off]) } }.0, classic, "the policy")
        let old = makeBridge()
        let os = TabsScene(bridge: old)
        scenes.append(os)
        XCTAssertEqual(old.install(webView: os.webView, presenter: os.web, pageBuild: "P1"), ["coach"], "the three-argument install: classic")

        // a classic decision is never adopted (its flag has no tabs): the root made over its web view (no window) is not
        let (decided, c) = try decide(nil) { _ in }
        XCTAssertFalse(decided.tabsRoot)
        let unwanted = RootTabController(web: c.web, webView: c.webView, first: "log", look: TabsModel.defaults(for: .heavyweight))
        c.bridge.adopt(root: unwanted)
        XCTAssertEqual(c.binding?.link.tabsRoot, false)
        XCTAssertNil(c.binding?.tabRoot)
        XCTAssertEqual(c.binding?.screens.stackAttached, false)
        XCTAssertEqual((c.bridge.describe()["root"] as? [String: Any])?["kind"] as? String, "classic")
        let off = await refusal(c, "selectTab", ["tab": "progress"])
        XCTAssertEqual(off, "off: no live tab root")

        // a tab-root decision: adopted, the link on the tab root's rule, the chat's host the Coach tab's stack
        let s = try await scene(first: "settings", hello: nil)
        let root = try XCTUnwrap(s.root)
        XCTAssertEqual(s.installed, ShellInstall(screens: ["coach", "coachHome", "tabs"], tabsRoot: true))
        XCTAssertEqual(s.binding?.link.tabsRoot, true)
        XCTAssertEqual(s.binding?.screens.stackAttached, true)
        let d = try XCTUnwrap(s.bridge.describe()["root"] as? [String: Any])
        XCTAssertEqual(d["kind"] as? String, "tabs")
        XCTAssertEqual(d["selected"] as? String, "settings")
        XCTAssertEqual(root.selected, "settings")
        // a second root for the same web view is not adopted
        let second = RootTabController(web: UIViewController(), webView: s.webView, first: "log", look: TabsModel.defaults(for: .lime))
        s.bridge.adopt(root: second)
        XCTAssertTrue(s.binding?.tabRoot === root)
        // hello negotiates on the tab root's rule; the status's gate reads the live root
        let h = try await hello(s)
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "tabs"])
        let st = try await message(s, "status", [:]).get()
        let tabs = try XCTUnwrap((st["screens"] as? [String: Any])?["tabs"] as? [String: Any])
        XCTAssertEqual(tabs["on"] as? Bool, true)
        XCTAssertEqual(tabs["live"] as? Bool, true)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: s.webView), 0, "the web view never left its window")
    }

    // MARK: 1. selectTab

    /// Contract 3.3, I3: `selectTab` runs the funnel at once and answers `{tab, seq}`, from the document's start (before
    /// hello) on; the selected tab moves nothing and answers the current seq; nothing goes back to the page for it.
    func test01SelectTabRunsTheFunnelAnswersTabAndSeqAndSendsNothingBack() async throws {
        let s = try await scene(first: "log", hello: nil)
        let root = try XCTUnwrap(s.root)
        var a = try await message(s, "selectTab", ["tab": "progress"]).get()
        XCTAssertEqual(a["tab"] as? String, "progress")
        XCTAssertEqual(a["seq"] as? Int, 1)
        XCTAssertEqual(root.selected, "progress", "before hello")
        XCTAssertEqual(root.funnelRuns.last?.source, .page(intent: nil))
        a = try await message(s, "selectTab", ["tab": "coach", "intent": "chat"]).get()
        XCTAssertEqual(a["tab"] as? String, "coach")
        XCTAssertEqual(a["seq"] as? Int, 2)
        XCTAssertEqual(root.funnelRuns.last?.source, .page(intent: "chat"), "the intent reaches the funnel (the hold's hint)")
        try await hello(s)
        a = try await message(s, "selectTab", ["tab": "log"]).get()
        XCTAssertEqual(a["tab"] as? String, "log")
        XCTAssertEqual(a["seq"] as? Int, 3)
        let runs = root.funnelRuns.count
        a = try await message(s, "selectTab", ["tab": "log"]).get()
        XCTAssertEqual(a["tab"] as? String, "log", "the selected tab: nothing moves")
        XCTAssertEqual(a["seq"] as? Int, 3, "and the current seq")
        XCTAssertEqual(root.funnelRuns.count, runs)
        try await sleep(0.3)
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 0, "no tabs.select for a page selection (I3)")
        XCTAssertEqual(s.binding?.pageLink.records.filter { $0.name == "tabs.select" }.count, 0)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: s.webView), 0)
    }

    // MARK: 2. Taps, re-taps, strays

    /// Contract 8.1 step 5, T-G12: a tap sends one `tabs.select {tab, seq}`; a re-tap the next seq with `again: true`; a
    /// stray one (counted for About); the page's own selection none.
    func test02ATapARetapAndAStraySendOneTabsSelectEachAndAPageSelectionNone() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        tap(s, "progress")
        try await expect("the tap's tabs.select") { await self.calls(s, "tabs.select").count == 1 }
        tap(s, "progress")
        try await expect("the re-tap's tabs.select") { await self.calls(s, "tabs.select").count == 2 }
        root.selectedIndex = ShellTabs.ids.firstIndex(of: "settings")!   // a stray: counted, redirected
        try await expect("the stray's tabs.select") { await self.calls(s, "tabs.select").count == 3 }
        let a = try await message(s, "selectTab", ["tab": "log"]).get()
        XCTAssertEqual(a["seq"] as? Int, 4)
        try await sleep(0.3)
        let sel = await calls(s, "tabs.select")
        XCTAssertEqual(sel.map(\.tab), ["progress", "progress", "settings"], "one per tap, re-tap and stray; none for the page's")
        XCTAssertEqual(sel.map(\.seq), [1, 2, 3])
        XCTAssertEqual(sel.map(\.again), [nil, true, nil], "again only on the re-tap")
        XCTAssertEqual(root.selected, "log")
        XCTAssertEqual(root.strays, 1)
        XCTAssertEqual(s.bridge.launchCounts.strays, 1, "the stray counted for About")
        XCTAssertEqual(s.bridge.counters.strays.total, 1)
        let st = try await message(s, "status", [:]).get()
        let strays = (st["counters"] as? [String: Any])?["strays"] as? [String: Any]
        XCTAssertEqual(strays?["launch"] as? Int, 1)
        XCTAssertEqual(strays?["total"] as? Int, 1)
        XCTAssertEqual(s.binding?.pageLink.records.filter { $0.name == "tabs.select" }.map(\.outcome), ["done", "done", "done"], "each sent once")
    }

    // MARK: 3. Refusals

    /// Contract 3.1, 3.6: every refusal new in 61 reads `<code>: <words>`: `off` with no live tab root, `bad-tab`,
    /// `not-presentable` for the bar and (without a live root) the Coach tab, `not-native` for the chat off a NATIVE Coach
    /// tab (WAITING or WEB); build 60's words for a piece not live and for a present with no model (the Coach tab's under a
    /// live root, H10: its model goes first); `dismiss tabs` answered under a classic root (under a live one it is the
    /// fallback: test 19).
    func test03RefusalsCarryTheirCode() async throws {
        // a classic root
        let c = try await scene(allowed: false, hello: ["coach"])
        XCTAssertNil(c.root)
        var why = await refusal(c, "selectTab", ["tab": "progress"])
        XCTAssertEqual(why, "off: no live tab root")
        why = await refusal(c, "sheets", ["open": true])
        XCTAssertEqual(why, "off: no live tab root")
        why = await refusal(c, "present", ["screen": "tabs"])
        XCTAssertEqual(why, "not-presentable: tabs is never presented")
        why = await refusal(c, "present", ["screen": "coachHome"])
        XCTAssertEqual(why, "not-presentable: coachHome needs a live tab root")
        _ = try await message(c, "dismiss", ["screen": "tabs"]).get()
        XCTAssertEqual(c.binding?.link.liveScreens, ["coach"], "dismiss tabs changes nothing under a classic root")

        // a live tab root
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        why = await refusal(s, "selectTab", ["tab": "home"])
        XCTAssertEqual(why, "bad-tab: home is not one of log, progress, coach, settings")
        XCTAssertEqual(root.selected, "log")
        why = await refusal(s, "present", ["screen": "tabs"])
        XCTAssertEqual(why, "not-presentable: tabs is never presented")
        why = await refusal(s, "present", ["screen": "coachHome"])
        XCTAssertEqual(why, "no coachHome model to open on", "a live root: build 60's check, the model first (contract 3.6)")
        XCTAssertEqual(root.coachMode, .waiting, "nothing presented")
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        XCTAssertEqual(root.coachMode, .waiting)
        why = await refusal(s, "present", ["screen": "coach"])
        XCTAssertEqual(why, "not-native: the Coach tab is not native", "WAITING")
        root.setCoachMode(.web)
        why = await refusal(s, "present", ["screen": "coach"])
        XCTAssertEqual(why, "not-native: the Coach tab is not native", "WEB")
        XCTAssertEqual(s.binding?.screens.shown, [], "nothing presented")

        // build 60's words for a piece not live: a new document whose hello names the bar alone
        try await load(s)
        let h = try await hello(s, ["tabs"], boot: "b2")
        XCTAssertEqual(h["screens"] as? [String], ["tabs"])
        why = await refusal(s, "present", ["screen": "coach"])
        XCTAssertEqual(why, "the coach screen is not on for this document", "build 60's words, no code")

        // a root that fell back on its own (its UI half alone, which the bridge runs for every fallback) is no live root
        root.fallBack(why: .switch, at: Date())
        why = await refusal(s, "selectTab", ["tab": "progress"])
        XCTAssertEqual(why, "off: no live tab root")
        why = await refusal(s, "sheets", ["open": false])
        XCTAssertEqual(why, "off: no live tab root")
    }

    /// The link's fallback (a hello that leaves `tabs` out: the page's decline, contract 3.2) ends the live root too:
    /// the root falls back with it, and `selectTab` and `sheets` are refused `off` from then on.
    func test03bAfterTheLinksFallbackSelectTabAndSheetsAreRefusedOff() async throws {
        let s = try await scene(first: "log", hello: nil)
        _ = try await message(s, "selectTab", ["tab": "progress"]).get()   // live before the hello
        try await hello(s, ["coach"])
        XCTAssertEqual(s.binding?.link.fellBackWhy, .page)
        XCTAssertEqual(s.root?.fellBack?.why, .page, "the root's half ran with it")
        XCTAssertEqual(s.root?.isTabBarHidden, true)
        var why = await refusal(s, "selectTab", ["tab": "log"])
        XCTAssertEqual(why, "off: no live tab root")
        why = await refusal(s, "sheets", ["open": true])
        XCTAssertEqual(why, "off: no live tab root")
        XCTAssertEqual(s.root?.selected, "progress")
    }

    // MARK: 4. Sheets

    /// Contract 3.4: on a web tab `sheets {open:true}` hides the bar at once and answers `h: 0`; closed answers the shown
    /// bar (the frame's cover, delta 14.1); a NATIVE Coach tab keeps its bar; back on a web tab with the state open the
    /// bar hides and the page hears `tabs.bar`; a document start resets the state (the bar shows again).
    func test04SheetsHideTheBarOnAWebTabKeepItOnANativeCoachTabAndEndWithTheDocument() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let safe = Int(s.window.safeAreaInsets.bottom.rounded())
        var bar = try await sheets(s, open: true)
        XCTAssertTrue(root.isTabBarHidden, "hidden at once")
        XCTAssertEqual(bar["h"], 0)
        XCTAssertEqual(bar["safe"], safe)
        let hiddenRev = try XCTUnwrap(bar["rev"])
        bar = try await sheets(s, open: false)
        XCTAssertFalse(root.isTabBarHidden)
        XCTAssertGreaterThan(bar["h"] ?? 0, 0)
        XCTAssertEqual(bar["h"], cover(s), "h is the bar frame's cover")
        XCTAssertEqual(bar["safe"], safe)
        XCTAssertGreaterThan(bar["rev"] ?? 0, hiddenRev, "rev rises")
        // a NATIVE Coach tab keeps its bar, and the answer says so
        root.setHome(s.home)
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        bar = try await sheets(s, open: true)
        XCTAssertFalse(root.isTabBarHidden)
        XCTAssertTrue(root.sheetsOpen)
        XCTAssertGreaterThan(bar["h"] ?? 0, 0)
        XCTAssertEqual(bar["h"], cover(s))
        // back to a web tab with the state open: hidden, and told as the shell's own change
        tap(s, "log")
        XCTAssertTrue(root.isTabBarHidden)
        try await expect("tabs.bar for the hide") { await self.calls(s, "tabs.bar").count == 1 }
        let told = await calls(s, "tabs.bar")
        XCTAssertEqual(told.first?.h, 0)
        XCTAssertEqual(told.first?.safe, safe)
        XCTAssertEqual(told.first?.rev, root.barRev)
        // a document start: the new document's state is closed
        try await load(s)
        try await expect("the bar shown again at the document start") { !root.isTabBarHidden && !root.sheetsOpen }
    }

    // MARK: 5. State, not replay

    /// Contract 4.3, D12: a `tabs.select` the page lets time out is never resent; once the link is idle (after the held
    /// timeout's ping, 4.4) one `tabs.select` with the current tab and a newer seq goes. A failed `tabs.bar` the same, with
    /// a new rev. Nothing counts: a busy page is not a broken one. The case makes each timeout itself once the page has
    /// the intent (`timeOut`), so the ping and the restate are answered on no clock of the case's.
    func test05AFailedTabsSelectOrTabsBarIsRestatedOnceTheLinkIsIdleNeverResent() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        b.pageLink.timeoutScale = Self.noClock
        await setHow(s, "tabs.select", ["never"])
        tap(s, "progress")
        try await timeOut(s, "tabs.select")
        try await expect("the restate, answered") { await self.calls(s, "tabs.select").count == 2 && b.pageLink.pending == 0 }
        let names = await got(s).map(\.name).filter { $0 == "tabs.select" || $0 == "ping" }
        XCTAssertEqual(names, ["tabs.select", "ping", "tabs.select"], "the failed one, its ping, the restate")
        let sel = await calls(s, "tabs.select")
        XCTAssertEqual(sel.map(\.tab), ["progress", "progress"])
        XCTAssertEqual(sel.map(\.seq), [1, 2], "the restate takes a new seq; seq 1 never goes again")
        XCTAssertEqual(sel.map(\.again), [nil, nil])
        XCTAssertEqual(root.seq, 2)
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.select" }.map(\.outcome), ["failed timeout", "done"])
        XCTAssertEqual(failures(s, "tabs"), 0, "held, then dropped by the ping's answer")
        XCTAssertEqual(b.link.heldTimeouts, 0)

        // a failed tabs.select with a newer one queued behind it: nothing goes before the link is idle, and the newer
        // one's answer leaves nothing to restate (the page has the newest selection)
        await setHow(s, "tabs.select", ["never", "ok"])
        tap(s, "settings")
        tap(s, "log")
        try await timeOut(s, "tabs.select")   // the first tap's; the second waits behind it
        try await expect("both taps' tabs.select and the second ping ended") {
            b.pageLink.pending == 0 && b.pageLink.records.filter { $0.name == "ping" }.count == 2
        }
        try await sleep(0.3)
        let queued = await calls(s, "tabs.select")
        XCTAssertEqual(queued.map(\.tab), ["progress", "progress", "settings", "log"], "no restate after the newer answer")
        XCTAssertEqual(queued.map(\.seq), [1, 2, 3, 4])
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.select" }.map(\.outcome), ["failed timeout", "done", "failed timeout", "done"])
        XCTAssertEqual(root.seq, 4)
        XCTAssertEqual(failures(s, "tabs"), 0)

        // the bar: on a NATIVE Coach tab with a sheet open, then back to Log, the root hides it and says so
        root.setHome(s.home)
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        _ = try await message(s, "sheets", ["open": true]).get()
        await setHow(s, "tabs.bar", ["never"])
        tap(s, "log")
        try await timeOut(s, "tabs.bar")
        try await expect("the bar's restate, answered") { await self.calls(s, "tabs.bar").count == 2 && b.pageLink.pending == 0 }
        let bars = await calls(s, "tabs.bar")
        XCTAssertEqual(bars.map(\.h), [0, 0])
        XCTAssertEqual(bars.map(\.safe), [bars.first?.safe, bars.first?.safe])
        XCTAssertEqual(bars.count == 2 ? bars[1].rev : nil, (bars.first?.rev ?? 0) + 1, "the restate takes a new rev")
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.bar" }.map(\.outcome), ["failed timeout", "done"])
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 5, "the tap's own tabs.select went once and was answered: no restate for it")
        XCTAssertEqual(failures(s, "tabs"), 0)
        XCTAssertTrue(b.link.isLive("tabs"))
    }

    /// Contract 4.3, 4.4, D12: a page whose `tabs.select` never settles while the rest of it answers, the ping included,
    /// hears at most three restates in a row (each timeout held, then dropped uncounted by its ping's answer), then none
    /// until the page answers one; an answer starts the count again. The same for `tabs.bar`. Nothing trips: a page
    /// broken this way keeps the bar, but no longer hears a `tabs.select` and a ping every timeout for the rest of the
    /// document. The case makes each timeout itself once the page has the intent (`timeOut`), so every ping is answered
    /// on no clock of the case's; a restate past the cap would go in the turn its ping is answered, so the link idle
    /// after the last ping says none went (the short sleeps after it stay as a lower bound).
    func test05bRestatesStopAfterThreeInARowThatNeverSettle() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        b.pageLink.timeoutScale = Self.noClock
        func records(_ name: String) -> [PageLink.Record] { b.pageLink.records.filter { $0.name == name } }
        /// `count` of `name` time out, one after the other: the one in the page, then each restate, which goes once the
        /// ping before it is answered.
        func timeOutEach(_ count: Int, _ name: String, line: UInt = #line) async throws {
            for _ in 0..<count { try await timeOut(s, name, line: line) }
        }
        await setHow(s, "tabs.select", "never")
        tap(s, "progress")
        try await timeOutEach(4, "tabs.select")   // the tap's and three restates
        try await expect("the tap's tabs.select and three restates, each timeout with its ping answered: \(records("tabs.select").count)") {
            records("ping").filter { $0.outcome == "done" }.count >= 4 && b.pageLink.pending == 0
        }
        try await sleep(0.3)   // nothing more goes
        XCTAssertEqual(records("tabs.select").map(\.outcome), Array(repeating: "failed timeout", count: 4), "the tap's and three restates")
        XCTAssertEqual(records("ping").map(\.outcome), Array(repeating: "done", count: 4))
        XCTAssertEqual(b.pageLink.pending, 0)
        XCTAssertEqual(root.seq, 4, "a new seq for each restate, none since")
        let sent = await calls(s, "tabs.select")
        XCTAssertEqual(sent.map(\.seq), [1, 2, 3, 4])
        XCTAssertEqual(failures(s, "tabs"), 0, "each held, dropped by its ping's answer")
        XCTAssertTrue(b.link.isLive("tabs"))
        XCTAssertNil(root.fellBack)

        // the cap holds for a new failure too, until the page answers one; then the count starts again
        tap(s, "settings")
        try await timeOut(s, "tabs.select")
        try await expect("the tap's tabs.select and its ping") {
            records("ping").filter { $0.outcome == "done" }.count == 5 && b.pageLink.pending == 0
        }
        try await sleep(0.3)
        XCTAssertEqual(records("tabs.select").count, 5, "no restate: three in a row went unanswered")
        await setHow(s, "tabs.select", "ok")
        tap(s, "log")
        try await expect("answered") { records("tabs.select").last?.outcome == "done" && b.pageLink.pending == 0 }
        await setHow(s, "tabs.select", "never")
        tap(s, "progress")
        try await timeOutEach(4, "tabs.select")
        try await expect("three restates again: \(records("tabs.select").count)") {
            records("ping").filter { $0.outcome == "done" }.count >= 9 && b.pageLink.pending == 0
        }
        try await sleep(0.3)
        XCTAssertEqual(records("tabs.select").count, 10, "5, the answered one, then the tap's and three restates")
        XCTAssertEqual(failures(s, "tabs"), 0)

        // so does a new document (its hello's reply carries the state): three in a row again
        try await load(s)
        try await hello(s, Self.all, boot: "b2")
        await setHow(s, "tabs.select", "never")
        tap(s, "log")
        try await timeOutEach(4, "tabs.select")
        try await expect("three restates in the new document: \(records("tabs.select").count)") {
            records("ping").filter { $0.outcome == "done" }.count >= 13 && b.pageLink.pending == 0
        }
        try await sleep(0.3)
        XCTAssertEqual(records("tabs.select").count, 14, "the tap's and three restates")
        let fresh = await calls(s, "tabs.select")
        XCTAssertEqual(fresh.map(\.tab), ["log", "log", "log", "log"])
        XCTAssertEqual(failures(s, "tabs"), 0)

        // tabs.bar: on a NATIVE Coach tab with a sheet open, back to Log hides the bar and says so
        await setHow(s, "tabs.select", "ok")
        root.setHome(s.home)
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        _ = try await message(s, "sheets", ["open": true]).get()
        try await expect("the link idle") { b.pageLink.pending == 0 }
        await setHow(s, "tabs.bar", "never")
        tap(s, "log")
        try await timeOutEach(4, "tabs.bar")   // the change and three restates
        try await expect("the bar's change and three restates: \(records("tabs.bar").count)") {
            records("tabs.bar").count >= 4 && records("tabs.bar").allSatisfy { $0.outcome != nil } && b.pageLink.pending == 0
        }
        try await sleep(0.3)
        XCTAssertEqual(records("tabs.bar").map(\.outcome), Array(repeating: "failed timeout", count: 4), "the change and three restates")
        let revs = await calls(s, "tabs.bar").compactMap(\.rev)
        XCTAssertEqual(revs.count, 4)
        XCTAssertEqual(revs, (0..<4).map { (revs.first ?? 0) + $0 }, "a new rev for each restate")
        XCTAssertEqual(failures(s, "tabs"), 0)
        XCTAssertTrue(b.link.isLive("tabs"))
        // an answered tabs.bar (back on the NATIVE Coach tab the bar shows again) starts the count again
        await setHow(s, "tabs.bar", "ok")
        tap(s, "coach")
        try await expect("the bar's change answered") { records("tabs.bar").last?.outcome == "done" && b.pageLink.pending == 0 }
        await setHow(s, "tabs.bar", "never")
        tap(s, "log")
        try await timeOutEach(4, "tabs.bar")
        try await expect("three bar restates again: \(records("tabs.bar").count)") {
            records("tabs.bar").count >= 9 && records("tabs.bar").allSatisfy { $0.outcome != nil } && b.pageLink.pending == 0
        }
        try await sleep(0.3)
        XCTAssertEqual(records("tabs.bar").count, 9, "4, the answered one, then the change and three restates")
        XCTAssertEqual(failures(s, "tabs"), 0)
    }

    // MARK: 6. TabsModel

    /// Contract 3.7, 6.1: a TabsModel repaints the bar (tint, idle, titles, labels, style) inside `model tabs@`; a stale
    /// rev is dropped; three that do not decode trip `tabs` for the page build, and the scene falls back (`failures`).
    /// (The hub's models: test 36.)
    func test06ATabsModelRepaintsTheBarAndUndecodableOnesTripTheBar() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        final class Rooms { var drawn: [String] = [] }
        let rooms = Rooms()
        s.bridge.environment.roomShown = { rooms.drawn.append($0) }
        let titles = ["log": "Journal", "progress": "Stats", "coach": "Trainer", "settings": "Setup"]
        let model = tabsModelJSON(rev: 2, room: "heavyweight", paper: true, tint: "#ff3b30", idle: "#34c759", titles: titles)
        _ = try await message(s, "model", ["screen": "tabs", "rev": 2, "json": model]).get()
        XCTAssertEqual(css(root.tabBar.tintColor), "#ff3b30")
        XCTAssertEqual(css(root.tabBar.unselectedItemTintColor), "#34c759")
        XCTAssertEqual(root.tabBar.items?.map(\.title), ShellTabs.ids.map { titles[$0] })
        XCTAssertEqual(root.tabBar.items?.map(\.accessibilityLabel), ShellTabs.ids.map { Optional(titles[$0]! + " tab") })
        XCTAssertEqual(root.tabBar.overrideUserInterfaceStyle, .light)
        XCTAssertEqual(root.look.rev, 2)
        let folder = s.bridge.folder
        XCTAssertEqual(String(decoding: try Data(contentsOf: folder.appendingPathComponent("model.tabs.marker")), as: UTF8.self),
                       "model tabs@P1 shell 61\n0", "decoded and applied inside its marker, which ended")
        // a stale rev is dropped; Lime's model darkens the bar and the Coach stack
        let lime2 = tabsModelJSON(rev: 2, room: "dark", paper: false, tint: "#f4f4f1", idle: "#8c8c91", titles: [:])
        _ = try await message(s, "model", ["screen": "tabs", "rev": 2, "json": lime2]).get()
        XCTAssertEqual(css(root.tabBar.tintColor), "#ff3b30", "stale: dropped")
        let lime3 = tabsModelJSON(rev: 3, room: "dark", paper: false, tint: "#f4f4f1", idle: "#8c8c91", titles: [:])
        _ = try await message(s, "model", ["screen": "tabs", "rev": 3, "json": lime3]).get()
        XCTAssertEqual(css(root.tabBar.tintColor), "#f4f4f1")
        XCTAssertEqual(root.tabBar.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(root.coachSlot.nav.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(root.tabBar.items?.map(\.title), ["Log", "Progress", "Coach", "Settings"])
        XCTAssertEqual(b.link.book.screens["tabs"]?.modelFailures ?? 0, 0)
        // three that do not decode: the bar trips for the page build
        for rev in 20..<23 {
            _ = try await message(s, "model", ["screen": "tabs", "rev": rev, "json": #"{"v":2}"#]).get()
            if rev < 22 { XCTAssertTrue(b.link.isLive("tabs"), "not yet at rev \(rev)") }
        }
        let trip = try XCTUnwrap(b.link.book.trip(screen: "tabs", pageBuild: "P1"))
        XCTAssertEqual(trip.reason, .failures)
        XCTAssertFalse(b.link.isLive("tabs"))
        XCTAssertEqual(b.link.fellBackWhy, .failures, "the link fell back")
        XCTAssertEqual(root.fellBack?.why, .failures, "and the root with it")
        XCTAssertTrue(root.isTabBarHidden)
        XCTAssertEqual(css(root.tabBar.tintColor), "#f4f4f1", "nothing undecodable applied")
        XCTAssertEqual(rooms.drawn, ["heavyweight", "dark"], "what was drawn is told, for a later start's first frame")
    }

    // MARK: 7. Deep links

    /// Contract 9, D24, H-G7: under a live tab root `trovo://start` selects Log, `trovo://share` selects Coach (held on a
    /// NATIVE tab), then `_trovoOpen` gets the URL as its argument; any other `trovo://` URL goes to `_trovoOpen` alone;
    /// a URL that would break out of a string literal reaches the page whole; a classic root only runs `_trovoOpen`.
    func test07DeepLinksSelectFirstThenTrovoOpenGetsTheURLAsItsArgument() async throws {
        let s = try await scene(first: "settings")
        let root = try XCTUnwrap(s.root)
        s.bridge.deepLink(URL(string: "trovo://start")!)
        XCTAssertEqual(root.selected, "log", "selected in the call, before _trovoOpen")
        XCTAssertEqual(root.funnelRuns.filter { $0.source == .deepLink(share: false) }.count, 1)
        try await expect("_trovoOpen(trovo://start)") { await self.opened(s) == ["trovo://start"] }
        try await expect("its tabs.select") { await self.calls(s, "tabs.select").count == 1 }
        let first = await calls(s, "tabs.select")
        XCTAssertEqual(first.first?.tab, "log")
        // share: Coach, the NATIVE tab held for the chat's push
        root.setHome(s.home)
        s.bridge.deepLink(URL(string: "trovo://share")!)
        XCTAssertEqual(root.selected, "coach")
        XCTAssertTrue(root.held, "held (contract 8.1)")
        XCTAssertEqual(root.funnelRuns.last?.source, .deepLink(share: true))
        try await expect("_trovoOpen(trovo://share)") { await self.opened(s).last == "trovo://share" }
        // another trovo URL: no selection
        let seq = root.seq
        s.bridge.deepLink(URL(string: "trovo://elsewhere")!)
        XCTAssertEqual(root.seq, seq)
        try await expect("_trovoOpen(trovo://elsewhere)") { await self.opened(s).last == "trovo://elsewhere" }
        // the URL is an argument, never part of the script's source
        let odd = try XCTUnwrap(URL(string: "trovo://share?x=');window.__pwned=1;('"))
        s.bridge.deepLink(odd)
        try await expect("the page got the URL whole") { await self.opened(s).last == odd.absoluteString }
        let pwned = await js(s, "typeof window.__pwned") as? String
        XCTAssertEqual(pwned, "undefined")
        XCTAssertFalse(ShellBridge.trovoOpenSource.contains("trovo:"))
        let all = await opened(s)
        XCTAssertEqual(all.count, 4, "\(all)")
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: s.webView), 0)
        // a classic root: _trovoOpen alone
        let c = try await scene(allowed: false, hello: ["coach"])
        c.bridge.deepLink(URL(string: "trovo://start")!)
        try await expect("_trovoOpen under a classic root") { await self.opened(c) == ["trovo://start"] }
        try await sleep(0.2)
        let none = await calls(c, "tabs.select")
        XCTAssertEqual(none.count, 0)
    }

    // MARK: 8. Covered

    /// Contract 8.1 steps 2 and 4, 8.4: entering a WAITING (or NATIVE) Coach tab sends `shell.covered {on:true}` before
    /// its `tabs.select`, leaving it `{on:false}`; the chat's push and pop send nothing (ScreenHost is silent in the stack).
    func test08CoveredFollowsTheCoachTabAndAChatPopSendsNothing() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        tap(s, "coach")
        try await expect("the tap's tabs.select") { await self.calls(s, "tabs.select").count == 1 }
        let order = await got(s).map(\.name).filter { $0 == "shell.covered" || $0 == "tabs.select" }
        XCTAssertEqual(order, ["shell.covered", "tabs.select"], "covered first (step 2)")
        var covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true])
        tap(s, "log")
        try await expect("the second tap's tabs.select") { await self.calls(s, "tabs.select").count == 2 }
        covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true, false])
        // NATIVE: entered by the page, the chat pushed and popped
        root.setHome(s.home)
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        try await expect("covered on entering the NATIVE tab") { await self.calls(s, "shell.covered").count == 3 }
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed") { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the push done") { s.binding?.screens.describe()["busy"] as? Bool == false }
        _ = try await message(s, "dismiss", ["screen": "coach"]).get()
        try await expect("the chat popped") { root.coachSlot.nav.viewControllers.count == 1 }
        try await sleep(0.4)
        covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true, false, true], "the push and the pop sent nothing")
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 2, "none for the page's selection")
    }

    // MARK: 9. Attribution

    /// Contract 4.4, D13: a failing `tabs.select` counts for `tabs` alone; a failing `shell.covered` for every live
    /// piece, the bar included.
    func test09ATabsSelectCountsForTheBarAloneAndShellCoveredForEveryLivePiece() async throws {
        let s = try await scene(first: "log")
        let b = try XCTUnwrap(s.binding)
        func counts() -> [Int] { [failures(s, "coach"), failures(s, "coachHome"), failures(s, "tabs")] }
        // Each late answer below is the page's when the case says so (`held`, `release`), read against no clock, and the
        // link's own clock is out of the way (`noClock`). As `late:1500` it had 1.5 s to be read before it came, and half
        // a second before the link's 2 s timed it out instead (a held timeout: its ping's answer cleans every piece).
        b.pageLink.timeoutScale = Self.noClock
        // covered fails on the way into the WAITING Coach tab (its tabs.select answers late)
        await setHow(s, "shell.covered", "fail:bad-args")
        await setHow(s, "tabs.select", ["held"])
        tap(s, "coach")
        try await expect("covered's failure counted, now \(counts())") { self.failures(s, "coach") == 1 }
        try await pageHolds(s, "tabs.select")
        XCTAssertEqual(counts(), [1, 1, 1], "one failure for each live piece, while the tabs.select is still out")
        await release(s, "tabs.select")
        try await expect("the late tabs.select answered") { b.pageLink.pending == 0 }
        XCTAssertEqual(counts(), [1, 1, 0], "the tabs.select's answer is the bar's success alone")
        // a tabs.select that fails (an error: no ping, its restate at once, answered late here)
        await setHow(s, "shell.covered", "ok")
        await setHow(s, "tabs.select", ["ok", "fail:bad-args", "held"])
        tap(s, "log")   // covered off (answered: every live piece clean again), its tabs.select answered
        try await expect("covered off and the tabs.select answered, now \(counts())") { b.pageLink.pending == 0 && self.failures(s, "coach") == 0 }
        tap(s, "progress")
        try await expect("the tabs.select's failure counted, now \(counts())") { self.failures(s, "tabs") == 1 }
        try await pageHolds(s, "tabs.select")   // the restate, in the page
        XCTAssertEqual(counts(), [0, 0, 1], "the bar alone")
        await release(s, "tabs.select")
        try await expect("the restate answered") { b.pageLink.pending == 0 }
        let sel = await calls(s, "tabs.select")
        XCTAssertEqual(sel.suffix(2).map(\.tab), ["progress", "progress"], "the failed one, then the restate")
        XCTAssertEqual(failures(s, "tabs"), 0, "the restate's answer")
    }

    // MARK: 10. Visibility

    /// I4's shell side (contract 3.8): in tabs mode the page sends every change; a hidden page on a web tab while the app
    /// is active is counted.
    func test10AHiddenPageOnAWebTabWhileTheAppIsActiveIsCounted() async throws {
        let s = try await scene(first: "progress")
        s.bridge.appActive = { true }
        s.bridge.activeSince = Date().addingTimeInterval(-5)
        XCTAssertEqual(s.root?.selected, "progress")
        let r = try await message(s, "visibility", ["state": "hidden", "at": Date().timeIntervalSince1970 * 1000]).get()
        XCTAssertEqual(r["counted"] as? Bool, true)
        XCTAssertEqual(s.bridge.launchCounts.hidden, 1)
    }

    // MARK: 11. Teardown

    /// H7's weak references (maps/lessons.md:29): after the adoption, a few funnel runs, N's hub at the Coach stack's root
    /// (H10), a pushed chat, `detachStack()` and `sceneDisconnected(webView:)`, nothing the bridge keeps (the binding,
    /// ScreenHost, the stack state, the root's hooks) holds the root, its slots, the hub's controller, the web controller or
    /// the web view: they go once the window lets them go, while the bridge itself lives on (the app's is a singleton).
    func test11ATeardownFreesTheRootItsSlotsTheWebControllerAndTheWebView() async throws {
        let bridge = makeBridge()
        let refs = try await sceneTornDown(bridge)
        let freed = try await until(6, "the root, its slots and the web view freed") { refs.allSatisfy { $0.1.object == nil } }
        XCTAssertTrue(freed, "still alive: \(refs.filter { $0.1.object != nil }.map(\.0))" + waitBracket)
        XCTAssertNil(bridge.binding)
    }

    /// Test 11's scene, driven and torn down; nothing of it outlives this call but weak references.
    private func sceneTornDown(_ bridge: ShellBridge) async throws -> [(String, Weak)] {
        let s = try await scene(first: "log", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        var refs: [(String, Weak)] = [("root", Weak(root)), ("nav", Weak(root.coachSlot.nav))]
            + root.slots.enumerated().map { ("slot \($0.offset)", Weak($0.element)) }
            + [("web controller", Weak(s.web)), ("web view", Weak(s.webView)), ("home", Weak(s.home))]
        tap(s, "progress")
        _ = try await message(s, "selectTab", ["tab": "settings"]).get()
        root.selectedIndex = 0   // a stray
        try await presentHome(s, rev: 1)   // NATIVE on N's hub (H10)
        refs.append(("hub", Weak(root.coachSlot.nav.viewControllers.first)))
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed") { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle") { bridge.binding?.pageLink.pending == 0 && bridge.binding?.screens.describe()["busy"] as? Bool == false }
        try XCTUnwrap(bridge.binding).screens.detachStack()
        XCTAssertEqual(root.coachSlot.nav.viewControllers.count, 1, "the chat popped with the stack")
        bridge.sceneDisconnected(webView: s.webView)
        XCTAssertNil(bridge.binding)
        autoreleasepool {
            s.webView.live = false
            s.window.isHidden = true
            s.window.rootViewController = nil
            scenes.removeAll { $0 === s }
        }
        return refs
    }

    /// The same holds while the binding lives on: a window that lets the root go before any `sceneDisconnected` (nothing
    /// tore the stack down or reset the root's hooks) frees the root, its slots, the web controller and the web view,
    /// so no strong capture in the stack state or the root's hooks (a cycle with the root) can hide behind the teardown,
    /// nor ScreenHost's hold on the hub's controller (H10), which was the Coach stack's root.
    func test11bWithTheBindingAliveNothingTheBridgeKeepsHoldsTheRoot() async throws {
        let bridge = makeBridge()
        let refs = try await sceneLetGoWithoutTeardown(bridge)
        let freed = try await until(6, "the root, its slots and the web view freed") { refs.allSatisfy { $0.1.object == nil } }
        XCTAssertTrue(freed, "still alive: \(refs.filter { $0.1.object != nil }.map(\.0))" + waitBracket)
        XCTAssertNotNil(bridge.binding, "the binding outlived them")
        XCTAssertEqual(bridge.binding?.screens.stackAttached, true, "the stack was never detached")
        bridge.sceneDisconnected(webView: nil)
        XCTAssertNil(bridge.binding)
    }

    /// Test 11b's scene: driven (the chat pushed), then let go by the window alone.
    private func sceneLetGoWithoutTeardown(_ bridge: ShellBridge) async throws -> [(String, Weak)] {
        let s = try await scene(first: "log", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        let refs: [(String, Weak)] = [("root", Weak(root)), ("nav", Weak(root.coachSlot.nav))]
            + root.slots.enumerated().map { ("slot \($0.offset)", Weak($0.element)) }
            + [("web controller", Weak(s.web)), ("web view", Weak(s.webView))]
        tap(s, "progress")
        try await presentHome(s, rev: 1)   // NATIVE on N's hub (H10): ScreenHost keeps its controller
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed") { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle") { bridge.binding?.pageLink.pending == 0 && bridge.binding?.screens.describe()["busy"] as? Bool == false }
        autoreleasepool {
            s.webView.live = false
            s.window.isHidden = true
            s.window.rootViewController = nil
            scenes.removeAll { $0 === s }
        }
        return refs
    }

    // MARK: 12. VoiceOver

    /// Contract 8.1 step 7, I17, G22: a tap to a web tab posts `.screenChanged` with the web view only once the page has
    /// answered its `tabs.select`, or once it has failed when it never does; a page selection posts once, at its run's
    /// end; entering a NATIVE Coach tab posts at once, with the stack's top.
    func test12VoiceOverHearsAWebTabOnceThePageHasDrawnIt() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        // No "not yet" below reads against a clock (a 1 s answer and a 1 s timeout, read 0.15 s in, were CI's two failures
        // of 17 Nov: the runner stalled the case past both). The page holds the first tap's answer until the case has read
        // (`held`, `release`), the second tap's `tabs.select` times out when the case says so, once the page has it
        // (`timeOut`), and the link's own clock is out of the way (`noClock`). The 0.15 s stay as a lower bound.
        b.pageLink.timeoutScale = Self.noClock
        await setHow(s, "tabs.select", ["held", "never"])
        tap(s, "progress")
        XCTAssertEqual(s.posts, [], "nothing in the funnel's turn")
        try await pageHolds(s, "tabs.select")
        try await sleep(0.15)
        XCTAssertEqual(s.posts, [], "nothing before the page answers")
        await release(s, "tabs.select")
        try await expect("the web view once answered: \(s.posts)") { s.posts == ["web"] }
        tap(s, "log")
        try await expect("the second tap's tabs.select in the page, unanswered") {
            await self.calls(s, "tabs.select").count == 2 && b.pageLink.inFlightName == "tabs.select"
        }
        try await sleep(0.15)
        XCTAssertEqual(s.posts, ["web"], "nothing while it is out")
        try await timeOut(s, "tabs.select")
        try await expect("the web view once it timed out: \(s.posts)") { s.posts == ["web", "web"] }
        try await expect("the restate went and was answered") { await self.calls(s, "tabs.select").count == 3 && b.pageLink.pending == 0 }
        XCTAssertEqual(s.posts.count, 2, "the restate is no move: nothing heard")
        _ = try await message(s, "selectTab", ["tab": "settings"]).get()
        XCTAssertEqual(s.posts, ["web", "web", "web"], "a page selection: at its run's end")
        try await sleep(0.3)
        XCTAssertEqual(s.posts.count, 3, "once")
        root.setHome(s.home)
        tap(s, "coach")
        XCTAssertEqual(s.posts.last, "top", "a NATIVE Coach tab at once, with the stack's top")
        XCTAssertEqual(s.posts.count, 4)
    }

    /// Contract 8.1 step 7, I17, D45: a tap whose `tabs.select` no page answers is still heard once a page has drawn the
    /// tab. Before the hello (a cold launch, a reload) the intent goes nowhere: the hello's answer carries the selection
    /// and VoiceOver hears the web view once the page has run that answer. One whose document goes before it answers is
    /// heard after the new document's hello the same way. One the page answers after the scene fell back (the fallback
    /// changes no selection) is heard at that answer. Each once, none at the tap.
    func test12bVoiceOverHearsATabNoPageAnsweredOnceAPageHasDrawnIt() async throws {
        let s = try await scene(first: "log", hello: nil)
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        // the link's own clock out of the way: the `tabs.select` no page answers below ends with its document, never on a
        // timeout that a slow turn between the tap and the reload could let run first (2 s), and the one the page answers
        // after the fallback is answered when the case says so (`held`, `release`)
        b.pageLink.timeoutScale = Self.noClock
        tap(s, "progress")
        try await sleep(0.3)
        XCTAssertEqual(s.posts, [], "no page has drawn Progress")
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.select" }.map(\.outcome), ["not linked"])
        let h = try await hello(s)
        XCTAssertEqual((h["tabs"] as? [String: Any])?["selected"] as? String, "progress", "the answer carries the tap")
        XCTAssertEqual(s.posts, [], "not with the answer: once the page has run it")
        try await expect("the web view once the page has the answer: \(s.posts)") { s.posts == ["web"] }
        try await sleep(0.3)
        XCTAssertEqual(s.posts, ["web"], "once")

        // a tabs.select in flight when its document goes (a reload): heard after the next hello
        await setHow(s, "tabs.select", "never")
        tap(s, "settings")
        try await sleep(0.2)
        try await load(s)
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.select" }.last?.outcome, "gone")
        XCTAssertEqual(s.posts, ["web"], "nothing when the document goes")
        try await hello(s, Self.all, boot: "b2")
        XCTAssertEqual(s.posts, ["web"], "not with the answer")
        try await expect("the web view after the new document's hello: \(s.posts)") { s.posts == ["web", "web"] }
        try await sleep(0.3)
        XCTAssertEqual(s.posts.count, 2, "once")

        // a tabs.select the page answers after the scene fell back
        await setHow(s, "tabs.select", ["held"])
        tap(s, "log")
        _ = try await message(s, "setSwitch", ["screen": "tabs", "on": false]).get()
        XCTAssertEqual(root.fellBack?.why, .switch)
        try await pageHolds(s, "tabs.select")
        XCTAssertEqual(s.posts.count, 2, "the page has not drawn Log yet")
        await release(s, "tabs.select")
        try await expect("the web view once the page answered: \(s.posts)") { s.posts == ["web", "web", "web"] }
        try await sleep(0.3)
        XCTAssertEqual(s.posts.count, 3, "once")
    }

    // MARK: 13. Busy, not broken

    /// G17 as contract 4.4 (D41) settled it, I15: a page whose main thread is busy while three taps queue: the three
    /// `tabs.select` time out (0.5 s each) and are held, the ping sent after them is answered once the page is free,
    /// nothing counts, nothing trips, and the restate leaves page and shell on the last tapped tab; the same page dead to
    /// every call trips `tabs` (`failures`) once the ping fails, and the scene falls back. No race of a fraction of a
    /// second between the stall and PageLink's timers, whatever the machine's load: the stall ends at a time fixed before
    /// it is sent, 2.5 s (25 s on CI) after the third timeout is due, however late the page starts it; and the ping, sent
    /// in the turn the third timeout is recorded, gets a timeout that outlasts the rest of the stall by 3 s (30 s on CI).
    func test13ABusyPageNeverTripsTheBarAndADeadOneDoes() async throws {
        let s = try await scene(first: "settings")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        b.pageLink.timeoutScale = 0.25   // 2 s -> 0.5 s: the three timeouts due at 0.5, 1 and 1.5 s
        let free = Date().addingTimeInterval(1.5 + 2.5 * Self.slack)
        let earlier = b.pageLink.onRecord
        var timedOut = 0
        b.pageLink.onRecord = { [weak b] r in
            earlier?(r)
            guard let b, r.name == "tabs.select", r.outcome == "failed timeout" else { return }
            timedOut += 1
            // the third: the ping its hold asked for goes next, in this same call, and takes this scale (a ping's 2 s)
            if timedOut == 3 { b.pageLink.timeoutScale = (max(0, free.timeIntervalSinceNow) + 3 * Self.slack) / 2 }
        }
        busy(s, until: free)
        tap(s, "progress")
        tap(s, "log")
        tap(s, "progress")
        try await expect("the three taps and the restate: \(b.pageLink.records.map { "\($0.name) \($0.outcome ?? "-")" })", within: 14) {
            b.pageLink.pending == 0 && b.pageLink.records.filter { $0.name == "tabs.select" }.count == 4
        }
        b.pageLink.onRecord = earlier
        try await expect("the page got the restate") { await self.calls(s, "tabs.select").count == 4 }
        let sel = await calls(s, "tabs.select")
        XCTAssertEqual(sel.map(\.seq), [1, 2, 3, 4], "each once, then the restate")
        XCTAssertEqual(sel.map(\.tab), ["progress", "log", "progress", "progress"])
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.select" }.map(\.outcome),
                       ["failed timeout", "failed timeout", "failed timeout", "done"])
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "ping" }.map(\.outcome), ["done"], "one ping, answered")
        XCTAssertEqual(root.selected, "progress")
        let pageTab = await js(s, "window.__tab") as? String
        let pageSeq = await js(s, "window.__seq") as? Int
        XCTAssertEqual(pageTab, "progress", "page and shell on the last tapped tab")
        XCTAssertEqual(pageSeq, 4)
        XCTAssertEqual(failures(s, "tabs"), 0, "busy is not broken")
        XCTAssertNil(b.link.book.trip(screen: "tabs", pageBuild: "P1"))
        XCTAssertTrue(b.link.isLive("tabs"))
        XCTAssertNil(b.link.fellBackWhy)
        // the same page, dead to every call: three held timeouts, the ping's failure counts them, the bar trips
        b.pageLink.timeoutScale = 0.5
        _ = await js(s, "window.__silent = true; 0")
        tap(s, "log")
        tap(s, "settings")
        tap(s, "progress")
        try await expect("the bar tripped", within: 16) { b.link.book.trip(screen: "tabs", pageBuild: "P1") != nil }
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "tabs.select" }.suffix(3).map(\.outcome),
                       ["failed timeout", "failed timeout", "failed timeout"], "held until the ping")
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "ping" }.map(\.outcome), ["done", "failed timeout"], "the second ping failed")
        XCTAssertEqual(b.link.book.trip(screen: "tabs", pageBuild: "P1")?.reason, .failures)
        XCTAssertEqual(b.link.fellBackWhy, .failures)
        XCTAssertEqual(root.fellBack?.why, .failures)
        XCTAssertFalse(b.link.isLive("tabs"))
    }

    // MARK: 14. Hello with tabs; a hello without them (H8 test 1)

    /// H8 test 1 (contract 3.2, 10.1, 10.3, D6): a hello naming `tabs` gets `tabs {selected, seq, bar}`: the shell's tab,
    /// the scene's seq and the bar as measured, and no `tabs.select`. A classic-mode page (`coach` alone) under a live tab
    /// root falls the scene back at its hello (`page`), records the decline for its page build (saved) and gets 60's
    /// overlay chat at once; the next launch decides the classic root for that page build and the tab root for another.
    func test14AHelloNamingTabsGetsTheSelectionAndTheBarAndOneWithoutFallsBackAndDeclines() async throws {
        let s = try await scene(first: "progress", hello: nil)
        let root = try XCTUnwrap(s.root)
        _ = try await message(s, "selectTab", ["tab": "settings"]).get()
        let h = try await hello(s)
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "tabs"])
        let tabs = try XCTUnwrap(h["tabs"] as? [String: Any], "tabs negotiated: the reply carries it")
        XCTAssertEqual(tabs["selected"] as? String, "settings")
        XCTAssertEqual(tabs["seq"] as? Int, 1)
        let bar = try XCTUnwrap(tabs["bar"] as? [String: Int])
        XCTAssertGreaterThan(bar["h"] ?? 0, 0)
        XCTAssertEqual(bar["h"], cover(s), "the bar frame's cover")
        XCTAssertEqual(bar["safe"], Int(s.window.safeAreaInsets.bottom.rounded()))
        XCTAssertEqual(bar["rev"], root.barRev)
        XCTAssertNil(root.fellBack)
        try await sleep(0.3)
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 0, "the reply carries the selection: no tabs.select")

        // a classic-mode page under a live tab root
        let home = makeHome()
        let c = try await scene(first: "log", hello: nil, bridge: makeBridge(home: home))
        let croot = try XCTUnwrap(c.root)
        let ch = try await hello(c, ["coach"])
        XCTAssertEqual(ch["screens"] as? [String], ["coach"], "negotiated on the classic rule: 60's overlay chat at once")
        XCTAssertNil(ch["tabs"])
        XCTAssertEqual(croot.fellBack?.why, .page)
        XCTAssertTrue(croot.isTabBarHidden)
        XCTAssertEqual(c.binding?.screens.stackAttached, false, "a present goes over the page from now on")
        XCTAssertEqual(c.binding?.link.book.declined["tabs"], "P1")
        XCTAssertEqual(ShellBridge.loadBook(folder: home.folder, defaults: home.defaults).declined["tabs"], "P1", "saved")
        XCTAssertFalse(decidesTabRoot(makeBridge(home: home)), "the next launch: the classic root for P1")
        XCTAssertTrue(decidesTabRoot(makeBridge(home: home), page: "P2"), "another page build: the tab root")
    }

    // MARK: 15. coachHome left out (H8 test 2)

    /// H8 test 2 (contract 1.4, 3.2): a page that names `coach` and `tabs` but not `coachHome` gets the bar alone, its page
    /// build declines `coachHome`, and the Coach tab turns WEB at once: the web view shown and, Coach being selected, the
    /// page uncovered; the resync covers nothing.
    func test15ATabsHelloWithoutCoachHomeGetsTheBarAloneAndTheCoachTabTurnsWeb() async throws {
        let s = try await scene(first: "coach", hello: nil)
        let root = try XCTUnwrap(s.root)
        XCTAssertEqual(root.coachMode, .waiting)
        XCTAssertTrue(s.webView.isHidden, "WAITING: the web view waits behind the room's ground")
        let h = try await hello(s, ["coach", "tabs"])
        XCTAssertEqual(h["screens"] as? [String], ["tabs"])
        XCTAssertNotNil(h["tabs"])
        XCTAssertEqual(s.binding?.link.book.declined["coachHome"], "P1")
        XCTAssertNil(s.binding?.link.book.declined["tabs"])
        XCTAssertEqual(root.coachMode, .web, "WEB at once")
        XCTAssertFalse(s.webView.isHidden)
        XCTAssertNil(root.fellBack, "the bar stays")
        XCTAssertNil(s.binding?.coachNet, "no net for a WEB tab")
        try await expect("covered off") { await self.calls(s, "shell.covered").map(\.on) == [false] }
        try await sleep(0.3)
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [false], "once")
    }

    // MARK: 16. A version refusal; the policy before the hello (H8 test 3)

    /// H8 test 3 (contract 3.2, 10.1, 10.3): a version refusal under a live tab root falls back (`refused`) and declines
    /// `tabs` for the page build (About: `off: page`); the policy file turning `tabs` off before the hello falls back with
    /// `policy`, declines nothing, and negotiates the classic rule (60's overlay chat).
    func test16AVersionRefusalDeclinesTabsAndThePolicyBeforeTheHelloFallsBackWithPolicy() async throws {
        let s = try await scene(first: "log", hello: nil)
        let h = try await message(s, "hello", ["v": 0, "page": "P1", "screens": Self.all, "boot": "b1"]).get()
        XCTAssertEqual(h["v"] as? Int, 0)
        XCTAssertEqual(h["why"] as? String, "no-version")
        XCTAssertNil(h["tabs"])
        XCTAssertEqual(s.root?.fellBack?.why, .refused)
        XCTAssertEqual(s.root?.isTabBarHidden, true)
        XCTAssertEqual(s.binding?.link.book.declined["tabs"], "P1")
        let st = try await message(s, "status", [:]).get()
        XCTAssertEqual((st["fellBack"] as? [String: Any])?["why"] as? String, "refused")
        XCTAssertEqual(((st["screens"] as? [String: Any])?["tabs"] as? [String: Any])?["off"] as? String, "page")

        let p = try await scene(first: "log", hello: nil)
        p.bridge.environment.policy = { Policy(screens: ["tabs": .off]) }
        let ph = try await hello(p)
        XCTAssertEqual(ph["screens"] as? [String], ["coach"], "the classic rule: 60's overlay chat")
        XCTAssertNil(ph["tabs"])
        XCTAssertEqual(p.root?.fellBack?.why, .policy)
        XCTAssertEqual(p.root?.isTabBarHidden, true)
        XCTAssertNil(p.binding?.link.book.declined["tabs"], "the policy, not the page: no decline")
    }

    // MARK: 17. No hello (H8 test 4)

    /// H8 test 4 (contract 2.3, 10.3): no hello within the deadline (1 s here) falls the scene back (`no-hello`): the bar
    /// hidden, the WAITING Coach tab WEB with the web view shown, every piece tripped for the page build, and nothing sent
    /// (no link to send on). The page's failsafe `dismiss tabs` after it finds the scene fallen back: ok, nothing changes.
    func test17NoHelloWithinTheDeadlineFallsBackAndSendsNothing() async throws {
        // WAITING is read where no clock runs, before the document starts (the deadline's second runs from there, through
        // the page's load: a load of a second or more, a slow runner's, had the scene fallen back before the read after
        // it), and again after the load unless the deadline has passed by then
        var before: RootTabController.CoachMode?
        let s = try await scene(first: "coach", hello: nil, bridge: makeBridge(linkConfig: LinkState.Config(helloDeadline: 1)),
                                built: { before = $0.root?.coachMode })
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        XCTAssertEqual(before, .waiting)
        if root.fellBack == nil { XCTAssertEqual(root.coachMode, .waiting) }
        try await expect("the no-hello fallback", within: 6) { root.fellBack != nil }
        XCTAssertEqual(root.fellBack?.why, .noHello)
        XCTAssertEqual(b.link.fellBackWhy, .noHello)
        XCTAssertTrue(root.isTabBarHidden)
        XCTAssertEqual(root.coachMode, .web)
        XCTAssertFalse(s.webView.isHidden)
        XCTAssertEqual(b.link.book.trip(screen: "tabs", pageBuild: "P1")?.reason, .noHello)
        XCTAssertFalse(b.screens.stackAttached)
        try await sleep(0.3)
        XCTAssertEqual(b.pageLink.records.count, 0, "no link: no screens.off, no covered")
        let inPage = await got(s)
        XCTAssertEqual(inPage.count, 0)
        _ = try await message(s, "dismiss", ["screen": "tabs"]).get()   // the page's failsafe
        XCTAssertEqual(root.fellBack?.why, .noHello, "nothing changes")
        XCTAssertNil(b.link.book.declined["tabs"])
        XCTAssertEqual(b.pageLink.records.count, 0)
        let st = try await message(s, "status", [:]).get()
        XCTAssertEqual((st["fellBack"] as? [String: Any])?["why"] as? String, "no-hello")
    }

    // MARK: 18. A tabs trip (H8 test 5)

    /// H8 test 5 (contract 4.2, 4.4, 10.3, D21): three failed `tabs.select` in a row (the owner's re-tap and its two
    /// restates, each answered `bad-args`) trip the bar and the scene falls back (`failures`) in one turn: the chat
    /// popped, the bar hidden, the web view shown. Then the page hears `screens.off` for `coach` (`needs`, with the
    /// composer's words), `coachHome` (`needs`) and `tabs` (`failures`), in that order, and `shell.covered {on:false}`
    /// (the NATIVE Coach tab was selected). It answers without `took`: the words stay native.
    func test18ThreeFailedTabsSelectsTripTheBarAndTheFallbackTellsThePageInOrder() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        root.setHome(s.home)   // NATIVE (H10 gives N's hub)
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "selectTab", ["tab": "coach"]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        b.screens.coach.draft.text = "  Words the owner typed\n"
        await setHow(s, "tabs.select", "fail:bad-args")
        _ = await js(s, "window.__got = []; 0")
        tap(s, "coach")   // a re-tap: its tabs.select fails, and so do the two restates after it
        try await expect("the bar tripped and the root fell back") { root.fellBack != nil }
        XCTAssertEqual(root.fellBack?.why, .failures)
        XCTAssertEqual(b.link.book.trip(screen: "tabs", pageBuild: "P1")?.reason, .failures)
        XCTAssertEqual(root.coachSlot.nav.viewControllers.count, 1, "the chat popped")
        XCTAssertEqual(b.screens.shown, [])
        XCTAssertFalse(b.screens.stackAttached, "a later present is 60's overlay")
        XCTAssertTrue(root.isTabBarHidden)
        XCTAssertEqual(root.coachMode, .web)
        XCTAssertFalse(s.webView.isHidden)
        try await expect("the page told, then uncovered") { await self.calls(s, "shell.covered").count == 1 }
        try await expect("the link idle again") { b.pageLink.pending == 0 }
        let told = await got(s).filter { $0.name == "screens.off" || $0.name == "shell.covered" }
        XCTAssertEqual(told.map(\.name), ["screens.off", "screens.off", "screens.off", "shell.covered"])
        XCTAssertEqual(told.map { $0.args["screen"] as? String }, ["coach", "coachHome", "tabs", nil])
        XCTAssertEqual(told.map { $0.args["why"] as? String }, ["needs", "needs", "failures", nil])
        XCTAssertEqual(told.first?.args["draft"] as? String, "Words the owner typed", "the composer's words, trimmed")
        XCTAssertEqual(told.dropFirst().compactMap { $0.args["draft"] as? String }, [], "a draft goes with coach alone")
        XCTAssertEqual(told.last?.on, false)
        XCTAssertEqual(b.screens.coach.draft.text, "  Words the owner typed\n", "no took: the words stay native")
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 3, "the re-tap's and two restates; none after the fallback")
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: s.webView), 0)
    }

    // MARK: 19. dismiss tabs (H8 test 6)

    /// H8 test 6 (contract 2.3, 3.6, 10.3, D32, I14): the page's `dismiss {screen:'tabs'}` under a live tab root falls
    /// the scene back within that one message (`page`: never two bars), declines `tabs` for the page build, and the page
    /// hears `screens.off` for its live `coach` and `coachHome` (`needs`) but none for `tabs`; sent again (the page's
    /// failsafe), and under a classic root, it is answered and changes nothing. The whole event runs inside one `tabs`
    /// section (contract 10.2, 10.3): each `screens.off` is queued while `section.tabs.marker` reads inside.
    func test19DismissTabsFallsBackDeclinesAndSendsNoScreensOffForTabs() async throws {
        let s = try await scene(first: "settings")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        let marker = s.bridge.folder.appendingPathComponent("section.tabs.marker")
        var queuedIn: [UInt8] = []
        let earlier = b.pageLink.onRecord
        b.pageLink.onRecord = { r in
            earlier?(r)
            if r.name == "screens.off", !r.sent, r.outcome == nil { queuedIn.append((try? Data(contentsOf: marker))?.last ?? 0) }
        }
        _ = try await message(s, "dismiss", ["screen": "tabs"]).get()
        XCTAssertEqual(queuedIn, [SectionMarker.inside, SectionMarker.inside], "the offs go out inside the fallback's section")
        XCTAssertEqual((try? Data(contentsOf: marker))?.last, SectionMarker.outside, "and it ended with the event")
        XCTAssertEqual(root.fellBack?.why, .page)
        XCTAssertTrue(root.isTabBarHidden, "hidden by the answer: never two bars (I14)")
        XCTAssertEqual(b.link.fellBackWhy, .page)
        XCTAssertEqual(b.link.book.declined["tabs"], "P1")
        XCTAssertEqual(b.link.liveScreens, [])
        try await expect("the live pieces' screens.off") { await self.calls(s, "screens.off").count == 2 }
        _ = try await message(s, "dismiss", ["screen": "tabs"]).get()
        try await sleep(0.3)
        let offs = await calls(s, "screens.off")
        XCTAssertEqual(offs.map { $0.args["screen"] as? String }, ["coach", "coachHome"], "none for tabs, nothing for the second dismiss")
        XCTAssertEqual(offs.map { $0.args["why"] as? String }, ["needs", "needs"])
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.count, 0, "Settings was selected: nothing to uncover")
        XCTAssertEqual(root.selected, "settings")

        let c = try await scene(allowed: false, hello: ["coach"])
        _ = try await message(c, "dismiss", ["screen": "tabs"]).get()
        XCTAssertEqual(c.binding?.link.liveScreens, ["coach"], "a classic root: nothing changes")
        XCTAssertNil(c.binding?.link.book.declined["tabs"])
        XCTAssertNil(c.binding?.link.fellBackWhy)
    }

    // MARK: 20. The policy file (H8 test 7)

    /// H8 test 7 (contract 8.3, 10.1, 10.3): the policy file turning `coachHome` off turns the Coach tab WEB at once (the
    /// web view shown and, Coach being selected, the page uncovered) and takes the chat with it (`needs`: joint), the bar
    /// staying; turning `tabs` off then falls the scene back at once (`policy`), with no decline.
    func test20ThePolicyTurnsTheCoachTabWebAndThenTheBarOff() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        var policy = Policy.defaults
        s.bridge.environment.policy = { policy }
        XCTAssertEqual(root.coachMode, .waiting)
        try await expect("covered on after the hello (a WAITING Coach tab)") { await self.calls(s, "shell.covered").map(\.on) == [true] }
        policy = Policy(screens: ["coachHome": .off])
        s.bridge.policyChanged(screens: ["coachHome"])
        XCTAssertEqual(root.coachMode, .web, "at once")
        XCTAssertFalse(s.webView.isHidden)
        XCTAssertNil(root.fellBack)
        XCTAssertTrue(b.link.isLive("tabs"), "the bar stays")
        XCTAssertFalse(b.link.isLive("coach"), "joint: the chat goes with the Coach tab")
        try await expect("covered off and the two offs") {
            let offs = await self.calls(s, "screens.off").count
            let covered = await self.calls(s, "shell.covered").count
            return offs == 2 && covered == 2
        }
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true, false])
        let offs = await calls(s, "screens.off")
        XCTAssertEqual(offs.map { $0.args["screen"] as? String }, ["coach", "coachHome"])
        XCTAssertEqual(offs.map { $0.args["why"] as? String }, ["needs", "withdrawn"])

        policy = Policy(screens: ["coachHome": .off, "tabs": .off])
        s.bridge.policyChanged(screens: ["tabs"])
        XCTAssertEqual(root.fellBack?.why, .policy)
        XCTAssertTrue(root.isTabBarHidden)
        XCTAssertNil(b.link.book.declined["tabs"], "no decline: on again from the launch after the policy says so")
        try await expect("tabs off with the policy's word") { await self.calls(s, "screens.off").count == 3 }
        let last = await calls(s, "screens.off").last
        XCTAssertEqual(last?.args["screen"] as? String, "tabs")
        XCTAssertEqual(last?.args["why"] as? String, "policy")
        try await sleep(0.3)
        let after = await calls(s, "shell.covered")
        XCTAssertEqual(after.count, 2, "the Coach tab was WEB already: nothing more to uncover")
    }

    // MARK: 21. The shell's switch (H8 test 8)

    /// H8 test 8 (contract 3.5, 10.1, D5): `setSwitch {tabs, on:false}` falls the scene back now (`switch`), answers the
    /// status (`switches.tabs` false) and holds at the next launch (the classic root); under that classic root `on:true`
    /// is accepted, changes nothing in the launch (`needs: ["root"]`) and gives the tab root from the next launch;
    /// `no-switch` for any other piece.
    func test21SetSwitchOffFallsBackNowAndHoldsOnActsFromTheNextLaunch() async throws {
        let home = makeHome()
        let s = try await scene(first: "progress", bridge: makeBridge(home: home))
        let root = try XCTUnwrap(s.root)
        var why = await refusal(s, "setSwitch", ["screen": "coach", "on": false])
        XCTAssertEqual(why, "no-switch: this binary keeps no switch for coach")
        why = await refusal(s, "setSwitch", ["screen": "coachHome", "on": false])
        XCTAssertEqual(code(why), "no-switch")
        XCTAssertNil(root.fellBack)
        let st = try await message(s, "setSwitch", ["screen": "tabs", "on": false]).get()
        XCTAssertEqual(root.fellBack?.why, .switch)
        XCTAssertTrue(root.isTabBarHidden)
        XCTAssertEqual(st["switches"] as? [String: Bool], ["tabs": false])
        XCTAssertEqual(st["root"] as? String, "tabs")
        XCTAssertEqual((st["fellBack"] as? [String: Any])?["why"] as? String, "switch")
        XCTAssertEqual(((st["screens"] as? [String: Any])?["tabs"] as? [String: Any])?["off"] as? String, "device")
        try await expect("tabs off with the switch's word") { await self.calls(s, "screens.off").last?.args["why"] as? String == "switch" }
        XCTAssertFalse(decidesTabRoot(makeBridge(home: home)), "the next launch: the classic root")

        let c = try await scene(hello: ["coach"], bridge: makeBridge(home: home))
        XCTAssertNil(c.root, "the switch holds: a classic root")
        let on = try await message(c, "setSwitch", ["screen": "tabs", "on": true]).get()
        XCTAssertEqual(on["switches"] as? [String: Bool], ["tabs": true])
        XCTAssertEqual(on["root"] as? String, "classic")
        XCTAssertTrue(on["fellBack"] is NSNull)
        let bar = try XCTUnwrap((on["screens"] as? [String: Any])?["tabs"] as? [String: Any])
        XCTAssertEqual(bar["off"] as? String, "needs")
        XCTAssertEqual(bar["needs"] as? [String], ["root"], "on from the next launch")
        XCTAssertEqual(c.binding?.link.liveScreens, ["coach"], "nothing changes in this launch")
        XCTAssertTrue(decidesTabRoot(makeBridge(home: home)), "the next launch: the tab root")
    }

    // MARK: Build 65's piece

    private static let build65 = ["coach", "coachHome", "settings", "tabs"]

    /// Build 65's binary before a page names `settings`: the install puts it among the screens and the flag says
    /// which row kinds the binary draws; the answer to a page that names build 61's three is build 61's, the root and the
    /// Coach tab as there; the status has its row; and a page that names it gets the name back, nothing else added.
    func testBuild65sBinaryOffersSettingsAndAPageThatDoesNotNameItGetsBuild61sAnswer() async throws {
        let s = try await scene(first: "log", hello: nil, bridge: makeBridge(binary: Self.build65), flag: true)
        XCTAssertEqual(s.installed, ShellInstall(screens: ["coach", "coachHome", "settings", "tabs"], tabsRoot: true))
        let kinds = await js(s, "JSON.stringify(window.__FP_SHELL.settings)") as? String
        XCTAssertEqual(kinds, #"{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]}"#)
        let h = try await hello(s)
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "tabs"])
        XCTAssertEqual(s.binding?.link.isLive("settings"), false)
        XCTAssertNil(s.root?.fellBack)
        let st = try await message(s, "status", [:]).get()
        let row = try XCTUnwrap((st["screens"] as? [String: Any])?["settings"] as? [String: Any])
        XCTAssertEqual(row["on"] as? Bool, true)
        XCTAssertEqual(row["live"] as? Bool, false, "this document does not have it")

        let n = try await scene(first: "log", hello: nil, bridge: makeBridge(binary: Self.build65))
        let named = try await hello(n, Self.all + ["settings"])
        XCTAssertEqual(named["screens"] as? [String], ["coach", "coachHome", "settings", "tabs"])
        XCTAssertEqual(Set(named.keys), Set(h.keys), "the reply gains nothing but the name")
        XCTAssertEqual(n.root?.isTabBarHidden, false)
    }

    // MARK: 22. After a fallback (H8 test 9)

    /// H8 test 9 (contract 2.3, 3.3, 3.4, 10.3, H-G3): after a fallback `selectTab` and `sheets` are refused `off`; the
    /// web view's user scripts hold the document-start script that deletes the flag's `tabs`, after the flag's own, so
    /// the scene's next document boots with no `tabs` in its flag (the rest of it kept); its hello gets the classic rule,
    /// `tabs` and `coachHome` left out, and no `tabs` in the reply.
    func test22AfterAFallbackLaterDocumentsHaveNoTabsAndHellosAreClassic() async throws {
        let s = try await scene(first: "log", flag: true)
        let root = try XCTUnwrap(s.root)
        let first = await js(s, "JSON.stringify(window.__FP_SHELL.tabs)") as? String
        XCTAssertEqual(first, #"{"bar":{"h":83,"safe":34},"selected":"log"}"#, "the tab root's flag")
        let ucc = s.webView.configuration.userContentController
        XCTAssertFalse(ucc.userScripts.contains { $0.source == ShellBridge.dropTabsScript })
        _ = try await message(s, "setSwitch", ["screen": "tabs", "on": false]).get()
        XCTAssertNotNil(root.fellBack)
        var why = await refusal(s, "selectTab", ["tab": "progress"])
        XCTAssertEqual(why, "off: no live tab root")
        why = await refusal(s, "sheets", ["open": true])
        XCTAssertEqual(why, "off: no live tab root")
        let scripts = ucc.userScripts.map(\.source)
        let flagAt = try XCTUnwrap(scripts.firstIndex { $0.hasPrefix("window.__FP_SHELL = ") })
        let dropAt = try XCTUnwrap(scripts.firstIndex(of: ShellBridge.dropTabsScript), "the delete script is in")
        XCTAssertLessThan(flagAt, dropAt, "after the flag's")
        XCTAssertEqual(scripts.filter { $0 == ShellBridge.dropTabsScript }.count, 1)
        XCTAssertTrue(ucc.userScripts[dropAt].isForMainFrameOnly)
        XCTAssertEqual(ucc.userScripts[dropAt].injectionTime, .atDocumentStart)

        try await load(s)   // the scene's next document
        let tabs = await js(s, "typeof window.__FP_SHELL.tabs") as? String
        XCTAssertEqual(tabs, "undefined", "no tabs in its flag: the page boots classic")
        let binary = await js(s, "JSON.stringify(window.__FP_SHELL.binary)") as? String
        XCTAssertEqual(binary, #"["coach","coachHome","tabs"]"#, "the rest of the flag stays")
        let h = try await hello(s, Self.all, boot: "b2")
        XCTAssertEqual(h["screens"] as? [String], ["coach"], "tabs and coachHome left out: the classic rule (60's overlay chat)")
        XCTAssertNil(h["tabs"])
        XCTAssertEqual(s.binding?.screens.stackAttached, false)
        XCTAssertEqual(root.selected, "log", "the selection never moved")
    }

    // MARK: 23. The Coach tab's modes (H8 test 10)

    /// H8 test 10 (contract 1.4, 3.6, 8.3, D17, I13): the Coach tab's modes belong to the scene. A WAITING tab turns WEB
    /// 3 s after the hello's answer (not before), shows the web view and uncovers the page while selected, and stays WEB
    /// across a reload with no net; a WAITING tab turns WEB at once on `dismiss coachHome`, after which no reload brings
    /// WAITING or the net back; a NATIVE tab across a reload is named in `up`, taken over with no net, and stays NATIVE.
    func test23TheCoachTabsModesBelongToTheScene() async throws {
        XCTAssertEqual(ShellBridge.coachNetSeconds, 3)
        let w = try await scene(first: "coach", hello: nil, bridge: makeBridge(net: ShellBridge.coachNetSeconds))
        let wroot = try XCTUnwrap(w.root)
        let asked = Date()
        try await hello(w)
        XCTAssertEqual(wroot.coachMode, .waiting)
        XCTAssertNotNil(w.binding?.coachNet, "the net runs")
        try await expect("WEB 3 s after the answer", within: 8) { wroot.coachMode == .web }
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(asked), ShellBridge.coachNetSeconds, "not before 3 s")
        XCTAssertFalse(w.webView.isHidden, "the web view shows")
        XCTAssertNil(w.binding?.coachNet)
        try await expect("covered on after the hello, off when it turned WEB") { await self.calls(w, "shell.covered").map(\.on) == [true, false] }
        try await load(w)
        try await hello(w, Self.all, boot: "b2")
        XCTAssertEqual(wroot.coachMode, .web, "WEB stays WEB across a reload")
        XCTAssertNil(w.binding?.coachNet, "no net for a WEB tab")

        let d = try await scene(first: "coach", bridge: makeBridge(net: ShellBridge.coachNetSeconds))
        let droot = try XCTUnwrap(d.root)
        XCTAssertEqual(droot.coachMode, .waiting)
        _ = try await message(d, "dismiss", ["screen": "coachHome"]).get()
        XCTAssertEqual(droot.coachMode, .web, "at once")
        XCTAssertFalse(d.webView.isHidden)
        XCTAssertNil(d.binding?.coachNet, "the net went")
        try await expect("covered on, then off") { await self.calls(d, "shell.covered").map(\.on) == [true, false] }
        try await load(d)
        try await hello(d, Self.all, boot: "b2")
        XCTAssertEqual(droot.coachMode, .web, "after the scene's first declaration no reload brings WAITING back")
        XCTAssertNil(d.binding?.coachNet, "nor the net")
        droot.setCoachMode(.waiting)
        XCTAssertEqual(droot.coachMode, .web, "WAITING never returns in the scene")

        let n = try await scene(first: "coach", hello: nil, bridge: makeBridge(net: ShellBridge.coachNetSeconds))
        let nroot = try XCTUnwrap(n.root)
        nroot.setHome(n.home)   // NATIVE (from H10: the page's present coachHome)
        try await hello(n)
        XCTAssertNil(n.binding?.coachNet, "a NATIVE tab runs no net")
        try await load(n)
        let h = try await hello(n, Self.all, boot: "b2")
        XCTAssertEqual(h["up"] as? [String], ["coachHome"], "the NATIVE tab named in up: the new document takes it over")
        XCTAssertNil(n.binding?.coachNet, "taken over: no present, no net")
        try await sleep(3.3)
        XCTAssertEqual(nroot.coachMode, .native, "still NATIVE after 3 s")
        XCTAssertTrue(n.webView.isHidden)
        let covered = await calls(n, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true], "the new document is covered after its hello")
    }

    // MARK: 24. A reload on a NATIVE Coach tab (H8 test 11)

    /// H8 test 11 (contract 3.2, 4.3, I3): a reload with Coach selected, NATIVE and the chat pushed: the hello's `up`
    /// names both, the reply carries the selection, and the resync covers the page and asks for the chat's snapshot, with
    /// no `tabs.select`; the NATIVE tab and the chat stay for the page to take over.
    func test24AReloadOnANativeCoachTabCoversThePageAndSendsNoTabsSelect() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        root.setHome(s.home)
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        try await load(s)
        let h = try await hello(s, Self.all, boot: "b2")
        XCTAssertEqual(h["up"] as? [String], ["coach", "coachHome"])
        XCTAssertEqual((h["tabs"] as? [String: Any])?["selected"] as? String, "coach")
        try await expect("covered on and the snapshot asked for") {
            let covered = await self.calls(s, "shell.covered").map(\.on)
            let snapshots = await self.calls(s, "coach.snapshot").count
            return covered == [true] && snapshots == 1
        }
        try await sleep(0.3)
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 0, "never tabs.select at the resync")
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.count, 1)
        XCTAssertEqual(root.coachMode, .native)
        XCTAssertEqual(root.coachSlot.nav.viewControllers.count, 2, "the chat stays for the page to take over")
        XCTAssertEqual(b.screens.shown, ["coach"])
    }

    /// A reload under the pushed chat whose new page leaves `tabs` out (an OTA page with `FP_TABS` false, contract 2.5,
    /// 10.3): the scene falls back at the hello before the reply is formed, so the chat that went with the Coach tab's
    /// stack is not named in `up` and is not resynced; the hello gets the classic rule (60's overlay chat on offer).
    func test24bAReloadWhoseHelloLeavesTabsOutDropsThePushedChatBeforeTheReply() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        root.setHome(s.home)
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        try await load(s)
        let h = try await hello(s, ["coach"], boot: "b2")
        XCTAssertEqual(h["screens"] as? [String], ["coach"], "the classic rule")
        XCTAssertNil(h["up"], "the chat went with the stack: nothing to take over")
        XCTAssertNil(h["tabs"])
        XCTAssertEqual(root.fellBack?.why, .page)
        XCTAssertEqual(root.coachSlot.nav.viewControllers.count, 1)
        XCTAssertEqual(b.screens.shown, [])
        XCTAssertFalse(b.screens.stackAttached)
        try await sleep(0.3)
        let resynced = await got(s).map(\.name)
        XCTAssertEqual(resynced, [], "no snapshot, no covered: nothing of the chat is this document's")
    }

    // MARK: 25. Status (H8 test 12)

    /// H8 test 12 (contract 3.10, 10.5): the status names the root built at scene connect (`tabs`, still after a
    /// fallback; `classic`), the fallback's word and time, the shell's switches, the policy file's last check, the strays
    /// and `leftAny` counters, and the pieces' offs: `page` for a decline (Try again clears it), `needs` with the pieces
    /// needed, `["root"]` for the bar whose checks pass with no live tab root.
    func test25TheStatusNamesTheRootTheFallbackTheSwitchesAndTheOffs() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        var state = PolicyState()
        state.record(.body(Data(#"{"v":1}"#.utf8)), at: Date(timeIntervalSince1970: 1_700_000_000))
        s.bridge.environment.policyState = { state }
        var st = try await message(s, "status", [:]).get()
        XCTAssertEqual(st["root"] as? String, "tabs")
        XCTAssertTrue(st["fellBack"] is NSNull)
        XCTAssertEqual(st["switches"] as? [String: Bool], ["tabs": true])
        let policy = try XCTUnwrap(st["policy"] as? [String: Any])
        XCTAssertEqual((policy["at"] as? NSNumber)?.doubleValue, 1_700_000_000_000, "the last check, in ms")
        XCTAssertEqual(policy["result"] as? String, "unchanged", "its result (a file that leaves the defaults)")
        XCTAssertNotNil((st["counters"] as? [String: Any])?["leftAny"] as? [String: Any])
        XCTAssertEqual(((st["screens"] as? [String: Any])?["tabs"] as? [String: Any])?["live"] as? Bool, true)
        root.selectedIndex = ShellTabs.ids.firstIndex(of: "progress")!   // a stray
        _ = try await message(s, "dismiss", ["screen": "tabs"]).get()
        st = try await message(s, "status", [:]).get()
        XCTAssertEqual(((st["counters"] as? [String: Any])?["strays"] as? [String: Any])?["launch"] as? Int, 1)
        XCTAssertEqual(st["root"] as? String, "tabs", "a fallen-back tab root stays tabs")
        let fell = try XCTUnwrap(st["fellBack"] as? [String: Any])
        XCTAssertEqual(fell["why"] as? String, "page")
        XCTAssertEqual((fell["at"] as? NSNumber)?.doubleValue ?? 0, Date().timeIntervalSince1970 * 1000, accuracy: 5000)
        let screens = try XCTUnwrap(st["screens"] as? [String: Any])
        let bar = try XCTUnwrap(screens["tabs"] as? [String: Any])
        XCTAssertEqual(bar["off"] as? String, "page")
        XCTAssertEqual(bar["canReset"] as? Bool, true)
        XCTAssertEqual(bar["live"] as? Bool, false)
        let home = try XCTUnwrap(screens["coachHome"] as? [String: Any])
        XCTAssertEqual(home["off"] as? String, "needs")
        XCTAssertEqual(home["needs"] as? [String], ["tabs"])
        let coach = try XCTUnwrap(screens["coach"] as? [String: Any])
        XCTAssertEqual(coach["on"] as? Bool, true, "the next document's: 60's overlay chat")
        XCTAssertEqual(coach["live"] as? Bool, false, "off for this document")
        // Try again clears the decline: the bar's own checks pass again and it needs a tab root (the next launch)
        let reset = try await message(s, "reset", ["screen": "tabs"]).get()
        let again = try XCTUnwrap((reset["screens"] as? [String: Any])?["tabs"] as? [String: Any])
        XCTAssertEqual(again["off"] as? String, "needs")
        XCTAssertEqual(again["needs"] as? [String], ["root"])
        XCTAssertEqual((reset["fellBack"] as? [String: Any])?["why"] as? String, "page", "the scene's fallback stays")

        let c = try await scene(allowed: false, hello: ["coach"])
        let cst = try await message(c, "status", [:]).get()
        XCTAssertEqual(cst["root"] as? String, "classic")
        XCTAssertTrue(cst["fellBack"] is NSNull)
        XCTAssertEqual(cst["switches"] as? [String: Bool], ["tabs": true])
        XCTAssertTrue(cst["policy"] is NSNull, "no policy state from this host")
        let cbar = try XCTUnwrap((cst["screens"] as? [String: Any])?["tabs"] as? [String: Any])
        XCTAssertEqual(cbar["off"] as? String, "needs")
        XCTAssertEqual(cbar["needs"] as? [String], ["root"])
    }

    // MARK: 26. The composer's words (H8 test 13)

    /// H8 test 13 (contract 4.2, D21, D38, G18): every `screens.off {screen:'coach'}` carries the native composer's
    /// unsent words, trimmed (here the policy file takes 60's overlay chat away under a classic root: any reason, any
    /// root). An answer with `took: true` empties the composer and `fpDraft.coach`; one without `took`, a refusal, a
    /// thrown error and a timeout each keep them; an empty composer sends no `draft`; the page's own `dismiss coach` sends
    /// no `screens.off` and hands nothing over.
    func test26TheComposersWordsGoToThePageOnlyWhenItTookThem() async throws {
        let home = makeHome()
        let s = try await scene(allowed: false, hello: nil, bridge: makeBridge(home: home))
        let b = try XCTUnwrap(s.binding)
        var policy = Policy.defaults
        s.bridge.environment.policy = { policy }
        let draft = b.screens.coach.draft
        var round = 0
        /// A new document with the overlay chat live and `words` in the composer, linked; the page answers `screens.off`
        /// as `how` (with `took` when `took`).
        func linked(_ words: String, how: String = "ok", took: Bool = false) async throws {
            round += 1
            policy = .defaults
            if round > 1 { try await load(s) }
            try await hello(s, ["coach"], boot: "b\(round)")
            XCTAssertEqual(b.link.liveScreens, ["coach"], "round \(round)")
            draft.text = words
            b.pageLink.timeoutScale = how == "never" ? 0.25 : 1   // the round that times out does so in 0.5 s
            await setHow(s, "screens.off", how)
            _ = await js(s, "window.__took = \(took); 0")
        }
        /// The policy file takes the chat away: the `screens.off` the page got, and how it ended.
        func takeAway() async throws -> (Call?, String?) {
            let before = b.pageLink.records.filter { $0.name == "screens.off" }.count
            policy = Policy(screens: ["coach": .off])
            s.bridge.policyChanged(screens: ["coach"])
            try await expect("round \(round): the screens.off ended", within: 6) {
                let offs = b.pageLink.records.filter { $0.name == "screens.off" }
                return offs.count == before + 1 && offs.last?.outcome != nil
            }
            let sent = await calls(s, "screens.off").last
            return (sent, b.pageLink.records.last { $0.name == "screens.off" }?.outcome)
        }
        try await linked("  The words I typed \n", took: true)
        var (off, outcome) = try await takeAway()
        XCTAssertEqual(off?.args["screen"] as? String, "coach")
        XCTAssertEqual(off?.args["why"] as? String, "withdrawn")
        XCTAssertEqual(off?.args["draft"] as? String, "The words I typed", "trimmed")
        XCTAssertEqual(outcome, "done")
        XCTAssertEqual(draft.text, "", "took: the composer empties")
        XCTAssertNil(home.defaults.string(forKey: CoachComposerDraft.defaultsKey), "and fpDraft.coach goes")
        for (how, words) in [("ok", "Answered without took"), ("refuse:busy", "Refused"), ("throw", "Thrown"), ("never", "Timed out")] {
            try await linked(words, how: how)
            (off, outcome) = try await takeAway()
            XCTAssertEqual(off?.args["draft"] as? String, words, how)
            XCTAssertEqual(draft.text, words, "\(how), \(outcome ?? "-"): the words stay native")
            XCTAssertEqual(home.defaults.string(forKey: CoachComposerDraft.defaultsKey), words, how)
        }
        let outcomes = b.pageLink.records.filter { $0.name == "screens.off" }.compactMap(\.outcome)
        XCTAssertEqual(outcomes.count, 5)
        XCTAssertEqual(Array(outcomes.prefix(3)), ["done", "done", "refused busy"])
        XCTAssertTrue(outcomes.count == 5 && outcomes[3].hasPrefix("failed script error"), "\(outcomes)")
        XCTAssertEqual(outcomes.last, "failed timeout")
        try await linked("  \n ", took: true)
        (off, outcome) = try await takeAway()
        XCTAssertNotNil(off)
        XCTAssertNil(off?.args["draft"], "an empty composer: no draft")
        // the page's own dismiss of the chat (D38): no screens.off, nothing handed over
        try await linked("Mine to keep")
        let offs = b.pageLink.records.filter { $0.name == "screens.off" }.count
        _ = try await message(s, "dismiss", ["screen": "coach"]).get()
        try await sleep(0.3)
        XCTAssertEqual(b.pageLink.records.filter { $0.name == "screens.off" }.count, offs)
        XCTAssertEqual(draft.text, "Mine to keep")
    }

    // MARK: 27. status {refresh} (H8 test 14)

    /// H8 test 14 (contract 3.10, 10.3, D43): `status {refresh: true}` asks `environment.fetchPolicy` once and answers
    /// once the fetch has ended, with what it changed acted on (a fetch that turns `tabs` off has fallen the scene back by
    /// then, `policy`); a plain `status` and a refresh inside the minute fetch nothing; a fetch that turns `tabs` on again
    /// changes nothing until the next launch (`needs: ["root"]`); a fetch that never ends is answered after the wait.
    func test27StatusRefreshFetchesThePolicyOnceAMinuteAndAnswersOnceItEnded() async throws {
        XCTAssertEqual(ShellBridge.refreshEvery, 60)
        XCTAssertEqual(ShellBridge.refreshWait, 10)
        final class Fetch {
            var count = 0
            var policy = Policy.defaults
            var next = Policy(screens: ["tabs": .off])
        }
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        let bridge = s.bridge
        let f = Fetch()
        bridge.environment.policy = { f.policy }
        bridge.environment.fetchPolicy = { [weak bridge] done in
            f.count += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak bridge] in   // a fetch takes a moment
                MainActor.assumeIsolated {
                    f.policy = f.next
                    bridge?.policyChanged(screens: ["tabs"])
                    done()
                }
            }
        }
        _ = try await message(s, "status", [:]).get()
        XCTAssertEqual(f.count, 0, "a plain status fetches nothing")
        var st = try await message(s, "status", ["refresh": true]).get()
        XCTAssertEqual(f.count, 1)
        XCTAssertEqual(root.fellBack?.why, .policy, "the fetch's off acted before the answer")
        XCTAssertEqual((st["fellBack"] as? [String: Any])?["why"] as? String, "policy")
        XCTAssertEqual(((st["screens"] as? [String: Any])?["tabs"] as? [String: Any])?["off"] as? String, "policy")
        st = try await message(s, "status", ["refresh": true]).get()
        XCTAssertEqual(f.count, 1, "inside the minute: the status as it stands")
        XCTAssertEqual((st["fellBack"] as? [String: Any])?["why"] as? String, "policy")

        bridge.refreshEvery = 0
        f.next = .defaults
        st = try await message(s, "status", ["refresh": true]).get()
        XCTAssertEqual(f.count, 2)
        let bar = try XCTUnwrap((st["screens"] as? [String: Any])?["tabs"] as? [String: Any])
        XCTAssertEqual(bar["off"] as? String, "needs")
        XCTAssertEqual(bar["needs"] as? [String], ["root"], "on from the next launch")
        XCTAssertTrue(root.isTabBarHidden, "the scene stays fallen back")

        bridge.refreshWait = 0.5
        bridge.environment.fetchPolicy = { _ in f.count += 1 }   // a fetch that never ends
        let t0 = Date()
        _ = try await message(s, "status", ["refresh": true]).get()
        XCTAssertEqual(f.count, 3)
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(t0), 0.45, "answered after the wait")
    }

    // MARK: 28. dismiss coachHome over the pushed chat

    /// The declaration's WEB half on a NATIVE Coach tab with the chat pushed (contract 3.6, 8.3): `dismiss coachHome`
    /// turns the tab WEB at once (the web view shown, the page uncovered) and the chat comes off with it, never as the
    /// owner's Back (no `coach.back`) and with nothing sent but covered; the page's own `dismiss coach` that follows
    /// finds it gone.
    func test28DismissCoachHomeOnANativeTabTakesThePushedChatOffWithIt() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        root.setHome(s.home)
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        _ = await js(s, "window.__got = []; 0")
        _ = try await message(s, "dismiss", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .web, "at once")
        XCTAssertFalse(s.webView.isHidden)
        try await expect("the chat popped before the page's own dismiss") {
            root.coachSlot.nav.viewControllers.count == 1 && b.screens.shown.isEmpty
        }
        _ = try await message(s, "dismiss", ["screen": "coach"]).get()
        try await sleep(0.3)
        let names = await got(s).map(\.name)
        XCTAssertEqual(names, ["shell.covered"], "covered off alone: no coach.back, no screens.off")
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [false])
        XCTAssertEqual(b.screens.transitions, ["present coach", "dismiss coach"], "the shell's pop, once")
        XCTAssertNil(root.fellBack)
        XCTAssertTrue(b.link.isLive("tabs"))
    }

    #if DEBUG
    // MARK: 29-33. The probe through the bridge (11-shell.md H11; its review)

    /// What the tests' probe heard: its events, as their log lines.
    private final class Heard {
        var events: [[String: Any]] = []
        func all(_ ev: String) -> [[String: Any]] { events.filter { $0["ev"] as? String == ev } }
        func last(_ ev: String) -> [String: Any]? { all(ev).last }
    }

    /// A build 61 bridge with the tests' probe as `ShellProbe.shared`, set before the scene binds so the bridge relays to
    /// it (`tearDown` takes it away).
    private func probed() -> (bridge: ShellBridge, probe: ShellProbe, heard: Heard) {
        let bridge = makeBridge()
        let heard = Heard()
        let probe = ShellProbe(bridge: bridge) { heard.events.append($0) }
        ShellProbe.shared = probe
        return (bridge, probe, heard)
    }

    /// Runs `steps` as one phase of the tests' probe, until it ends; fails the case and ends it (`WaitRanOut`) when the
    /// phase has not ended in 15 s (times the CI factor). A phase's `state` step reads the page with no bound of its own
    /// (ShellProbe's `js`), so a page that never answers left the case waiting for good.
    private func runSteps(_ probe: ShellProbe, _ steps: [[String: Any]], file: StaticString = #filePath, line: UInt = #line) async throws {
        let ended = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            var open = true   // the main thread's alone: the phase's end and the timer both come there
            probe.runPhase(steps) {
                guard open else { return }
                open = false
                c.resume(returning: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 15 * Self.slack) {
                guard open else { return }
                open = false
                c.resume(returning: false)
            }
        }
        guard ended else {
            XCTFail("never: the probe's phase ended (\(steps.compactMap { $0["op"] as? String }.joined(separator: ", ")))"
                        + (await silentPages()), file: file, line: line)
            throw WaitRanOut()
        }
    }

    /// Contract 15.3 and 8.1 step 7 (the H11 review): the probe hears each VoiceOver screen change under the funnel run
    /// whose step 7 it is. A tap to Progress, then the owner's re-tap before the page has drawn it: the move is heard once
    /// its `tabs.select` is answered, under the move's seq, never the re-tap's (a re-tap posts nothing of its own), and
    /// each run is a `funnel` event of its seq. Entering the NATIVE Coach tab is heard at once under its run; ScreenHost's
    /// own post for the chat pushed onto it is heard too, `by: screens`, with no run.
    func test29TheProbeHearsEachScreenChangeUnderItsRun() async throws {
        let (bridge, _, heard) = probed()
        let s = try await scene(first: "log", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        XCTAssertEqual(heard.all("funnel").first?["atAdopt"] as? Bool, true, "the first frame's run, at the adoption")
        await setHow(s, "tabs.select", ["late:600"])
        tap(s, "progress")
        let move = root.seq
        tap(s, "progress")
        XCTAssertEqual(root.seq, move + 1, "the re-tap took the next seq")
        try await expect("the move heard once the page answered: \(s.posts)") { s.posts == ["web"] }
        try await sleep(0.3)
        let changes = heard.all("screenChanged")
        XCTAssertEqual(changes.count, 1, "the move, once; the re-tap nothing: \(changes)")
        XCTAssertEqual(changes.first?["seq"] as? Int, move, "under the move's seq")
        XCTAssertEqual(changes.first?["rootSeq"] as? Int, move + 1, "the root's own seq is the re-tap's by then")
        XCTAssertEqual(changes.first?["by"] as? String, "root")
        XCTAssertEqual(changes.first?["why"] as? String, "run")
        XCTAssertEqual(changes.first?["target"] as? String, "web")
        XCTAssertEqual(changes.first?["selected"] as? String, "progress")
        let runs = heard.all("funnel").filter { $0["atAdopt"] == nil }
        XCTAssertEqual(runs.map { $0["seq"] as? Int }, [move, move + 1])
        XCTAssertEqual(runs.last?["again"] as? Bool, true)

        root.setHome(s.home)
        tap(s, "coach")
        XCTAssertEqual(heard.last("screenChanged")?["seq"] as? Int, root.seq, "a NATIVE Coach tab: its run, at once")
        XCTAssertEqual(heard.last("screenChanged")?["target"] as? String, "native")
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("ScreenHost's own post heard", within: 10) { heard.last("screenChanged")?["by"] as? String == "screens" }
        let pushed = try XCTUnwrap(heard.last("screenChanged"))
        XCTAssertTrue(pushed["seq"] is NSNull, "no funnel run made it")
        XCTAssertEqual(pushed["why"] as? String, "screens")
        XCTAssertEqual(pushed["target"] as? String, "native")
        XCTAssertEqual(pushed["selected"] as? String, "coach")
    }

    /// Contract 15.3 (the H11 review): a page message is logged at its answer, with the moment it came in. `status
    /// {refresh}` is answered after the forced fetch: its `page` event comes then, never when the handler returned; and
    /// one whose binding went during the fetch is answered with a refusal, logged as `pageRefused`, never as taken.
    func test30TheProbeLogsAPageMessageAtItsAnswer() async throws {
        let (bridge, _, heard) = probed()
        let s = try await scene(first: "log", bridge: bridge)
        XCTAssertNotNil(heard.all("page").first { $0["method"] as? String == "hello" }, "the hello, at its answer")
        final class Fetch { var dropBinding = false }
        let f = Fetch()
        bridge.environment.fetchPolicy = { [weak s] done in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {   // a fetch takes a moment
                MainActor.assumeIsolated {
                    if f.dropBinding, let s { s.bridge.sceneDisconnected(webView: s.webView) }
                    done()
                }
            }
        }
        _ = try await message(s, "status", ["refresh": true]).get()
        let taken = try XCTUnwrap(heard.all("page").last { $0["method"] as? String == "status" })
        XCTAssertEqual(taken["refresh"] as? Bool, true)
        let waited = (taken["t"] as? Int ?? 0) - (taken["recvT"] as? Int ?? 0)
        XCTAssertGreaterThanOrEqual(waited, 350, "logged at the answer, after the forced fetch (\(waited) ms after it came in)")

        bridge.refreshEvery = 0
        f.dropBinding = true
        let r = await message(s, "status", ["refresh": true])
        guard case .failure = r else { return XCTFail("answered though the binding went: \(r)") }
        let statuses = heard.events.filter { $0["method"] as? String == "status" }
        XCTAssertEqual(statuses.map { $0["ev"] as? String }, ["page", "pageRefused"], "the refusal logged as refused, once")
        XCTAssertNotNil(statuses.last?["refused"] as? String)
    }

    /// `tapTab` through the probe's own step (the H11 review, uikit lens): a bar a web sheet hid is tapped by no one, so the
    /// step is an error event and nothing moves; shown again, the same step taps Progress through UIKit's path.
    func test31TheProbesTapTabTapsOnlyABarAFingerCanReach() async throws {
        let (bridge, probe, heard) = probed()
        let s = try await scene(first: "log", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        try await sleep(0.5)
        root.view.layoutIfNeeded()
        guard !ShellProbe.tabControls(root, "progress").controls.isEmpty else {
            throw XCTSkip("this host draws no control under the bar (the probe's tapTab finds them in the app)")
        }
        _ = try await sheets(s, open: true)
        XCTAssertTrue(root.isTabBarHidden)
        let runs = root.funnelRuns.count
        try await runSteps(probe, [["op": "tapTab", "tab": "progress"]])
        let refused = try XCTUnwrap(heard.last("tapTab"))
        XCTAssertEqual(refused["activated"] as? Bool, false)
        XCTAssertEqual(refused["error"] as? String, "the bar is hidden (a sheet is open, or the root fell back): no finger can tap progress")
        XCTAssertEqual(root.selected, "log", "nothing tapped")
        XCTAssertEqual(root.funnelRuns.count, runs, "no funnel run")

        _ = try await sheets(s, open: false)
        try await sleep(0.8)
        try await runSteps(probe, [["op": "tapTab", "tab": "progress"]])
        let tapped = try XCTUnwrap(heard.last("tapTab"))
        XCTAssertEqual(tapped["activated"] as? Bool, true, "\(tapped)")
        XCTAssertNil(tapped["error"])
        XCTAssertEqual(root.selected, "progress")
        XCTAssertEqual(root.funnelRuns.last?.source, .tap)
    }

    /// `sceneDestroy` (20-order section 9 item 35; the H11 review): UIKit refuses it for this app, so nothing was replaced
    /// and the phase goes on; a request with no answer within the wait counts as granted: the phase ends and every state
    /// that follows says whether the web view, the root and the window the scene held are still alive (`replaced`, by
    /// `sceneDestroy`), as after a `sceneCycle`; a refusal after the wait is logged (`late`) and takes that back.
    func test32TheProbesSceneDestroyHoldsWhatTheSceneHeldUnlessUIKitRefuses() async throws {
        let (bridge, probe, heard) = probed()
        let request = ShellProbe.destroySession, wait = ShellProbe.destroyWait
        defer {
            ShellProbe.destroySession = request
            ShellProbe.destroyWait = wait
        }
        ShellProbe.destroyWait = 0.3
        _ = try await scene(first: "log", bridge: bridge)
        struct Refused: Error, CustomStringConvertible {
            var description: String { "The current device does not support multiple scenes." }
        }

        ShellProbe.destroySession = { window, refused in
            XCTAssertNotNil(window, "the page's window")
            refused(Refused())
            return "S1"
        }
        try await runSteps(probe, [["op": "sceneDestroy"], ["op": "state", "label": "refused"]])
        XCTAssertEqual(heard.last("sceneDestroy")?["session"] as? String, "S1")
        XCTAssertEqual(heard.last("sceneDestroyRefused")?["error"] as? String, "The current device does not support multiple scenes.")
        XCTAssertNil(heard.last("sceneDestroyRefused")?["late"])
        XCTAssertNil(heard.last("sceneDestroyNoAnswer"))
        XCTAssertEqual(heard.last("state")?["label"] as? String, "refused", "the phase went on")
        XCTAssertTrue(heard.last("state")?["replaced"] is NSNull, "refused: nothing was replaced")

        final class Later { var refuse: ((Error) -> Void)? }
        let later = Later()
        ShellProbe.destroySession = { _, refused in
            later.refuse = refused
            return "S2"
        }
        try await runSteps(probe, [["op": "sceneDestroy"], ["op": "state", "label": "not run: the phase ended"]])
        XCTAssertEqual(heard.last("sceneDestroyNoAnswer")?["ms"] as? Int, 300)
        XCTAssertFalse(heard.all("state").contains { $0["label"] as? String == "not run: the phase ended" })
        try await runSteps(probe, [["op": "state", "label": "granted"]])
        let granted = try XCTUnwrap(heard.last("state")?["replaced"] as? [String: Any], "what the scene held, reported")
        XCTAssertEqual(granted["by"] as? String, "sceneDestroy")
        XCTAssertEqual(granted["webView"] as? Bool, true, "this test still holds the scene: alive")
        XCTAssertEqual(granted["root"] as? Bool, true)
        XCTAssertEqual(granted["window"] as? Bool, true)

        later.refuse?(Refused())
        try await expect("the late refusal logged") { heard.last("sceneDestroyRefused")?["late"] as? Bool == true }
        try await runSteps(probe, [["op": "state", "label": "taken back"]])
        XCTAssertTrue(heard.last("state")?["replaced"] is NSNull, "refused after all: nothing replaced")
    }

    /// `press {label, where: hub}` through the probe's own step (11-shell.md H11; the H11 review): with no hub on screen it
    /// is an error event (`error`, `why` in the same words) that presses nothing, said before the accessibility runtime
    /// is touched: the Coach tab not NATIVE, not selected, and the chat pushed over the hub.
    func test33TheProbesHubPressIsAnErrorUnlessTheOwnerSeesTheHub() async throws {
        let (bridge, probe, heard) = probed()
        let s = try await scene(first: "log", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        let press: [String: Any] = ["op": "press", "label": "Open the chat", "where": "hub"]
        func check(_ words: String, file: StaticString = #filePath, line: UInt = #line) {
            let e = heard.last("press")
            XCTAssertEqual(e?["pressed"] as? Bool, false, file: file, line: line)
            XCTAssertEqual(e?["error"] as? String, words, file: file, line: line)
            XCTAssertEqual(e?["why"] as? String, words, file: file, line: line)
            XCTAssertEqual(e?["where"] as? String, "hub", file: file, line: line)
            XCTAssertEqual(e?["control"] as? String, "Open the chat", file: file, line: line)
        }
        try await runSteps(probe, [press])
        check("no hub: the Coach tab is waiting, not native")
        root.setHome(s.home)
        try await runSteps(probe, [press])
        check("the hub is not on screen: log is selected")
        tap(s, "coach")
        _ = try await message(s, "model", ["screen": "coach", "rev": 1, "json": try coachModelJSON(rev: 1)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await runSteps(probe, [press])
        check("the hub is covered: the chat is pushed over it")
    }
    #endif

    // MARK: 34-40. The native Coach tab wired (11-shell.md H10)

    /// H10 (contract 1.4, 3.6, 3.7, 8.4, 15.2): a `present coachHome` with no model is refused (build 60's words) and
    /// changes nothing, and a model alone declares nothing; on the store's model the present puts ScreenHost's home (N's
    /// root on its CoachHomeStore) at the Coach stack's root and turns the tab NATIVE: the web view hidden, the WAITING net
    /// gone, `describe().root.coach.root` the home's route, VoiceOver on the hub, and covered on once more from the root
    /// while Coach is selected (none of the bridge's own). `dismiss coachHome` turns it WEB: the web view shown, covered
    /// off. A present from WEB turns it NATIVE again on the same home; while Coach is not selected neither sends covered.
    func test34PresentCoachHomeTurnsTheTabNativeOnTheStoresModelAndDismissTurnsItWeb() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        XCTAssertEqual(root.coachMode, .waiting)
        try await expect("covered on after the hello (WAITING)") { await self.calls(s, "shell.covered").map(\.on) == [true] }
        let why = await refusal(s, "present", ["screen": "coachHome"])
        XCTAssertEqual(why, "no coachHome model to open on")
        XCTAssertEqual(root.coachMode, .waiting, "no model: nothing presented")
        XCTAssertNotNil(b.coachNet, "still on its net")
        _ = try await message(s, "model", ["screen": "coachHome", "rev": 2, "json": try homeJSON(rev: 2)]).get()
        XCTAssertEqual(b.screens.home.model?.rev, 2, "the store holds the page's model")
        XCTAssertEqual(String(decoding: try Data(contentsOf: s.bridge.folder.appendingPathComponent("model.coachHome.marker")), as: UTF8.self),
                       "model coachHome@P1 shell 61\n0", "its section's line names the page build and the shell, and it ended (test 46: inside it)")
        XCTAssertEqual(root.coachMode, .waiting, "a model alone declares nothing")
        s.posts = []
        _ = try await message(s, "present", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .native)
        let home = try XCTUnwrap(root.coachSlot.nav.viewControllers.first)
        XCTAssertTrue(home is ScreenHostingController, "ScreenHost's own controller of N's root")
        XCTAssertTrue(root.coachSlot.home === home, "the root's home")
        XCTAssertTrue(b.screens.hostView("coachHome") === home.view)
        XCTAssertTrue(s.webView.isHidden)
        XCTAssertTrue(s.webView.accessibilityElementsHidden)
        XCTAssertNil(b.coachNet, "declared: the net went")
        XCTAssertEqual(s.posts, ["top"], "VoiceOver hears the hub")
        XCTAssertEqual(b.screens.shown, ["coachHome"])
        var coach = try XCTUnwrap((s.bridge.describe()["root"] as? [String: Any])?["coach"] as? [String: Any])
        XCTAssertEqual(coach["root"] as? String, "hub")
        XCTAssertEqual(coach["mode"] as? String, "native")
        // contract 15.3: ScreenHost's report gives each screen up its host, coachHome's too
        let entry = try XCTUnwrap((b.screens.describe()["screens"] as? [String: Any])?["coachHome"] as? [String: Any])
        XCTAssertEqual(entry["host"] as? String, "stack")
        XCTAssertEqual(entry["presented"] as? Bool, true)
        XCTAssertEqual(entry["inWindow"] as? Bool, true)
        XCTAssertEqual(entry["route"] as? String, "hub")
        XCTAssertEqual(entry["rev"] as? Int, 2)
        XCTAssertEqual(entry["boot"] as? String, "b1")
        try await expect("covered on again, from the root") { await self.calls(s, "shell.covered").map(\.on) == [true, true] }
        _ = try await message(s, "dismiss", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .web)
        XCTAssertFalse(s.webView.isHidden)
        XCTAssertFalse(s.webView.accessibilityElementsHidden)
        XCTAssertEqual(b.screens.shown, [])
        XCTAssertNil((b.screens.describe()["screens"] as? [String: Any])?["coachHome"], "not up: no entry")
        coach = try XCTUnwrap((s.bridge.describe()["root"] as? [String: Any])?["coach"] as? [String: Any])
        XCTAssertEqual(coach["mode"] as? String, "web")
        try await expect("covered off") { await self.calls(s, "shell.covered").map(\.on) == [true, true, false] }
        _ = try await message(s, "present", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .native, "WEB turns NATIVE again on a present")
        XCTAssertTrue(root.coachSlot.nav.viewControllers.first === home, "on the same home")
        try await expect("covered on: WEB to NATIVE with Coach selected") {
            await self.calls(s, "shell.covered").map(\.on) == [true, true, false, true]
        }
        tap(s, "log")
        try await expect("covered off: Coach left") { await self.calls(s, "shell.covered").map(\.on) == [true, true, false, true, false] }
        _ = try await message(s, "dismiss", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .web)
        _ = try await message(s, "present", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .native)
        try await sleep(0.3)
        try await linkIdle(s)
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true, true, false, true, false], "Coach not selected: no covered either way")
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: s.webView), 0)
    }

    /// H10 (contract 1.4, 3.2, 8.3, I13): a reload under the NATIVE Coach tab keeps it NATIVE on its last model
    /// (`documentGone(keep: true)`); hello's `up` names `coachHome`, and the resync asks for `coachHome.snapshot` and
    /// applies the new document's model (another boot, whatever its rev), with covered on and no `tabs.select`. A
    /// snapshot that does not decode counts against `coachHome` and leaves the model drawn.
    func test35AReloadKeepsTheNativeTabOnItsLastModelUntilTheSnapshot() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        try await presentHome(s, rev: 7)
        XCTAssertEqual(root.coachMode, .native)
        try await load(s)
        XCTAssertEqual(root.coachMode, .native, "a document start changes no mode")
        XCTAssertEqual(b.screens.home.model?.rev, 7, "the last model stays drawn")
        XCTAssertEqual(b.screens.home.model?.boot, "b1")
        XCTAssertTrue(b.screens.isUp("coachHome"))
        let snapshot = try homeJSON(boot: "b2", rev: 1, connect: true)
        _ = await js(s, "window.__json['coachHome.snapshot'] = \(Self.jsString(snapshot)); 0")
        let h = try await hello(s, Self.all, boot: "b2")
        XCTAssertEqual(h["up"] as? [String], ["coachHome"], "the NATIVE tab named in up: the new document takes it over")
        try await expect("the snapshot applied") { b.screens.home.model?.boot == "b2" }
        XCTAssertEqual(b.screens.home.model?.rev, 1, "the new document's, whatever its rev")
        XCTAssertEqual(b.screens.homeRoute, "connect")
        XCTAssertEqual(root.coachMode, .native)
        XCTAssertNil(b.coachNet, "taken over: no net")
        let snapshots = await calls(s, "coachHome.snapshot")
        XCTAssertEqual(snapshots.count, 1)
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [true])
        let selects = await calls(s, "tabs.select")
        XCTAssertEqual(selects.count, 0, "never tabs.select at the resync")
        // a reload whose snapshot does not decode: counted, the model stays drawn
        try await load(s)
        _ = await js(s, "window.__json['coachHome.snapshot'] = 'not a model'; 0")
        try await hello(s, Self.all, boot: "b3")
        try await expect("the undecodable snapshot counted") { b.link.book.screens["coachHome"]?.modelFailures == 1 }
        XCTAssertEqual(b.screens.home.model?.boot, "b2", "drawn until a model that decodes")
        XCTAssertEqual(root.coachMode, .native)
    }

    /// H10 (contract 3.7, 4.4, 8.3, 10.1, 10.2, I12): three hub models in a row that do not decode (each read in its own
    /// `model coachHome@` section, which ends; test 46 shows a model applied inside it) trip `coachHome` for the page
    /// build, and `coach` goes with it (`needs`): the Coach tab turns WEB at once, the pushed
    /// chat comes off (never as the owner's Back), the page hears `screens.off` for both and covered off (Coach was
    /// selected); the bar stays, and a later `present coachHome` is build 60's "not on".
    func test36ThreeUndecodableHubModelsTripCoachHomeAndTheChatGoesWithIt() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        try await presentHome(s, rev: 2)
        _ = try await message(s, "model", ["screen": "coach", "rev": 3, "json": try coachModelJSON(rev: 3)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed over the hub", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        _ = await js(s, "window.__got = []; 0")
        let marker = s.bridge.folder.appendingPathComponent("model.coachHome.marker")
        for rev in 4..<7 {
            _ = try await message(s, "model", ["screen": "coachHome", "rev": rev, "json": "not a model"]).get()
            XCTAssertEqual((try? Data(contentsOf: marker))?.last, SectionMarker.outside, "its section ended, the model counted (test 46: inside it)")
            if rev < 6 { XCTAssertTrue(b.link.isLive("coachHome"), "not yet at rev \(rev)") }
        }
        let trip = try XCTUnwrap(b.link.book.trip(screen: "coachHome", pageBuild: "P1"))
        XCTAssertEqual(trip.reason, .failures)
        XCTAssertFalse(b.link.isLive("coachHome"))
        XCTAssertFalse(b.link.isLive("coach"), "joint: the chat goes with it")
        XCTAssertTrue(b.link.isLive("tabs"), "the bar stays")
        XCTAssertNil(root.fellBack)
        XCTAssertEqual(root.coachMode, .web, "WEB at once")
        XCTAssertFalse(s.webView.isHidden)
        XCTAssertEqual(b.screens.home.model?.rev, 2, "nothing undecodable applied")
        try await expect("the chat came off", within: 10) { root.coachSlot.nav.viewControllers.count == 1 && b.screens.shown.isEmpty }
        try await expect("the page told and uncovered") {
            let offs = await self.calls(s, "screens.off").count
            let covered = await self.calls(s, "shell.covered").count
            return offs == 2 && covered == 1
        }
        let offs = await calls(s, "screens.off")
        XCTAssertEqual(offs.map { $0.args["screen"] as? String }, ["coach", "coachHome"])
        XCTAssertEqual(offs.map { $0.args["why"] as? String }, ["needs", "failures"])
        let covered = await calls(s, "shell.covered")
        XCTAssertEqual(covered.map(\.on), [false])
        let backs = await calls(s, "coach.back")
        XCTAssertEqual(backs.count, 0, "the shell's pop, not the owner's Back")
        let why = await refusal(s, "present", ["screen": "coachHome"])
        XCTAssertEqual(why, "the coachHome screen is not on for this document")
    }

    /// H10 (contract 6.2, 8.1, D34): `resume: true` in the newest hub model holds the owner's tap into the NATIVE Coach tab
    /// (the home blank for the chat's push on its way, shown at the hold's end); `resume: false` does not, and a newer
    /// model's `resume` replaces an older one's. A present while Coach is not selected covers nothing.
    func test37ResumeInTheNewestModelHoldsATapIntoCoach() async throws {
        let s = try await scene(first: "log")
        let root = try XCTUnwrap(s.root)
        try await presentHome(s, rev: 2, resume: false)
        XCTAssertEqual(root.coachMode, .native)
        XCTAssertFalse(root.coachResume)
        try await sleep(0.2)
        try await linkIdle(s)
        let none = await calls(s, "shell.covered")
        XCTAssertEqual(none.count, 0, "Coach not selected: the present covers nothing")
        tap(s, "coach")
        XCTAssertFalse(root.held, "resume false: the hub at once")
        XCTAssertEqual(s.posts.last, "top")
        tap(s, "log")
        _ = try await message(s, "model", ["screen": "coachHome", "rev": 3, "json": try homeJSON(rev: 3, resume: true)]).get()
        XCTAssertTrue(root.coachResume, "the newest model says the chat comes back")
        tap(s, "coach")
        XCTAssertTrue(root.held, "the owner's tap held")
        XCTAssertEqual(root.coachSlot.nav.viewControllers.first?.view.alpha, 0, "the home blank")
        try await expect("the hold ends by its time") { !root.held }
        XCTAssertEqual(root.coachSlot.nav.viewControllers.first?.view.alpha, 1, "then the hub shows")
        tap(s, "log")
        _ = try await message(s, "model", ["screen": "coachHome", "rev": 4, "json": try homeJSON(rev: 4, resume: false)]).get()
        XCTAssertFalse(root.coachResume)
        tap(s, "coach")
        XCTAssertFalse(root.held)
    }

    /// H10 (contract 3.6, 8.3, 10.2, D20): the chat pushed over the hub and popped back to it by the owner's Back (the page
    /// hears `coach.back`), the home staying at the stack's root: one Coach-tab marker for what is on top (`coachHome`,
    /// then `coach`, then `coachHome`; never both; none with Coach unselected), and the toast anchor under the hub's meta
    /// row, then the chat's header, then the hub's again.
    func test38TheChatGoesOverTheHubAndComesBackWithTheMarkerAndTheAnchor() async throws {
        FPFonts.register()
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        b.screens.isActive = { true }   // the app in use (a test host's own state varies)
        try await presentHome(s, rev: 2)
        let home = try XCTUnwrap(root.coachSlot.nav.viewControllers.first)
        XCTAssertEqual(presenting(s), ["presenting coachHome@P1 shell 61"], "the hub on top of the selected NATIVE tab")
        root.view.layoutIfNeeded()
        try await expect("the hub's meta row reported", within: 6) { b.screens.overlay.anchor != nil }
        let hub = try XCTUnwrap(b.screens.overlay.anchor)
        XCTAssertGreaterThan(hub, 0)
        _ = try await message(s, "model", ["screen": "coach", "rev": 3, "json": try coachModelJSON(rev: 3)]).get()
        _ = try await message(s, "present", ["screen": "coach"]).get()
        try await expect("the chat pushed over the hub", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        XCTAssertTrue(root.coachSlot.nav.viewControllers.first === home, "over the hub")
        XCTAssertEqual(presenting(s), ["presenting coach@P1 shell 61"], "the chat on top: never both")
        try await expect("under the chat's header", within: 6) {
            b.screens.overlay.anchor != nil && b.screens.overlay.anchor != hub
        }
        b.screens.userBack("coach")   // the chat's Back
        try await expect("popped back to the hub", within: 10) { root.coachSlot.nav.viewControllers.count == 1 }
        try await expect("the page heard coach.back") { await self.calls(s, "coach.back").count == 1 }
        XCTAssertTrue(root.coachSlot.nav.topViewController === home)
        XCTAssertEqual(root.coachMode, .native)
        XCTAssertEqual(presenting(s), ["presenting coachHome@P1 shell 61"], "the hub on top again")
        XCTAssertEqual(b.screens.overlay.anchor, hub, "under the hub's meta row again")
        tap(s, "log")
        XCTAssertEqual(presenting(s), [], "Coach not selected: none")
        XCTAssertNil(b.screens.overlay.anchor)
        tap(s, "coach")
        XCTAssertEqual(presenting(s), ["presenting coachHome@P1 shell 61"])
        XCTAssertEqual(b.screens.overlay.anchor, hub)
        XCTAssertEqual(RecordingWebView.nilMovesWhileLive(of: s.webView), 0)
    }

    /// H10 (contract 10.3, 15.2): the fallback's drop empties the home's store (the hidden home draws the ground, and no
    /// present is taken: no live root), and so does the teardown at the scene's end.
    func test39TheDropAndTheTeardownEmptyTheHomesStore() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        try await presentHome(s, rev: 2)
        XCTAssertNotNil(b.screens.home.model)
        _ = try await message(s, "dismiss", ["screen": "tabs"]).get()   // the page left tabs mode: the fallback
        XCTAssertEqual(root.fellBack?.why, .page)
        XCTAssertNil(b.screens.home.model, "dropped with the stack")
        XCTAssertEqual(root.coachMode, .web)
        XCTAssertFalse(b.screens.stackAttached)
        XCTAssertFalse(b.screens.isUp("coachHome"))
        let coach = try XCTUnwrap((s.bridge.describe()["root"] as? [String: Any])?["coach"] as? [String: Any])
        XCTAssertEqual(coach["root"] as? String, "ground", "the hidden home draws the ground")
        let why = await refusal(s, "present", ["screen": "coachHome"])
        XCTAssertEqual(why, "not-presentable: coachHome needs a live tab root")

        let t = try await scene(first: "coach")
        try await presentHome(t, rev: 2)
        let store = try XCTUnwrap(t.binding?.screens.home)
        XCTAssertNotNil(store.model)
        t.bridge.sceneDisconnected(webView: t.webView)
        XCTAssertNil(t.binding)
        XCTAssertNil(store.model, "torn down with the binding")
    }

    /// H10 (contract 5 K1-K4): with a canary typed into the connect screen's key field through its UITextField (the field
    /// the probe's `type` and `nativeFocus` find), the field's flag says `typed`, and the serialised `describe()` (the
    /// bridge's whole report: ScreenHost, the home's store, the root, the status) holds no 6-character piece of it.
    func test40TheKeyFieldsTextIsInNoReport() async throws {
        FPFonts.register()
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        try await presentHome(s, rev: 4, connect: true)
        root.view.layoutIfNeeded()
        var field: UITextField?
        try await expect("the connect screen's key field", within: 6) {
            field = b.screens.hostView("coachHome").flatMap { Self.find(UITextField.self, in: $0) }
            return field != nil
        }
        let tf = try XCTUnwrap(field)
        XCTAssertTrue(b.screens.firstTextInput() === tf, "the top screen's first text input")
        let key = CoachHomeViewTests.canary()
        _ = tf.becomeFirstResponder()
        tf.insertText(key)
        CoachHomeViewTests.send(.editingChanged, from: tf)
        try await expect("the field says it holds text") { b.screens.home.keyFieldTyped }
        let stack = try XCTUnwrap(b.screens.describe()["stack"] as? [String: Any])
        XCTAssertEqual(stack["keyField"] as? String, "typed")
        let text = String(decoding: try JSONSerialization.data(withJSONObject: s.bridge.describe()), as: UTF8.self)
        XCTAssertEqual(CoachHomeViewTests.pieces(key).filter { text.contains($0) }, [], "no piece of the key in describe()")
        _ = tf.resignFirstResponder()
    }

    /// H10 (contract 3.6; delta 15.2): the page's one pass (`_fpSync`: the hub's model, `present coachHome`, the chat's
    /// model, `present coach`, handed over back to back in one turn) puts the hub at the Coach stack's root and pushes the
    /// chat over it, never refused (no `screens.off`, the page keeps the native chat): UIKit drops an animated push asked
    /// in the turn of the hub's still install, so ScreenHost's queue waits a turn after it.
    func test41ThePagesOnePassPutsTheHubAndPushesTheChatOverIt() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        let pass: [(String, [String: Any])] = [
            ("model", ["screen": "coachHome", "rev": 2, "json": try homeJSON(rev: 2)]),
            ("present", ["screen": "coachHome"]),
            ("model", ["screen": "coach", "rev": 3, "json": try coachModelJSON(rev: 3)]),
            ("present", ["screen": "coach"]),
        ]
        var answered: [Bool] = []
        for (method, options) in pass {
            s.bridge.pageMessage(method, options: options, webView: s.webView) { r in
                if case .success = r { answered.append(true) } else { answered.append(false) }
            }
        }
        XCTAssertEqual(answered, [true, true, true, true], "each answered in the turn")
        XCTAssertEqual(root.coachMode, .native)
        try await expect("the chat pushed over the hub", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        XCTAssertTrue(root.coachSlot.nav.viewControllers.first === root.coachSlot.home, "over the hub")
        XCTAssertEqual(b.screens.transitions, ["present coach"], "never refused")
        XCTAssertEqual(b.screens.shown, ["coach", "coachHome"])
        try await sleep(0.3)
        try await linkIdle(s)
        let offs = await calls(s, "screens.off")
        XCTAssertEqual(offs.count, 0, "the page keeps the native chat")
        XCTAssertTrue(b.link.isLive("coach"))
    }

    #if DEBUG
    // MARK: 42-43. The probe on N's hub (delta 17.13)

    /// `press {label, where: hub}` through the probe's own step with N's hub on top of the selected NATIVE Coach tab
    /// (delta 17.13): while the shell's confirm, which the page forwards while the Coach tab covers it, is open over the
    /// hub, the step is an error event that presses nothing, said before the accessibility runtime is touched, and the
    /// page hears no row's intent. Answered (the toast window's Cancel), the confirm is gone and the hub is the probe's to
    /// press again. (A press that lands is the app's to show: SwiftUI vends no element inside the hub's scroll view to a
    /// test host with no accessibility client, CoachHomeOptions.)
    func test42TheProbesHubPressIsAnErrorUnderTheShellsConfirm() async throws {
        let (bridge, probe, heard) = probed()
        let s = try await scene(first: "coach", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        try await presentHome(s, rev: 2)
        root.view.layoutIfNeeded()
        let hub = try XCTUnwrap(b.screens.hostView("coachHome"))
        XCTAssertTrue(ShellProbe.hubCheck(root, hosted: hub).view === hub, "the hub on screen, no confirm")
        _ = try await message(s, "confirm", ["id": "c1.b1", "title": "Clear chat history?", "confirm": "Clear"]).get()
        XCTAssertEqual(b.screens.openConfirm, "c1.b1")
        _ = await js(s, "window.__got = []; 0")
        let words = "the hub is covered: the shell's confirm is open"
        try await runSteps(probe, [["op": "press", "label": "Open Chat", "where": "hub"]])
        let refused = try XCTUnwrap(heard.last("press"))
        XCTAssertEqual(refused["pressed"] as? Bool, false)
        XCTAssertEqual(refused["error"] as? String, words)
        XCTAssertEqual(refused["why"] as? String, words)
        XCTAssertEqual(refused["where"] as? String, "hub")
        XCTAssertEqual(refused["control"] as? String, "Open Chat")
        XCTAssertEqual(refused["matches"] as? Int, 0, "no element looked for")
        try await sleep(0.3)
        try await linkIdle(s)
        let sent = await calls(s, "coachHome.openChat")
        XCTAssertEqual(sent.count, 0, "nothing reached the page")
        XCTAssertEqual(b.screens.openConfirm, "c1.b1", "the confirm untouched")

        XCTAssertTrue(b.screens.overlay.tapConfirm(false), "the confirm answered: Cancel")
        try await expect("the page heard the answer") { await self.calls(s, "confirm").map { $0.args["yes"] as? Bool } == [false] }
        XCTAssertNil(b.screens.openConfirm)
        let again = ShellProbe.hubCheck(root, hosted: b.screens.hostView("coachHome"), confirmOpen: b.screens.openConfirm != nil)
        XCTAssertNil(again.why)
        XCTAssertTrue(again.view === hub, "the hub is the probe's to press again")
    }

    /// The probe hears the root's screen changes that no funnel run made (delta 17.13's info; contract 15.3): the Coach
    /// tab turning NATIVE while Coach is selected (the page's `present coachHome`: `why: mode`, the hub heard) and the
    /// fallback (`why: fallback`, the web view heard), each `by: root` with `seq: null` beside the root's own seq then.
    func test43TheProbeHearsAModeChangeAndTheFallbackUnderNoRun() async throws {
        let (bridge, _, heard) = probed()
        let s = try await scene(first: "coach", bridge: bridge)
        let root = try XCTUnwrap(s.root)
        try await presentHome(s, rev: 2)
        let mode = try XCTUnwrap(heard.all("screenChanged").last { $0["why"] as? String == "mode" },
                                 "the mode change heard: \(heard.all("screenChanged"))")
        XCTAssertTrue(mode["seq"] is NSNull, "no funnel run made it")
        XCTAssertEqual(mode["by"] as? String, "root")
        XCTAssertEqual(mode["target"] as? String, "native", "the hub")
        XCTAssertEqual(mode["coachMode"] as? String, "native")
        XCTAssertEqual(mode["selected"] as? String, "coach")
        XCTAssertEqual(mode["rootSeq"] as? Int, root.seq)
        _ = try await message(s, "dismiss", ["screen": "tabs"]).get()   // the page leaves tabs mode: the fallback
        XCTAssertNotNil(root.fellBack)
        let fallback = try XCTUnwrap(heard.all("screenChanged").last { $0["why"] as? String == "fallback" },
                                     "the fallback heard: \(heard.all("screenChanged"))")
        XCTAssertTrue(fallback["seq"] is NSNull, "no funnel run made it")
        XCTAssertEqual(fallback["by"] as? String, "root")
        XCTAssertEqual(fallback["target"] as? String, "web", "the page")
        XCTAssertEqual(fallback["coachMode"] as? String, "web")
    }
    #endif

    /// H10 (contract 6.1, 15.2): the hub's ground is drawn in the first frame's room, the root's look before any
    /// TabsModel (read at the adoption, inside SceneDelegate's build), whatever room the hub's own models draw in: a Lime
    /// first frame gives N's root Lime's ground under a Heavyweight hub model, and a later TabsModel changes nothing there
    /// (the controller is made once). Heavyweight's own first frame: test 34's scene, asserted here too.
    func test44TheHubsGroundTakesTheFirstFramesRoom() async throws {
        func ground(_ s: TabsScene) -> [String: Any]? {
            ((s.binding?.screens.describe()["stack"] as? [String: Any])?["homeGround"]) as? [String: Any]
        }
        let s = try await scene(first: "coach", room: .lime)
        let root = try XCTUnwrap(s.root)
        XCTAssertEqual(root.firstRoom, "dark")
        XCTAssertTrue((s.binding?.screens.describe()["stack"] as? [String: Any])?["homeGround"] is NSNull, "no home made yet")
        try await presentHome(s, rev: 2)   // the hub's model is Heavyweight's
        XCTAssertEqual(root.coachMode, .native)
        XCTAssertEqual(ground(s)?["room"] as? String, "dark", "the first frame's room, not the model's")
        XCTAssertEqual(ground(s)?["paper"] as? Bool, false)
        _ = try await message(s, "model", ["screen": "tabs", "rev": 3, "json": tabsModelJSON(rev: 3, room: "heavyweight", paper: true,
            tint: "#0a43f5", idle: "#6b6b6b", titles: [:])]).get()
        XCTAssertEqual(ground(s)?["room"] as? String, "dark", "made once: a later TabsModel changes no ground")

        let t = try await scene(first: "coach")
        try await presentHome(t, rev: 2)
        XCTAssertEqual(ground(t)?["room"] as? String, "heavyweight")
        XCTAssertEqual(ground(t)?["paper"] as? Bool, true)
    }

    /// H10 (contract 1.4, 3.6): the page's one pass from a WEB Coach tab while Coach is selected (a document that
    /// declares the tab again: its hub's model, `present coachHome`, the chat's model, `present coach`, back to back in
    /// one turn). The home is already the stack's root, so nothing at the stack's bottom changes and ScreenHost's queue
    /// waits no turn: the root shows the stack again and the chat is pushed over the hub, never dropped by UIKit
    /// (refused) and shown.
    func test45ThePagesOnePassFromAWebTabPushesTheChatOverTheHub() async throws {
        let s = try await scene(first: "coach")
        let root = try XCTUnwrap(s.root)
        let b = try XCTUnwrap(s.binding)
        try await presentHome(s, rev: 2)
        let home = try XCTUnwrap(root.coachSlot.home)
        _ = try await message(s, "dismiss", ["screen": "coachHome"]).get()
        XCTAssertEqual(root.coachMode, .web)
        XCTAssertTrue(root.coachSlot.nav.view.isHidden, "WEB hides the stack")
        try await sleep(0.3)
        try await linkIdle(s)
        let pass: [(String, [String: Any])] = [
            ("model", ["screen": "coachHome", "rev": 3, "json": try homeJSON(rev: 3)]),
            ("present", ["screen": "coachHome"]),
            ("model", ["screen": "coach", "rev": 4, "json": try coachModelJSON(rev: 4)]),
            ("present", ["screen": "coach"]),
        ]
        var answered: [Bool] = []
        for (method, options) in pass {
            s.bridge.pageMessage(method, options: options, webView: s.webView) { r in
                if case .success = r { answered.append(true) } else { answered.append(false) }
            }
        }
        XCTAssertEqual(answered, [true, true, true, true], "each answered in the turn")
        XCTAssertEqual(root.coachMode, .native)
        XCTAssertFalse(root.coachSlot.nav.view.isHidden)
        try await expect("the chat pushed over the hub", within: 10) { root.coachSlot.nav.viewControllers.count == 2 }
        try await expect("the link idle", within: 10) { b.pageLink.pending == 0 && b.screens.describe()["busy"] as? Bool == false }
        XCTAssertTrue(root.coachSlot.nav.viewControllers.first === home, "over the same hub")
        XCTAssertEqual(b.screens.transitions, ["present coach"], "never refused")
        XCTAssertEqual(b.screens.shown, ["coach", "coachHome"])
        XCTAssertEqual((b.screens.describe()["screens"] as? [String: Any]).flatMap { ($0["coach"] as? [String: Any])?["presented"] as? Bool },
                       true, "UIKit showed it")
        try await sleep(0.3)
        try await linkIdle(s)
        let offs = await calls(s, "screens.off")
        XCTAssertEqual(offs.count, 0, "the page keeps the native chat")
    }

    /// H10 (contract 3.7, 10.2; 11-shell.md H10): every hub model is decoded by N's decoder and applied to the home's store
    /// while `model coachHome@` holds 1, a pushed one and the resync's `coachHome.snapshot` alike (H6's chat cases,
    /// ShellBridgeTests, check the chat's the same way): a crash there leaves the file at 1, a verdict for `coachHome`
    /// alone at the next launch, where a decode or apply run outside the section would leave none and crash every launch.
    func test46TheHubsModelAndItsSnapshotAreAppliedInsideTheirSection() async throws {
        let s = try await scene(first: "coach")
        let b = try XCTUnwrap(s.binding)
        let marker = "model.coachHome.marker"
        var during: [UInt8?] = []
        let watch = b.screens.home.$model.dropFirst().sink { m in
            if m != nil { during.append(self.markerByte(s, marker)) }
        }
        defer { watch.cancel() }
        try await presentHome(s, rev: 7)
        XCTAssertEqual(b.screens.home.model?.rev, 7)
        XCTAssertEqual(during, [SectionMarker.inside], "the pushed model applied inside its section")
        XCTAssertEqual(markerByte(s, marker), SectionMarker.outside, "which ended")
        during = []
        try await load(s)   // a reload under the NATIVE tab: the model stays drawn, published again only by the snapshot
        let snapshot = try homeJSON(boot: "b2", rev: 1, connect: true)
        _ = await js(s, "window.__json['coachHome.snapshot'] = \(Self.jsString(snapshot)); 0")
        try await hello(s, Self.all, boot: "b2")
        try await expect("the snapshot applied") { b.screens.home.model?.boot == "b2" }
        XCTAssertEqual(during, [SectionMarker.inside], "the resync's snapshot applied inside its section")
        XCTAssertEqual(markerByte(s, marker), SectionMarker.outside, "which ended")
    }

    /// Build 62's restart flag: every hello's reply numbers its document in the scene (`doc`), the link's count of the
    /// web view's documents that said hello, one scene connection's: 1 for the scene's first, 2 after a reload, 3 for a
    /// new boot whose document start went unseen (each boot counts at its first hello), the same boot again no new
    /// document. A scene connected again (the old one let go, a new web view and binding on the same bridge) starts at 1
    /// again; a classic root's reply and a refusal carry it too. Test 48: starts that never said hello count nothing.
    func test47HelloNumbersItsDocumentInTheScene() async throws {
        let s = try await scene(first: "log", hello: nil)
        let first = try await hello(s)
        XCTAssertEqual(first["doc"] as? Int, 1, "the scene's first document")
        XCTAssertNotNil(first["tabs"], "beside the tab root's selection")
        try await load(s)
        let reload = try await hello(s, boot: "b2")
        XCTAssertEqual(reload["doc"] as? Int, 2, "a reload: the scene's second document")
        let unseen = try await hello(s, boot: "b3")
        XCTAssertEqual(unseen["doc"] as? Int, 3, "a new boot with no document start seen counts as one (LinkState)")
        let same = try await hello(s, boot: "b3")
        XCTAssertEqual(same["doc"] as? Int, 3, "the same boot again: no new document")
        // the scene goes and connects again: a new web view and binding on the same bridge count from 1
        s.letGo()
        scenes.removeAll { $0 === s }
        let again = try await scene(first: "log", hello: nil, bridge: s.bridge)
        let reconnected = try await hello(again)
        XCTAssertEqual(reconnected["doc"] as? Int, 1, "a new scene connection's first document")
        // a classic root's reply carries it too, and so does a refusal (a new boot of the same scene: its second document)
        let c = try await scene(allowed: false, hello: nil)
        let linked = try await hello(c, ["coach"])
        XCTAssertEqual(linked["doc"] as? Int, 1)
        XCTAssertNil(linked["tabs"], "a classic root: no selection")
        let refused = try await message(c, "hello", ["v": 0, "page": "P1", "screens": ["coach"], "boot": "b2"]).get()
        XCTAssertEqual(refused["why"] as? String, "no-version")
        XCTAssertEqual(refused["doc"] as? Int, 2, "a refusal carries it")
    }

    /// Build 62's review (F-R1): `doc` counts the web view's documents that said hello (each boot once, this one
    /// included), not its document starts. A scene's first document that ended before its hello (its WebContent died
    /// during the boot, the reload landing in the foreground) leaves the first document that says hello 1, so the page
    /// reads it as the scene's first, never as a later one that lost the scene's marks; a start between two hellos that
    /// said none counts nothing; a second scene starts at 1 again, after a start with no hello too. Before (547d7a5) the
    /// reply counted the starts: 2 for the first document to say hello, which the page then read as booted blind.
    func test48HelloCountsOnlyTheDocumentsThatSaidHello() async throws {
        let s = try await scene(first: "log", hello: nil)   // the scene's first document: it never says hello
        try await load(s)
        let first = try await hello(s, boot: "b2")
        XCTAssertEqual(first["doc"] as? Int, 1, "the first document to say hello is the scene's first")
        XCTAssertNotNil(first["tabs"], "on the tab root")
        try await load(s)   // a document that never says hello
        try await load(s)
        let second = try await hello(s, boot: "b4")
        XCTAssertEqual(second["doc"] as? Int, 2, "the second to say hello")
        let same = try await hello(s, boot: "b4")
        XCTAssertEqual(same["doc"] as? Int, 2, "the same boot again counts nothing more")
        XCTAssertEqual(s.binding?.documents, 4, "four document starts")
        // the scene goes and connects again: its first document says no hello either
        s.letGo()
        scenes.removeAll { $0 === s }
        let again = try await scene(first: "log", hello: nil, bridge: s.bridge)
        try await load(again)
        let reconnected = try await hello(again, boot: "c2")
        XCTAssertEqual(reconnected["doc"] as? Int, 1, "a second scene starts at 1")
    }

    /// T6: the shell's answer to a page message is a bounded wait. On 1 Dec, under a load near 400, test06 waited 27
    /// minutes in an unbounded `message()` and the allowance did not end it. The answer that never comes runs in a task
    /// of its own, watched with plain sleeps (never a second polled wait), so a `message()` without its bound fails here
    /// instead of holding the case.
    func test49AShellAnswerThatNeverComesEndsItsWaitAtItsBound() async throws {
        @MainActor final class Box { var done = false; var got = false }
        let box = Box(), bound = 0.5, t0 = Date()
        Task { @MainActor in
            box.got = await self.answered("selfTest", within: bound, line: #line) { _ in } != nil
            box.done = true
        }
        let limit = bound * Self.slack + 10
        while !box.done, Date().timeIntervalSince(t0) < limit { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertTrue(box.done, "message()'s wait is bounded: an answer that never comes ends it (watched \(limit) s)")
        guard box.done else { return }
        XCTAssertFalse(box.got, "no answer: nil")
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(t0), bound * Self.slack, "not before its bound")
        XCTAssertEqual(lastWait?.passed, false, "the wait's record kept for the failure line")
        XCTAssertTrue(waitBracket.hasPrefix(" [wall "), waitBracket)
        XCTAssertEqual(Self.unanswered("selfTest"), "never: the shell's answer to selfTest")
    }

}

/// The stand-in page never came up: the case fails there, saying so.
private struct PageDidNotLoad: Error, CustomStringConvertible {
    var description: String { "the stand-in page did not load" }
}
#endif
