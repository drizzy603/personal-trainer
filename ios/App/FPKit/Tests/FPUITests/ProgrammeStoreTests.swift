#if os(iOS)
import XCTest
import FPCore
@testable import FPUI

/// The native programme's pages (build 69) between the desk and the tabs that hold them: every order carried out, a store for
/// each page on a stack, one of them on the glass, and the three native tabs that push one, read it by its own store and let
/// it go. What a press asks and what an answer means is FPCore's to hold (`ProgrammeDeskTests`).
@MainActor
final class ProgrammeStoreTests: XCTestCase {
    /// The page's side.
    @MainActor
    private final class Page {
        var asked: [(intent: Intent, done: (PageLink.Outcome, IntentReply?) -> Void)] = []
        var toasts: [String] = []
        var intents: [Intent] { asked.map(\.intent) }
        /// What was asked since the last look, by name and what it is about.
        private var seen = 0
        var news: [String] {
            defer { seen = asked.count }
            return asked[seen...].map { a in
                switch a.intent {
                case .programmeAt(let key): return "at " + key
                case .programmeRead(let what, let key, _, _): return "read " + what + (key.isEmpty ? "" : " " + key)
                case .programmeAct(let id, _, _, _): return "act " + id
                default: return a.intent.name
                }
            }
        }
        func answer(_ outcome: PageLink.Outcome, _ reply: IntentReply? = nil, last name: String) {
            guard let i = asked.lastIndex(where: { $0.intent.name == name }) else { return XCTFail("\(name) was never asked") }
            asked[i].done(outcome, reply)
        }
    }

    private let page = Page()
    private var later: [@MainActor () -> Void] = []
    private var left: [String] = [], pushed: [String] = []

    nonisolated private static func json(_ file: String) -> JSONValue {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FPCoreTests/Fixtures/\(file).json")
        return try! JSONText.parse(utf8: Data(contentsOf: url))
    }

    private static func done(_ what: String, _ file: String) -> PageLink.Outcome {
        .answered(.done(IntentReply(json: .object(["ok": true, what: json("programme/\(file)")]))))
    }

    private static func refused(_ why: String, _ more: [String: JSONValue] = [:]) -> (PageLink.Outcome, IntentReply?) {
        (.answered(.refused(why)), IntentReply(json: .object(["ok": false, "error": .string(why)].merging(more) { $1 })))
    }

    private func turn() {
        let now = later
        later = []
        now.forEach { $0() }
    }

    private func wire(_ shelf: ProgrammeShelf) {
        shelf.ask = { [page] in page.asked.append(($0, $1)) }
        shelf.toast = { [page] in page.toasts.append($0.text) }
        shelf.soon = { [weak self] in self?.later.append($0) }
    }

    private func shelf() -> ProgrammeShelf {
        let s = ProgrammeShelf()
        wire(s)
        s.leave = { [weak self] in self?.left.append($0) }
        s.push = { [weak self] key, from in self?.pushed.append(from + " > " + key) }
        s.model(boot: "b1", logs: 7)
        return s
    }

    // MARK: One page

    func testAKeyOfNoPageHasNoStore() {
        XCTAssertNil(ProgrammeStore(key: "week", logs: 1))
        XCTAssertNil(ProgrammeStore(key: "pg:routine", logs: 1))
        XCTAssertNotNil(ProgrammeStore(key: "pg:plan:3/Arms", logs: nil))
    }

