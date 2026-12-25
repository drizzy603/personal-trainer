#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The page's own line to the shell (build 66, PageLine) on a real web view. The stand-in page's TrovoShell plugin never
/// answers, as every call of the page did on 24 Dec while another plugin held Capacitor's one queue: a call is only noted
/// in `window.__old`. With the shell's line behind the plugin's methods the same calls are answered.
@MainActor
final class PageLineTests: XCTestCase {
    private var webView: WKWebView!
    private var root: UIViewController!
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite: String!

    /// Capacitor's page half with its queue standing still: every method of TrovoShell notes its call and never settles.
    private static let stuckPlugin = """
        (function () { var t = {}; window.__old = [];
        \(jsonText(PageMessage.methods)).forEach(function (m) { t[m] = function (o) { window.__old.push(m); return new Promise(function () {}); }; });
        window.Capacitor = { Plugins: { TrovoShell: t } }; })();
        """
    private static func jsonText(_ v: [String]) -> String { "[" + v.map { "\"\($0)\"" }.joined(separator: ",") + "]" }
    /// `P.<method>(<options>)` settled as text: `ok <json>`, `no <the error's message>`, or `silent` after `ms`.
    private static let asker = """
        window.__ask = function (m, o, ms) {
          var P = window.Capacitor.Plugins.TrovoShell, c;
          try { c = P[m](o); } catch (e) { return Promise.resolve('threw ' + e.message); }
          return Promise.race([
            Promise.resolve(c).then(function (v) { return 'ok ' + JSON.stringify(v); }, function (e) { return 'no ' + (e && e.message); }),
            new Promise(function (r) { setTimeout(function () { r('silent'); }, ms); })
          ]);
        };
        """

    override func setUp() async throws {
        try await WebKitWarmUp.ensure()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("fpline-\(UUID().uuidString)", isDirectory: true)
        suite = "fp.line.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        root = UIViewController()   // no window: nothing here is shown
    }

