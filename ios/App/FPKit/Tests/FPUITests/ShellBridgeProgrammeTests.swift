#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The native programme through ShellBridge (build 69), on TabBridgeCase's window and stand-in page. It is no tab and no
/// layer: a page on the stack of a native tab, never presented and never dismissed. Which orders its store carries out is
/// ProgrammeStoreTests' to hold; here is what the shell makes of the piece: how it is offered, whose crash mark stands,
/// what the page hears and in which order, and that it falls alone.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeProgrammeTests: TabBridgeCase {
    nonisolated private static let names = ["coachHome", "coach", "log", "workout", "progress", "settings", "programme", "tabs"]

    private func bridge(policy: @escaping () -> Policy = { .defaults }) -> ShellBridge {
        let b = makeBridge(binary: ShellContract.binaryScreens, shell: "69")
        b.environment.policy = policy
        return b
    }

    private func model(boot: String = "b1", rev: Int, logs: Int, route: [String]? = nil) throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FPCoreTests/Fixtures/settings/native-programme.json")
        var o = try XCTUnwrap(JSONText.parse(utf8: Data(contentsOf: url)).object)
        (o["rev"], o["boot"], o["logs"]) = (.number(Double(rev)), .string(boot), .number(Double(logs)))
        o["route"] = route.map { ProgressStoreTests.route($0, n: rev) }
        return JSONValue.object(o).jsonText
    }

    /// A scene whose Settings is native and in front, a page of the programme over the list, the page's record empty.
    private func open(policy: @escaping () -> Policy = { .defaults }) async throws -> Scene {
        let s = try await scene(first: "settings", hello: Self.names, bridge: bridge(policy: policy))
        try say(s, "model", ["screen": "settings", "rev": 1, "json": try model(rev: 1, logs: 7)])
        try say(s, "present", ["screen": "settings"])
        XCTAssertEqual(marks, ["settings"])
        s.root.rest = 0
        let store = try host(s).store
        store.press("programme.routines", value: nil)
        try await expect("it stands there") { store.programme.front == "pg:plan" }
        try await idle(s)
        return s
    }

    private func host(_ s: Scene) throws -> SettingsHost { try XCTUnwrap(s.bridge.binding?.settings) }

    /// The screens whose marks are on the disk now.
    private var marks: [String] {
        ScreenMarkers(folder: base).found(defaultShell: "69").compactMap { if case .screen(let s)? = $0.marker?.piece { return s } else { return nil } }.sorted()
    }

    private func row(_ s: Scene) throws -> [String: Any] {
        try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["programme"] as? [String: Any])
    }

    func test01ItIsOfferedAndNeverPresented() async throws {
        let s = try await scene(first: "settings", hello: nil, bridge: bridge())
        XCTAssertEqual(s.installed.screens, ShellContract.binaryScreens)
        let h = try await hello(s, Self.names)
        XCTAssertEqual(h["screens"] as? [String], ShellContract.binaryScreens)
        XCTAssertEqual(refusal(s, "present", ["screen": "programme"]), "not-presentable: programme is never presented")
        XCTAssertEqual(try row(s)["live"] as? Bool, true)
        XCTAssertNil(s.bridge.binding?.tabs["programme"], "no host: the tab it stands on has it")
    }

    /// One mark at a time: the programme's while a page of it is on the glass, its tab's before and after.
    func test02ItsMarkStandsWhileItIsOnTheGlass() async throws {
        let s = try await open()
        XCTAssertEqual(marks, ["programme"])
        try say(s, "sheets", ["open": true])
        XCTAssertEqual(marks, [], "in a visit the page is what is on screen")
        try say(s, "sheets", ["open": false])
        XCTAssertEqual(marks, ["programme"])
        tap(s, "coach")
        XCTAssertEqual(marks, [])
        tap(s, "settings")
        XCTAssertEqual(marks, ["programme"], "it stands there still")
        tap(s, "settings")
        try await expect("back on the list") { self.marks == ["settings"] }
        XCTAssertEqual(try host(s).store.path, [])
    }

    /// The sheet over it has gone: what lies under the finger that pressed its Save takes no touch for a moment, the bar too.
    func test07WhatItsSheetCoveredRests() async throws {
        let s = try await open(), store = try host(s).store
        func at(_ y: CGFloat) -> UIView? { s.root.view.hitTest(CGPoint(x: 195, y: y), with: nil) }
        try await expect("nothing rests") { at(400).map { !($0 is RestView) } == true }
        s.root.rest = 0.6
        store.programme.closed()
        XCTAssertTrue(at(400) is RestView)
        XCTAssertTrue(at(s.root.view.bounds.maxY - 50) is RestView, "the bar")
        try await expect("then every touch counts") { at(400).map { !($0 is RestView) } == true }
    }

    /// Progress and the Log have a host of their own, and it does the same.
    func test08ItRestsOnProgressToo() async throws {
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        try say(s, "model", ["screen": "progress", "rev": 1, "json": ProgressStoreTests.json(rev: 1, boot: "b1").jsonText])
        try say(s, "present", ["screen": "progress"])
        try await idle(s)
        func rests() -> Bool { s.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil) is RestView }
        try await expect("nothing rests") { !rests() }
        s.root.rest = 0.6
        try XCTUnwrap(s.bridge.binding?.tabs["progress"] as? ProgressHost).store.programme.closed()
        XCTAssertTrue(rests())
        try await expect("then every touch counts") { !rests() }
    }

    /// The page hears of the tab before it is asked anything for it: asked first, it would say that another tab is in front.
    func test03ThePageHearsOfTheTabFirst() async throws {
        let s = try await open()
        tap(s, "coach")
        try await idle(s)
        await forget(s)
        tap(s, "settings")
        try await idle(s)
        let h = await heard(s, ["tabs.select", "programme.at", "programme.read"]).map { $0.split(separator: " ").first.map(String.init) ?? "" }
        XCTAssertEqual(h, ["tabs.select", "programme.at", "programme.read"])
    }

    /// The policy file, in the middle: the screen goes from the stack, and the tab stays native.
    func test04ItFallsAlone() async throws {
        var off = false
        let s = try await open { Policy(screens: off ? ["programme": .off] : [:]) }
        await forget(s)
        off = true
        s.bridge.policyChanged(screens: ["programme"])
        XCTAssertEqual(try host(s).store.path, [])
        XCTAssertEqual(s.root.mode(of: "settings"), .native)
        XCTAssertNil(s.root.fellBack)
        try await expect("the list's own mark") { self.marks == ["settings"] }
        assertSees(s, list: true, bar: true, "the list")
        try await idle(s)
        let h = await heard(s, ["screens.off"])
        XCTAssertEqual(h, ["screens.off programme withdrawn"])
        XCTAssertEqual(try row(s)["on"] as? Bool, false)
    }

    /// A death while it was on the glass turns the programme off for the pair and nothing else; Try again gives it back.
    func test05AMarkerLeftBehindTurnsItOffAloneAndResetClearsIt() async throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try Data((CrashMarker(piece: .screen("programme"), pageBuild: "P1", shellBuild: "69").line + "\n").utf8)
            .write(to: base.appendingPathComponent("presenting.programme.marker"))
        let s = try await scene(first: "settings", hello: Self.names, bridge: bridge())
        XCTAssertEqual(s.installed.screens, ShellContract.binaryScreens.filter { $0 != "programme" }, "only it")
        XCTAssertEqual(try row(s)["off"] as? String, "crash")
        try say(s, "reset", ["screen": "programme"])
        XCTAssertEqual(try row(s)["on"] as? Bool, true)
    }

    /// Another document knows nothing of what stands on the glass: it is told, and asked anew, once its model is there.
    func test06TheNextDocumentIsTold() async throws {
        let s = try await open(), h = try host(s)
        s.webView.reload()
        try await expect("the next document") { h.told.contains("gone keep") }
        XCTAssertEqual(h.store.path, ["pg:plan"])
        try await pageUp(s)
        _ = await js(s, "window.__json['settings.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [try model(boot: "b2", rev: 1, logs: 7)]), as: UTF8.self))[0]; 0")
        _ = try await hello(s, Self.names, boot: "b2")
        try await expect("the new document's model") { h.store.model?.boot == "b2" }
        try await idle(s)
        let heard = await heard(s, ["programme.at", "programme.read"]).map { $0.split(separator: " ").first.map(String.init) ?? "" }
        XCTAssertEqual(heard, ["programme.at", "programme.read"])
    }
}
#endif
