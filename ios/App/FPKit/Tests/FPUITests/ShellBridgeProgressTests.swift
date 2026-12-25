#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The native Progress tab through ShellBridge (build 66), beside native Settings, on TabBridgeCase's window and stand-in
/// page. What a native tab does in the shell is ShellBridgeSettingsTests' to hold; here is that Progress is one, that each
/// of the two stands and falls on its own, and what is Progress' alone: the pages behind it, read from the page.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeProgressTests: TabBridgeCase {
    nonisolated private static let names = all + ["progress"]

    private func bridge() -> ShellBridge { makeBridge(binary: ShellContract.binaryScreens, shell: "66") }

    private func progress(_ s: Scene) throws -> ProgressHost { try XCTUnwrap(s.bridge.binding?.progress) }

    private func modelJSON(boot: String = "b1", rev: Int, route: JSONValue? = nil) -> String {
        ProgressStoreTests.json(rev: rev, boot: boot) { if let route { $0["route"] = route } }.jsonText
    }

    private func push(_ s: Scene, boot: String = "b1", rev: Int, json: String? = nil, route: JSONValue? = nil) throws {
        try say(s, "model", ["screen": "progress", "rev": rev, "json": json ?? modelJSON(boot: boot, rev: rev, route: route)])
    }

    /// A scene whose Progress is native, `tab` selected, the page's record empty.
    private func native(_ tab: String = "progress") async throws -> Scene {
        let s = try await scene(first: tab, hello: Self.names, bridge: bridge())
        try push(s, rev: 1)
        try say(s, "present", ["screen": "progress"])
        XCTAssertEqual(s.root.mode(of: "progress"), .native)
        try await idle(s)
        await forget(s)
        return s
    }

    private var marker: String? {
        (try? String(contentsOf: base.appendingPathComponent("presenting.progress.marker"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: The piece

    /// The flag offers it with the block kinds this binary draws; a page from before it gets build 65's answer and keeps its
    /// own Progress, native Settings as there.
    func test01ThisBinaryOffersProgressAndAPageThatDoesNotNameItKeepsItsOwn() async throws {
        let s = try await scene(first: "progress", hello: nil, bridge: bridge())
        XCTAssertEqual(s.installed, ShellInstall(screens: ["coach", "coachHome", "progress", "settings", "tabs"], tabsRoot: true))
        let h = try await hello(s)
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "settings", "tabs"])
        try push(s, rev: 1)
        XCTAssertEqual(refusal(s, "present", ["screen": "progress"]), "off: progress is not on for this document")
        assertSees(s, list: false, bar: true, "the page's own Progress")
        let row = try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["progress"] as? [String: Any])
        XCTAssertEqual(row["on"] as? Bool, true)
        XCTAssertEqual(row["live"] as? Bool, false, "this document does not have it")
        let n = try await scene(hello: nil, bridge: bridge())
        let named = try await hello(n, Self.names)
        XCTAssertEqual(named["screens"] as? [String], ["coach", "coachHome", "progress", "settings", "tabs"])
        XCTAssertEqual(Set(named.keys), Set(h.keys), "the reply gains nothing but the name")
    }

    func test02ItIsNativeOnceThePageSentAModelAndThePagesAgainAtADismiss() async throws {
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        XCTAssertEqual(refusal(s, "present", ["screen": "progress"]), "no-model: no progress model to open on")
        assertSees(s, list: false, bar: true, "refused")
        try push(s, rev: 1)
        try say(s, "present", ["screen": "progress"])
        assertSees(s, list: true, bar: true, "native")
        XCTAssertTrue(s.clear)
        XCTAssertEqual(marker, CrashMarker(piece: .screen("progress"), pageBuild: "P1", shellBuild: "66").line)
        XCTAssertEqual(s.root.mode(of: "settings"), .web, "the other tab's own")
        try say(s, "dismiss", ["screen": "progress"])
        assertSees(s, list: false, bar: true, "the page's again")
        XCTAssertNil(marker)
        try await expect("the page's own ground back") { s.ownGround }
    }

    /// Three models that do not read, or the policy file: Progress is the page's, and Settings stays native.
    func test03ItsTripLeavesSettingsNative() async throws { try await turnsOff("models") }
    func test03ItsPolicyLeavesSettingsNative() async throws { try await turnsOff("policy") }

    private func turnsOff(_ how: String) async throws {
        var off = false
        let b = bridge()
        b.environment.policy = { Policy(screens: off ? ["progress": .off] : [:]) }
        let s = try await scene(first: "progress", hello: Self.names, bridge: b)
        try push(s, rev: 1)
        try say(s, "model", ["screen": "settings", "rev": 1, "json": #"{"v":1,"rev":1,"boot":"b1","room":"heavyweight","title":"Settings","sections":[]}"#])
        for id in ["progress", "settings"] { try say(s, "present", ["screen": id]) }
        try await idle(s)
        await forget(s)
        if how == "models" {
            for rev in 2...4 { try push(s, rev: rev, json: "{\"v\":9}") }
        } else {
            off = true
            b.policyChanged(screens: ["progress"])
        }
        XCTAssertEqual(s.root.mode(of: "progress"), .web, how)
        XCTAssertEqual(s.root.mode(of: "settings"), .native, how)
        XCTAssertNil(s.root.fellBack, how)
        assertSees(s, list: false, bar: true, how)
        try await idle(s)
        let h = await heard(s, ["screens.off"])
        XCTAssertEqual(h, ["screens.off progress \(how == "models" ? "failures" : "withdrawn")"])
    }

    /// A death while it covered the page turns Progress off for the pair, Settings not, and Try again gives it back.
    func test04AMarkerLeftBehindTurnsItOffAloneAndResetClearsIt() async throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try Data((CrashMarker(piece: .screen("progress"), pageBuild: "P1", shellBuild: "66").line + "\n").utf8)
            .write(to: base.appendingPathComponent("presenting.progress.marker"))
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        XCTAssertEqual(s.installed.screens, ["coach", "coachHome", "settings", "tabs"], "only it")
        func row() throws -> [String: Any] {
            try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["progress"] as? [String: Any])
        }
        XCTAssertEqual(try row()["off"] as? String, "crash")
        try say(s, "reset", ["screen": "progress"])
        XCTAssertEqual(try row()["on"] as? Bool, true)
        try await reload(s)
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["screens"] as? [String], ["coach", "coachHome", "progress", "settings", "tabs"])
    }

    // MARK: What the shell tells it

    func test05TheMarkerAndTheStoreFollowTheTabTheVisitAndTheApp() async throws {
        let s = try await native("log")
        let host = try progress(s)
        host.told = []
        XCTAssertNil(marker, "on Log")
        tap(s, "progress")
        XCTAssertNotNil(marker)
        tap(s, "progress")
        XCTAssertEqual(host.told, ["retap"])
        try say(s, "sheets", ["open": true])
        XCTAssertTrue(host.store.visiting)
        XCTAssertNil(marker, "in a visit the page is what is on screen")
        try say(s, "sheets", ["open": false])
        XCTAssertNotNil(marker)
        s.inUse = false
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertNil(marker, "the app is not in use")
        s.inUse = true
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertNotNil(marker)
        tap(s, "settings")
        XCTAssertNil(marker)
        XCTAssertEqual(host.told, ["retap", "visit on", "visit off", "left"])
    }

    func test06AReloadKeepsItAndTheNextDocumentTakesItOver() async throws {
        let s = try await native()
        let host = try progress(s)
        s.webView.reload()
        try await expect("the next document") { host.told.contains("gone keep") }
        assertSees(s, list: true, bar: true, "between two documents")
        XCTAssertEqual(host.store.model?.boot, "b1", "it stays drawn")
        try await pageUp(s)
        let json = modelJSON(boot: "b2", rev: 1)
        _ = await js(s, "window.__json['progress.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; 0")
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["up"] as? [String], ["progress"])
        try await expect("the new document's model") { host.store.model?.boot == "b2" && host.told.last == "linked" }
        assertSees(s, list: true, bar: true, "taken over")
    }

    func test07TheTeardownFreesTheStackAndTheStore() async throws {
        weak var content: UIViewController?
        weak var store: ProgressStore?
        do {
            let s = try await native()
            content = s.root.native["progress"]?.slot.content
            store = try progress(s).store
            XCTAssertNotNil(content)
            s.bridge.sceneDisconnected(webView: s.webView)
            XCTAssertNil(marker)
            s.window.isHidden = true
            s.window.rootViewController = nil
            s.root = nil
            scenes = []
        }
        try await expect("the stack and the store freed", within: 10) { content == nil && store == nil }
    }

    // MARK: The pages behind it

    private func answers(_ s: Scene, _ name: String) async throws {
        let file = try ProgressViewTests.json(name).jsonText
        _ = await js(s, """
            (function () {
              var call = window.FPScreens.call, page = \(file);
              window.FPScreens.call = function (name, args) {
                var plain = call.call(window.FPScreens, name, args);
                return name === 'progress.read' && plain && typeof plain.then === 'function' && !window.__no ? plain.then(function (r) {
                  return r && r.ok ? page : r; }) : plain;
              };
            })(); 0
            """)
    }

    /// The whole way: a press asks the page over the link, its answer comes up in the stack, the tab goes back, and no
    /// record of the link holds the lift's name.
    func test08APageIsReadFromThePageAndComesUpInTheStack() async throws {
        let s = try await native()
        let host = try progress(s)
        try await answers(s, "page-lift")
        let key = "lift:Bench Press"
        host.store.press(.page(key), on: nil)
        try await expect("the page read") { host.store.opened(key)?.page != nil }
        let nav = try XCTUnwrap(s.root.native["progress"]?.slot.content as? ProgressNavigationController)
        try await expect("on the stack") { nav.viewControllers.count == 2 && nav.transitionCoordinator == nil }
        XCTAssertEqual((nav.topViewController as? any TabScreen)?.titleLabel.text, "Bench Press")
        let h = await heard(s, ["progress.read"])
        XCTAssertEqual(h.count, 1)
        let record = try XCTUnwrap(s.bridge.binding?.pageLink.records.last { $0.name == "progress.read" })
        XCTAssertEqual(record.key, "lift", "its kind, never the owner's words after it")
        try push(s, rev: 2)
        try await expect("read again at the new model") { await self.heard(s, ["progress.read"]).count == 2 }
        tap(s, "progress")
        try await expect("back at the main screen") { nav.viewControllers.count == 1 }
        XCTAssertEqual(host.store.path, [])
    }

    func test09APageRefusedDoesNotComeUpAndALostTabTakesTheOneOnItsWay() async throws {
        let s = try await native()
        let host = try progress(s)
        host.store.pushSeconds = 60
        await how(s, "progress.read", "refuse:stale")
        host.store.press(.page("lift:Gone"), on: nil)
        try await expect("said") { host.store.toasts == ["Could not open it"] }
        XCTAssertEqual(host.store.path, [])
        host.store.pushSeconds = 0.05
        await how(s, "progress.read", "never")
        host.store.press(.page("goals"), on: nil)
        tap(s, "log")
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(host.store.path, [], "nothing comes up behind the owner's back")
    }

    /// A route in the model that comes before `present`: the page answers no read until it has asked for the native screen.
    func test10APlaceInTheFirstModelIsReadOnceItIsNative() async throws {
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        try await answers(s, "page-goals")
        try push(s, rev: 1, route: ProgressStoreTests.route(["goals"], n: 1))
        try await idle(s)
        let before = await heard(s, ["progress.read"])
        XCTAssertEqual(before, [])
        try say(s, "present", ["screen": "progress"])
        let host = try progress(s)
        try await expect("the place") { host.store.opened("goals")?.page != nil }
        XCTAssertEqual(host.store.path, ["goals"])
        try say(s, "dismiss", ["screen": "progress"])
        try push(s, rev: 2)
        try await idle(s)
        let after = await heard(s, ["progress.read"])
        XCTAssertEqual(after.count, 1, "the page's own again: it is asked nothing")
    }
}
#endif
