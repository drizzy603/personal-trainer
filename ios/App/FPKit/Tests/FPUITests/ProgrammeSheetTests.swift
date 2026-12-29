#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The one sheet over a page of the programme (build 69): the exercise that is open, the list to choose from, or a set of a filed
/// workout; when it comes, what stands on it while an answer is on its way, and what a finger that pulls it away leaves behind.
/// What a press asks is ProgrammeDeskTests'; what each of the three looks like is ProgrammeViewTests'.
@MainActor
final class ProgrammeSheetTests: XCTestCase {
    nonisolated override class func setUp() {
        super.setUp()
        ProgressViewTests.axOn()
    }

    nonisolated override class func tearDown() {
        ProgressViewTests.axOff()
        super.tearDown()
    }

    override func setUp() async throws {
        try await super.setUp()
        FPFonts.register()
        UIView.setAnimationsEnabled(false)
    }

    private var rigs: [GlassRig] = [], windows: [UIWindow] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        windows.forEach { $0.isHidden = true; $0.rootViewController = nil }
        windows = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    // MARK: A tab with a page of the programme on its stack

    /// Settings' newest model: the room and the text size, which are all the programme takes from its tab.
    private struct Look: NativeTabModel {
        var rev = 1, boot = "b1", leftOut = 0
        let tokens: Tokens, paper: Bool
        let dynTypeOn = true
        static func decode(json text: String) throws -> Look { throw CancellationError() }
    }

    /// The tab's own controller; `other`: something else of the iPhone's is up over it.
    private final class Host: UIViewController {
        var other: UIViewController?
        override var presentedViewController: UIViewController? { other }
    }

    @MainActor
    private final class Tab {
        let shelf = ProgrammeShelf(), stand = SheetsStandIn(), host = Host(), key: String
        var asked: [(intent: Intent, done: (PageLink.Outcome, IntentReply?) -> Void)] = [], floated = 0, now: TimeInterval = 100
        private var seen = 0

        init(_ key: String, lime: Bool) throws {
            self.key = key
            let t = try ProgressViewTests.theme(lime), look = Look(tokens: t.tokens, paper: t.paper)
            shelf.soon = { $0() }
            shelf.ask = { [unowned self] in asked.append(($0, $1)) }
            shelf.look = { look }
            shelf.floated = { [unowned self] in floated += 1 }
            shelf.model(boot: "b1", logs: 1)
            shelf.stand(over: host)
            shelf.sheets?.sheets = stand
        }

        var store: ProgrammeStore { shelf.stores[key]! }

        func up() {
            shelf.stands([key], glass: true)
            store.clock = { [unowned self] in now }
        }

        /// What was asked since the last look.
        var news: [String] {
            defer { seen = asked.count }
            return asked[seen...].map { a in
                switch a.intent {
                case .programmeRead(let what, let key, let fields, let text): return ["read", what, key, fields.map { $0.map { "\($0)=\($1)" }.sorted().joined(separator: " ") }, text].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
                case .programmeAct(let id, _, _, _): return "act " + id
                default: return a.intent.name
                }
            }
        }

        /// The page's answer to the last thing of that kind, with one of its own files, `say` in its sentence's place. A second
        /// passes: presses count again.
        func answer(_ what: String, _ file: String, say: String? = nil) throws {
            let name = what == "act" ? "programme.act" : "programme.read"
            let a = try XCTUnwrap(asked.last { $0.intent.name == name }, "\(name) was never asked")
            var json: JSONValue = what == "act" ? [:] : try ProgrammeViewTests.json(file)
            if let say, case .object(var o) = json { o["say"] = .string(say); json = .object(o) }
            let more: [String: JSONValue] = what == "act" ? [:] : [what: json]
            a.done(.answered(.done(IntentReply(json: .object(["ok": true].merging(more) { $1 })))), nil)
            now += 1
            turn()
        }

        /// A sheet that was brought stands, one that was sent has gone.
        func turn() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }

    private func tab(_ key: String = "pg:plan", lime: Bool = false) throws -> Tab {
        let t = try Tab(key, lime: lime), w = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        w.rootViewController = t.host
        w.isHidden = false
        windows.append(w)
        t.up()
        try t.answer(key.hasPrefix("pg:log") ? "log" : "plan", key.hasPrefix("pg:log") ? "log" : "plan")
        _ = t.news
        return t
    }