    override func tearDown() async throws {
        webView = nil
        root = nil
        if let suite { defaults?.removePersistentDomain(forName: suite) }
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    private func bridge() -> ShellBridge {
        let b = ShellBridge(defaults: defaults, folder: folder, shellBuild: "61", binary: ShellBridgeTests.build61,
                            linkConfig: ShellBridgeTests.patient)
        b.appActive = { true }
        return b
    }

    private func atStart(_ source: String) {
        webView.configuration.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    private func load(_ body: String = "") async throws {
        webView.loadHTMLString("<!doctype html><meta charset=\"utf-8\"><title>line</title>" + body, baseURL: URL(string: "https://fp.test/"))
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
            if !webView.isLoading, (try? await webView.evaluateJavaScript("typeof window.__ask")) as? String == "function" { return }
        }
        XCTFail("the stand-in page did not load")
    }

    /// The page's call of `method`, with the options written as JavaScript.
    private func ask(_ method: String, _ options: String = "{}", within ms: Int = 20_000) async throws -> String {
        try await js("return await window.__ask('\(method)', \(options), \(ms));") as? String ?? "?"
    }

    private func js(_ body: String) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: [:], in: nil, contentWorld: .page)
    }

    /// What reached the plugin's own way.
    private func old() async throws -> [String] { try await js("return window.__old;") as? [String] ?? [] }

    /// The control: this stand-in is the failure. Without the line nothing the page says to the shell is answered.
    func testWithoutTheLineTheStandInAnswersNothing() async throws {
        let b = bridge()
        b.install(webView: webView, presenter: root, pageBuild: "P1")
        atStart(Self.stuckPlugin)
        atStart(Self.asker)
        try await load()
        let hello = try await ask("hello", "{v:1,page:'P1',screens:['coach'],boot:'b1'}", within: 400)
        XCTAssertEqual(hello, "silent")
        let went = try await old()
        XCTAssertEqual(went, ["hello"])
    }

    func testThePagesMessagesReachTheShellWhileThePluginsQueueStandsStill() async throws {
        let b = bridge()
        b.install(webView: webView, presenter: root, pageBuild: "P1")
        atStart(Self.stuckPlugin)
        atStart(ShellBridge.lineScript)   // after the plugin's own script, as the App adds it
        atStart(Self.asker)
        try await load()
        let hello = try await ask("hello", "{v:1,page:'P1',screens:['coach'],boot:'b1'}")
        XCTAssertTrue(hello.hasPrefix("ok {"), hello)
        XCTAssertTrue(hello.contains("\"screens\":[\"coach\"]"), hello)
        let status = try await ask("status")
        XCTAssertTrue(status.hasPrefix("ok {"), status)
        // a refusal reaches the page as the plugin's does: an error whose message is the refusal's words, the code first
        let present = try await ask("present", "{screen:'coach'}")
        XCTAssertEqual(present, "no " + ShellBridge.Refusal.noModel("coach").description)
        let tabs = try await ask("present", "{screen:'tabs'}")
        XCTAssertEqual(tabs, "no not-presentable: tabs is never presented")
        let bad = try await ask("present")
        XCTAssertTrue(bad.hasPrefix("no bad message: present"), bad)
        let went = try await old()
        XCTAssertEqual(went, [], "nothing went the plugin's way")
    }

    /// coachFetch is a callback method, and its cancel must never overtake it: both stay on Capacitor's queue.
    func testAStreamedAttemptAndItsCancelKeepThePluginsWay() async throws {
        let b = bridge()
        b.install(webView: webView, presenter: root, pageBuild: "P1")
        atStart(Self.stuckPlugin)
        atStart(ShellBridge.lineScript)
        atStart(Self.asker)
        try await load()
        for m in PageMessage.methods where m.hasPrefix("coach") && m != "coachLive" {
            let r = try await ask(m, "{id:'a1.b1'}", within: 50)
            XCTAssertEqual(r, "silent", m)
        }
        let went = try await old()
        XCTAssertEqual(went, ["coachFetch", "coachCancel"])
        XCTAssertEqual(PageLine.methods, PageMessage.methods.filter { $0 != "coachFetch" && $0 != "coachCancel" })
    }

    /// The messages of one task reach the shell in the page's order, and their options as the page wrote them.
    func testTheOrderAndTheOptionsAreThePages() async throws {
        var got: [(String, JSONValue)] = []
        let line = PageLine { method, options, web, done in
            XCTAssertTrue(web === self.webView)
            got.append((method, (try? JSONValue(foundation: options)) ?? .null))
            done(.success(["n": got.count, "on": true, "list": ["a", NSNull()], "half": 0.5]))
        }
        webView.configuration.userContentController.addScriptMessageHandler(line, contentWorld: .page, name: PageLine.name)
        atStart(Self.stuckPlugin)
        atStart(PageLine.script)
        atStart(Self.asker)
        try await load()
        let answers = try await js("""
            var P = window.Capacitor.Plugins.TrovoShell, all = [];
            for (var i = 0; i < 40; i++) all.push(i % 2 ? P.log({ text: 'n' + i }) : P.model({ screen: 'coach', rev: i, json: '{"a":"\\u00e9 \\ud83d\\ude00"}' }));
            return (await Promise.all(all)).map(function (v) { return v.n; });
            """) as? [Int]
        XCTAssertEqual(answers, Array(1...40))
        XCTAssertEqual(got.map(\.0), (0..<40).map { $0 % 2 == 1 ? "log" : "model" })
        XCTAssertEqual(got[3].1["text"]?.string, "n3")
        XCTAssertEqual(got[6].1["rev"]?.int, 6)
        XCTAssertEqual(got[6].1["json"]?.string, "{\"a\":\"é 😀\"}")
        got = []
        let sheets = try await ask("sheets", "{open:true, n:1, none:null, inside:{list:[1,'b',false]}}")
        XCTAssertEqual(sheets, "ok {\"n\":1,\"on\":true,\"list\":[\"a\",null],\"half\":0.5}".sortedKeysOfTheAnswer(like: sheets))
        XCTAssertEqual(got.first?.1["open"], .bool(true), "a switch stays a switch, never the number 1")
        XCTAssertEqual(got.first?.1["n"]?.int, 1)
        XCTAssertNil(got.first?.1["n"]?.bool)
        let bare = try await js("return (await window.Capacitor.Plugins.TrovoShell.status()).on;") as? Bool
        XCTAssertEqual(bare, true, "a call with no options")
    }

    /// Only the page itself is heard: not a frame inside it, and not a method that is not the shell's.
    func testAFrameInsideThePageAndAnUnknownMethodAreRefused() async throws {
        var got: [String] = []
        let line = PageLine { method, _, _, done in got.append(method); done(.success([:])) }
        webView.configuration.userContentController.addScriptMessageHandler(line, contentWorld: .page, name: PageLine.name)
        atStart(Self.stuckPlugin)
        atStart(PageLine.script)
        atStart(Self.asker)
        try await load("""
            <script>window.addEventListener('message', function (e) { window.__frame = String(e.data); });</script>
            <iframe srcdoc="<script>try { window.webkit.messageHandlers.\(PageLine.name).postMessage({ m: 'status', o: {} }).then(function () { parent.postMessage('heard', '*'); }, function (e) { parent.postMessage('refused', '*'); }); } catch (e) { parent.postMessage('refused', '*'); }</script>"></iframe>
            """)
        let frame = try await js("for (var i = 0; i < 400 && !window.__frame; i++) await new Promise(function (r) { setTimeout(r, 25); }); return window.__frame;") as? String
        XCTAssertEqual(frame, "refused")
        for body in ["{ m: 'coachFetch', o: {} }", "{ m: 'nothing', o: {} }", "{ o: {} }", "'status'", "null"] {
            let r = try await js("try { await window.webkit.messageHandlers.\(PageLine.name).postMessage(\(body)); return 'heard'; } catch (e) { return 'refused'; }") as? String
            XCTAssertEqual(r, "refused", body)
        }
        XCTAssertEqual(got, [])
    }

    /// A page the shell let go of is refused at once, never left waiting; bound again, the same web view is answered.
    func testAPageTheShellLetGoOfIsRefusedAtOnceAndAnsweredWhenBoundAgain() async throws {
        let b = bridge()
        b.install(webView: webView, presenter: root, pageBuild: "P1")
        atStart(Self.stuckPlugin)
        atStart(ShellBridge.lineScript)
        atStart(Self.asker)
        try await load()
        b.sceneDisconnected(webView: webView)
        let r = try await ask("status")
        XCTAssertTrue(r.hasPrefix("no "), r)
        let went = try await old()
        XCTAssertEqual(went, [])
        // the same web view bound again (a scene that comes back): no name is taken twice, which would raise
        b.install(webView: webView, presenter: root, pageBuild: "P1")
        try await load()
        let again = try await ask("status")
        XCTAssertTrue(again.hasPrefix("ok {"), again)
    }
}

private extension String {
    /// The page's answer is an object whose keys come in no fixed order: `self` when `other` holds the same object.
    func sortedKeysOfTheAnswer(like other: String) -> String {
        func object(_ s: String) -> NSDictionary? {
            guard s.hasPrefix("ok "), let d = s.dropFirst(3).data(using: .utf8) else { return nil }
            return try? JSONSerialization.jsonObject(with: d) as? NSDictionary
        }
        guard let a = object(self), let b = object(other), a == b else { return self }
        return other
    }
}
#endif
