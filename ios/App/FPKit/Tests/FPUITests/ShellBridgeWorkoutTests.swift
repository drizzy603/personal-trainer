#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The native workout through ShellBridge (build 68), over the native Log, on TabBridgeCase's window and stand-in page. Where
/// it stands is RootTabControllerTests' to hold (section 17), which presses count FPCore's (WorkoutDeskTests), what becomes of
/// an answer WorkoutStoreTests'; here is that the three hang together: the page's present and dismissal, what the page hears
/// and in which order, a new document, and that the piece falls alone or with the Log, never taking it along.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeWorkoutTests: TabBridgeCase {
    nonisolated private static let names = ["coachHome", "coach", "log", "workout", "progress", "settings", "tabs"]

    private func bridge(policy: @escaping () -> Policy = { .defaults }) -> ShellBridge {
        let b = makeBridge(binary: ["coach", "coachHome", "log", "progress", "settings", "tabs", "workout"], shell: "68")
        b.environment.policy = policy
        return b
    }

    private func host(_ s: Scene) throws -> WorkoutHost { try XCTUnwrap(s.bridge.binding?.workout) }

    private func push(_ s: Scene, _ name: String = "first", boot: String = "b1", rev: Int, changing changes: [String: Any?] = [:]) throws {
        try say(s, "model", ["screen": "workout", "rev": rev, "json": WorkoutStoreTests.json(name, rev: rev, boot: boot, changing: changes)])
    }

    /// A scene whose Log is native, nothing resting, the page's record empty.
    private func log(policy: @escaping () -> Policy = { .defaults }) async throws -> Scene {
        let s = try await scene(hello: Self.names, bridge: bridge(policy: policy))
        s.root.slide = 0
        s.root.rest = 0
        try say(s, "model", ["screen": "log", "rev": 1, "json": LogStoreTests.json(rev: 1, boot: "b1").jsonText])
        try say(s, "present", ["screen": "log"])
        try await idle(s)
        await forget(s)
        return s
    }

    /// And a workout over it, full as the page asked, its first press free.
    private func full(_ name: String = "first", policy: @escaping () -> Policy = { .defaults }) async throws -> Scene {
        let s = try await log(policy: policy)
        let h = try host(s)
        (h.feel, h.say, h.awake) = ({ _ in }, { _ in }, { _ in })
        try push(s, name, rev: 2)
        try say(s, "present", ["screen": "workout"])
        XCTAssertEqual(s.root.workout, .full)
        try await free(s)
        await forget(s)
        return s
    }

    /// Until a press counts again, and nothing is on its way to the page.
    private func free(_ s: Scene, line: UInt = #line) async throws {
        let h = try host(s)
        try await expect("a press counts again", line: line) { !h.store.desk.rests(Date()) && !h.store.desk.buttonRests(Date()) }
        try await idle(s, line: line)
    }

    private func marker(_ screen: String = "workout") -> String? {
        (try? String(contentsOf: base.appendingPathComponent("presenting.\(screen).marker"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// What the page heard of the shell's moves, with their sizes.
    private func told(_ s: Scene) async -> [String] {
        guard let text = await js(s, "JSON.stringify(window.__got || [])") as? String,
              let list = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [[String: Any]] else { return ["the page did not answer"] }
        return list.map { call in
            let name = call["name"] as? String ?? "", a = call["args"] as? [String: Any] ?? [:]
            switch name {
            case "shell.covered": return "covered \(a["on"] as? Bool == true)"
            case "tabs.select": return "tab \(a["tab"] as? String ?? "?")"
            case "tabs.bar": return "bar \(Int((a["h"] as? NSNumber)?.doubleValue ?? -1))"
            case "workout.at": return "at \(a["size"] as? String ?? "?")"
            case "workout.set", "workout.act", "workout.open": return "\(name.dropFirst(8)) \(a["id"] as? String ?? "?")"
            case "screens.off": return "off \(a["screen"] as? String ?? "?") \(a["why"] as? String ?? "?")"
            default: return name
            }
        }
    }

    private func pill(_ s: Scene) -> CGFloat { s.bridge.binding!.screens.barHeight() }

    // MARK: The piece

    func test01ThisBinaryOffersItAndAPageWithoutTheLogDoesNotGetIt() async throws {
        let s = try await scene(hello: nil, bridge: bridge())
        XCTAssertEqual(s.installed, ShellInstall(screens: ["coach", "coachHome", "log", "progress", "settings", "tabs", "workout"], tabsRoot: true))
        let h = try await hello(s, Self.all + ["workout"])
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "settings", "tabs"], "it stands over the native Log alone")
        try push(s, rev: 1)
        XCTAssertEqual(refusal(s, "present", ["screen": "workout"]), "off: workout is not on for this document")
        XCTAssertEqual(s.root.workout, .web)
        XCTAssertNil(try host(s).store.size)
    }

    /// Before its first model there is nothing to stand there, and over a Log that is not native yet nothing for it to stand on.
    func test02APresentNeedsAModelAndTheNativeLog() async throws {
        let s = try await scene(hello: Self.names, bridge: bridge())
        XCTAssertEqual(refusal(s, "present", ["screen": "workout"]), "no-model: no workout model to open on")
        try push(s, rev: 1)
        XCTAssertNotNil(refusal(s, "present", ["screen": "workout"]), "full, over a Log that is not native")
        XCTAssertEqual(s.root.workout, .web)
        XCTAssertNil(marker())
    }

    // MARK: Its two sizes

    func test03ItComesUpFullAndTheOwnerMakesItSmall() async throws {
        let s = try await log()
        let h = try host(s)
        try push(s, rev: 2)
        XCTAssertNil(h.store.size, "a model alone shows nothing")
        XCTAssertNotNil(marker("log"))
        try say(s, "present", ["screen": "workout"])
        assertSees(s, list: true, bar: false, "full")
        XCTAssertEqual(h.store.size, .full)
        XCTAssertEqual(marker(), CrashMarker(piece: .screen("workout"), pageBuild: "P1", shellBuild: "68").line)
        XCTAssertNil(marker("log"), "a crash now is the workout's")
        XCTAssertTrue(s.root.view.hitTest(CGPoint(x: 195, y: 400), with: nil)?.isDescendant(of: try XCTUnwrap(s.root.workoutLayer).view) == true, "the workout, not the list under it")
        try await idle(s)
        var t = await told(s)
        XCTAssertEqual(t, ["bar 0", "at full"], "the page was covered already")
        try await free(s)
        await forget(s)
        h.store.smaller()
        assertSees(s, list: true, bar: true, "small")
        XCTAssertEqual(h.store.size, .small)
        XCTAssertNotNil(s.root.bottomAccessory)
        XCTAssertNil(marker())
        XCTAssertNotNil(marker("log"))
        try await idle(s)
        t = await told(s)
        XCTAssertEqual(t, ["bar \(Int(s.root.barMetrics().h))", "at small"])
        XCTAssertEqual(s.root.barMetrics().h, 83 + 56, accuracy: 1)
        try await free(s)
        await forget(s)
        h.store.larger()
        assertSees(s, list: true, bar: false, "full again")
        XCTAssertNil(s.root.bottomAccessory)
        try await idle(s)
        t = await told(s)
        XCTAssertEqual(t, ["bar 0", "at full"])
    }

    /// From another tab the small bar leads to the workout over the Log, and its arrow back to that tab.
    func test04FromAnotherTabAndBackToIt() async throws {
        let s = try await full()
        let h = try host(s)
        h.store.smaller()
        tap(s, "progress")
        assertSees(s, list: false, bar: true, "the page's Progress, the small bar over the tab bar")
        XCTAssertNotNil(s.root.bottomAccessory)
        try await free(s)
        await forget(s)
        h.store.larger()
        XCTAssertEqual(s.root.selected, "log")
        assertSees(s, list: true, bar: false, "full")
        try await idle(s)
        var t = await told(s)
        XCTAssertEqual(t, ["covered true", "tab log", "bar 0", "at full"])
        try await free(s)
        await forget(s)
        h.store.smaller()
        XCTAssertEqual(s.root.selected, "progress")
        assertSees(s, list: false, bar: true, "back where the owner was")
        try await idle(s)
        t = await told(s)
        XCTAssertEqual(t, ["covered false", "tab progress", "bar 139", "at small"])
    }

    /// The page's own way to another tab makes it small, and the page hears so last.
    func test05ThePagesOwnMoveMakesItSmall() async throws {
        let s = try await full()
        try say(s, "selectTab", ["tab": "progress"])
        XCTAssertEqual(s.root.workout, .small)
        XCTAssertEqual(try host(s).store.size, .small)
        assertSees(s, list: false, bar: true, "the page's Progress")
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t.last, "at small")
        XCTAssertFalse(t.contains("tab progress"), "it moved there itself")
    }

    /// The page asks for the size with a model: Resume, a link.
    func test06ThePagesWishForFull() async throws {
        let s = try await full()
        let h = try host(s)
        h.store.smaller()
        try await free(s)
        await forget(s)
        try push(s, rev: 3, changing: ["show": ["size": "full", "n": 1]])
        XCTAssertEqual(s.root.workout, .small, "a wish that was followed already")
        try push(s, rev: 4, changing: ["show": ["size": "full", "n": 2]])
        XCTAssertEqual(s.root.workout, .full)
        XCTAssertEqual(h.store.size, .full)
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t, ["bar 0", "at full"])
    }

    // MARK: Its end

    /// The summary stands in the same layer; Done is the page's to answer, which then takes the workout back.
    func test07TheSummaryAndTheWayOut() async throws {
        let s = try await full()
        let h = try host(s)
        try push(s, "end", rev: 3)
        assertSees(s, list: true, bar: false, "the summary")
        try await expect("its bottom button on the glass") { h.over > 0 }
        XCTAssertEqual(s.root.barTaken, 0)
        XCTAssertEqual(pill(s), h.over, "a toast stands over its Done")
        try await free(s)
        await forget(s)
        h.store.smaller()
        XCTAssertEqual(s.root.workout, .full, "it has no small size: its arrow is Done")
        try await expect("told") { await self.told(s) == ["act done"] }
        try say(s, "dismiss", ["screen": "workout"])
        assertSees(s, list: true, bar: true, "the Log")
        XCTAssertNil(h.store.size)
        XCTAssertNil(marker())
        XCTAssertNotNil(marker("log"))
        XCTAssertNil(s.root.bottomAccessory)
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t, ["act done", "bar 83"], "nothing about a size: it stands nowhere")
        h.store.press(.button)
        try await idle(s)
        let late = await told(s)
        XCTAssertEqual(late, t, "a press that comes late does nothing")
    }

    /// Left for another tab the summary goes on being the page's: told so, the page takes it away itself.
    func test08ASummaryIsNeverSmall() async throws {
        let s = try await full()
        try push(s, "end", rev: 3)
        try say(s, "selectTab", ["tab": "progress"])
        XCTAssertNil(s.root.bottomAccessory, "no small bar for it")
        XCTAssertEqual(s.root.barMetrics().h, 83, accuracy: 1)
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t.last, "at small", "the page closes it at that")
        try say(s, "dismiss", ["screen": "workout"])
        XCTAssertEqual(s.root.workout, .web)
        assertSees(s, list: false, bar: true, "the page's Progress")
    }

    /// The one after a summary is none: its small bar is there as it is presented, before another model comes. And one that
    /// is filed as it is presented has none.
    func test08TheNextOneIsNoSummary() async throws {
        let s = try await full()
        try push(s, "end", rev: 3)
        try say(s, "dismiss", ["screen": "workout"])
        try push(s, rev: 4)
        try say(s, "present", ["screen": "workout"])
        XCTAssertEqual(s.root.workout, .small)
        XCTAssertNotNil(s.root.bottomAccessory)
        try say(s, "dismiss", ["screen": "workout"])
        try push(s, "end", rev: 5)
        try say(s, "present", ["screen": "workout"])
        XCTAssertEqual(s.root.workout, .small)
        XCTAssertNil(s.root.bottomAccessory)
    }

    // MARK: Its presses

    func test09APressReachesThePageAndNoRecordNamesTheExercise() async throws {
        let s = try await full()
        let h = try host(s)
        let at = try XCTUnwrap(h.store.model?.at)
        h.store.press(.button)
        try await expect("asked") { await self.told(s) == ["set log"] }
        let text = await js(s, "JSON.stringify(window.__got[0].args)") as? String
        let args = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(XCTUnwrap(text).utf8)) as? [String: Any])
        XCTAssertEqual(args["lift"] as? String, at.lift)
        XCTAssertEqual(args["set"] as? Int, at.set)
        XCTAssertNil(args["load"], "a number nobody touched is the page's own")
        XCTAssertNotNil(args["nonce"] as? String)
        let record = try XCTUnwrap(s.bridge.binding?.pageLink.records.last { $0.name == "workout.set" })
        XCTAssertFalse((record.key ?? "").contains(at.lift), "\(record.key ?? "-")")
        XCTAssertFalse(String(describing: h.describe()).contains(at.lift))
    }

    /// A page that broke over a press: the shell says that it did not go through, over the bottom button.
    func test10WhatDoesNotGoThroughIsSaid() async throws {
        let s = try await full()
        let h = try host(s)
        await how(s, "workout.act", "throw")
        let menu = try XCTUnwrap(h.store.model?.menu.first { if case .act = $0.tap { return true } else { return false } }, "a row of the workout's menu")
        h.store.press(.tap(menu.tap))
        try await expect("said") { s.bridge.binding?.screens.overlay.toast?.text == WorkoutStore.notThrough }
    }

    /// The second of two quick taps on a row of a "…" menu lands on what lay under it: another menu came up so, over the
    /// question whether to discard the workout.
    func test27WhatLayUnderAMenuRests() async throws {
        let s = try await full()
        let h = try host(s), row = try XCTUnwrap(h.store.model?.menu.first).tap
        s.root.rest = 0.6
        func rests() -> Bool { s.root.view.hitTest(CGPoint(x: 195, y: 300), with: nil) is RestView }
        h.store.press(.tap(row))
        XCTAssertFalse(rests(), "a button of the screen's own")
        try await free(s)
        h.store.press(.menu(row))
        XCTAssertTrue(rests())
        try await expect("then the screen's") { !rests() }
    }

    // MARK: A sheet of the page's

    func test11AVisitAndBack() async throws {
        let s = try await full()
        let h = try host(s)
        try say(s, "sheets", ["open": true])
        assertSees(s, list: false, bar: false, "the page's sheet over the workout")
        XCTAssertTrue(s.clear)
        XCTAssertTrue(h.store.visiting)
        XCTAssertNil(marker())
        XCTAssertEqual(pill(s), 0, "the page's own ground")
        try say(s, "sheets", ["open": false])
        assertSees(s, list: true, bar: false, "back in the workout")
        XCTAssertFalse(h.store.visiting)
        XCTAssertNotNil(marker())
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t, ["covered false", "covered true"], "nothing about a size")
    }

    // MARK: The sheet of a set that is put right

    /// A set that is done is up on its sheet over the full workout, which is the iPhone's own and no visit.
    private func fixing() async throws -> (Scene, WorkoutHost, SheetsStandIn) {
        let s = try await full("next-lift")
        let h = try host(s), stand = SheetsStandIn()
        h.store.sheetRest = 0
        try XCTUnwrap(h.full).sheets.sheets = stand
        h.store.press(.open(lift: "Bench Press", set: 1))
        try await expect("its sheet") { stand.up is WorkoutSheet }
        return (s, h, stand)
    }

    func test20ASetIsPutRightOnASheetOverTheWorkout() async throws {
        let (s, h, stand) = try await fixing()
        let sheet = try XCTUnwrap(stand.up as? WorkoutSheet)
        XCTAssertNotNil(sheet.sheetPresentationController)
        XCTAssertEqual(sheet.overrideUserInterfaceStyle, .light, "the room's, whatever the phone's")
        assertSees(s, list: true, bar: false, "under it the workout as it was")
        XCTAssertFalse(h.store.visiting)
        XCTAssertNotNil(marker())
        try await free(s)
        h.store.step(.load, 1, .fix)
        h.store.press(.save)
        try await expect("saved") { h.store.desk.fix == nil }
        try await expect("the sheet gone") { stand.up == nil }
        let text = await js(s, "JSON.stringify(window.__got.filter(function (c) { return c.name === 'workout.set'; }).map(function (c) { return c.args; }))") as? String
        let sent = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(XCTUnwrap(text).utf8)) as? [[String: Any]])
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual([sent[0]["id"], sent[0]["lift"], sent[0]["load"]].map { $0 as? String }, ["fix", "Bench Press", "200"])
        XCTAssertEqual([sent[0]["set"], sent[0]["seen"]].map { $0 as? Int }, [1, 4])
        XCTAssertNil(sent[0]["count"])
        XCTAssertFalse(String(describing: h.describe()).contains("Bench Press"))
        // once more: a sheet of its own
        try await free(s)
        h.store.press(.open(lift: "Bench Press", set: 0))
        try await expect("another") { stand.up is WorkoutSheet && stand.up !== sheet }
    }

    /// A sheet of the page's, the small size, another tab, the page's own dismissal, the set gone from the model: whatever
    /// takes the workout from under it takes the sheet along, and nothing is saved.
    func test21AVisitTakesItsSheet() async throws { try await takesItsSheet("visit") }
    func test21TheSmallSizeTakesItsSheet() async throws { try await takesItsSheet("small") }
    func test21AnotherTabTakesItsSheet() async throws { try await takesItsSheet("tab") }
    func test21TheDismissalTakesItsSheet() async throws { try await takesItsSheet("dismiss") }
    func test21AModelWithoutTheSetTakesItsSheet() async throws { try await takesItsSheet("model") }
    func test21TheLogTakesItsSheet() async throws { try await takesItsSheet("log") }

    private func takesItsSheet(_ way: String) async throws {
        var off = false
        let s = try await full("next-lift") { Policy(screens: off ? ["log": .off] : [:]) }
        let h = try host(s), stand = SheetsStandIn()
        h.store.sheetRest = 0
        try XCTUnwrap(h.full).sheets.sheets = stand
        h.store.press(.open(lift: "Bench Press", set: 1))
        try await expect("its sheet") { stand.up is WorkoutSheet }
        h.store.step(.load, 1, .fix)
        switch way {
        case "visit": try say(s, "sheets", ["open": true])
        case "small": h.store.hooks.size(.small, true)
        case "tab": try say(s, "selectTab", ["tab": "progress"])
        case "dismiss": try say(s, "dismiss", ["screen": "workout"])
        case "model": try push(s, "first", rev: 3)
        default:
            off = true
            s.bridge.policyChanged(screens: ["log"])
        }
        XCTAssertNil(h.store.desk.fix)
        try await expect("the sheet gone") { stand.up == nil }
        XCTAssertEqual(stand.moves, ["up", "down"])
        try await idle(s)
        let t = await told(s)
        XCTAssertFalse(t.contains { $0.hasPrefix("set") }, "\(t)")
        if way == "visit" {
            try say(s, "sheets", ["open": false])
            XCTAssertNil(stand.up, "it does not come back")
        }
    }

    /// Dragged away it is forgotten, and the next one starts from the set as it is. One that is closed on its way up goes once
    /// it stands, and another that is wanted meanwhile waits for it.
    func test22DraggedAwayOrClosedOnItsWayUp() async throws {
        let (s, h, stand) = try await fixing()
        let sheet = try XCTUnwrap(stand.up as? WorkoutSheet)
        try await expect("it stands") { sheet.up }
        try await free(s)
        h.store.step(.load, 1, .fix)
        stand.dragged(sheet)
        sheet.presentationControllerDidDismiss(try XCTUnwrap(sheet.presentationController))
        XCTAssertNil(h.store.desk.fix)
        XCTAssertEqual(stand.moves, ["up"], "UIKit had taken it away by itself")
        try await free(s)
        stand.held = []
        h.store.press(.open(lift: "Bench Press", set: 1))
        XCTAssertEqual(h.store.desk.text(.load, .fix), "195")
        try await expect("on its way up") { stand.moves == ["up", "up"] }
        try await free(s)
        h.store.press(.close)
        XCTAssertNil(h.store.desk.fix)
        XCTAssertEqual(stand.moves, ["up", "up"], "UIKit takes no dismissal yet")
        try await free(s)
        h.store.press(.open(lift: "Bench Press", set: 2))
        XCTAssertEqual(stand.moves, ["up", "up"], "nor another sheet")
        stand.release()
        XCTAssertEqual(stand.moves, ["up", "up", "down"])
        stand.release()
        XCTAssertEqual(stand.moves, ["up", "up", "down", "up"], "now the one that waited")
        stand.release()
        XCTAssertEqual(h.store.desk.fix?.set, 2)
        XCTAssertTrue(stand.up is WorkoutSheet)
    }

    /// All the exercises, and from there a set: two kinds, and the one comes once the other has gone.
    func test22AnotherKindOfSheetWaits() async throws {
        let s = try await full("next-lift"), h = try host(s), stand = SheetsStandIn()
        h.store.sheetRest = 0
        try XCTUnwrap(h.full).sheets.sheets = stand
        try await free(s)
        h.store.press(.list)
        try await expect("the list") { (stand.up as? WorkoutSheet)?.up == true }
        let list = try XCTUnwrap(stand.up)
        try await free(s)
        h.store.press(.open(lift: "Bench Press", set: 1))
        XCTAssertEqual(h.store.desk.sheet, .fix)
        try await expect("the set's") { stand.up is WorkoutSheet && stand.up !== list }
        XCTAssertEqual(stand.moves, ["up", "down", "up"])
        // another set of it is drawn by the sheet that is up
        try await free(s)
        h.store.press(.open(lift: "Bench Press", set: 2))
        XCTAssertEqual(h.store.desk.fix?.set, 2)
        XCTAssertEqual(stand.moves, ["up", "down", "up"])
        // an exercise that is done is looked at, and the list goes
        try await free(s)
        h.store.press(.list)
        try await expect("the list again") { stand.moves.count == 5 }
        try await free(s)
        h.store.press(.pick("Bench Press"))
        try await expect("nothing over it") { stand.up == nil }
        XCTAssertEqual(h.store.desk.lift?.key, "Bench Press")
        XCTAssertTrue(h.store.desk.leadsBack)
        XCTAssertEqual(stand.moves, ["up", "down", "up", "down", "up", "down"])
    }

    /// Over something else of the iPhone's, its share sheet say, none of its sheets comes, then or later.
    func test22NoSheetOverSomethingElse() async throws {
        let s = try await full("next-lift"), h = try host(s), c = try XCTUnwrap(h.full), stand = SheetsStandIn()
        c.sheets.sheets = stand
        c.present(UIViewController(), animated: false)
        XCTAssertNotNil(c.presentedViewController)
        h.store.press(.list)
        XCTAssertNil(h.store.desk.sheet)
        XCTAssertEqual(stand.moves, [])
    }

    // MARK: The iPhone's clock

    /// It is light while the water of a rest stands under it, in the paper room too, and dark again once it does not.
    func test24TheClockOnTheWater() async throws {
        let s = try await full(), h = try host(s)
        func rest(_ left: Double, rev: Int) throws {
            var r = try XCTUnwrap(WorkoutFixtures.object("answered")["rest"] as? [String: Any])
            r["ends"] = (Date().timeIntervalSince1970 + left) * 1000
            try push(s, "answered", rev: rev, changing: ["rest": r])
        }
        XCTAssertEqual(s.root.preferredStatusBarStyle, .darkContent)
        try rest(150, rev: 3)
        try await expect("on water") { s.root.preferredStatusBarStyle == .lightContent }
        try await free(s)
        h.store.smaller()
        XCTAssertEqual(s.root.preferredStatusBarStyle, .darkContent, "the list is there")
        try await free(s)
        h.store.larger()
        XCTAssertEqual(s.root.preferredStatusBarStyle, .lightContent)
        try rest(80, rev: 4)
        try await expect("the water has fallen") { s.root.preferredStatusBarStyle == .darkContent }
    }

    // MARK: The probe's hands

    /// What the simulator runs press with does what a finger could, and nothing else, and names no exercise.
    func test23TheProbesHands() async throws {
        let s = try await log()
        let h = try host(s), stand = SheetsStandIn()
        (h.feel, h.say, h.awake) = ({ _ in }, { _ in }, { _ in })
        h.store.sheetRest = 0
        var answers: [String] = []
        func run(_ verb: String, _ step: [String: Any] = [:]) -> String {
            let a = WorkoutProbe.run(s.root, h, verb, step, confirmOpen: false)
            answers.append(String(describing: a))
            return a["error"] as? String ?? "counted \(a["counted"].map { "\($0)" } ?? "-")"
        }
        func yet(_ step: [String: Any]) -> String? { WorkoutProbe.notYet(s.root, h, step, confirmOpen: false) }
        XCTAssertEqual(run("press", ["what": "button"]), "no native workout")
        XCTAssertNil(yet(["size": "web"]))
        XCTAssertEqual(yet(["size": "full"]), "no native workout")
        try push(s, "next-lift", rev: 2)
        try say(s, "present", ["screen": "workout"])
        try XCTUnwrap(h.full).sheets.sheets = stand
        XCTAssertEqual(yet(["size": "small"]), "the workout is full")
        XCTAssertEqual(yet(["size": "full"]), "it rests")
        XCTAssertEqual(run("press", ["what": "button"]), "counted false", "it has just come up")
        XCTAssertEqual(WorkoutProbe.run(s.root, h, "press", ["what": "button"], confirmOpen: false)["what"] as? String, "button", "the tools count one kind of press")
        try await expect("nothing under way") { yet(["size": "full"]) == nil }
        await forget(s)
        // the sheet: only what lies on it, and only once it stands
        XCTAssertEqual(run("press", ["what": "save"]), "no sheet is up")
        XCTAssertEqual(run("step", ["field": "load", "way": 1, "fix": true]), "no sheet is up")
        XCTAssertEqual(run("press", ["what": "open", "lift": 9, "set": 0]), "no such exercise")
        stand.held = []
        XCTAssertEqual(run("press", ["what": "open", "lift": 0, "set": 1]), "counted true")
        XCTAssertEqual(run("press", ["what": "save"]), "its sheet is moving")
        XCTAssertEqual(yet(["size": "full", "sheet": "fix"]), "its sheet is moving")
        stand.release()
        XCTAssertEqual(run("press", ["what": "button"]), "a sheet is over it")
        XCTAssertEqual(yet(["size": "full"]), "a sheet is over it")
        try await expect("it stands and has rested") { yet(["size": "full", "sheet": "fix"]) == nil }
        XCTAssertEqual(run("step", ["field": "load", "way": 1, "fix": true]), "counted true")
        XCTAssertEqual(run("type", ["field": "count", "value": "5", "fix": true]), "counted -")
        XCTAssertEqual([h.store.desk.text(.load, .fix), h.store.desk.text(.count, .fix)], ["200", "5"])
        XCTAssertEqual((WorkoutProbe.report(s.root, h)["sheet"] as? String), "up")
        XCTAssertEqual(run("press", ["what": "pick", "lift": 1]), "a sheet is over it")
        XCTAssertEqual(run("step", ["field": "load", "way": 1]), "a sheet is over it")
        XCTAssertEqual(run("press", ["what": "close"]), "counted true")
        stand.release()
        try await expect("gone") { yet(["size": "full"]) == nil }
        // the list, and the next set's numbers, which can be changed there too
        XCTAssertEqual(yet(["size": "full", "sheet": "list"]), "no sheet is up")
        XCTAssertEqual(run("press", ["what": "list"]), "counted true")
        stand.release()
        XCTAssertEqual(yet(["size": "full", "sheet": "next"]), "another sheet is up")
        try await expect("the list has rested") { yet(["size": "full", "sheet": "list"]) == nil }
        XCTAssertEqual(run("press", ["what": "pick"]), "no exercise named")
        /// The exercise and set that come next, the exercise that is on the glass, by number, and whether that is another one.
        func stands() -> [String] {
            let o = WorkoutProbe.report(s.root, h)["store"] as? [String: Any] ?? [:]
            return ["\(o["at"] ?? "-")", "\(o["shown"] ?? "-")", "\(o["looked"] ?? "-")"]
        }
        XCTAssertEqual(stands(), ["[1, 0]", "1", "false"])
        XCTAssertEqual(run("press", ["what": "pick", "lift": 0]), "counted true")
        XCTAssertEqual(stands(), ["[1, 0]", "0", "true"])
        stand.release()
        try await expect("it is gone") { yet(["size": "full"]) == nil }
        XCTAssertEqual(run("press", ["what": "button"]), "counted true", "it leads back")
        XCTAssertEqual(stands(), ["[1, 0]", "1", "false"])
        try await expect("back") { yet(["size": "full"]) == nil }
        XCTAssertEqual(run("press", ["what": "numbers"]), "counted true")
        stand.release()
        try await expect("the numbers have rested") { yet(["size": "full", "sheet": "next"]) == nil }
        XCTAssertEqual(run("step", ["field": "load", "way": 1]), "counted true")
        XCTAssertEqual(run("away"), "counted -")
        try await expect("dragged away") { yet(["size": "full"]) == nil }
        // the numbers of the next set, the one button, the two sizes
        XCTAssertEqual(run("step", ["field": "load", "way": -1]), "counted true")
        let none = run("press", ["what": "tap", "id": "nothing"])
        XCTAssertTrue(none.hasPrefix("nothing to press there but ") && ["menu.add", "menu.discard", "lift.cues", "lift.skip"].allSatisfy(none.contains), none)
        XCTAssertEqual(WorkoutProbe.taps(try WorkoutStoreTests.model("end", rev: 1), lift: nil).map(\.id), ["end.done", "end.share"])
        XCTAssertEqual(run("type", ["field": "load", "value": "140", "keep": true]), "no such field on the glass", "the steppers of a rest are none")
        XCTAssertEqual(run("press", ["what": "larger"]), "it is full")
        XCTAssertEqual(run("press", ["what": "smaller"]), "counted true")
        try await expect("small") { yet(["size": "small"]) == nil }
        XCTAssertEqual(run("step", ["field": "load", "way": 1]), "the small bar has no fields")
        XCTAssertEqual(run("press", ["what": "look", "lift": 1]), "the small bar has no such press")
        XCTAssertEqual(run("press", ["what": "larger"]), "counted true")
        try await expect("full") { yet(["size": "full"]) == nil }
        // another tab, a sheet of the page's
        tap(s, "progress")
        XCTAssertEqual(yet(["size": "full"]), "the workout is small")
        try say(s, "sheets", ["open": true])
        XCTAssertEqual(run("press", ["what": "button"]), "the bar is hidden")
        try say(s, "sheets", ["open": false])
        let report = WorkoutProbe.report(s.root, h)
        XCTAssertEqual(report["place"] as? String, "small")
        for text in answers + [String(describing: report)] { XCTAssertFalse(text.contains("Bench") || text.contains("195"), text) }
    }

    /// `keep`: the field itself takes the iPhone's keys, and what is typed takes the place of the figure that stood there, as
    /// under a finger. It stays once the field is left.
    func test25ATapIntoAFigure() async throws {
        let s = try await full(), h = try host(s)
        try await free(s)
        for (id, value, field) in [("load", "187.5", WorkoutDesk.Field.load), ("count", "6", .count)] {
            let a = WorkoutProbe.run(s.root, h, "type", ["field": id, "value": value, "keep": true], confirmOpen: false)
            XCTAssertNil(a["error"], id)
            let own = try XCTUnwrap(WorkoutProbe.field(id, in: h.full?.view), id)
            XCTAssertTrue(own.isFirstResponder, id)
            try await expect("typed into \(id)") { own.text == value }
            // this process is no app, and UIKit has nowhere to send a field's word that it changed
            CoachHomeViewTests.send(.editingChanged, from: own)
            XCTAssertEqual(h.store.desk.text(field), value)
        }
        XCTAssertTrue(WorkoutProbe.field("count", in: h.full?.view)?.resignFirstResponder() == true)
        try await free(s)
        XCTAssertEqual([h.store.desk.text(.load), h.store.desk.text(.count)], ["187.5", "6"])
    }

    // MARK: Another document

    /// The page's process gone in the middle of a workout: the last model stands, no press counts, and the next document's
    /// takes over where the glass is, with nothing presented anew.
    func test12AnotherDocumentTakesTheFullOneOver() async throws { try await takenOver(.full) }
    func test12AnotherDocumentTakesTheSmallOneOver() async throws { try await takenOver(.small) }

    private func takenOver(_ size: WorkoutModel.Size) async throws {
        let s = try await full()
        let h = try host(s)
        if size == .small { h.store.smaller() }
        try await free(s)
        s.webView.reload()
        try await expect("the document gone") { h.store.events.contains("document gone") }
        XCTAssertEqual(h.store.size, size)
        XCTAssertNotNil(h.store.model)
        let asked = h.store.events.count
        h.store.press(.button)
        XCTAssertFalse(h.store.events.dropFirst(asked).contains { $0.hasPrefix("ask") }, "no press counts between two documents")
        assertSees(s, list: true, bar: size == .small, "between two documents")
        try await pageUp(s)
        let json = WorkoutStoreTests.json("first", rev: 1, boot: "b2", changing: ["show": nil])
        _ = await js(s, "window.__json['workout.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; 0")
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["up"] as? [String], ["log", "workout"])
        try await expect("the new document's model") { h.store.model?.boot == "b2" }
        try await expect("told where the glass is") { await self.told(s).contains("at \(size.rawValue)") }
        XCTAssertEqual(h.store.size, size)
        assertSees(s, list: true, bar: size == .small, "taken over")
        try await free(s)
        await forget(s)
        h.store.press(.button)
        try await expect("its presses count") { await self.told(s) == ["set log"] }
    }

    /// The next document has no workout: it says so, and the Log stands there.
    func test13ADocumentWithoutAWorkoutTakesItAway() async throws {
        let s = try await full()
        let h = try host(s)
        try await reload(s)
        try await hello(s, Self.names, boot: "b2")
        try say(s, "dismiss", ["screen": "workout"])
        assertSees(s, list: true, bar: true, "the Log")
        XCTAssertNil(h.store.size)
    }

    // MARK: It falls alone, or with the Log

    func test14ItsTripLeavesTheLogNative() async throws { try await turnsOff("models") }
    func test14ItsPolicyLeavesTheLogNative() async throws { try await turnsOff("policy") }

    private func turnsOff(_ how: String) async throws {
        var off = false
        let s = try await full { Policy(screens: off ? ["workout": .off] : [:]) }
        if how == "models" {
            for rev in 3...5 { try say(s, "model", ["screen": "workout", "rev": rev, "json": "{\"v\":9}"]) }
        } else {
            off = true
            s.bridge.policyChanged(screens: ["workout"])
        }
        XCTAssertEqual(s.root.workout, .web, how)
        XCTAssertEqual(s.root.mode(of: "log"), .native, how)
        XCTAssertNil(s.root.fellBack, how)
        XCTAssertNil(try host(s).store.size)
        XCTAssertNil(marker())
        assertSees(s, list: true, bar: true, how)
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t, ["bar 83", "off workout \(how == "models" ? "failures" : "withdrawn")"])
    }

    /// The Log's own switch takes the workout along: neither is seen for a moment, and the page hears of both.
    func test15TheLogTakesItAlong() async throws {
        var off = false
        let s = try await full { Policy(screens: off ? ["log": .off] : [:]) }
        off = true
        s.bridge.policyChanged(screens: ["log"])
        XCTAssertEqual(s.root.workout, .web)
        XCTAssertEqual(s.root.mode(of: "log"), .web)
        assertSees(s, list: false, bar: true, "the page's own Log")
        try await idle(s)
        let t = await told(s)
        XCTAssertEqual(t.filter { $0.hasPrefix("off") }, ["off log withdrawn", "off workout needs"])
        XCTAssertFalse(t.contains { $0.hasPrefix("at") }, "\(t)")
    }

    /// Out of the native tab bar: everything native goes, and no small bar is left behind.
    func test16WithoutTheTabBarThereIsNoFullOne() async throws { try await withoutTheBar(small: false) }
    func test16WithoutTheTabBarThereIsNoSmallOne() async throws { try await withoutTheBar(small: true) }

    private func withoutTheBar(small: Bool) async throws {
        let s = try await full()
        let h = try host(s)
        var held: [Bool] = []
        h.awake = { held.append($0) }
        if small { h.store.smaller() }
        try say(s, "dismiss", ["screen": "tabs"])
        XCTAssertNotNil(s.root.fellBack)
        XCTAssertNil(s.root.bottomAccessory)
        XCTAssertNil(h.store.size)
        XCTAssertEqual(held, [false], "and the iPhone may lock again")
        XCTAssertNil(marker())
        assertSees(s, list: false, bar: false, "the page alone")
    }

    /// A death while it covered the page, or while its model was read, turns the workout off for the pair and nothing else.
    func test17AMarkerLeftBehindTurnsItOffAloneAndResetClearsIt() async throws {
        for piece in [CrashMarker.Piece.screen("workout"), .model("workout")] {
            base = base.appendingPathComponent("again", isDirectory: true)
            try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            try Data((CrashMarker(piece: piece, pageBuild: "P1", shellBuild: "68").line + (piece == .model("workout") ? "\n1" : "\n")).utf8)
                .write(to: base.appendingPathComponent(piece == .model("workout") ? "model.workout.marker" : "presenting.workout.marker"))
            let s = try await scene(hello: Self.names, bridge: bridge())
            XCTAssertEqual(s.installed.screens, ["coach", "coachHome", "log", "progress", "settings", "tabs"], "only it: \(piece)")
            func row() throws -> [String: Any] {
                try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["workout"] as? [String: Any])
            }
            XCTAssertEqual(try row()["off"] as? String, "crash")
            try say(s, "reset", ["screen": "workout"])
            XCTAssertEqual(try row()["on"] as? Bool, true)
        }
    }

    /// What stands on the small bar draws under the workout's own mark, and outside the tab bar's section: a crash in there
    /// turns the workout off, and not the bar with every native tab.
    func test26TheSmallBarDrawsUnderItsOwnMark() async throws {
        let s = try await log(), h = try host(s)
        (h.feel, h.say, h.awake) = ({ _ in }, { _ in }, { _ in })
        func inside(_ section: String) -> Bool { (try? Data(contentsOf: base.appendingPathComponent(section + ".marker")))?.last == SectionMarker.inside }
        var drawn: [String] = [], places: [CGRect] = [], bar: WorkoutBarView?
        let place = { (v: UIView) in v.convert(v.bounds, to: nil) }
        h.draw = { [unowned self] small in
            bar = small
            places.append(place(small))
            drawn.append("\(marker() != nil ? "marked" : inside("model.workout") ? "in its model" : "unmarked")\(inside("section.tabs") ? ", in the tab bar's section" : "")\(small.window == nil ? ", not up" : "")")
            small.draw()
        }
        func small(_ n: Int) -> [String: Any?] { ["show": ["size": "small", "n": n] as [String: Any]] }
        try push(s, rev: 2, changing: small(1))
        try say(s, "present", ["screen": "workout"])
        XCTAssertEqual(s.root.workout, .small)
        XCTAssertNotNil(s.root.bottomAccessory)
        XCTAssertEqual(drawn, ["marked"])
        XCTAssertNil(marker(), "and it leaves none")
        XCTAssertFalse(inside("section.tabs"))
        try await free(s)
        XCTAssertEqual(places.first, bar.map(place), "drawn where it stays: a layout after the mark would draw it once more, under none")
        drawn = []
        try push(s, "skipped", rev: 3, changing: small(1))
        XCTAssertEqual(drawn, ["in its model"])
        // over the bar as it comes back, on the page's wish, on the owner's, and as the owner goes to another tab
        for (i, way) in ["page", "arrow", "tab"].enumerated() {
            try await free(s)
            h.store.larger()
            XCTAssertEqual(s.root.workout, .full)
            try await free(s)
            (drawn, places) = ([], [])
            switch way {
            case "page": try push(s, "watch", rev: 4, changing: small(2))
            case "arrow": h.store.smaller()
            default: tap(s, "coach")
            }
            XCTAssertEqual(s.root.workout, .small)
            XCTAssertNotNil(s.root.bottomAccessory)
            XCTAssertEqual(drawn.first, "marked", "\(i) \(way)")
            XCTAssertNil(marker())
            try await expect("the bar's section is over") { !inside("section.tabs") }
            try await free(s)
            XCTAssertEqual(places.first, bar.map(place), "\(i) \(way): with the tab bar back under it")
        }
        // with the app not in use a death in there is nobody's crash
        try await free(s)
        h.store.larger()
        s.inUse = false
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        drawn = []
        try push(s, "skipped", rev: 5, changing: small(3))
        XCTAssertEqual(s.root.workout, .small)
        XCTAssertEqual(drawn.first, "unmarked")
        XCTAssertFalse(drawn.contains { $0.hasPrefix("marked") }, "\(drawn)")
        s.inUse = true
    }

    // MARK: The app leaves and comes back

    func test18AwayItLeavesNoMarkerAndTheScreenMayGoDark() async throws {
        let s = try await full()
        let h = try host(s)
        var held: [Bool] = []
        h.awake = { held.append($0) }
        s.inUse = false
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertNil(marker(), "a death in the background is nobody's crash")
        XCTAssertEqual(held, [false])
        s.inUse = true
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertNotNil(marker())
        XCTAssertEqual(held, [false, true])
    }

    /// While the small bar is there the shell's toast stands over it, and over the Log's own button.
    func test19TheToastOverTheSmallBar() async throws {
        let s = try await full()
        try host(s).store.smaller()
        XCTAssertEqual(s.root.barTaken, 139, accuracy: 1)
        let list = try XCTUnwrap(s.bridge.binding?.log)
        XCTAssertEqual(pill(s), s.root.barTaken + list.over)
        tap(s, "progress")
        XCTAssertEqual(pill(s), s.root.barTaken)
    }

    /// One that is up moves with it: over the big button of the full one, however high that reaches, over the small bar, and
    /// over the tab bar.
    func test19AToastFollowsTheWorkout() async throws {
        let s = try await full(), h = try host(s)
        let o = try XCTUnwrap(s.bridge.binding).screens.overlay, pill = OverlayWindow(frame: .zero)
        pill.windowScene = s.window.windowScene
        s.window.frame = pill.windowScene?.screen.bounds ?? s.window.frame
        s.window.layoutIfNeeded()
        defer { pill.isHidden = true }
        o.makeWindow = { pill }
        try await expect("its button on the glass") { h.over > 0 }
        try say(s, "toast", ["text": "Cable Fly removed from today"])
        let screen = pill.windowScene?.screen.bounds ?? UIScreen.main.bounds
        func bottom() -> CGFloat { screen.maxY - pill.frame.maxY }
        XCTAssertEqual(o.toastStyle, .tab)
        // in the place kept for it between the answers and the button, 52 high
        XCTAssertEqual(bottom(), try XCTUnwrap(h.full).over + 4, accuracy: 0.6)
        XCTAssertLessThanOrEqual(pill.frame.height + 4, 52)
        let was = h.over
        h.full?.additionalSafeAreaInsets.bottom = 40
        try await expect("its button higher") { h.over > was + 20 }
        XCTAssertEqual(bottom(), h.over + 16, accuracy: 0.6, "with the button")
        h.full?.additionalSafeAreaInsets.bottom = 0
        try await expect("and back") { h.over == was }
        try await free(s)
        h.store.smaller()
        let list = try XCTUnwrap(s.bridge.binding?.log)
        XCTAssertEqual(bottom(), s.root.barTaken + list.over + 16, accuracy: 0.6, "small, over the Log's own button")
        tap(s, "progress")
        XCTAssertEqual(bottom(), s.root.barTaken + 16, accuracy: 0.6)
    }

    /// Over a sheet it goes above the sheet's top, whose Save it would cover (28 Dec, in the walk through the app), and back
    /// over the button once the sheet goes.
    func test19AToastGoesOverASheet() async throws {
        let (s, h, stand) = try await fixing()
        let sheet = try XCTUnwrap(stand.up as? WorkoutSheet)
        try await expect("its button on the glass") { h.over > 0 }
        let phone = SheetsStandIn.glass(sheet, top: 300)
        defer { phone.isHidden = true }
        XCTAssertEqual(pill(s), phone.bounds.height - 300, accuracy: 0.6)
        sheet.view.frame.origin.y = 120
        sheet.view.frame.size.height = phone.bounds.height - 120
        sheet.view.layoutIfNeeded()
        XCTAssertEqual(pill(s), phone.bounds.height - 120, accuracy: 0.6, "as the sheet grows")
        try await free(s)
        h.store.press(.close)
        XCTAssertEqual(pill(s), h.over, accuracy: 0.6)
    }
}
#endif
