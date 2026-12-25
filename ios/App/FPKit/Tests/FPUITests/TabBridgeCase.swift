#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// What the cases of a native tab through ShellBridge stand on (ShellBridgeSettingsTests, ShellBridgeProgressTests): a real
/// window, a real tab root, the app's own web view class and the stand-in page of ShellBridgeTabsTests, served from a
/// scheme of the test's own, so a reload and a restart after the page's process has died load it again as Capacitor's do
/// and nothing leaves the test. The page speaks through `pageMessage`; what the shell sends it is read from
/// `window.__got`.
@available(iOS 26.0, *)
@MainActor
class TabBridgeCase: XCTestCase {
    nonisolated static let all = ["coachHome", "coach", "settings", "tabs"]
    static let slack: Double = ProcessInfo.processInfo.environment["CI"] == nil ? 1 : 10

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

        var clear: Bool { !webView.isOpaque && webView.backgroundColor == .clear && webView.scrollView.backgroundColor == .clear }
        /// Opaque, and in the room's ground (the root's to give: Capacitor's brown here is gone from the first frame).
        var ownGround: Bool {
            let ground = TabBarLook.background(root.look)
            return webView.isOpaque && webView.backgroundColor == ground && webView.scrollView.backgroundColor == ground
        }
    }

    struct WaitRanOut: Error {}

    var base: URL!
    var suite = ""
    var scenes: [Scene] = []

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
                          "the tab root exists only on iOS 26 and later")
        try await WebKitWarmUp.ensure()
        base = FileManager.default.temporaryDirectory.appendingPathComponent("fpshell-tab-\(UUID().uuidString)", isDirectory: true)
        suite = "fp.shell.tab.tests.\(UUID().uuidString)"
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

    /// A bridge of build 65 (or `shell`'s) on the case's folder: a second one is the next launch.
    func makeBridge(binary: [String] = ["coach", "coachHome", "settings", "tabs"], shell: String = "65") -> ShellBridge {
        let b = ShellBridge(defaults: UserDefaults(suiteName: suite)!, folder: base, shellBuild: shell, binary: binary,
                            linkConfig: ShellBridgeTests.patient)
        b.osMajor = { 27 }
        b.coachNetSeconds = 60 * Self.slack
        return b
    }

    func scene(first: String = "log", tabs: Bool = true, hello screens: [String]? = TabBridgeCase.all,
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

    func pageUp(_ s: Scene, line: UInt = #line) async throws {
        try await expect("the stand-in page", within: 20, line: line) {
            guard !s.webView.isLoading else { return false }
            return await self.js(s, "typeof window.FPScreens === 'object' && typeof window.__fpOld === 'undefined'") as? Bool == true
        }
    }

    /// The page again, a new document.
    func reload(_ s: Scene, line: UInt = #line) async throws {
        _ = await js(s, "window.__fpOld = true; 0")
        s.webView.reload()
        try await pageUp(s, line: line)
    }

    /// A page read with a bound of its own (ShellBridgeTabsTests' `evaluate` says why).
    func js(_ s: Scene, _ script: String) async -> Any? {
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

    func expect(_ what: String, within seconds: Double = 5, line: UInt = #line, _ ok: () async -> Bool) async throws {
        let record = try await WaitProbe.poll(for: seconds * Self.slack, test: name, words: what, line: line, host: nil, ok)
        guard !record.passed else { return }
        XCTFail("never: \(what) \(record.bracket)", line: line)
        throw WaitRanOut()
    }

    /// The shell's answer to a page message. Every message of these cases is answered in its own call.
    @discardableResult
    func say(_ s: Scene, _ method: String, _ options: [String: Any], line: UInt = #line) throws -> [String: Any] {
        var answer: Result<[String: Any], Error>?
        s.bridge.pageMessage(method, options: options, webView: s.webView) { answer = $0 }
        return try XCTUnwrap(answer, "\(method) answered in the call", line: line).get()
    }

    func refusal(_ s: Scene, _ method: String, _ options: [String: Any]) -> String? {
        var why: String?
        s.bridge.pageMessage(method, options: options, webView: s.webView) { if case .failure(let e) = $0 { why = String(describing: e) } }
        return why
    }

    @discardableResult
    func hello(_ s: Scene, _ screens: [String] = TabBridgeCase.all, boot: String = "b1", line: UInt = #line) async throws -> [String: Any] {
        try say(s, "hello", ["v": 1, "page": "P1", "screens": screens, "boot": boot], line: line)
    }

    func forget(_ s: Scene) async {
        _ = await js(s, "window.__got = []; 0")
        s.bridge.binding?.settings?.told = []
        s.posts = []
    }

    func idle(_ s: Scene, line: UInt = #line) async throws {
        try await expect("the link idle", within: 10, line: line) { s.bridge.binding?.pageLink.pending == 0 }
    }

    /// What the page heard, in order, as "name detail" ("shell.covered true", "tabs.select log 3", ...).
    func heard(_ s: Scene, _ names: [String]? = nil) async -> [String] {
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

    func how(_ s: Scene, _ name: String, _ word: String) async { _ = await js(s, "window.__how['\(name)'] = '\(word)'; 0") }

    func tap(_ s: Scene, _ tab: String) {
        XCTAssertFalse(s.root.tabBarController(s.root, shouldSelect: s.root.slots[ShellTabs.ids.firstIndex(of: tab)!]))
    }

    /// What the owner sees and can touch: the list with its bar, or the page.
    func assertSees(_ s: Scene, list: Bool, bar: Bool, _ what: String, line: UInt = #line) {
        XCTAssertEqual(s.webView.isHidden, list, "\(what): the page \(list ? "behind the list" : "on screen")", line: line)
        XCTAssertEqual(s.root.isTabBarHidden, !bar, "\(what): the bar", line: line)
        let hit = s.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)
        let onPage = hit?.isDescendant(of: s.webView) == true
        XCTAssertEqual(onPage, !list, "\(what): a touch lands on \(String(describing: hit))", line: line)
    }
}
#endif
