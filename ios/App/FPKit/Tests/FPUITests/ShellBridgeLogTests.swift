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
        let other = try await scene(first: "progress", hello: nil, bridge: bridge())
        XCTAssertTrue(other.ownGround, "another first tab")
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
        try await expect("and nothing of Progress' own") { await self.heard(s) == ["log.read", "log.at"] }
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

    // MARK: Its places, and the button over the bar

    private func pill(_ s: Scene) -> CGFloat { s.bridge.binding!.screens.barHeight() }

    /// The page hears of a place and a day pressed, and the bar shows the title of what is on the glass.
    func test13APlaceAndADay() async throws {
        let s = try await native()
        let store = try log(s).store
        store.head(.day("2026-12-23"))
        store.head(.place("run"))
        try await expect("told") { await self.heard(s, ["log.at"]).count == 2 }
        let args = await js(s, "JSON.stringify(window.__got.filter(function (c) { return c.name === 'log.at'; }).map(function (c) { return c.args; }))") as? String
        let list = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(XCTUnwrap(args).utf8)) as? [[String: Any]])
        XCTAssertEqual(list.map { $0["place"] as? String }, ["workout", "run"])
        XCTAssertEqual(list.map { $0["day"] as? String }, ["2026-12-23", nil])
        let nav = try XCTUnwrap(s.root.native["log"]?.slot.content as? ProgressDeck).nav
        XCTAssertEqual((nav.viewControllers.first as? any TabScreen)?.titleLabel.text, "Run")
        XCTAssertTrue(nav.viewControllers.first is TabScreenController<LogMain>)
        XCTAssertEqual(try XCTUnwrap(s.bridge.binding?.pageLink.records.last { $0.name == "log.at" }).key ?? "", "", "no record names a place or a day")
    }

    /// The shell's toast stands above the button, wherever that is, and over the bar alone where there is none.
    func test14TheToastStandsAboveTheButton() async throws {
        let s = try await native()
        let store = try log(s).store
        try await expect("the button on the glass") { store.over > 0 }
        XCTAssertEqual(store.over, 70, accuracy: 1, "58 high, 12 over the bar")
        XCTAssertEqual(pill(s), s.root.barTaken + store.over)
        try say(s, "sheets", ["open": true])
        XCTAssertEqual(pill(s), 0, "over the page's sheet it is where it ever was")
        try say(s, "sheets", ["open": false])
        store.press(.page("weighins"), on: nil)
        store.apply(try LogModel(json: LogStoreTests.json(rev: 9) { $0["places"] = [["id": "run", "name": "Run", "pages": [["id": "run", "title": "Run", "blocks": []]]]] }))
        store.retap()
        try await expect("no button") { self.pill(s) == s.root.barTaken }
    }

    /// "Ask the Coach" opens the chat, not the hub: the tab first, then its chat, and nothing takes a touch meanwhile.
    func test15TheCoachsChat() async throws {
        let s = try await native()
        s.root.rest = 0.3
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/coachHome/hub-history.json")
        var home = try XCTUnwrap(JSONText.parse(utf8: Data(contentsOf: file)).object)
        (home["boot"], home["rev"]) = ("b1", 2)
        try say(s, "model", ["screen": "coachHome", "rev": 2, "json": JSONValue.object(home).jsonText])
        try say(s, "present", ["screen": "coachHome"])
        try log(s).store.press(.chat, on: nil)
        XCTAssertEqual(s.root.selected, "coach")
        XCTAssertTrue(s.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil) is RestView)
        try await expect("the tab, then the chat") { await self.heard(s, ["tabs.select", "coachHome.openChat"]) == ["tabs.select coach", "coachHome.openChat"] }
    }

    // MARK: An open workout, the page's

    /// The bar's hides and shows since the last look.
    private func bars(_ s: Scene, from n: Int) -> [Bool] { s.root.barCalls[n...].map(\.hidden) }

    /// Behind the native list the page has drawn the workout: the list goes, and the bar never moves. At its end the native Log
    /// is there at once, and COMPLETE comes over it as any sheet of the page's.
    func test16AWorkoutTakesTheTabAndGivesItBack() async throws {
        let s = try await native()
        let host = try log(s)
        host.store.head(.day("2026-12-23"))
        try await idle(s)
        await forget(s)
        host.told = []
        let n = s.root.barCalls.count
        try say(s, "dismiss", ["screen": "log"])
        assertSees(s, list: false, bar: true, "the workout")
        XCTAssertTrue(s.clear, "no ground of the web view's before the page has run the answer")
        XCTAssertNil(marker(), "no crash of the page's is the Log's")
        XCTAssertEqual(host.told, ["left"])
        try await expect("the page's own ground") { s.ownGround }
        XCTAssertFalse(s.webView.accessibilityElementsHidden)
        // a toast meanwhile stands over the bar alone
        XCTAssertEqual(pill(s), s.root.barTaken)
        // off to another tab and back: the workout there
        tap(s, "progress")
        tap(s, "log")
        assertSees(s, list: false, bar: true, "back in the workout")
        // its end
        try push(s, rev: 2)
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: true, bar: true, "the native Log")
        XCTAssertTrue(s.webView.accessibilityElementsHidden)
        XCTAssertNotNil(marker())
        XCTAssertEqual(bars(s, from: n).filter { $0 }, [], "the bar never went")
        XCTAssertEqual(host.store.title, "Push day", "today's page")
        // the page's last frame is still the workout: it comes to the front, and its sheet starts, once it has drawn
        await holdFrames(s)
        var bar: Any?
        s.bridge.pageMessage("sheets", options: ["open": true], webView: s.webView) { bar = (try? $0.get())?["bar"] }
        XCTAssertFalse(s.webView.isHidden, "a hidden page may draw nothing")
        let slot = s.root.native["log"]!.slot
        for frame in 1...3 {
            try await expect("frame \(frame) asked for") { await self.js(s, "window.__due.length") as? Int == 1 }
            XCTAssertNil(bar, "before frame \(frame)")
            XCTAssertEqual(slot.view.subviews.last, slot.content?.view, "the list in front, before frame \(frame)")
            _ = await js(s, "window.__due.shift()(); 0")
        }
        try await expect("answered") { bar != nil }
        assertSees(s, list: false, bar: false, "COMPLETE")
        XCTAssertTrue(s.clear, "over the native list")
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "closed")
        try say(s, "sheets", ["open": true])
        assertSees(s, list: false, bar: false, "its next sheet waits for nothing")
        try say(s, "sheets", ["open": false])
        try await idle(s)
        let h = await heard(s, ["shell.covered"])
        XCTAssertEqual(h, ["shell.covered false", "shell.covered true", "shell.covered false", "shell.covered true", "shell.covered false", "shell.covered true"])
    }

    /// From here on the page's frames and timers come only when the test says so (`__due`).
    private func holdFrames(_ s: Scene) async {
        _ = await js(s, "window.__due = []; window.requestAnimationFrame = function (f) { window.__due.push(f); return 1; }; window.setTimeout = function () { return 1; }; 0")
    }

    /// Out of its overview, a sheet of the page's: the native list never shows between the two, and the bar comes up once.
    func test17OutOfAVisit() async throws {
        let s = try await native()
        let host = try log(s)
        try say(s, "sheets", ["open": true])
        let n = s.root.barCalls.count
        await holdFrames(s)
        try say(s, "dismiss", ["screen": "log"])
        assertSees(s, list: false, bar: false, "the overview still over the workout")
        let slot = s.root.native["log"]!.slot
        XCTAssertTrue(slot.content!.view.isHidden, "nothing native behind it any more")
        let picture = try XCTUnwrap(s.root.leftBehind, "but its picture, until the page has drawn the workout")
        XCTAssertEqual(slot.view.subviews.first, picture)
        XCTAssertEqual(picture.frame, slot.view.bounds)
        try say(s, "sheets", ["open": false])
        assertSees(s, list: false, bar: true, "the workout")
        XCTAssertEqual(bars(s, from: n), [false], "up once")
        for frame in 1...3 {
            try await expect("frame \(frame) asked for") { await self.js(s, "window.__due.length") as? Int == 1 }
            XCTAssertTrue(s.clear, "before frame \(frame)")
            XCTAssertNotNil(picture.superview, "before frame \(frame)")
            _ = await js(s, "window.__due.shift()(); 0")
        }
        try await expect("the page's own ground") { s.ownGround }
        XCTAssertNil(picture.superview)
        XCTAssertNil(s.root.leftBehind)
        XCTAssertFalse(host.store.visiting)
        // ended by the page's own sheet: the present comes before that sheet has gone, and COMPLETE right after it has
        try say(s, "sheets", ["open": true])
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: false, bar: false, "a visit now")
        XCTAssertEqual(slot.view.subviews.last, s.webView, "with nothing over it")
        XCTAssertTrue(s.clear)
        XCTAssertTrue(host.store.visiting)
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "the native Log")
        XCTAssertFalse(host.store.visiting)
        await holdFrames(s)
        var bar: Any?
        s.bridge.pageMessage("sheets", options: ["open": true], webView: s.webView) { bar = (try? $0.get())?["bar"] }
        XCTAssertEqual(slot.view.subviews.last, slot.content?.view, "the page has still to draw")
        for frame in 1...3 {
            try await expect("frame \(frame) asked for") { await self.js(s, "window.__due.length") as? Int == 1 }
            XCTAssertNil(bar, "before frame \(frame)")
            _ = await js(s, "window.__due.shift()(); 0")
        }
        try await expect("answered") { bar != nil }
        assertSees(s, list: false, bar: false, "COMPLETE")
    }

    /// A workout that ends with nothing to say: its last button had the finger, and the list comes under it. The second of two
    /// quick taps presses neither a row nor the bar. At a start nothing of the page's was there to press, and nothing rests.
    func test20TheSecondTapOnTheWorkoutsLastButton() async throws {
        let s = try await scene(hello: Self.names, bridge: bridge())
        s.root.rest = 0.6
        func at(_ y: CGFloat) -> UIView? { s.root.view.hitTest(CGPoint(x: 195, y: y), with: nil) }
        try push(s, rev: 1)
        try say(s, "present", ["screen": "log"])
        XCTAssertFalse(at(400) is RestView, "a start")
        try say(s, "dismiss", ["screen": "log"])
        try await expect("the page's own ground") { s.ownGround }
        XCTAssertTrue(try XCTUnwrap(at(400)).isDescendant(of: s.webView), "the workout has every touch")
        try push(s, rev: 2)
        try say(s, "present", ["screen": "log"])
        XCTAssertTrue(at(400) is RestView)
        XCTAssertTrue(at(s.root.view.bounds.maxY - 50) is RestView, "the bar")
        try await expect("then the list's") { at(400).map { !($0 is RestView) } == true }
    }

    /// A document that takes the native Log over hears where the glass is, once, though nothing moved.
    func test21TheNextDocumentHearsWhereTheGlassIs() async throws {
        let s = try await native()
        try log(s).store.head(.day("2026-12-23"))
        try await expect("told") { await self.heard(s, ["log.at"]).count == 1 }
        try await reload(s)
        try await hello(s, Self.names, boot: "b2")
        try push(s, boot: "b2", rev: 1)
        try await expect("the new document too") { await self.heard(s, ["log.at"]).count == 1 }
        let at = await js(s, "JSON.stringify(window.__got.filter(function (c) { return c.name === 'log.at'; })[0].args)") as? String
        XCTAssertEqual(try JSONText.parse(XCTUnwrap(at)), ["place": "workout", "day": "2026-12-23"])
        try await idle(s)
        let n = await heard(s, ["log.at"]).count
        XCTAssertEqual(n, 1)
    }

    // MARK: Forms

    /// The form's sheet as the deck asked for it.
    private var stand = SheetsStandIn()

    private func deck(_ s: Scene) -> ProgressDeck? { s.root.native["log"]?.slot.content as? ProgressDeck }

    /// The page's side of the forms: the typed fixtures by their keys, a line for whatever is typed, and a save that finds
    /// the distance missing until it is there.
    private func forms(_ s: Scene) async throws {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FPCoreTests/Fixtures/log/typed")
        let all = try ["run": "run", "activity:Pickleball": "activity"].map { "\"\($0.key)\": " + (try String(contentsOf: dir.appendingPathComponent("form-\($0.value).json"), encoding: .utf8)) }
        _ = await js(s, """
            (function () {
              var forms = {\(all.joined(separator: ","))};
              var call = window.FPScreens.call;
              window.FPScreens.call = function (name, args) {
                call.call(window.FPScreens, name, args);
                if (name === 'log.read' && args.what === 'form') return forms[args.key] ? {ok: true, form: forms[args.key]} : {ok: false, error: 'stale'};
                if (name === 'log.read' && args.what === 'check') return {ok: true, live: 'A line of the page'};
                if (name === 'log.save') return args.fields.km ? {ok: true} : {ok: false, error: 'invalid', field: 'km', text: 'How far was it?'};
                return {ok: true};
              };
            })(); 0
            """)
    }

    /// A form up over the native Log, with a word typed into it.
    private func formed(_ key: String = "run", field: String = "notes") async throws -> (Scene, ProgressStore) {
        let s = try await native()
        try await forms(s)
        let store = try log(s).store
        store.restSeconds = 0
        stand = SheetsStandIn()
        try XCTUnwrap(deck(s)).sheets = stand
        store.press(.form(key), on: nil)
        try await expect("the form") { store.form?.key == key }
        try await expect("its sheet") { self.stand.up is LogFormSheet }
        store.formActions.type(.text("Canal path"), field)
        return (s, store)
    }

    private func args(_ s: Scene, _ name: String) async throws -> [JSONValue] {
        let text = await js(s, "JSON.stringify(window.__got.filter(function (c) { return c.name === '\(name)'; }).map(function (c) { return c.args; }))") as? String
        return try XCTUnwrap(JSONText.parse(XCTUnwrap(text)).array)
    }

    /// A form is a sheet of the iPhone's over the Log and its bar. The page hears that it is up, is asked for its line, and
    /// what it finds wrong at Save comes back to the field with its words. Saved, the sheet goes, and the list that comes
    /// under the finger takes no touch for a moment.
    func test22AFormIsASheetOverTheLogAndItsBar() async throws {
        let (s, store) = try await formed()
        s.root.rest = 0.6
        let sheet = try XCTUnwrap(stand.up as? LogFormSheet)
        XCTAssertNotNil(sheet.sheetPresentationController)
        XCTAssertEqual(sheet.overrideUserInterfaceStyle, .light, "the room's, whatever the phone's")
        assertSees(s, list: true, bar: true, "under it the Log as it was")
        XCTAssertFalse(store.visiting)
        try await expect("the page hears where the glass is") { (try? await self.args(s, "log.at").last) == ["place": "workout", "day": "2026-12-21", "form": "run"] }
        try await expect("its line") { store.form?.state.live == "A line of the page" }
        store.formActions.type(.text(""), "km")
        store.formActions.save()
        try await expect("what the page found") { store.form?.state.fault != nil }
        XCTAssertEqual(store.form?.state.fault, .init(field: "km", text: "How far was it?", n: 1))
        XCTAssertTrue(stand.up === sheet, "the sheet stays")
        store.formActions.type(.text("5,2"), "km")
        store.formActions.save()
        try await expect("saved") { store.form == nil }
        func at(_ y: CGFloat) -> UIView? { s.root.view.hitTest(CGPoint(x: 195, y: y), with: nil) }
        XCTAssertTrue(at(400) is RestView, "the list under the finger")
        XCTAssertTrue(at(s.root.view.bounds.maxY - 50) is RestView, "and the bar")
        try await expect("the sheet gone") { self.stand.up == nil }
        let saves = try await args(s, "log.save")
        XCTAssertEqual(saves.count, 2)
        XCTAssertEqual(saves[1]["fields"]?["km"], "5.2")
        XCTAssertEqual(saves[1]["fields"]?["notes"], "Canal path")
        XCTAssertEqual(saves[0]["nonce"], saves[1]["nonce"], "one log")
        XCTAssertNotNil(saves[0]["nonce"]?.string)
        XCTAssertNil(store.glass.drafts["run"])
        try await expect("the page hears that it went") { (try? await self.args(s, "log.at").last) == ["place": "workout", "day": "2026-12-21"] }
        try await expect("then the list's") { at(400).map { !($0 is RestView) } == true }
        // dragged away: the store hears it from the sheet itself
        store.press(.form("run"), on: nil)
        try await expect("up again") { self.stand.up is LogFormSheet }
        let next = try XCTUnwrap(stand.up as? LogFormSheet)
        store.formActions.type(.text("Wet"), "notes")
        stand.dragged(next)
        next.presentationControllerDidDismiss(try XCTUnwrap(next.sheetPresentationController))
        XCTAssertEqual(stand.moves, ["up", "down", "up"], "UIKit took it down itself: the deck asks for nothing more")
        XCTAssertNil(store.form)
        XCTAssertEqual(store.glass.drafts["run"]?["notes"].text, "Wet", "its words wait")
    }

    /// Whatever takes the Log's screen closes the sheet first and keeps what was typed: a sheet of the page's, a tab the page
    /// selects, a workout that opens, the bar's switch. Nothing of the iPhone's is left over the page.
    func test23WhatTakesTheLogsScreenClosesTheSheetFirst() async throws {
        let ways: [(String, (Scene) throws -> Void)] = [
            ("a sheet of the page's", { try self.say($0, "sheets", ["open": true]) }),
            ("a tab the page selects", { try self.say($0, "selectTab", ["tab": "progress"]) }),
            ("a workout", { try self.say($0, "dismiss", ["screen": "log"]) }),
        ]
        for (way, go) in ways { try await taken(way, go) }
        // and when the Log is the tab again the form is not there by itself, but its words are
        let (s, store) = try await formed()
        try say(s, "sheets", ["open": true])
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "the native Log")
        try await idle(s)
        XCTAssertNil(store.form, "a sheet of the page's own gives nothing back")
        store.press(.form("run"), on: nil)
        try await expect("the form") { store.form?.key == "run" }
        XCTAssertEqual(store.glass.drafts["run"]?["notes"].text, "Canal path")
    }

    /// And so does the page's way out of tabs mode (a case of its own: the shell remembers that way out for the scenes
    /// after it).
    func test23bLeavingTabsModeClosesTheSheetToo() async throws {
        try await taken("the page leaves tabs mode") { try self.say($0, "dismiss", ["screen": "tabs"]) }
    }

    private func taken(_ way: String, _ go: (Scene) throws -> Void) async throws {
        let (s, store) = try await formed()
        s.root.rest = 0.6
        try go(s)
        XCTAssertNil(store.form, way)
        XCTAssertEqual(store.glass.drafts["run"]?["notes"].text, "Canal path", way)
        XCTAssertFalse(s.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil) is RestView, "\(way): the page's own, with every touch")
        try await expect("\(way): the sheet gone") { self.stand.up == nil }
    }

    /// A link in a form: the sheet goes, the page's screen comes up as a visit, and when that has closed the form is there
    /// again with what was typed.
    func test24AFormComesBackAfterTheVisitItOpened() async throws {
        let (s, store) = try await formed("activity:Pickleball", field: "f:Partner")
        store.formActions.open(.open("fields:Pickleball", args: nil))
        XCTAssertNil(store.form, "the sheet first")
        try await expect("asked of the page") { await self.heard(s, ["log.open"]).count == 1 }
        try await expect("the sheet gone") { self.stand.up == nil }
        try say(s, "sheets", ["open": true])
        assertSees(s, list: false, bar: false, "the page's screen")
        XCTAssertNil(store.form)
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: true, "the native Log")
        try await expect("the form again") { store.form?.key == "activity:Pickleball" }
        try await expect("its sheet") { self.stand.up is LogFormSheet }
        XCTAssertEqual(store.glass.drafts["activity:Pickleball"]?["f:Partner"].text, "Canal path")
        let reads = try await args(s, "log.read").filter { $0["what"] == "form" }
        XCTAssertEqual(reads.count, 2, "read anew")
    }

    /// UIKit takes no dismissal of a sheet it still brings up: one that is closed on its way up goes once it stands. And a
    /// form that comes while the last sheet still slides away comes up after it, never under it.
    func test25ASheetClosedOnItsWayUpGoesOnceItStands() async throws {
        let s = try await native()
        try await forms(s)
        let store = try log(s).store
        store.restSeconds = 0
        stand = SheetsStandIn()
        stand.held = []
        try XCTUnwrap(deck(s)).sheets = stand
        store.press(.form("run"), on: nil)
        try await expect("on its way up") { self.stand.moves == ["up"] }
        let first = try XCTUnwrap(stand.up as? LogFormSheet)
        store.formActions.cancel()
        XCTAssertNil(store.form)
        try await idle(s)
        XCTAssertEqual(stand.moves, ["up"], "not asked of UIKit yet")
        stand.release()
        XCTAssertEqual(stand.moves, ["up", "down"], "it stands: now it goes")
        // the next form is read while the first one's sheet still slides away
        store.press(.form("activity:Pickleball"), on: nil)
        try await expect("the next form") { store.form?.key == "activity:Pickleball" }
        try await idle(s)
        XCTAssertEqual(stand.moves, ["up", "down"], "nothing comes up under a sheet that goes")
        XCTAssertTrue(stand.up === first)
        stand.release()
        XCTAssertEqual(stand.moves, ["up", "down", "up"], "after it")
        let second = try XCTUnwrap(stand.up as? LogFormSheet)
        XCTAssertFalse(second === first, "a sheet of its own")
        // and one that stands goes at once
        stand.release()
        store.formActions.cancel()
        XCTAssertEqual(stand.moves, ["up", "down", "up", "down"])
        stand.release()
        XCTAssertNil(stand.up)
    }

    /// The sheet comes up under the finger that pressed its button, and its Save stands where that button was: until it has
    /// stood for the store's own rest it takes no touch. The second of two taps on Body's button, 0.7 s after the first,
    /// filed a weigh-in nobody meant (27 Dec, on the simulator: the weight form is whole with nothing typed).
    func test26TheSheetTakesNoTouchUntilItHasStoodForAMoment() async throws {
        let s = try await native()
        try await forms(s)
        let store = try log(s).store
        store.restSeconds = 0.6
        stand = SheetsStandIn()
        stand.held = []
        try XCTUnwrap(deck(s)).sheets = stand
        store.press(.form("run"), on: nil)
        try await expect("on its way up") { self.stand.moves == ["up"] }
        let sheet = try XCTUnwrap(stand.up as? LogFormSheet)
        sheet.loadViewIfNeeded()
        sheet.view.frame = CGRect(x: 0, y: 0, width: 390, height: 600)
        sheet.view.layoutIfNeeded()
        func rests() -> Bool { [CGPoint(x: 195, y: 560), CGPoint(x: 340, y: 30), CGPoint(x: 195, y: 300)].allSatisfy { sheet.view.hitTest($0, with: nil) is RestView } }
        XCTAssertTrue(rests(), "on its way up: its button, the head's Save, a field")
        // what rests lies beside the form's own view, never in it: SwiftUI reports a view of ours in a hosting
        // controller's view as a fault ("may result in a broken view hierarchy")
        let drawn = sheet.children.first?.viewIfLoaded
        XCTAssertTrue(drawn != nil && drawn?.superview === sheet.view, "the form is drawn by a controller of its own inside the sheet")
        XCTAssertEqual(drawn?.subviews.contains { $0 is RestView }, false, "nothing of ours in the form's view")
        XCTAssertTrue(sheet.view.subviews.last is RestView, "over it")
        stand.release()
        XCTAssertTrue(sheet.up, "UIKit has brought it up")
        XCTAssertTrue(rests(), "it stands, and rests")
        let began = Date()
        try await expect("then every touch is the form's") { !rests() }
        XCTAssertGreaterThan(Date().timeIntervalSince(began), 0.4, "for as long as the store rests")
        XCTAssertFalse(sheet.view.subviews.contains { $0 is RestView }, "and nothing is left over the form")
        XCTAssertTrue(drawn?.superview === sheet.view, "which stays")
        // the next sheet rests anew; with no rest asked for (a test's own) there is none
        stand.release()
        store.formActions.cancel()
        stand.release()
        XCTAssertNil(stand.up)
        store.restSeconds = 0
        store.press(.form("run"), on: nil)
        try await expect("up again") { self.stand.up is LogFormSheet }
        let next = try XCTUnwrap(stand.up as? LogFormSheet)
        next.loadViewIfNeeded()
        next.view.frame = CGRect(x: 0, y: 0, width: 390, height: 600)
        next.view.layoutIfNeeded()
        XCTAssertFalse(next.view.subviews.contains { $0 is RestView }, "no rest: every touch at once")
    }

    /// Opened from a page or a card over the main screen, or while another tab is on: the bar is up in the workout, and
    /// neither is there any more when the Log comes back, on a tab that is somewhere else.
    func test18WhatLayOverTheMainScreenIsGone() async throws {
        let s = try await native()
        let host = try log(s)
        _ = await js(s, """
            (function () {
              var call = window.FPScreens.call;
              window.FPScreens.call = function (name, args) {
                call.call(window.FPScreens, name, args);
                return name === 'log.read' ? {ok: true, page: {key: args.key, title: 'A page', card: args.key.indexOf('day:') === 0, blocks: []}} : {ok: true};
              };
            })(); 0
            """)
        host.store.restSeconds = 0
        host.store.press(.page("workout:Pull"), on: nil)
        try await expect("a page") { host.store.path == ["workout:Pull"] }
        host.store.press(.page("day:2026-12-22"), on: "workout:Pull")
        try await expect("a card over it") { host.store.card?.page != nil }
        XCTAssertTrue(s.root.isTabBarHidden)
        try say(s, "dismiss", ["screen": "log"])
        assertSees(s, list: false, bar: true, "the workout")
        XCTAssertNil(host.store.card)
        XCTAssertEqual(host.store.path, [])
        tap(s, "settings")
        try push(s, rev: 2)
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: false, bar: true, "Settings, the page's")
        XCTAssertNil(marker())
        try await expect("its ground") { s.ownGround }
        tap(s, "log")
        assertSees(s, list: true, bar: true, "the native Log")
        try await expect("the stack too") { (s.root.native["log"]?.slot.content as? ProgressDeck)?.nav.viewControllers.count == 1 }
        // and from another tab: the page takes the Log back before it selects it
        tap(s, "settings")
        try say(s, "dismiss", ["screen": "log"])
        assertSees(s, list: false, bar: true, "still Settings")
        try say(s, "selectTab", ["tab": "log"])
        assertSees(s, list: false, bar: true, "the workout")
        XCTAssertFalse(s.root.covers)
    }

    /// The page replaced with a workout open: the bare ground, never a stale list, until the next document hands the Log over.
    func test19AReloadInTheMiddle() async throws {
        let s = try await native()
        try say(s, "dismiss", ["screen": "log"])
        try await expect("the page's own ground") { s.ownGround }
        try await reload(s)
        assertSees(s, list: false, bar: true, "the next document")
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["up"] as? [String] ?? [], [], "nothing to take over")
        try push(s, boot: "b2", rev: 1)
        try say(s, "present", ["screen": "log"])
        assertSees(s, list: true, bar: true, "the native Log")
        XCTAssertEqual(try log(s).store.model?.boot, "b2")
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

/// The form's sheet with no UIKit under it: what the deck asked for, in order, each move ended on the next turn of the
/// main thread, or when the test says (`held`).
@MainActor
private final class SheetsStandIn: FormSheets {
    private(set) var up: UIViewController?
    private(set) var moves: [String] = []
    /// Not nil: the moves' ends wait for `release()`.
    var held: [() -> Void]?

    func bring(_ sheet: UIViewController, over host: UIViewController, done: @escaping () -> Void) {
        up = sheet
        moves.append("up")
        end(done)
    }

    func send(_ sheet: UIViewController, done: @escaping () -> Void) {
        moves.append("down")
        end { [weak self] in
            if self?.up === sheet { self?.up = nil }
            done()
        }
    }

    func stands(_ sheet: UIViewController) -> Bool { up === sheet }

    /// A finger dragged it down: UIKit took it away by itself.
    func dragged(_ sheet: UIViewController) { if up === sheet { up = nil } }

    func release() {
        let ends = held ?? []
        if held != nil { held = [] }
        ends.forEach { $0() }
    }

    private func end(_ done: @escaping () -> Void) {
        if held != nil { held?.append(done) } else { DispatchQueue.main.async(execute: done) }
    }
}
#endif