    func testTheOrdersAreCarriedOut() throws {
        let s = try XCTUnwrap(ProgrammeStore(key: "pg:plan", logs: 7))
        var titles = 0, leaves = 0, now: TimeInterval = 100
        s.clock = { now }
        s.hooks = .init(ask: { [page] in page.asked.append(($0, $1)) }, toast: { [page] in page.toasts.append($0.text) }, leave: { leaves += 1 }, titled: { titles += 1 })
        s.shown()
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        XCTAssertNil(s.head)
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        XCTAssertEqual(s.head, .init(title: "Week 3 of 12", under: TabUnder(quiet: "This week, base block", short: "This week")))
        XCTAssertEqual(s.desk.shownDay?.id, "Push")
        XCTAssertEqual(titles, 1)
        // another week has the way back under it, whatever its block is called; the day alone is no other title
        s.press(.week(8))
        XCTAssertEqual(s.head, .init(title: "Week 8 of 12", under: TabUnder(quiet: "A lighter week", word: "Back to this week")))
        s.press(.day("Pull"))
        XCTAssertEqual(titles, 2)
        s.press(.day("Push"))
        s.press(.week(3))
        XCTAssertEqual(titles, 3)

        s.press(.lift("3/Push/Bench Press"))
        XCTAssertEqual(page.news, ["read lift 3/Push/Bench Press"])
        page.answer(Self.done("lift", "lift"), last: "programme.read")
        s.step(.load, 1)
        page.answer(Self.done("lift", "lift-typed"), last: "programme.read")
        s.press(.save)
        XCTAssertEqual(page.news, ["read lift 3/Push/Bench Press"], "the second of two quick taps")
        now += 1
        s.press(.save)
        XCTAssertEqual(page.news, ["act save:3/Push/Bench Press"])
        // no answer: said, and it is all still there
        page.answer(.answered(.failed(.timeout)), last: "programme.act")
        XCTAssertEqual(page.toasts, ["That didn\u{2019}t go through. Try again."])
        XCTAssertEqual(s.desk.lift?.text(.load), "190")
        now += 1
        s.press(.save)
        let (no, words) = Self.refused("invalid", ["field": "load", "text": "Type the weight, or 0 for none."])
        page.answer(no, words, last: "programme.act")
        XCTAssertEqual([s.desk.lift?.bad?.field, s.desk.lift?.bad?.text], ["load", "Type the weight, or 0 for none."])
        XCTAssertEqual(page.toasts.count, 1, "the words stand by the number")
        now += 1
        s.press(.tap(.act("off:3/Push/Bench Press", value: nil)))
        page.answer(Self.refused("stale").0, last: "programme.act")
        XCTAssertEqual(page.toasts.last, "That isn\u{2019}t there any more.")
        page.answer(Self.refused("off").0, last: "programme.read")
        XCTAssertEqual(leaves, 1)
    }

    // MARK: The shelf

    /// The page hears of its tab first: what is asked for a page that has come goes last in the turn.
    func testAPageOnTheGlassIsAskedForLastInTheTurn() {
        let s = shelf()
        var turns = 0
        s.turned = { turns += 1 }
        s.stands(["week", "pg:plan"], glass: true)
        XCTAssertEqual(s.front, "pg:plan", "whose mark stands is known at once")
        XCTAssertEqual(turns, 1)
        XCTAssertEqual(page.news, [])
        turn()
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        s.stands(["week", "pg:plan"], glass: true)
        turn()
        XCTAssertEqual(page.news, [], "nothing has changed")
        // it went before the turn was over
        s.stands([], glass: true)
        XCTAssertEqual(page.news, ["at "])
        s.stands(["pg:plan"], glass: true)
        s.stands([], glass: true)
        turn()
        XCTAssertEqual(page.news, ["at "])
        XCTAssertNil(s.front)
        XCTAssertEqual(turns, 4)
    }

    func testAnotherPageInItsPlace() {
        let s = shelf()
        s.stands(["pg:plan"], glass: true)
        turn()
        _ = page.news
        s.stands(["pg:plan:3/Arms"], glass: true)
        turn()
        XCTAssertEqual(page.news, ["at ", "at pg:plan:3/Arms", "read plan"], "the one that went is said first")
        XCTAssertEqual(s.stores.keys.sorted(), ["pg:plan:3/Arms"])
        // a page of the tab's over it: it waits
        s.stands(["pg:plan:3/Arms", "goals"], glass: true)
        turn()
        XCTAssertNil(s.front)
        XCTAssertEqual(page.news, [])
        s.stands(["pg:plan:3/Arms"], glass: true)
        turn()
        XCTAssertEqual(page.news, ["at pg:plan:3/Arms", "read plan"])
    }

    /// Behind another tab nothing is asked, and the page's `off` for a tab that is not its own takes nothing away.
    /// A workout pushed over the programme: its tab's stack puts it there, over the page it was asked from.
    func testAnotherPageOverIt() throws {
        let s = shelf()
        s.stands(["pg:plan"], glass: true)
        turn()
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        let plan = try XCTUnwrap(s.stores["pg:plan"]), last = try XCTUnwrap(plan.desk.shownDay?.last)
        plan.press(.tap(last.tap))
        XCTAssertEqual(pushed, ["pg:plan > pg:log:1791280800000:2026-10-06"])
        XCTAssertEqual(page.toasts, [])
    }