    private final class Told { var all: [CGFloat] = []; var tall: CGFloat { all.last ?? 0 } }

    /// What stands on the sheet, in a window as large as the sheet is.
    private func glass(_ t: Tab, height: CGFloat = 700, width: CGFloat = 402, whole: Bool = true) -> (GlassRig, Told) {
        let told = Told()
        let r = GlassRig(ProgrammeSheetHolder(store: t.store, look: t.shelf.look) { told.all.append($0) }.environment(\.workoutUnscrolled, whole), CGSize(width: width, height: height))
        r.host.safeAreaRegions = []
        r.settle()
        rigs.append(r)
        return (r, told)
    }

    private static let bench = "3/Push/Bench Press", press = "3/Push/Overhead Press"

    // MARK: What stands on it

    func testAnExercise() throws {
        let t = try tab()
        t.store.press(.lift(Self.bench))
        let (r, _) = glass(t)
        XCTAssertEqual(r.labels, [], "its numbers are on the way")
        try t.answer("lift", "lift")
        r.settle()
        XCTAssertEqual(r.labels.prefix(2), ["Cancel", "Bench Press"])
        XCTAssertEqual(r.element("Bench Press")?.traits.contains(.header), true)
        let more = try XCTUnwrap(r.views(UIButton.self).first { $0.accessibilityLabel == "Bench Press, more" })
        XCTAssertEqual(more.menu?.children.map(\.title), ["Swap for another exercise", "Move down", "Take it off Push"])
        XCTAssertEqual(r.labels.last, "Save")
        r.press("5 lb more")
        XCTAssertEqual(t.news, ["read lift 3/Push/Bench Press", "read lift 3/Push/Bench Press load=190"])
        try t.answer("lift", "lift-typed")
        r.settle()
        XCTAssertTrue(r.labels.contains { $0.hasPrefix("5 sets of 5 at 195 lb") })
        r.press("Save")
        XCTAssertEqual(t.news, ["act save:3/Push/Bench Press"])
        r.press("Cancel")
        XCTAssertNil(t.store.desk.lift)
        XCTAssertTrue(r.labels.contains("Bench Press"), "it is drawn as it was while the sheet slides away")
    }

    /// Another one in its place: what stood there stays until the next thing has its answer, and no numbers of the one before are
    /// seen under the new one's name.
    func testAnotherOneInItsPlace() throws {
        let t = try tab()
        t.store.press(.lift(Self.press))
        try t.answer("lift", "lift-flat")
        let (r, _) = glass(t)
        t.store.press(.tap(.page("swap:" + Self.press)))
        r.settle()
        XCTAssertTrue(r.labels.contains("Overhead Press"), "the list is on its way")
        try t.answer("choose", "choose")
        r.settle()
        XCTAssertTrue(r.labels.contains("Instead of Overhead Press"))
        XCTAssertFalse(r.labels.contains("Save"))
        r.press("Arnold Press, Shoulders (dumbbells), 35 lb last time")
        XCTAssertEqual(t.news.last, "read lift 3/Push/Overhead Press swap=Arnold Press")
        XCTAssertTrue(r.labels.contains("Instead of Overhead Press"), "its numbers are on the way")
        try t.answer("lift", "lift-swap")
        r.settle()
        XCTAssertEqual(r.labels.prefix(2), ["Cancel", "Arnold Press"])
        XCTAssertEqual(r.value("Weight, lb"), "35")
        XCTAssertNil(r.views(UIButton.self).first { $0.accessibilityLabel == "Arnold Press, more" }, "it is not there yet: nothing else can be done with it")
    }

    func testTheListGoesBackToTheExercise() throws {
        let t = try tab()
        t.store.press(.lift(Self.press))
        try t.answer("lift", "lift-flat")
        t.store.press(.tap(.page("swap:" + Self.press)))
        try t.answer("choose", "choose")
        let (r, _) = glass(t)
        r.press("Cancel")
        XCTAssertEqual(r.labels.prefix(2), ["Cancel", "Overhead Press"])
        XCTAssertNotNil(t.store.desk.lift)
    }

