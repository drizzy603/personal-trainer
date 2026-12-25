#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The native Settings tab through ShellBridge (build 65): a real window, a real tab root, the app's own web view class
/// and the stand-in page of ShellBridgeTabsTests, served from a scheme of the test's own, so a reload and a restart after
/// the page's process has died load it again as Capacitor's do and nothing leaves the test. The page speaks through
/// `pageMessage`; what the shell sends it is read from `window.__got`. What the store is told is read from the host's
/// list (`told`): the store's own behaviour is SettingsStoreTests'.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeSettingsTests: XCTestCase {
    nonisolated private static let all = ["coachHome", "coach", "settings", "tabs"]
    private static let slack: Double = ProcessInfo.processInfo.environment["CI"] == nil ? 1 : 10

    /// A scene as SceneDelegate builds it.
    @MainActor
    final class Scene: NSObject, WKNavigationDelegate {
        let bridge: ShellBridge
        let pages = PageScheme()
        let webView: ShellWebView
        let web: StandInWebController
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        var root: RootTabController!
        var installed = ShellInstall(screens: [], tabsRoot: false)
        var inUse = true
        var posts: [UIView?] = []

        init(bridge: ShellBridge) {
            self.bridge = bridge
            pages.pages["/"] = ShellBridgeTabsTests.page
            webView = ShellWebView(frame: window.bounds, configuration: pages.configuration())
            web = StandInWebController(webView: webView)
            super.init()
            web.loadViewIfNeeded()
            webView.isOpaque = true
            webView.backgroundColor = .brown
            webView.scrollView.backgroundColor = .brown
            webView.navigationDelegate = self
            if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        }

        /// Capacitor's answer to the page's process dying (WebViewDelegationHandler).
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            deaths += 1
            webView.reload()
        }
        var deaths = 0

        var host: SettingsHost { bridge.binding!.settings! }
        var clear: Bool { !webView.isOpaque && webView.backgroundColor == .clear && webView.scrollView.backgroundColor == .clear }
        var ownGround: Bool { webView.isOpaque && webView.backgroundColor == .brown && webView.scrollView.backgroundColor == .brown }
    }

    private struct WaitRanOut: Error {}

    private var base: URL!
    private var suite = ""
    private var scenes: [Scene] = []

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
                          "the tab root exists only on iOS 26 and later")
        try await WebKitWarmUp.ensure()
        base = FileManager.default.temporaryDirectory.appendingPathComponent("fpshell-settings-\(UUID().uuidString)", isDirectory: true)
        suite = "fp.shell.settings.tests.\(UUID().uuidString)"
        scenes = []
    }

    override func tearDown() async throws {
        for s in scenes {
            s.bridge.sceneDisconnected(webView: s.webView)
            s.window.isHidden = true
            s.window.rootViewController = nil
        }
        scenes = []
        if !suite.isEmpty { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        if let base { try? FileManager.default.removeItem(at: base) }
    }

    // MARK: Helpers

    /// A bridge of build 65 on the case's folder: a second one is the next launch.
    private func makeBridge(binary: [String] = ShellContract.binaryScreens) -> ShellBridge {
        let b = ShellBridge(defaults: UserDefaults(suiteName: suite)!, folder: base, shellBuild: "65", binary: binary,
                            linkConfig: ShellBridgeTests.patient)
        b.osMajor = { 27 }
        b.coachNetSeconds = 60 * Self.slack
        return b
    }

    private func scene(first: String = "log", tabs: Bool = true, hello screens: [String]? = ShellBridgeSettingsTests.all,
                       bridge: ShellBridge? = nil, native: [String] = RootTabController.nativeTabs) async throws -> Scene {
        let s = Scene(bridge: bridge ?? makeBridge())
        s.bridge.appActive = { [weak s] in s?.inUse ?? false }
        scenes.append(s)
        s.installed = s.bridge.install(webView: s.webView, presenter: s.web, pageBuild: "P1",
                                       launch: ShellLaunch(tabRootAllowed: tabs, first: first, barGuess: (83, 34)))
        if s.installed.tabsRoot {
            let root = RootTabController(web: s.web, webView: s.webView, first: first, look: TabsModel.defaults(for: .heavyweight), native: native)
            root.postScreenChanged = { [weak s] in s?.posts.append($0 as? UIView) }
            s.root = root
            s.bridge.adopt(root: root)
            s.window.rootViewController = root
        } else {
            s.window.rootViewController = s.web
        }
        s.window.makeKeyAndVisible()
        s.window.layoutIfNeeded()
        s.webView.load(URLRequest(url: PageScheme.url("/")))
        try await pageUp(s)
        if let screens { try await hello(s, screens) }
        return s
    }

    private func pageUp(_ s: Scene, line: UInt = #line) async throws {
        try await expect("the stand-in page", within: 20, line: line) {
            guard !s.webView.isLoading else { return false }
            return await self.js(s, "typeof window.FPScreens === 'object' && typeof window.__fpOld === 'undefined'") as? Bool == true
        }
    }

    /// The page again, a new document.
    private func reload(_ s: Scene, line: UInt = #line) async throws {
        _ = await js(s, "window.__fpOld = true; 0")
        s.webView.reload()
        try await pageUp(s, line: line)
    }

    /// A page read with a bound of its own (ShellBridgeTabsTests' `evaluate` says why).
    private func js(_ s: Scene, _ script: String) async -> Any? {
        final class Answer: @unchecked Sendable { let v: Any?; init(_ v: Any?) { self.v = v } }
        let a = await withCheckedContinuation { (c: CheckedContinuation<Answer, Never>) in
            var open = true
            func end(_ v: Any?) {
                guard open else { return }
                open = false
                c.resume(returning: Answer(v))
            }
            s.webView.evaluateJavaScript(script) { v, e in end(e == nil ? v : nil) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5 * Self.slack) { end(nil) }
        }
        return a.v
    }

    private func expect(_ what: String, within seconds: Double = 5, line: UInt = #line, _ ok: () async -> Bool) async throws {
        let record = try await WaitProbe.poll(for: seconds * Self.slack, test: name, words: what, line: line, host: nil, ok)
        guard !record.passed else { return }
        XCTFail("never: \(what) \(record.bracket)", line: line)
        throw WaitRanOut()
    }

    /// The shell's answer to a page message. Every message of these cases is answered in its own call.
    @discardableResult
    private func say(_ s: Scene, _ method: String, _ options: [String: Any], line: UInt = #line) throws -> [String: Any] {
        var answer: Result<[String: Any], Error>?
        s.bridge.pageMessage(method, options: options, webView: s.webView) { answer = $0 }
        return try XCTUnwrap(answer, "\(method) answered in the call", line: line).get()
    }

    private func refusal(_ s: Scene, _ method: String, _ options: [String: Any]) -> String? {
        var why: String?
        s.bridge.pageMessage(method, options: options, webView: s.webView) { if case .failure(let e) = $0 { why = String(describing: e) } }
        return why
    }

    @discardableResult
    private func hello(_ s: Scene, _ screens: [String] = ShellBridgeSettingsTests.all, boot: String = "b1", line: UInt = #line) async throws -> [String: Any] {
        try say(s, "hello", ["v": 1, "page": "P1", "screens": screens, "boot": boot], line: line)
    }

    private func modelJSON(boot: String = "b1", rev: Int, title: String = "Settings") throws -> String {
        let o: [String: Any] = ["v": 1, "rev": rev, "boot": boot, "room": "heavyweight", "paper": true, "title": title, "sections": [
            ["id": "me", "rows": [["id": "name", "kind": "nav", "title": "Sam", "page": "name"], ["id": "about.storage", "kind": "web", "title": "Storage"]]],
        ], "pages": [["id": "name", "title": "Your name", "sections": []]]]
        return String(decoding: try JSONSerialization.data(withJSONObject: o), as: UTF8.self)
    }

    private func push(_ s: Scene, boot: String = "b1", rev: Int, json: String? = nil) throws {
        try say(s, "model", ["screen": "settings", "rev": rev, "json": json ?? modelJSON(boot: boot, rev: rev)])
    }

    /// A scene whose Settings is native, `tab` selected, the page's record empty.
    private func native(_ tab: String = "settings", bridge: ShellBridge? = nil) async throws -> Scene {
        let s = try await scene(first: tab, bridge: bridge)
        try push(s, rev: 1)
        try say(s, "present", ["screen": "settings"])
        XCTAssertEqual(s.root.mode(of: "settings"), .native)
        try await idle(s)
        await forget(s)
        return s
    }

    private func forget(_ s: Scene) async {
        _ = await js(s, "window.__got = []; 0")
        s.host.told = []
        s.posts = []
    }

    private func idle(_ s: Scene, line: UInt = #line) async throws {
        try await expect("the link idle", within: 10, line: line) { s.bridge.binding?.pageLink.pending == 0 }
    }

    /// What the page heard, in order, as "name detail" ("shell.covered true", "tabs.select log 3", ...).
    private func heard(_ s: Scene, _ names: [String]? = nil) async -> [String] {
        guard let text = await js(s, "JSON.stringify(window.__got || [])") as? String,
              let list = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [[String: Any]] else { return ["the page did not answer"] }
        return list.compactMap { call in
            let name = call["name"] as? String ?? "", a = call["args"] as? [String: Any] ?? [:]
            if let names, !names.contains(name) { return nil }
            switch name {
            case "shell.covered": return "shell.covered \(a["on"] as? Bool == true)"
            case "tabs.select": return "tabs.select \(a["tab"] as? String ?? "?")\(a["again"] as? Bool == true ? " again" : "")"
            case "screens.off": return "screens.off \(a["screen"] as? String ?? "?") \(a["why"] as? String ?? "?")"
            case "settings.page": return "settings.page \((a["path"] as? [String] ?? []).joined(separator: "/"))"
            default: return name
            }
        }
    }

    private func how(_ s: Scene, _ name: String, _ word: String) async { _ = await js(s, "window.__how['\(name)'] = '\(word)'; 0") }

    private func tap(_ s: Scene, _ tab: String) {
        XCTAssertFalse(s.root.tabBarController(s.root, shouldSelect: s.root.slots[ShellTabs.ids.firstIndex(of: tab)!]))
    }

    /// What the owner sees and can touch: the list with its bar, or the page.
    private func assertSees(_ s: Scene, list: Bool, bar: Bool, _ what: String, line: UInt = #line) {
        XCTAssertEqual(s.webView.isHidden, list, "\(what): the page \(list ? "behind the list" : "on screen")", line: line)
        XCTAssertEqual(s.root.isTabBarHidden, !bar, "\(what): the bar", line: line)
        let hit = s.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)
        let onPage = hit?.isDescendant(of: s.webView) == true
        XCTAssertEqual(onPage, !list, "\(what): a touch lands on \(String(describing: hit))", line: line)
    }

    private var markerFile: URL { base.appendingPathComponent("presenting.settings.marker") }
    private var marker: String? {
        (try? String(contentsOf: markerFile, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Present and dismiss

    func test01PresentIsRefusedInOrderAndTheTabStaysThePages() async throws {
        let c = try await scene(tabs: false)
        XCTAssertEqual(refusal(c, "present", ["screen": "settings"]), "not-presentable: settings needs a live tab root")
        try say(c, "dismiss", ["screen": "settings"])

        let old = try await scene(first: "settings", hello: ["coachHome", "coach", "tabs"])
        try push(old, rev: 1)
        XCTAssertEqual(refusal(old, "present", ["screen": "settings"]), "off: settings is not on for this document")

        let s = try await scene(first: "settings")
        XCTAssertEqual(refusal(s, "present", ["screen": "settings"]), "no-model: no settings model to open on")
        for x in [old, s] {
            XCTAssertEqual(x.root.mode(of: "settings"), .web)
            assertSees(x, list: false, bar: true, "refused")
            XCTAssertTrue(x.ownGround, "nothing of the page's view changed")
        }
        XCTAssertEqual(ShellBridge.Refusal.tabOff("settings").code, "off")
        XCTAssertEqual(ShellBridge.Refusal.tabNoModel("settings").code, "no-model")
        XCTAssertNil(ShellBridge.Refusal.notLive("coach").code, "build 60's words stay as they were")
        try push(s, rev: 1)
        try say(s, "present", ["screen": "settings"])
        XCTAssertEqual(s.root.mode(of: "settings"), .native)
    }

    func test02PresentCoversThePageWhenItsTabIsUpAndDismissUncoversIt() async throws {
        let s = try await scene(first: "settings")
        try push(s, rev: 1)
        await forget(s)
        try say(s, "present", ["screen": "settings"])
        assertSees(s, list: true, bar: true, "native")
        XCTAssertTrue(s.clear)
        try say(s, "present", ["screen": "settings"])   // a page that says it twice
        try say(s, "dismiss", ["screen": "settings"])
        assertSees(s, list: false, bar: true, "the page's again")
        XCTAssertTrue(s.clear, "until the page has drawn its Settings")
        XCTAssertEqual(s.host.told, ["left"])
        try await expect("the page's own ground back") { s.ownGround }
        try await idle(s)
        var h = await heard(s)
        XCTAssertEqual(h, ["shell.covered true", "shell.covered false"])

        // on another tab nothing is said until the tap
        tap(s, "log")
        try await idle(s)
        await forget(s)
        try say(s, "present", ["screen": "settings"])
        XCTAssertTrue(s.ownGround, "Log: the page is not touched")
        tap(s, "settings")
        try await idle(s)
        h = await heard(s)
        XCTAssertEqual(h, ["shell.covered true", "tabs.select settings"])
    }

    func test03AModelIsDecodedInItsSectionAndThreeThatDoNotReadGiveTheTabBack() async throws {
        let s = try await native()
        XCTAssertNotNil(try? Data(contentsOf: base.appendingPathComponent("model.settings.marker")), "decoded inside model settings")
        XCTAssertEqual(s.host.store.model?.rev, 1)
        try push(s, rev: 3)
        try push(s, rev: 2)
        XCTAssertEqual(s.host.store.model?.rev, 3, "an older one is dropped")
        for rev in 4...6 { try push(s, rev: rev, json: "{\"v\":9}") }
        XCTAssertEqual(s.root.mode(of: "settings"), .web)
        assertSees(s, list: false, bar: true, "tripped")
        XCTAssertNil(s.root.fellBack, "the bar stays")
        XCTAssertEqual(s.bridge.binding?.link.isLive("coach"), true, "and the Coach")
        try await idle(s)
        let h = await heard(s, ["screens.off", "shell.covered"])
        XCTAssertEqual(h, ["shell.covered false", "screens.off settings failures"])
        XCTAssertEqual(refusal(s, "present", ["screen": "settings"]), "off: settings is not on for this document")
        try await expect("the page's own ground back") { s.ownGround }
    }

    // MARK: The page comes and goes

    func test04AReloadKeepsTheListAndTheNextDocumentTakesItOver() async throws {
        let s = try await native()
        s.webView.reload()
        try await expect("the next document") { s.host.told.contains("gone keep") }
        XCTAssertEqual(s.root.mode(of: "settings"), .native)
        assertSees(s, list: true, bar: true, "between two documents")
        XCTAssertEqual(s.host.store.model?.boot, "b1", "the list stays drawn")
        try await pageUp(s)
        XCTAssertTrue(s.clear, "after the load as before it")
        let json = try modelJSON(boot: "b2", rev: 1)
        _ = await js(s, "window.__json['settings.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; 0")
        s.host.told = []
        let r = try await hello(s, boot: "b2")
        XCTAssertEqual(r["up"] as? [String], ["settings"])
        try await expect("the new document's model") { s.host.store.model?.boot == "b2" }
        XCTAssertEqual(s.host.told, ["linked"], "after the model, so the open page is one it still has")
        try await idle(s)
        let h = await heard(s)
        XCTAssertEqual(h, ["shell.covered true", "settings.snapshot"])
    }

    func test05AHelloWithoutSettingsGivesTheTabToThePage() async throws {
        let s = try await native()
        try await reload(s)
        let r = try await hello(s, ["coachHome", "coach", "tabs"], boot: "b2")
        XCTAssertEqual(r["up"] as? [String] ?? [], [])
        XCTAssertEqual(s.root.mode(of: "settings"), .web)
        assertSees(s, list: false, bar: true, "an older page")
        try await expect("the page's own ground back") { s.ownGround }
        XCTAssertNil(s.root.fellBack)
        try await idle(s)
        let h = await heard(s, ["settings.snapshot", "screens.off"])
        XCTAssertEqual(h, [], "a page that does not know settings hears nothing of it")
    }

    /// The page's process dies while its sheet is up (as iOS takes it under memory pressure): the list and the bar are
    /// back before the next document, and what the page draws next is over nothing.
    func test06ThePagesProcessDiesInAVisit() async throws {
        let s = try await native()
        try say(s, "sheets", ["open": true])
        assertSees(s, list: false, bar: false, "in the visit")
        let pid = try XCTUnwrap((s.webView.value(forKey: "_webProcessIdentifier") as? NSNumber)?.int32Value)
        XCTAssertGreaterThan(pid, 0)
        s.host.told = []
        var atReload: [Bool] = []
        let told = s.webView.willLoad
        s.webView.willLoad = { form in
            told?(form)
            atReload = [s.webView.isHidden, s.root.isTabBarHidden, s.root.visit]
        }
        XCTAssertEqual(kill(pid, SIGKILL), 0)
        try await expect("the reload asked", within: 20) { !atReload.isEmpty }
        XCTAssertEqual(s.deaths, 1)
        XCTAssertEqual(atReload, [true, false, false], "at the death, not at the next document's start")
        assertSees(s, list: true, bar: true, "the page dead")
        XCTAssertEqual(s.host.told.first, "visit off")
        try await pageUp(s)
        XCTAssertEqual(s.host.told, ["visit off", "gone keep"])
        XCTAssertTrue(s.clear)
        try await hello(s, boot: "b2")
        try say(s, "sheets", ["open": false])
        try await idle(s)
        let h = await heard(s, ["shell.covered"])
        XCTAssertEqual(h, ["shell.covered true"], "the new document hears where it stands, once")
        tap(s, "log")
        assertSees(s, list: false, bar: true, "a tap works")
        try await expect("the page's own ground back") { s.ownGround }
    }

    func test07ADocumentThatNeverSaysHelloLeavesTheListAndTheTabs() async throws {
        let s = try await native()
        try say(s, "sheets", ["open": true])
        _ = await js(s, "window.__fpOld = true; location.reload(); 0")   // not asked of the web view: only the document's start tells
        try await pageUp(s)
        assertSees(s, list: true, bar: true, "no hello yet")
        tap(s, "log")
        tap(s, "settings")
        assertSees(s, list: true, bar: true, "and back")
        tap(s, "progress")
        assertSees(s, list: false, bar: true, "Progress")
        try await hello(s, boot: "b2")
        try await expect("the page's own ground back, by the hello that carried the tab") { s.ownGround }
        XCTAssertTrue(s.root.childForStatusBarStyle != nil, "and the clock")
    }

    // MARK: A visit

    func test08SheetsIsAnsweredOnceThePageIsOverTheListAndTheBarDown() async throws {
        let s = try await native()
        var seen: [Bool] = []
        s.bridge.pageMessage("sheets", options: ["open": true], webView: s.webView) { r in
            let bar = (try? r.get())?["bar"] as? [String: Int]
            seen = [bar?["h"] == 0, s.root.visit, !s.webView.isHidden, s.root.isTabBarHidden, s.host.told == ["visit on"]]
        }
        XCTAssertEqual(seen, [true, true, true, true, true], "answered in the same turn, after all of it")
        assertSees(s, list: false, bar: false, "in the visit")
        XCTAssertTrue(s.clear)
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "after it")
        XCTAssertEqual(s.host.told, ["visit on", "visit off"])
        try await idle(s)
        let h = await heard(s)
        XCTAssertEqual(h, ["shell.covered false", "shell.covered true"], "and no tabs.bar: the answers carried the numbers")
    }

    func test09LeavingWithTheSheetOpenAndComingBack() async throws {
        let s = try await native()
        try say(s, "sheets", ["open": true])
        try say(s, "selectTab", ["tab": "log"])
        XCTAssertEqual(s.host.told, ["visit on", "left", "visit off"], "left first: the row's focus is not asked for on a tab that is gone")
        assertSees(s, list: false, bar: false, "Log, the page's sheet still open")
        try await expect("the page's own ground back after its own selection") { s.ownGround }
        try say(s, "selectTab", ["tab": "settings"])
        XCTAssertTrue(s.root.visit)
        XCTAssertTrue(s.clear)
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "closed")
    }

    func test10ASecondTapGoesToTheStoreAndInAVisitOnlyToThePage() async throws {
        let s = try await native()
        tap(s, "settings")
        XCTAssertEqual(s.host.told, ["retap"])
        try say(s, "sheets", ["open": true])
        s.host.told = []
        tap(s, "settings")
        XCTAssertEqual(s.host.told, [])
        try await idle(s)
        let h = await heard(s, ["tabs.select"])
        XCTAssertEqual(h, ["tabs.select settings again", "tabs.select settings again"], "the page hears both, as on every tab")
        try say(s, "sheets", ["open": false])
        tap(s, "log")
        s.host.told = []
        tap(s, "log")
        XCTAssertEqual(s.host.told, [])
    }

    /// The web view stays clear, and the clock the room's, until the page has drawn the tab that follows.
    func test11TheGroundComesBackWhenThePageHasAnsweredTheTap() async throws {
        for word in ["held", "fail:no", "never"] {
            let s = try await native()
            await how(s, "tabs.select", word)
            tap(s, "log")
            assertSees(s, list: false, bar: true, word)
            XCTAssertTrue(s.clear, word)
            XCTAssertNil(s.root.childForStatusBarStyle, "\(word): the clock is still the room's")
            if word == "held" {
                try await expect("the tap in the page") { await self.js(s, "(window.__held['tabs.select'] || []).length") as? Int == 1 }
                XCTAssertTrue(s.clear, "not answered yet")
                _ = await js(s, "window.__release('tabs.select'); 0")
            }
            try await expect("\(word): the page's own ground back", within: 8) { s.ownGround }
            XCTAssertNotNil(s.root.childForStatusBarStyle, word)
        }
    }

    // MARK: Off

    func test12ThePolicyTurnsItOffAtOnceAndOnlyIt() async throws {
        let bridge = makeBridge()
        var off = false
        bridge.environment.policy = { Policy(screens: off ? ["settings": .off] : [:]) }
        let s = try await native(bridge: bridge)
        try say(s, "sheets", ["open": true])
        await how(s, "screens.off", "held")
        await forget(s)
        off = true
        bridge.policyChanged(screens: ["settings"])
        XCTAssertEqual(s.root.mode(of: "settings"), .web)
        assertSees(s, list: false, bar: false, "the sheet that is open stays the owner's")
        XCTAssertEqual(s.host.told, ["left", "visit off"])
        XCTAssertTrue(s.clear, "until the page has heard it")
        try await expect("the page told") { await self.heard(s, ["screens.off"]) == ["screens.off settings withdrawn"] }
        _ = await js(s, "window.__release('screens.off'); 0")
        try await expect("the page's own ground back") { s.ownGround }
        XCTAssertNil(s.root.fellBack)
        XCTAssertEqual(s.bridge.binding?.link.isLive("coach"), true)
        try say(s, "sheets", ["open": false])
        assertSees(s, list: false, bar: true, "the page's own Settings")
        let row = try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["settings"] as? [String: Any])
        XCTAssertEqual(row["on"] as? Bool, false)
        XCTAssertEqual(row["off"] as? String, "policy")
    }

    func test13TheFallbackTakesItAlongAndThePagesSheetStays() async throws {
        for sheet in [false, true] {
            base = base.appendingPathComponent(sheet ? "2" : "1", isDirectory: true)   // the switch is kept: a phone of its own each
            UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
            let s = try await native()
            try say(s, "sheets", ["open": sheet])
            try await idle(s)
            await forget(s)
            try say(s, "setSwitch", ["screen": "tabs", "on": false])
            XCTAssertNotNil(s.root.fellBack)
            XCTAssertEqual(s.root.mode(of: "settings"), .web)
            assertSees(s, list: false, bar: false, "fallen back")
            try await expect("the page's own ground back") { s.ownGround }
            try await idle(s)
            let h = await heard(s, ["screens.off", "shell.covered"])
            XCTAssertEqual(h.filter { $0.hasPrefix("screens.off settings") }, ["screens.off settings needs"])
            XCTAssertEqual(h.last == "shell.covered false", !sheet, "uncovered after the offs, when the list had covered it: \(h)")
            XCTAssertEqual(h.filter { $0.hasPrefix("shell.covered") }.count, sheet ? 0 : 1)
            XCTAssertEqual(refusal(s, "present", ["screen": "settings"]), "not-presentable: settings needs a live tab root")
            XCTAssertNil(marker)
        }
    }

    // MARK: The crash marker

    func test14TheMarkerStandsWhileTheListCoversThePageAndTheAppIsInUse() async throws {
        let s = try await native("log")
        XCTAssertNil(marker, "on Log")
        tap(s, "settings")
        XCTAssertEqual(marker, CrashMarker(piece: .screen("settings"), pageBuild: "P1", shellBuild: "65").line)
        try say(s, "sheets", ["open": true])
        XCTAssertNil(marker, "in a visit the page is what is on screen")
        try say(s, "sheets", ["open": false])
        XCTAssertNotNil(marker)
        s.inUse = false
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertNil(marker, "the app is not in use")
        XCTAssertEqual(s.host.told.last, "away", "and what was typed is saved")
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        XCTAssertEqual(s.host.told.last, "left", "in the background a half-typed key goes too")
        try push(s, rev: 2)
        XCTAssertNil(marker, "a model in the background")
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        XCTAssertNil(marker, "on its way back")
        s.inUse = true
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertNotNil(marker)
        tap(s, "coach")
        XCTAssertNil(marker)
        tap(s, "settings")
        XCTAssertNotNil(marker)
        s.bridge.sceneDisconnected(webView: s.webView)
        XCTAssertNil(marker, "the scene went")
    }

    func test15AMarkerLeftBehindTurnsItOffForThePairAndResetClearsIt() async throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try Data((CrashMarker(piece: .screen("settings"), pageBuild: "P1", shellBuild: "65").line + "\n").utf8).write(to: markerFile)
        let s = try await scene(first: "settings")
        XCTAssertEqual(s.installed.screens, ["coach", "coachHome", "tabs"], "only it")
        XCTAssertNil(marker, "a marker acts once")
        try push(s, rev: 1)
        XCTAssertEqual(refusal(s, "present", ["screen": "settings"]), "off: settings is not on for this document")
        func row() throws -> [String: Any] {
            try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["settings"] as? [String: Any])
        }
        XCTAssertEqual(try row()["off"] as? String, "crash")
        try say(s, "reset", ["screen": "settings"])
        XCTAssertEqual(try row()["on"] as? Bool, true)
        try await reload(s)
        let r = try await hello(s, boot: "b2")
        XCTAssertEqual(r["screens"] as? [String], ["coach", "coachHome", "settings", "tabs"], "back for the next document")
    }

    // MARK: The store's words

    func test16TheStoresAsksReachThePageAndItsToastTheOverlayAndTheKeyNoReport() async throws {
        let s = try await native()
        var outcome: PageLink.Outcome?
        s.host.store.hooks.ask(.settingsSetKey(secret: "sk-ant-api03-test")) { outcome = $0 }
        try await expect("the page's answer") { outcome != nil }
        let secret = await js(s, "JSON.stringify(window.__got).indexOf('sk-ant-api03-test') >= 0") as? Bool
        XCTAssertEqual(secret, true, "the page has it")
        XCTAssertFalse(String(describing: s.bridge.describe()).contains("sk-ant-api03"), "and no report")
        s.host.store.hooks.toast(ToastRequest(text: "Not saved", style: "err", undo: nil))
        XCTAssertEqual(s.bridge.binding?.screens.shownToast?.text, "Not saved")
        let b = try XCTUnwrap(s.bridge.binding)
        s.bridge.sceneDisconnected(webView: s.webView)
        XCTAssertNil(b.settings!.store.model)
        var after: PageLink.Outcome?
        b.settings!.store.hooks.ask(.settingsSnapshot) { after = $0 }
        guard case .notLinked? = after else { return XCTFail("a store that outlives its binding asks nobody") }
    }

    // MARK: The shell's toasts and questions over Settings

    /// Over the native Settings they have Settings' look and room; the list stands down for VoiceOver under a question and
    /// is back at its answer, which the page hears; over the Coach and over the page's tabs they are as before.
    func test18AQuestionOverSettingsStandsTheListDownAndItsAnswerReachesThePage() async throws {
        let s = try await native()
        let b = try XCTUnwrap(s.bridge.binding)
        let list = try XCTUnwrap(s.root.native["settings"]?.slot.content?.view)
        try say(s, "confirm", ["id": "c1", "title": "Disconnect API key?", "body": "Your chat history stays.", "confirm": "Disconnect"])
        XCTAssertEqual(b.screens.overlay.confirmStyle, .tab)
        XCTAssertTrue(list.accessibilityElementsHidden, "VoiceOver reads the question alone")
        XCTAssertTrue(b.screens.overlay.tapConfirm(true))
        XCTAssertFalse(list.accessibilityElementsHidden)
        try await expect("the answer at the page") { await self.heard(s, ["confirm"]) == ["confirm"] }
        // a tab change under an open one: it keeps its look and its answer is the page's to refuse
        try say(s, "confirm", ["id": "c2", "title": "Reset?"])
        try say(s, "selectTab", ["tab": "log"])
        XCTAssertEqual(b.screens.openConfirm, "c2")
        XCTAssertEqual(b.screens.overlay.confirmStyle, .tab)
        await how(s, "confirm", "refuse:stale")
        XCTAssertTrue(b.screens.overlay.tapConfirm(true))
        try await idle(s)
        XCTAssertNil(b.screens.openConfirm)
        XCTAssertTrue(b.link.isLive("settings"), "a late answer is no failure of the tab's")
        XCTAssertFalse(list.accessibilityElementsHidden)
        try say(s, "confirm", ["id": "c3", "title": "Reset?"])
        XCTAssertEqual(b.screens.overlay.confirmStyle, .coach, "over the page's own tab: as before")
        // its document goes: unanswered
        _ = b.screens.overlay.tapConfirm(false)
        try say(s, "selectTab", ["tab": "settings"])
        try say(s, "confirm", ["id": "c4", "title": "Reset?"])
        try await reload(s)
        XCTAssertNil(b.screens.openConfirm, "closed with its document")
        XCTAssertFalse(list.accessibilityElementsHidden, "and the list is read again")
    }

    /// The question a row of the list asked gives VoiceOver back to that row, after the list is read again; one over the
    /// page's own tab, or answered once Settings was left, is the overlay's to say, as before.
    func test20AQuestionsEndTakesVoiceOverToTheRowThatAsked() async throws {
        let s = try await native()
        let b = try XCTUnwrap(s.bridge.binding)
        let store = b.settings!.store, overlay = b.screens.overlay
        var tops = 0   // "another screen, from its top"
        overlay.postScreen = { if $0 == nil { tops += 1 } }
        let row = "about.storage"
        store.press(row, value: nil)
        try say(s, "confirm", ["id": "c1", "title": "Sure?"])
        XCTAssertTrue(store.returnsFocus)
        XCTAssertTrue(overlay.tapConfirm(false))
        XCTAssertEqual(store.focus?.id, row)
        XCTAssertEqual(tops, 0)
        let seq = store.focus?.seq
        try say(s, "confirm", ["id": "c2", "title": "Sure?"])
        try say(s, "selectTab", ["tab": "log"])
        XCTAssertTrue(overlay.tapConfirm(false))
        XCTAssertEqual(store.focus?.seq, seq, "Settings was left: its row is not on screen")
        XCTAssertFalse(store.returnsFocus)
        XCTAssertEqual(tops, 1)
        try say(s, "confirm", ["id": "c3", "title": "Sure?"])
        XCTAssertTrue(overlay.tapConfirm(false))
        XCTAssertEqual(tops, 2)
    }

    /// A toast stands 16 above the bar, moves to the home indicator while a sheet of the page's has the screen, and is
    /// back above the bar after it; the overlay wears the newest model's room, Settings' too.
    func test19AToastFollowsTheBarAndTheRoomTheNewestModel() async throws {
        let s = try await native()
        let o = try XCTUnwrap(s.bridge.binding).screens.overlay
        let pill = OverlayWindow(frame: .zero)
        pill.windowScene = s.window.windowScene
        s.window.frame = pill.windowScene?.screen.bounds ?? s.window.frame   // the app's window is the screen: the home indicator is read from it
        s.window.layoutIfNeeded()
        defer { pill.isHidden = true }
        o.makeWindow = { pill }
        try say(s, "toast", ["text": "Reminders on"])
        XCTAssertEqual(o.toastStyle, .tab)
        XCTAssertFalse(pill.isHidden)
        let screen = pill.windowScene?.screen.bounds ?? UIScreen.main.bounds
        func bottom() -> CGFloat { screen.maxY - pill.frame.maxY }   // where it stands, so a bar that moved has to have told it
        XCTAssertEqual(bottom(), s.root.barTaken + 16, accuracy: 0.6)
        XCTAssertGreaterThan(s.root.barTaken, 40)
        try say(s, "sheets", ["open": true])
        XCTAssertEqual(s.root.barTaken, 0)
        XCTAssertGreaterThan(s.window.safeAreaInsets.bottom, 20)
        XCTAssertEqual(bottom(), s.window.safeAreaInsets.bottom + 16, accuracy: 0.6, "in the visit: over the home indicator")
        XCTAssertEqual(o.toastStyle, .tab, "the page's toasts over its sheet are the shell's while Settings is native")
        try say(s, "sheets", ["open": false])
        XCTAssertEqual(bottom(), s.root.barTaken + 16, accuracy: 0.6)
        XCTAssertEqual(o.theme.interfaceStyle, .light)
        let lime = try modelJSON(rev: 2).replacingOccurrences(of: "heavyweight", with: "dark").replacingOccurrences(of: "\"paper\":true", with: "\"paper\":false")
        try push(s, rev: 2, json: lime)
        XCTAssertEqual(o.theme.interfaceStyle, .dark, "Settings' newest model")
        try push(s, rev: 1)
        XCTAssertEqual(o.theme.interfaceStyle, .dark, "a stale one hands nothing")
        try say(s, "selectTab", ["tab": "coach"])
        try say(s, "toast", ["text": "Saved"])
        XCTAssertEqual(o.toastStyle, .coach)
    }

    func test17TheTeardownFreesTheStackAndTheRoot() async throws {
        weak var root: RootTabController?
        weak var content: UIViewController?
        weak var store: SettingsStore?
        do {
            let s = try await native()
            root = s.root
            content = s.root.native["settings"]?.slot.content
            store = s.host.store
            XCTAssertNotNil(content)
            s.bridge.sceneDisconnected(webView: s.webView)
            s.window.isHidden = true
            s.window.rootViewController = nil
            s.root = nil
            scenes = []
        }
        try await expect("the root, the stack and the store freed", within: 10) { root == nil && content == nil && store == nil }
    }

    // MARK: Two native tabs

    /// The second native tab of these cases, over Progress' slot: a plain stack, and what it was told. Its model is read as
    /// a Settings model is, for its rev and boot alone.
    @MainActor
    final class StandInHost: NativeTabHost {
        typealias Model = SettingsModel
        var pageBuild: String?
        var snapshot: Intent { .progressSnapshot }
        var ask: ((Intent, @escaping (PageLink.Outcome) -> Void) -> Void)?
        var model: SettingsModel?
        var told: [String] = []
        let stack = UINavigationController(rootViewController: UITableViewController())
        private weak var root: UIViewController?

        func connect(ask: @escaping (Intent, @escaping (PageLink.Outcome) -> Void) -> Void, toast: @escaping (ToastRequest) -> Void) { self.ask = ask }
        func update(_ m: SettingsModel) -> Bool {
            model = m
            return true
        }
        func forgetModels(keep: Bool) { told.append(keep ? "gone keep" : "gone") }
        func linked() { told.append("linked") }
        @available(iOS 26.0, *)
        func present(in root: RootTabController) -> Bool {
            guard model != nil else { return false }
            self.root = root
            root.install(stack, for: two)
            root.setMode(.native, for: two)
            return root.mode(of: two) == .native
        }
        func dismiss() {
            told.append("dismiss")
            if #available(iOS 26.0, *), let root = root as? RootTabController { root.setMode(.web, for: two) }
        }
        func retap() { told.append("retap") }
        func shown(_ on: Bool) { told.append(on ? "shown" : "left") }
        func visit(_ on: Bool) { told.append(on ? "visit on" : "visit off") }
        func question(_ on: Bool) { told.append(on ? "question on" : "question off") }
        var returnsFocus: Bool { false }
        func appActive(_ on: Bool) { told.append(on ? "active" : "away") }
        func appLeft() { told.append("app left") }
        func tearDown() { told.append("torn down") }
        func describe() -> [String: Any] { ["told": told] }
        private let two = ShellBridgeSettingsTests.two
    }

    nonisolated static let two = "progress"

    /// A binary and a root that know two native tabs, both NATIVE, `tab` selected and the page's record empty.
    private func bothNative(_ tab: String, policy: (() -> Policy)? = nil) async throws -> (Scene, StandInHost) {
        let bridge = makeBridge(binary: ShellPieces.all), other = StandInHost()
        let own = bridge.tabHosts
        bridge.tabHosts = { own($0, $1, $2, $3).merging([Self.two: other]) { a, _ in a } }
        if let policy { bridge.environment.policy = policy }
        let s = try await scene(first: tab, hello: Self.all + [Self.two], bridge: bridge, native: [Self.two, "settings"])
        XCTAssertEqual(refusal(s, "present", ["screen": Self.two]), "no-model: no progress model to open on")
        for id in [Self.two, "settings"] {
            try say(s, "model", ["screen": id, "rev": 1, "json": modelJSON(rev: 1, title: id)])
            try say(s, "present", ["screen": id])
            XCTAssertEqual(s.root.mode(of: id), .native, id)
        }
        XCTAssertEqual(other.model?.title, Self.two)
        XCTAssertEqual(s.host.store.model?.title, "settings", "each model to its own store")
        try await idle(s)
        await forget(s)
        other.told = []
        return (s, other)
    }

    func test21TheAppMakesAHostForEveryRowOfItsTable() async throws {
        let s = try await scene()
        let b = try XCTUnwrap(s.bridge.binding)
        XCTAssertEqual(Set(b.tabs.keys), Set(RootTabController.nativeTabs))
        XCTAssertEqual(Set(b.tabs.keys), Set(ShellTabs.overPage).intersection(ShellContract.binaryScreens))
    }

    func test22EachTabsHostHearsItsOwnAndThePageStaysCovered() async throws {
        let (s, other) = try await bothNative("log")
        for tab in [Self.two, Self.two, "settings", Self.two] { tap(s, tab) }
        XCTAssertEqual(other.told, ["shown", "retap", "left", "shown"])
        XCTAssertEqual(s.host.told, ["left"])
        try await idle(s)
        XCTAssertTrue(s.clear, "the page's answers give no ground back between two native tabs")
        XCTAssertTrue(s.webView.isHidden)
        let h = await heard(s, ["shell.covered"])
        XCTAssertEqual(h, ["shell.covered true"], "once, at the first")
        other.told = []
        s.host.told = []
        try say(s, "sheets", ["open": true])
        try say(s, "confirm", ["id": "c1", "title": "Reset?"])
        XCTAssertEqual(other.told, ["visit on", "question on"])
        XCTAssertEqual(s.root.native[Self.two]?.quiet, true)
        try say(s, "sheets", ["open": false])
        try say(s, "selectTab", ["tab": "settings"])
        XCTAssertEqual(s.root.native["settings"]?.quiet, false, "the question was the other tab's")
        XCTAssertTrue(try XCTUnwrap(s.bridge.binding).screens.overlay.tapConfirm(false))
        XCTAssertEqual(other.told, ["visit on", "question on", "visit off", "left", "question off"])
        XCTAssertEqual(s.root.native[Self.two]?.quiet, false)
        XCTAssertEqual(s.host.told, [])
    }

    func test23OneOffLeavesTheOtherNative() async throws {
        for (off, stays) in [(Self.two, "settings"), ("settings", Self.two)] {
            for up in [off, stays] {
                let what = "\(off) off, \(up) on screen"
                base = base.appendingPathComponent("\(off)-\(up)", isDirectory: true)   // a phone of its own each
                var gone = false
                let (s, _) = try await bothNative(up) { Policy(screens: gone ? [off: .off] : [:]) }
                gone = true
                s.bridge.policyChanged(screens: [off])
                XCTAssertEqual(s.root.mode(of: off), .web, what)
                XCTAssertEqual(s.root.mode(of: stays), .native, what)
                XCTAssertNil(s.root.fellBack, what)
                XCTAssertEqual(s.webView.isHidden, up == stays, what)
                try await idle(s)
                let h = await heard(s, ["screens.off", "shell.covered"])
                XCTAssertEqual(h, (up == off ? ["shell.covered false"] : []) + ["screens.off \(off) withdrawn"], what)
                if up == off { try await expect("the page's own ground back") { s.ownGround } } else { XCTAssertTrue(s.clear, what) }
                tap(s, stays)
                XCTAssertTrue(s.webView.isHidden, "\(what): the other as before")
                XCTAssertEqual(refusal(s, "present", ["screen": off]), "off: \(off) is not on for this document", what)
            }
        }
    }

    func test24TheNextDocumentTakesBothOver() async throws {
        let (s, other) = try await bothNative(Self.two)
        try await reload(s)
        XCTAssertEqual(other.told, ["gone keep"])
        for id in [Self.two, "settings"] {
            let json = try modelJSON(boot: "b2", rev: 1, title: id)
            _ = await js(s, "window.__json['\(id).snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; 0")
        }
        let r = try await hello(s, Self.all + [Self.two], boot: "b2")
        XCTAssertEqual(r["up"] as? [String], [Self.two, "settings"])
        try await expect("each its own model of the new document") {
            other.told.last == "linked" && other.model?.boot == "b2" && s.host.store.model?.boot == "b2"
        }
        XCTAssertEqual(other.model?.title, Self.two)
        XCTAssertEqual(s.host.store.model?.title, "settings")
        assertSees(s, list: true, bar: true, "taken over")

        // and one that names Settings alone gives the other back
        try await reload(s)
        let next = try await hello(s, boot: "b3")
        XCTAssertEqual(next["up"] as? [String], ["settings"])
        XCTAssertEqual(s.root.mode(of: Self.two), .web)
        XCTAssertEqual(s.root.mode(of: "settings"), .native)
        assertSees(s, list: false, bar: true, "the page's own Progress")
    }

    /// Both turned off at once: the page hears of one after the other, and while it has not drawn the tab on screen it is
    /// still see-through, whichever of the two it answers first.
    func test25BothOffTheGroundWaitsForTheOneOnScreen() async throws {
        for up in [Self.two, "settings"] {
            for bar in [true, false] {
                let what = "\(bar ? "the bar" : "the policy") off on \(up)"
                base = base.appendingPathComponent("\(bar)-\(up)", isDirectory: true)   // a phone of its own each
                UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
                var gone = false
                let (s, _) = try await bothNative(up) { Policy(screens: gone ? [Self.two: .off, "settings": .off] : [:]) }
                let before = (bar ? ["coach needs", "coachHome needs"] : []) + (up == "settings" ? [Self.two + (bar ? " needs" : " withdrawn")] : [])
                _ = await js(s, "window.__how['screens.off'] = \(before.map { _ in "ok" } + ["held"]); 0")
                gone = !bar
                if bar { try say(s, "setSwitch", ["screen": "tabs", "on": false]) } else { s.bridge.policyChanged(screens: [Self.two, "settings"]) }
                try await expect("\(what): in the page") { await self.js(s, "(window.__held['screens.off'] || []).length") as? Int == 1 }
                let h = await heard(s, ["screens.off"])
                XCTAssertEqual(h, before.map { "screens.off \($0)" } + ["screens.off \(up) \(bar ? "needs" : "withdrawn")"], what)
                XCTAssertTrue(s.clear, "\(what): the page has not drawn it yet")
                _ = await js(s, "window.__release('screens.off'); 0")
                try await expect("\(what): the page's own ground back") { s.ownGround }
            }
        }
    }

    /// Settings left for Log, which the page has not drawn yet, and the page gives the other tab back meanwhile.
    func test26ADismissOfTheOtherLeavesTheGroundToTheTabThatIsBeingDrawn() async throws {
        let (s, _) = try await bothNative("settings")
        await how(s, "tabs.select", "held")
        tap(s, "log")
        try await expect("the tap in the page") { await self.js(s, "(window.__held['tabs.select'] || []).length") as? Int == 1 }
        try say(s, "dismiss", ["screen": Self.two])
        XCTAssertEqual(s.root.mode(of: Self.two), .web)
        for _ in 0..<10 { _ = await js(s, "0") }   // the page has run the dismiss's answer, and what the shell may have sent after it
        XCTAssertTrue(s.clear, "Log is not drawn yet")
        _ = await js(s, "window.__release('tabs.select'); 0")
        try await expect("the page's own ground back") { s.ownGround }
    }

    /// The page answers one intent at a time: the tab on screen is asked for first, so a silence about the other holds up nothing.
    func test27TheNextDocumentIsAskedForTheTabOnScreenFirst() async throws {
        let (s, _) = try await bothNative("settings")
        try await reload(s)
        let json = try modelJSON(boot: "b2", rev: 1)
        _ = await js(s, "window.__json['settings.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; window.__how['progress.snapshot'] = 'never'; 0")
        try await hello(s, Self.all + [Self.two], boot: "b2")
        try await expect("Settings' new model", within: 12) { s.host.store.model?.boot == "b2" }
        try await expect("both asked", within: 12) { await self.heard(s, ["settings.snapshot", "progress.snapshot"]).count == 2 }
        let h = await heard(s, ["settings.snapshot", "progress.snapshot"])
        XCTAssertEqual(h, ["settings.snapshot", "progress.snapshot"])
    }
}
#endif
