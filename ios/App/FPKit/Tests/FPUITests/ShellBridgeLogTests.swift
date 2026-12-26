#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The native Log tab through ShellBridge (build 67), beside native Progress and Settings, on TabBridgeCase's window and
/// stand-in page. What a native tab does in the shell is ShellBridgeSettingsTests' to hold and what a tab drawn from blocks
/// does ShellBridgeProgressTests'; here is that the Log is one, that it stands and falls on its own, and what is its alone:
/// a launch begins on it, before the page has said anything.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeLogTests: TabBridgeCase {
    nonisolated private static let names = ["coachHome", "coach", "log", "progress", "settings", "tabs"]

    private func bridge(policy: @escaping () -> Policy = { .defaults }) -> ShellBridge {
        let b = makeBridge(binary: ShellContract.binaryScreens, shell: "67")
        b.environment.policy = policy
        return b
    }

    private func log(_ s: Scene) throws -> LogHost { try XCTUnwrap(s.bridge.binding?.log) }

    private func push(_ s: Scene, boot: String = "b1", rev: Int, json: String? = nil) throws {
        try say(s, "model", ["screen": "log", "rev": rev, "json": json ?? LogStoreTests.json(rev: rev, boot: boot).jsonText])
    }

    /// A scene whose Log is native, `tab` selected, the page's record empty.
    private func native(_ tab: String = "log", policy: @escaping () -> Policy = { .defaults }) async throws -> Scene {
        let s = try await scene(first: tab, hello: Self.names, bridge: bridge(policy: policy))
        try push(s, rev: 1)
        try say(s, "present", ["screen": "log"])
        XCTAssertEqual(s.root.mode(of: "log"), .native)
        try await idle(s)
        await forget(s)
        return s
    }

    private func marker(_ kind: String = "presenting") -> String? {
        (try? String(contentsOf: base.appendingPathComponent("\(kind).log.marker"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The room's bare ground: the page is in front and draws nothing of its own, clear over the slot's ground, the bar up.
    private func assertBare(_ s: Scene, _ what: String, line: UInt = #line) {
        assertSees(s, list: false, bar: true, what, line: line)
        XCTAssertTrue(s.clear, "\(what): the web view clear", line: line)
        XCTAssertEqual(s.root.native["log"]?.slot.view.backgroundColor, TabBarLook.background(s.root.look), "\(what): over the room's ground", line: line)
    }

    /// Time for the page to run the answer it was given and for what waits for that.
    private func turns() async throws { try await Task.sleep(nanoseconds: 300_000_000) }

    // MARK: The piece

    func test01ThisBinaryOffersTheLogAndAPageThatDoesNotNameItKeepsItsOwn() async throws {
        let s = try await scene(hello: nil, bridge: bridge())
        XCTAssertEqual(s.installed, ShellInstall(screens: ["coach", "coachHome", "log", "progress", "settings", "tabs"], tabsRoot: true))
        let h = try await hello(s, Self.all + ["progress"])
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "progress", "settings", "tabs"])
        try await expect("the page's own ground") { s.ownGround }
        try push(s, rev: 1)
        XCTAssertEqual(refusal(s, "present", ["screen": "log"]), "off: log is not on for this document")
        assertSees(s, list: false, bar: true, "the page's own Log")
        let row = try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["log"] as? [String: Any])
        XCTAssertEqual(row["on"] as? Bool, true)
        XCTAssertEqual(row["live"] as? Bool, false, "this document does not have it")
    }

    // MARK: The first frame

    /// From the first frame the room's bare ground, never the page's Log, until the native one is there with its first model.
    func test02ALaunchShowsTheRoomsGroundUntilTheNativeLog() async throws {
        let s = try await scene(hello: nil, bridge: bridge())
        assertBare(s, "before the page has said anything")
        try await hello(s, Self.names)
        try await idle(s)
        try await turns()
        assertBare(s, "it named the Log")
        try push(s, rev: 1)
        assertBare(s, "its model")
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: true, bar: true, "native")
        XCTAssertEqual(marker(), CrashMarker(piece: .screen("log"), pageBuild: "P1", shellBuild: "67").line)
        XCTAssertEqual(try log(s).store.model?.title, try LogModel(json: LogStoreTests.json()).title)
        XCTAssertEqual(s.root.mode(of: "progress"), .web, "the other tabs' own")
        // and once it was there the page is the page again at every way out
        tap(s, "coach")
        tap(s, "settings")
        try await expect("the page's ground under another tab") { s.ownGround }
        tap(s, "log")
        try say(s, "dismiss", ["screen": "log"])
        assertSees(s, list: false, bar: true, "taken back")
        XCTAssertNil(marker())
        try await expect("the page's own ground") { s.ownGround }
    }

    /// The web Log at once when the page takes it back or cannot give it: a dismiss before any model, and a present refused.
    func test03ThePageKeepsItsOwnLogAtOnce() async throws {
        for way in ["dismiss", "refused"] {
            let s = try await scene(hello: Self.names, bridge: bridge())
            assertBare(s, way)
            if way == "dismiss" { try say(s, "dismiss", ["screen": "log"]) } else {
                XCTAssertEqual(refusal(s, "present", ["screen": "log"]), "no-model: no log model to open on")
            }
            try await expect("\(way): the page's own ground") { s.ownGround }
            assertSees(s, list: false, bar: true, way)
        }
    }

    /// Another tab while the page still starts: that one is the page's as ever, and back on the Log the ground is bare again.
    func test04AnotherTabMeanwhileIsThePages() async throws {
        let s = try await scene(hello: nil, bridge: bridge())
        tap(s, "progress")
        try await hello(s, Self.names)
        try await expect("the page's Progress") { s.ownGround }
        tap(s, "log")
        try await idle(s)
        try await turns()
        assertBare(s, "back on the Log")
        tap(s, "progress")
        try await expect("the page's Progress again") { s.ownGround }
        tap(s, "log")
        try push(s, rev: 1)
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: true, bar: true, "native")
    }

    /// A launch on another tab, and one whose Log is off: the page's ground from the first frame, as in build 66.
    func test05WithoutANativeLogToComeTheGroundIsThePagesFromTheFirstFrame() async throws {
        let other = try await scene(first: "progress", hello: nil, bridge: makeBridge(binary: ["coach", "coachHome", "log", "settings", "tabs"], shell: "67"))
        XCTAssertTrue(other.ownGround, "a first tab that is the page's")
        let off = try await scene(hello: nil, bridge: bridge { Policy(screens: ["log": .off]) })
        XCTAssertEqual(off.installed.screens, ["coach", "coachHome", "progress", "settings", "tabs"])
        XCTAssertTrue(off.ownGround, "the policy file")
        let old = try await scene(hello: nil, bridge: makeBridge(binary: ["coach", "coachHome", "progress", "settings", "tabs"], shell: "66"))
        XCTAssertTrue(old.ownGround, "a binary without it")
    }

    // MARK: It stands and falls alone

    func test06ItsTripLeavesTheOthersNative() async throws { try await turnsOff("models") }
    func test06ItsPolicyLeavesTheOthersNative() async throws { try await turnsOff("policy") }

    private func turnsOff(_ how: String) async throws {
        var off = false
        let s = try await native { Policy(screens: off ? ["log": .off] : [:]) }
        try say(s, "model", ["screen": "progress", "rev": 1, "json": ProgressStoreTests.json(rev: 1, boot: "b1") { _ in }.jsonText])
        try say(s, "model", ["screen": "settings", "rev": 1, "json": #"{"v":1,"rev":1,"boot":"b1","room":"heavyweight","title":"Settings","sections":[]}"#])
        for id in ["progress", "settings"] { try say(s, "present", ["screen": id]) }
        if how == "models" {
            for rev in 2...4 { try push(s, rev: rev, json: "{\"v\":9}") }
        } else {
            off = true
            s.bridge.policyChanged(screens: ["log"])
        }
        XCTAssertEqual(s.root.mode(of: "log"), .web, how)
        for id in ["progress", "settings"] { XCTAssertEqual(s.root.mode(of: id), .native, how) }
        XCTAssertNil(s.root.fellBack, how)
        assertSees(s, list: false, bar: true, how)
        try await idle(s)
        let h = await heard(s, ["screens.off"])
        XCTAssertEqual(h, ["screens.off log \(how == "models" ? "failures" : "withdrawn")"])
        try await expect("the page's own ground") { s.ownGround }
    }

    /// Withdrawn between its hello and its present: the page is told and draws its own, and nothing waits for it any more.
    func test07WithdrawnBeforeItCameItIsThePages() async throws {
        var off = false
        let s = try await scene(hello: Self.names, bridge: bridge { Policy(screens: off ? ["log": .off] : [:]) })
        assertBare(s, "named")
        off = true
        s.bridge.policyChanged(screens: ["log"])
        try await expect("the page's own ground") { s.ownGround }
        let h = await heard(s, ["screens.off"])
        XCTAssertEqual(h, ["screens.off log withdrawn"])
        tap(s, "progress")
        tap(s, "log")
        try await turns()
        XCTAssertTrue(s.ownGround, "and stays the page's when the owner comes back to it")
    }

    /// A death while it covered the page, or while its model was read, turns the Log off for the pair and nothing else.
    func test08AMarkerLeftBehindTurnsItOffAloneAndResetClearsIt() async throws {
        for piece in [CrashMarker.Piece.screen("log"), .model("log")] {
            base = base.appendingPathComponent("again", isDirectory: true)
            try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            try Data((CrashMarker(piece: piece, pageBuild: "P1", shellBuild: "67").line + (piece == .model("log") ? "\n1" : "\n")).utf8)
                .write(to: base.appendingPathComponent(piece == .model("log") ? "model.log.marker" : "presenting.log.marker"))
            let s = try await scene(hello: Self.names, bridge: bridge())
            XCTAssertEqual(s.installed.screens, ["coach", "coachHome", "progress", "settings", "tabs"], "only it: \(piece)")
            XCTAssertTrue(s.ownGround, "\(piece)")
            func row() throws -> [String: Any] {
                try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["log"] as? [String: Any])
            }
            XCTAssertEqual(try row()["off"] as? String, "crash")
            try say(s, "reset", ["screen": "log"])
            XCTAssertEqual(try row()["on"] as? Bool, true)
        }
    }

    // MARK: What it asks and what it is told

    /// Its pages are read with its own intent, and no record of the link holds the owner's words.
    func test09APageIsReadInTheLogsOwnWords() async throws {
        let s = try await native()
        let host = try log(s)
        _ = await js(s, """
            (function () {
              var call = window.FPScreens.call;
              window.FPScreens.call = function (name, args) {
                var plain = call.call(window.FPScreens, name, args);
                return name === 'log.read' && plain && typeof plain.then === 'function' ? plain.then(function (r) {
                  return r && r.ok ? {ok: true, page: {key: 'move:Chest + Back', title: 'Move it', blocks: []}} : r; }) : plain;
              };
            })(); 0
            """)
        host.store.press(.page("move:Chest + Back"), on: nil)
        try await expect("the page read") { host.store.opened("move:Chest + Back")?.page?.title == "Move it" }
        XCTAssertEqual(host.store.path, ["move:Chest + Back"])
        let h = await heard(s)
        XCTAssertEqual(h, ["log.read"], "and nothing of Progress' own")
        XCTAssertEqual(try XCTUnwrap(s.bridge.binding?.pageLink.records.last { $0.name == "log.read" }).key, "move")
        tap(s, "log")
        XCTAssertEqual(host.store.path, [], "a second tap on the tab goes back")
        XCTAssertEqual(try XCTUnwrap(s.bridge.binding?.progress).told, [], "Progress heard nothing")
    }

    /// The page's sheets over it are visits, as on the two other tabs.
    func test10AVisitAndBack() async throws {
        let s = try await native()
        let host = try log(s)
        host.told = []
        try say(s, "sheets", ["open": true])
        assertSees(s, list: false, bar: false, "the page's sheet")
        XCTAssertTrue(s.clear)
        XCTAssertNil(marker())
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "back")
        XCTAssertNotNil(marker())
        XCTAssertEqual(host.told, ["visit on", "visit off"])
    }

    func test11AReloadKeepsItAndTheNextDocumentTakesItOver() async throws {
        let s = try await native()
        let host = try log(s)
        s.webView.reload()
        try await expect("the next document") { host.told.contains("gone keep") }
        assertSees(s, list: true, bar: true, "between two documents")
        try await pageUp(s)
        let json = LogStoreTests.json(rev: 1, boot: "b2").jsonText
        _ = await js(s, "window.__json['log.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; 0")
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["up"] as? [String], ["log"])
        try await expect("the new document's model") { host.store.model?.boot == "b2" && host.told.last == "linked" }
        assertSees(s, list: true, bar: true, "taken over")
    }

    /// The page's process gone before the native Log had come: the ground stays bare through the next document too.
    func test12ADocumentReplacedBeforeItCame() async throws {
        let s = try await scene(hello: Self.names, bridge: bridge())
        try await reload(s)
        assertBare(s, "the next document")
        try await hello(s, Self.names, boot: "b2")
        try push(s, boot: "b2", rev: 1)
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: true, bar: true, "native")
    }
}
#endif