    func testASetOfAFiledWorkout() throws {
        let t = try tab("pg:log:1791280800000:2026-10-06")
        t.store.press(.set(lift: 0, set: 2))
        let (r, told) = glass(t)
        XCTAssertEqual(r.labels.prefix(3), ["Cancel", "Set 3", "Bench Press"])
        XCTAssertGreaterThan(told.tall, 300)
        XCTAssertLessThan(told.tall, 640, "as high as it needs")
        t.now += 1
        r.press("1 rep more")
        r.press("1")
        t.now += 1
        r.press("Save")
        XCTAssertEqual(t.news, ["act log.set:1791280800000:2026-10-06/0/2"])
        // one that was left out: the list stays until its first set has its numbers
        t.now += 1
        try t.answer("act", "")
        t.store.press(.tap(.page("log:1791280800000:2026-10-06")))
        try t.answer("choose", "choose-log")
        r.settle()
        let title = try XCTUnwrap(r.elements.first { $0.traits.contains(.header) }?.label)
        t.store.press(.pick("Overhead Press"))
        r.settle()
        XCTAssertEqual(r.elements.first { $0.traits.contains(.header) }?.label, title)
        try t.answer("log", "log-left-out")
        r.settle()
        XCTAssertEqual(r.labels.prefix(3), ["Cancel", "Set 1", "Overhead Press"])
    }

    /// A week gone by is read: there is nothing to cancel.
    func testAWeekGoneBy() throws {
        let t = try tab()
        t.store.press(.lift("2/Push/Bench Press"))
        try t.answer("lift", "lift-gone")
        let (r, _) = glass(t)
        XCTAssertNil(r.element("Cancel"))
        XCTAssertTrue(r.labels.contains("Change it from week 3 on"))
        r.press("Done")
        XCTAssertNil(t.store.desk.lift)
    }

    // MARK: How high it is, and the keys

    /// It keeps its height and its Save its place whatever is asked: − and + stay under the finger.
    func testTheExercisesSheetKeepsItsHeight() throws {
        let t = try tab()
        t.store.press(.lift(Self.bench))
        try t.answer("lift", "lift")
        let (r, told) = glass(t)
        let tall = told.tall, plus = try XCTUnwrap(r.element("5 lb more")).frame, save = try XCTUnwrap(r.element("Save")).frame
        XCTAssertGreaterThan(tall, 600)
        XCTAssertLessThan(tall, 740)
        XCTAssertEqual(save.maxY, 700, accuracy: 20, "it stands at the sheet's foot")
        r.press("5 lb more")
        try t.answer("lift", "lift-typed")
        r.settle()
        XCTAssertEqual(told.tall, tall, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(r.element("5 lb more")).frame, plus)
        XCTAssertEqual(try XCTUnwrap(r.element("Save")).frame, save)
    }

    /// A longer sentence has its room from what is over it, never from the sheet's height: − and + stay under the finger, Save too.
    func testALongerSentenceMovesNothing() throws {
        let long = "5 sets of 5 at 195 lb from week 3 on, up to 230 lb by week 11. Weeks 9 to 11 have 5 sets of 4. Lighter weeks keep their own sets and reps. Weeks 5 to 11 keep 2 more possible."
        for height in [700, 560] as [CGFloat] {
            let t = try tab()
            t.store.press(.lift(Self.bench))
            try t.answer("lift", "lift")
            let (r, told) = glass(t, height: height, whole: false)
            // as the app has it, the numbers in their scroller: a field says where they stand
            func weight() throws -> CGRect { let f = try XCTUnwrap(r.field("Weight, lb")); return f.convert(f.bounds, to: nil) }
            let tall = told.tall, before = told.all.count, was = try weight(), save = try XCTUnwrap(r.element("Save")).frame
            t.store.step(.load, 1)
            try t.answer("lift", "lift-typed", say: long)
            r.settle()
            let said = try XCTUnwrap(r.element(long)).frame
            XCTAssertGreaterThan(said.height, 80, "four lines")
            XCTAssertEqual(try weight(), was, "\(height)")
            XCTAssertEqual(try XCTUnwrap(r.element("Save")).frame, save, "\(height)")
            XCTAssertLessThan(said.maxY, save.minY, "over the button")
            for h in told.all.dropFirst(before) { XCTAssertEqual(h, tall, accuracy: 0.5, "the sheet is as high as it was, on the way too") }
        }
    }