    func testBehindAnotherTab() {
        let s = shelf()
        s.stands(["pg:plan"], glass: false)
        turn()
        XCTAssertEqual(page.news, [])
        s.stands(["pg:plan"], glass: true)
        turn()
        s.stands(["pg:plan"], glass: false)
        page.answer(Self.refused("off").0, last: "programme.read")
        XCTAssertEqual(left, [])
        s.model(boot: "b1", logs: 8)
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        s.stands(["pg:plan"], glass: true)
        turn()
        page.answer(Self.refused("off").0, last: "programme.read")
        XCTAssertEqual(left, ["pg:plan"])
    }

    func testANewerModel() {
        let s = shelf()
        s.stands(["pg:plan"], glass: true)
        turn()
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        _ = page.news
        s.model(boot: "b1", logs: 7)
        XCTAssertEqual(page.news, [])
        s.model(boot: "b1", logs: 8)
        XCTAssertEqual(page.news, ["read plan"])
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        // another document counts from the start: the same number says nothing, and it does not know what stands here
        s.model(boot: "b2", logs: 8)
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        s.visit(false)
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        XCTAssertEqual(page.news, ["read plan"], "one of the page's sheets has gone: once more, after the one that is out")
    }

    // MARK: Progress and the Log

    @MainActor
    private final class Stage: SettingsStage {
        var paths = 0
        func pathChanged(animated: Bool) { paths += 1 }
        func modelChanged() {}
        func endEditing() {}
        func readTitle() {}
        func pickFile(for id: String) {}
        func dropPicker() {}
    }
    private let stage = Stage()
    private var others: [String] = []

    func testProgressPushesItAndNeverReadsItItself() {
        let s = ProgressStore()
        wire(s.programme)
        s.hooks.ask = { [weak self] i, _ in self?.others.append(i.name) }
        s.stage = stage
        s.native(true)
        s.inFront(true)
        s.apply(ProgressStoreTests.model { $0["logs"] = 7 })
        let key = "pg:log:9:2026-10-06"
        s.perform(.page(key), on: nil)
        XCTAssertEqual(s.path, [key], "at once: it has a place for its answer")
        XCTAssertNil(s.card)
        turn()
        XCTAssertEqual(page.news, ["at " + key, "read log 9:2026-10-06"])
        XCTAssertEqual(others, [])
        page.answer(Self.done("log", "log"), last: "programme.read")
        XCTAssertEqual(s.programme.stores[key]?.head?.title, "Chest + Back", "the owner's name for the day")
        s.apply(ProgressStoreTests.model(rev: 2) { $0["logs"] = 8 })
        XCTAssertEqual(page.news, ["read log 9:2026-10-06"])
        XCTAssertEqual(others, [], "Progress' own read is for its own pages")
        // back by the finger, then by a route, then the tab is left
        s.stackIs([])
        XCTAssertEqual(page.news, ["at "])
        s.apply(ProgressStoreTests.model(rev: 3) { $0["logs"] = 8; $0["route"] = ProgressStoreTests.route(["pg:plan"], n: 1) })
        XCTAssertEqual(s.path, ["pg:plan"])
        turn()
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        s.inFront(false)
        XCTAssertNil(s.programme.front)
        XCTAssertEqual(s.path, ["pg:plan"], "it stands there for the next time")
        s.inFront(true)
        turn()
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        s.native(false)
        XCTAssertNil(s.programme.front)
        s.native(true)
        s.programmeOff()
        XCTAssertEqual(s.path, [])
        XCTAssertEqual(s.programme.stores.count, 0)
    }

    /// The page says that it is off: the screen goes from the stack.
    func testOffTakesItFromTheStack() {
        let s = ProgressStore()
        wire(s.programme)
        s.stage = stage
        s.native(true)
        s.inFront(true)
        s.apply(ProgressStoreTests.model { $0["logs"] = 7 })
        s.perform(.page("pg:plan"), on: nil)
        turn()
        page.answer(Self.refused("off").0, last: "programme.read")
        XCTAssertEqual(s.path, [])
    }