    /// The list is as high as a sheet can be from the start: its search does not move once its keys come.
    func testTheListIsAsHighAsCanBe() throws {
        let t = try tab()
        t.store.press(.tap(.page("add:3/Push")))
        try t.answer("choose", "choose-none")
        XCTAssertGreaterThan(glass(t).1.tall, 2000)
    }

    /// While a number is typed the keys stand where the foot was, and the head has the button.
    func testTheKeys() throws {
        let t = try tab()
        t.store.press(.lift(Self.bench))
        try t.answer("lift", "lift")
        let (r, told) = glass(t)
        let tall = told.tall
        XCTAssertEqual(r.elements.filter { $0.label == "Save" }.count, 1)
        r.empty("Sets")
        r.type("5", into: "Sets")
        let saves = r.elements.filter { $0.label == "Save" }
        XCTAssertEqual(saves.count, 1)
        XCTAssertLessThan(try XCTUnwrap(saves.first).frame.minY, 40, "in the head")
        XCTAssertNil(r.views(UIButton.self).first { $0.accessibilityLabel == "Bench Press, more" })
        XCTAssertEqual(told.tall, tall, accuracy: 0.5, "the sheet does not shrink under the keys")
        r.leave()
        XCTAssertGreaterThan(try XCTUnwrap(r.element("Save")).frame.minY, 500)
        XCTAssertNotNil(r.views(UIButton.self).first { $0.accessibilityLabel == "Bench Press, more" })
    }

    // MARK: When it comes and goes

    func testItComesWithTheAnswerAndStaysForTheNextThing() throws {
        let t = try tab()
        t.store.press(.lift(Self.press))
        XCTAssertEqual(t.stand.moves, [], "an empty sheet would come up")
        try t.answer("lift", "lift-flat")
        XCTAssertEqual(t.stand.moves, ["up"])
        t.store.press(.tap(.page("swap:" + Self.press)))
        try t.answer("choose", "choose")
        t.store.press(.pick("Arnold Press"))
        try t.answer("lift", "lift-swap")
        XCTAssertEqual(t.stand.moves, ["up"], "all of it on one sheet")
        t.store.press(.save)
        try t.answer("act", "")
        XCTAssertEqual(t.stand.moves, ["up", "down"])
        XCTAssertNil(t.store.desk.lift)
    }

    /// A read that comes to nothing brings no sheet.
    func testNothingToShow() throws {
        let t = try tab()
        t.store.press(.lift(Self.press))
        try XCTUnwrap(t.asked.last).done(.answered(.failed(.timeout)), nil)
        XCTAssertEqual(t.stand.moves, [])
    }

    func testAFingerPullsItAway() throws {
        let t = try tab()
        t.store.press(.lift(Self.bench))
        try t.answer("lift", "lift")
        t.store.step(.load, 1)
        try t.answer("lift", "lift-typed")
        let sheet = try XCTUnwrap(t.stand.up as? ProgrammeSheet)
        t.stand.dragged(sheet)
        sheet.presentationControllerDidDismiss(try XCTUnwrap(sheet.presentationController))
        XCTAssertNil(t.store.desk.lift)
        XCTAssertEqual(t.stand.moves, ["up"], "it is gone already")
        _ = t.news
        t.now += 1
        t.store.press(.lift(Self.bench))
        XCTAssertEqual(t.news, ["read lift 3/Push/Bench Press load=190"], "what was typed is there again")
        try t.answer("lift", "lift-typed")
        XCTAssertEqual(t.stand.moves, ["up", "up"])
    }

    /// Another tab, a screen of the page's and something else of the iPhone's have no sheet over them.
    func testWhatElseTakesItAway() throws {
        for take in ["tab", "visit", "back"] {
            let t = try tab()
            t.store.press(.lift(Self.bench))
            try t.answer("lift", "lift")
            t.store.step(.load, 1)
            let store = t.store
            switch take {
            case "tab": t.shelf.stands([t.key], glass: false)
            case "visit": t.shelf.visit(true)
            default: t.shelf.stands([], glass: true)
            }
            XCTAssertEqual(t.stand.moves, ["up", "down"], take)
            XCTAssertNil(store.desk.lift, take)
        }
        // under the iPhone's own sheet none comes up, and it does not come by itself later
        let t = try tab()
        t.host.other = UIViewController()
        XCTAssertEqual(t.shelf.sheets?.patience, 1, "a filed workout's menu asks for the list")
        t.shelf.sheets?.patience = 0
        t.store.press(.lift(Self.bench))
        try t.answer("lift", "lift")
        XCTAssertEqual(t.stand.moves, [])
        XCTAssertNil(t.store.desk.lift)
    }