    // MARK: Settings

    private static func settings(rev: Int, logs: Int?, route: [String]? = nil, n: Int = 1) -> SettingsModel {
        var o = json("settings/native-programme").object!
        o["rev"] = .number(Double(rev))
        o["logs"] = logs.map { .number(Double($0)) }
        o["route"] = route.map { ProgressStoreTests.route($0, n: n) }
        return try! SettingsModel(json: .object(o))
    }

    func testSettingsOpensItByItsRowWhileThePageHandsItOver() {
        let s = SettingsStore()
        wire(s.programme)
        s.hooks.ask = { [weak self] i, _ in
            if case .settingsPage(let path) = i { self?.others.append(path.joined(separator: ">")) }
        }
        s.stage = stage
        s.inFront(true)
        s.apply(Self.settings(rev: 1, logs: 7))
        s.press("programme.routines", value: nil)
        XCTAssertEqual(s.path, ["pg:plan"])
        XCTAssertEqual(others, ["pg:plan"])
        turn()
        XCTAssertEqual(page.news, ["at pg:plan", "read plan"])
        s.apply(Self.settings(rev: 2, logs: 8))
        XCTAssertEqual(s.path, ["pg:plan"], "no page of the list's own, and it stays")
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        XCTAssertEqual(page.news, ["read plan"])
        // the page has the programme for itself again
        s.apply(Self.settings(rev: 3, logs: nil))
        XCTAssertEqual(s.path, [])
        XCTAssertEqual(page.news.last, "at ")
        s.apply(Self.settings(rev: 4, logs: nil, route: ["pg:plan"]))
        XCTAssertEqual(s.path, [], "and no way there")
        s.apply(Self.settings(rev: 5, logs: 9, route: ["pg:plan:3/Arms"], n: 2))
        XCTAssertEqual(s.path, ["pg:plan:3/Arms"])
        s.programmeOff()
        XCTAssertEqual(s.path, [])
    }

    // MARK: Marks and reports

    /// One mark a tab: the programme's while a page of it is on the glass, and never none in between.
    func testWhoseMarkStands() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("marks-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let marks = ScreenMarkers(folder: folder)
        var mark: ScreenMark?
        func there() -> [String] { marks.found(defaultShell: "69").compactMap { $0.marker?.line } }
        func line(_ piece: String, _ page: String) -> String { CrashMarker(piece: .screen(piece), pageBuild: page, shellBuild: "69").line }
        marks.change(from: &mark, to: ScreenMark(piece: "settings", page: "P1"), shell: "69")
        XCTAssertEqual(there(), [line("settings", "P1")])
        marks.change(from: &mark, to: ScreenMark(piece: "programme", page: "P1"), shell: "69")
        XCTAssertEqual(there(), [line("programme", "P1")])
        marks.change(from: &mark, to: ScreenMark(piece: "programme", page: "P2"), shell: "69")
        XCTAssertEqual(there(), [line("programme", "P2")])
        marks.change(from: &mark, to: nil, shell: "69")
        XCTAssertEqual(there(), [])
        XCTAssertNil(mark)
    }

    /// Neither an event nor the report holds an exercise's name, a number or a key.
    func testTheReportHoldsNoneOfTheOwnersWords() throws {
        let s = shelf()
        s.stands(["pg:plan"], glass: true)
        turn()
        let store = try XCTUnwrap(s.stores["pg:plan"])
        page.answer(Self.done("plan", "plan"), last: "programme.read")
        var now: TimeInterval = 100
        store.clock = { now += 1; return now }
        store.press(.lift("3/Push/Bench Press"))
        page.answer(Self.done("lift", "lift"), last: "programme.read")
        store.type("187.5", .load)
        store.press(.save)
        page.answer(.answered(.failed(.timeout)), last: "programme.act")
        store.press(.tap(.page("swap:3/Push/Bench Press")))
        let said = try String(decoding: JSONSerialization.data(withJSONObject: s.describe()), as: UTF8.self)
        for word in ["Bench", "Push", "187", "195", "Arms"] { XCTAssertFalse(said.contains(word), "\(word) in \(said)") }
        XCTAssertTrue(said.contains("\"working\":null") && said.contains("typed"), said)
    }
}
#endif