    /// What takes the place of the one before lies still under the finger that put it there, its fields too, and VoiceOver goes to
    /// it. What only changes on the one that stands there rests nothing.
    func testWhatTookAnothersPlaceRests() throws {
        let t = try tab()
        t.store.press(.lift(Self.press))
        try t.answer("lift", "lift-flat")
        let sheet = try XCTUnwrap(t.stand.up as? ProgrammeSheet)
        var told = 0
        sheet.focusScreen = { told += 1 }
        windows.append(SheetsStandIn.glass(sheet, top: 174))
        func rests() -> Bool {
            t.turn()
            return [100, 400, 680].contains { sheet.view.hitTest(CGPoint(x: 340, y: $0), with: nil) is RestView }
        }
        func free(line: UInt = #line) {
            let end = Date().addingTimeInterval(3)
            while rests(), Date() < end {}
            XCTAssertFalse(rests(), line: line)
        }
        free()
        t.store.step(.load, 1)
        try t.answer("lift", "lift-typed")
        XCTAssertFalse(rests(), "the same one, with another number")
        t.store.press(.tap(.page("swap:" + Self.press)))
        XCTAssertFalse(rests(), "the list is on its way")
        XCTAssertEqual(told, 0)
        try t.answer("choose", "choose")
        XCTAssertTrue(rests())
        XCTAssertEqual(told, 1)
        free()
        t.store.look("arn")
        try t.answer("choose", "choose")
        XCTAssertFalse(rests())
        t.store.press(.pick("Arnold Press"))
        try t.answer("lift", "lift-swap")
        XCTAssertTrue(rests())
        XCTAssertEqual(told, 2)
        free()
    }

    /// The bar and the page lie under the finger that pressed Save, once the sheet has gone: they rest. Where something else took
    /// the sheet's place, or the page's, they do not.
    func testWhatItCoveredRests() throws {
        for (take, rests) in [("save", 1), ("cancel", 1), ("finger", 1), ("list", 0), ("tab", 0), ("visit", 0), ("back", 0)] {
            let t = try tab()
            var closed = 0
            t.shelf.closed = { closed += 1 }
            t.store.press(.lift(Self.press))
            try t.answer("lift", "lift-flat")
            t.store.step(.load, 1)
            try t.answer("lift", "lift-typed")
            switch take {
            case "save":
                t.store.press(.save)
                XCTAssertEqual(closed, 0, "it is at work")
                try t.answer("act", "")
            case "cancel": t.store.press(.close)
            case "finger":
                let sheet = try XCTUnwrap(t.stand.up as? ProgrammeSheet)
                t.stand.dragged(sheet)
                sheet.presentationControllerDidDismiss(try XCTUnwrap(sheet.presentationController))
            case "list":
                t.store.press(.tap(.page("swap:" + Self.press)))
                try t.answer("choose", "choose")
            case "tab": t.shelf.stands([t.key], glass: false)
            case "visit": t.shelf.visit(true)
            default: t.shelf.stands([], glass: true)
            }
            t.turn()
            XCTAssertEqual(closed, rests, take)
        }
        // none was up
        let t = try tab()
        var closed = 0
        t.shelf.closed = { closed += 1 }
        t.store.press(.lift(Self.press))
        try XCTUnwrap(t.asked.last).done(.answered(.failed(.timeout)), nil)
        t.store.press(.week(4))
        XCTAssertEqual(closed, 0)
    }

    /// The shell's messages stand over it.
    func testHowFarItReachesUp() throws {
        let t = try tab()
        XCTAssertEqual(t.shelf.reach, 0)
        t.store.press(.lift(Self.bench))
        try t.answer("lift", "lift")
        t.floated = 0
        let sheet = try XCTUnwrap(t.stand.up as? ProgrammeSheet)
        windows.append(SheetsStandIn.glass(sheet, top: 200))
        sheet.view.layoutIfNeeded()
        XCTAssertEqual(t.shelf.reach, 674, accuracy: 1)
        XCTAssertGreaterThan(t.floated, 0)
        t.store.press(.close)
        XCTAssertEqual(t.shelf.reach, 0)
    }
}
#endif
