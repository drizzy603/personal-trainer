#if os(iOS)
import XCTest
import FPCore
@testable import FPUI

/// The native Progress' store (build 66): models in order, what only the glass knows kept through them, the pages open,
/// the reads behind them, and none of the owner's words in what it reports.
@MainActor
final class ProgressStoreTests: XCTestCase {
    /// The page's side: what it was asked, and its answers when the case gives them.
    @MainActor
    final class Page {
        var asked: [(intent: Intent, done: (PageLink.Outcome) -> Void)] = []
        var toasts: [ToastRequest] = []
        /// Answers the newest question, or the newest about `key`.
        func answer(_ outcome: PageLink.Outcome, of key: String? = nil) {
            guard let last = asked.last(where: { key == nil || $0.intent == .progressRead(what: "page", key: key!) }) else {
                return XCTFail("the page was not asked for \(key ?? "anything")")
            }
            last.done(outcome)
        }
        /// The keys read, in order.
        var reads: [String] { asked.compactMap { if case .progressRead("page", let key) = $0.intent { return key } else { return nil } } }
    }

    final class Stage: TabStage {
        var paths: [Bool] = []
        var ends = 0
        func pathChanged(animated: Bool) { paths.append(animated) }
        func modelChanged() {}
        func endEditing() { ends += 1 }
        func readTitle() {}
    }

    private let page = Page()
    private let stage = Stage()

    /// The main screen's model as the page would send it, changed.
    nonisolated static func json(rev: Int = 1, boot: String = "b1", _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> JSONValue {
        var o = try! ProgressViewTests.json("main").object!
        o["rev"] = .number(Double(rev))
        o["boot"] = .string(boot)
        change(&o)
        return .object(o)
    }

    nonisolated static func model(rev: Int = 1, boot: String = "b1", _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> ProgressModel {
        try! ProgressModel(json: json(rev: rev, boot: boot, change))
    }

    nonisolated static func route(_ path: [String], at: String? = nil, n: Int) -> JSONValue {
        .object(["path": .array(path.map(JSONValue.string)), "at": at.map(JSONValue.string) ?? .null, "n": .number(Double(n))])
    }

    private func store(_ m: ProgressModel? = ProgressStoreTests.model()) -> ProgressStore {
        let s = ProgressStore()
        s.hooks.ask = { [page] in page.asked.append(($0, $1)) }
        s.hooks.toast = { [page] in page.toasts.append($0) }
        s.stage = stage
        s.native(true)
        if let m { s.apply(m) }
        return s
    }

    private var month: ProgressMonths {
        for case .month(let m) in Self.model().blocks { return m }
        fatalError("the fixture has a month")
    }

    // MARK: Models

    func testOnlyANewerRevOfItsDocumentReplacesTheModelAndAnotherDocumentsAlways() {
        let s = store(Self.model(rev: 5))
        XCTAssertFalse(s.apply(Self.model(rev: 5)))
        XCTAssertFalse(s.apply(Self.model(rev: 4)))
        XCTAssertTrue(s.apply(Self.model(rev: 6)))
        XCTAssertTrue(s.apply(Self.model(rev: 1, boot: "b2")))
        XCTAssertEqual(s.model?.boot, "b2")
    }

    /// The month paged to, a switch's side and a range stay through a new model and through a new document; what was typed
    /// is in the model now, and a month that is gone goes.
    func testWhatOnlyTheGlassKnowsStaysThroughANewModelAndANewDocument() {
        let s = store()
        var k = ProgressKept()
        k.months = ["month": "2026-11"]
        k.tabs = ["weeks": "run"]
        k.typed = ["goal.bench": "225"]
        s.keep(k, on: nil)
        s.apply(Self.model(rev: 2))
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"])
        XCTAssertEqual(s.kept(on: nil).tabs, ["weeks": "run"])
        XCTAssertEqual(s.kept(on: nil).typed, [:])
        s.documentGone(keep: true)
        XCTAssertNotNil(s.model, "drawn until the next document's")
        s.apply(Self.model(boot: "b2"))
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"])
        XCTAssertNil(s.place, "and the place it was scrolled to")
        s.apply(Self.model(rev: 2, boot: "b2") { o in
            o["blocks"] = .array(o["blocks"]!.array!.filter { $0["kind"]?.string != "month" })
        })
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"], "no month to be gone from")
        s.documentGone(keep: false)
        XCTAssertNil(s.model)
        XCTAssertEqual(s.kept(on: nil), ProgressKept(), "Progress is the page's: nothing of it is left")
    }

    /// Once per document and number; a tap on the tab goes to the top.
    func testAPlaceIsFollowedOnceAndATapOnTheTabGoesToTheTop() {
        let s = store(Self.model { $0["route"] = Self.route([], at: "weeks", n: 1) })
        let first = s.place
        XCTAssertEqual(first?.at, "weeks")
        XCTAssertNil(first?.page)
        XCTAssertEqual(first?.animated, false)
        s.placed(first!)
        XCTAssertNil(s.place)
        s.apply(Self.model(rev: 2) { $0["route"] = Self.route([], at: "weeks", n: 1) })
        XCTAssertNil(s.place, "the same number again")
        s.apply(Self.model(rev: 3) { $0["route"] = Self.route([], at: "month", n: 2) })
        XCTAssertEqual(s.place?.at, "month")
        s.apply(Self.model(rev: 1, boot: "b2") { $0["route"] = Self.route([], at: "weeks", n: 1) })
        XCTAssertEqual(s.place?.at, "weeks", "another document counts anew")
        s.retap()
        XCTAssertNil(s.place?.at)
        XCTAssertEqual(s.place?.animated, true)
        XCTAssertTrue(stage.paths.isEmpty)
    }

    func testAnUnknownBlockIsSaidOnce() {
        let odd: (inout [String: JSONValue]) -> Void = { o in o["blocks"] = .array(o["blocks"]!.array! + [.object(["kind": "wheel", "id": "w"])]) }
        let s = store(Self.model(odd))
        s.apply(Self.model(rev: 2, odd))
        XCTAssertEqual(s.events.filter { $0.contains("wheel") }.count, 1)
        XCTAssertEqual(s.model?.blocks.count, Self.model().blocks.count)
    }

    func testAShortWordOfAScreensIsAToast() {
        let s = store()
        s.actions(on: nil).say("Nothing logged on December 3")
        XCTAssertEqual(page.toasts.map(\.text), ["Nothing logged on December 3"])
        XCTAssertEqual(page.toasts.first?.style, .ok)
    }

    func testAVisitAndLeavingTakeTheKeysFromAField() {
        let s = store()
        s.visit(true)
        XCTAssertTrue(s.visiting)
        XCTAssertEqual(stage.ends, 1)
        s.visit(false)
        XCTAssertEqual(stage.ends, 1)
        s.left()
        XCTAssertEqual(stage.ends, 2)
    }

    /// Lift names, titles, figures and what is typed are the owner's: none of it is in the report.
    func testTheReportHoldsNoneOfTheOwnersWords() {
        let s = store()
        var k = s.kept(on: nil)
        k.typed = ["goal.bench": "SECRETTEXT"]
        k.open = ["log/SECRETTEXT/0"]
        s.keep(k, on: nil)
        let said = String(describing: s.describe())
        for word in ["Bench", "Squat", "SECRETTEXT", "185", "207"] { XCTAssertFalse(said.contains(word), word) }
        XCTAssertTrue(said.contains("month"))
        XCTAssertEqual((s.describe()["main"] as? [String: Any])?["typed"] as? Int, 1)
        XCTAssertEqual(ProgressStore.word("lift:Bench Press"), "lift")
        XCTAssertEqual(ProgressStore.word(["lift:Bench Press", "day:2026-12-17"]), "lift > day")
    }

    // MARK: Pages

    /// A page's answer: `day:` ones are cards.
    nonisolated static func answer(_ key: String, title: String = "T", text: String = "one") -> PageLink.Outcome {
        let p: [String: JSONValue] = ["key": .string(key), "title": .string(title), "card": .bool(key.hasPrefix("day:")),
                                      "blocks": .array([.object(["kind": "note", "id": "n", "text": .string(text)])])]
        return .answered(.done(IntentReply(json: .object(["ok": true, "page": .object(p)]))))
    }

    private func words(_ s: ProgressStore, _ key: String) -> String? {
        guard case .note(let n)? = s.opened(key)?.page?.blocks.first else { return nil }
        return n.text
    }

    private func turn(until what: String, line: UInt = #line, _ ok: () -> Bool) {
        let end = Date().addingTimeInterval(10)
        while !ok(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.005)) }
        XCTAssertTrue(ok(), what, line: line)
    }

    private let bench = "lift:Bench Press"

    func testAPageComesUpWithItsAnswer() {
        let s = store()
        s.pushSeconds = 60
        s.press(.page(bench), on: nil)
        XCTAssertEqual(page.asked.map(\.intent), [.progressRead(what: "page", key: bench)])
        XCTAssertEqual(s.path, [], "not before it")
        s.press(.page("lift:Deadlift"), on: nil)
        XCTAssertEqual(page.reads, [bench], "one at a time: two rows tapped at once open one page")
        page.answer(Self.answer(bench, title: "Bench Press"))
        XCTAssertEqual(s.path, [bench])
        XCTAssertEqual(s.opened(bench)?.title, "Bench Press")
        XCTAssertEqual(words(s, bench), "one")
        XCTAssertEqual(stage.paths, [true])
        // from there on; a press on the screen underneath is one that was too late
        s.press(.page("goals"), on: nil)
        XCTAssertEqual(page.reads, [bench])
        s.press(.page("goals"), on: bench)
        page.answer(Self.answer("goals"))
        XCTAssertEqual(s.path, [bench, "goals"])
        // a page that is open already is gone back to
        s.press(.page(bench), on: "goals")
        XCTAssertEqual(s.path, [bench])
        XCTAssertEqual(page.reads, [bench, "goals"])
    }

    func testWithNoAnswerInTimeItComesUpWithItsRowsNameAndFillsIn() {
        let s = store()
        s.pushSeconds = 0.02
        s.press(.page("pace"), on: nil)
        turn(until: "it comes up without the answer") { s.path == ["pace"] }
        XCTAssertEqual(s.opened("pace")?.title, "Average pace", "as its row is called")
        XCTAssertNil(s.opened("pace")?.page)
        page.answer(Self.answer("pace", title: "Pace"))
        XCTAssertEqual(s.opened("pace")?.title, "Pace")
        XCTAssertEqual(words(s, "pace"), "one")
        XCTAssertEqual(stage.paths, [true])
        s.press(.page("day:2026-12-12"), on: "pace")
        turn(until: "the day") { s.card != nil }
        XCTAssertEqual(s.card?.title, "Saturday, December 12", "a day by its date, never \u{201C}Longest run\u{201D}")
        XCTAssertEqual(s.pages.map(\.key), ["pace"], "over the page it was opened on")
        XCTAssertEqual(s.path, ["pace", "day:2026-12-12"])
    }

    func testAPageThatCannotBeHadDoesNotComeUpOrGoesAgain() {
        for (n, no) in [PageLink.Outcome.answered(.refused("stale")), .answered(.refused("failed")), .answered(.failed(.timeout)), .notLinked,
                        .answered(.done(IntentReply(json: .object(["ok": true]))))].enumerated() {
            let s = store()
            (page.toasts, page.asked, stage.paths) = ([], [], [])
            s.pushSeconds = 60
            s.press(.page(bench), on: nil)
            page.answer(no)
            XCTAssertEqual(s.path, [], "\(n)")
            XCTAssertEqual(stage.paths, [], "\(n)")
            XCTAssertEqual(page.toasts.map(\.text), ["Could not open it"], "\(n)")
            XCTAssertEqual(page.toasts.first?.style, .err)
            s.pushSeconds = 0.01
            s.press(.page(bench), on: nil)
            turn(until: "up without its answer") { s.path == [self.bench] }
            page.answer(no)
            XCTAssertEqual(s.path, [], "\(n)")
            XCTAssertEqual(stage.paths, [true, true], "\(n)")
            XCTAssertEqual(page.toasts.count, 2, "\(n)")
            XCTAssertEqual(s.opened(bench)?.title, "Bench Press", "drawn until it has slid away")
            s.landed()
            XCTAssertNil(s.opened(bench))
        }
    }

    /// The owner went elsewhere before it came: nothing comes up behind their back, and nothing is said.
    func testAPageOnItsWayInIsLetGoOfWhenTheOwnerLeaves() {
        for leave in [{ $0.left() }, { $0.visit(true) }, { $0.retap() }, { $0.native(false) }] as [(ProgressStore) -> Void] {
            let s = store()
            page.asked = []
            s.pushSeconds = 0.01
            s.press(.page(bench), on: nil)
            leave(s)
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            page.answer(Self.answer(bench))
            XCTAssertEqual(s.path, [])
            XCTAssertTrue(page.toasts.isEmpty)
        }
        let s = store()
        s.visit(true)
        page.asked = []
        s.press(.page(bench), on: nil)
        XCTAssertEqual(page.reads, [], "a finger already down on a row when the page's screen came over it")
    }

    // MARK: Read again

    private func opened(_ keys: [String], in s: ProgressStore) {
        s.pushSeconds = 60
        for (i, k) in keys.enumerated() {
            s.press(.page(k), on: i > 0 ? keys[i - 1] : nil)
            page.answer(Self.answer(k))
        }
        XCTAssertEqual(s.path, keys)
        page.asked = []
        stage.paths = []
    }

    func testEveryPageOpenIsReadAgainAtANewModel() {
        let s = store()
        opened(["pace", "day:2026-12-12"], in: s)
        var k = ProgressKept()
        k.open = ["fold"]
        s.keep(k, on: "day:2026-12-12")
        s.apply(Self.model(rev: 2))
        XCTAssertEqual(page.reads, ["pace", "day:2026-12-12"])
        XCTAssertEqual(words(s, "pace"), "one", "it stands until the answer")
        page.answer(Self.answer("pace", text: "two"), of: "pace")
        page.answer(Self.answer("day:2026-12-12", text: "two"), of: "day:2026-12-12")
        XCTAssertEqual(words(s, "pace"), "two")
        XCTAssertEqual(words(s, "day:2026-12-12"), "two")
        XCTAssertEqual(s.kept(on: "day:2026-12-12").open, ["fold"])
        // one that fails, or is lost, stays as it was
        s.apply(Self.model(rev: 3))
        page.answer(.answered(.refused("failed")), of: "pace")
        page.answer(.answered(.failed(.timeout)), of: "day:2026-12-12")
        XCTAssertEqual(words(s, "pace"), "two")
        XCTAssertEqual(s.path, ["pace", "day:2026-12-12"])
        // a day with nothing on it any more closes, the page under it stays
        s.apply(Self.model(rev: 4))
        page.answer(.answered(.refused("stale")), of: "day:2026-12-12")
        XCTAssertEqual(s.path, ["pace"])
        XCTAssertNil(s.card)
        XCTAssertEqual(stage.paths, [true])
        XCTAssertTrue(page.toasts.isEmpty, "the page has said what happened")
    }

    /// A lift's page that goes takes the pages over it along; the day on the card is still a day.
    func testAPageThatGoesTakesThoseOverItAlong() {
        let s = store()
        opened(["lifts", bench, "records:Bench Press"], in: s)
        s.apply(Self.model(rev: 2))
        page.answer(.answered(.refused("stale")), of: bench)
        XCTAssertEqual(s.path, ["lifts"])
    }

    /// One read a page: a model that comes while one is out has it read once more, and only what the newest read says counts.
    func testAnAnswerOlderThanTheNewestModelIsReadOnceMore() {
        let s = store()
        opened(["pace"], in: s)
        for rev in 2...5 { s.apply(Self.model(rev: rev)) }
        XCTAssertEqual(page.reads, ["pace"])
        page.answer(.answered(.refused("stale")), of: "pace")
        XCTAssertEqual(s.path, ["pace"], "said of an older model: the next answer decides")
        XCTAssertEqual(page.reads, ["pace", "pace"])
        page.answer(Self.answer("pace", text: "five"), of: "pace")
        XCTAssertEqual(words(s, "pace"), "five")
        XCTAssertEqual(page.reads.count, 2)
    }

    /// The pages open stay on the glass when their document goes, are read again from the next one's first model, and what
    /// the old one still answers is nothing.
    func testTheNextDocumentReadsThePagesAgainAndTheOldOnesAnswersAreDropped() throws {
        let s = store()
        opened(["pace"], in: s)
        s.apply(Self.model(rev: 2))
        let old = try XCTUnwrap(page.asked.first).done
        s.documentGone(keep: true)
        old(.documentGone)
        XCTAssertEqual(s.path, ["pace"])
        XCTAssertEqual(words(s, "pace"), "one")
        XCTAssertTrue(page.toasts.isEmpty)
        s.apply(Self.model(boot: "b2"))
        XCTAssertEqual(page.reads, ["pace", "pace"])
        page.answer(Self.answer("pace", text: "new"), of: "pace")
        old(Self.answer("pace", text: "old"))
        XCTAssertEqual(words(s, "pace"), "new")
        // a press that was out when it went says so
        s.press(.page("goals"), on: "pace")
        s.documentGone(keep: true)
        XCTAssertEqual(page.toasts.map(\.text), ["Could not open it"])
        s.documentGone(keep: false)
        XCTAssertEqual(s.path, [])
    }

    func testTurnedNativeAgainItReadsThePagesThatWereOpen() {
        let s = store()
        opened(["pace"], in: s)
        s.native(false)
        s.apply(Self.model(rev: 2))
        XCTAssertEqual(page.reads, [], "the page answers no read while Progress is its own")
        s.native(true)
        XCTAssertEqual(page.reads, ["pace"])
    }

    // MARK: Places

    func testAPlaceWithPagesIsGoneToOnceWithoutSliding() {
        let s = store(Self.model { $0["route"] = Self.route(["lifts", "lift:Bench Press"], at: "rows", n: 4) })
        s.pushSeconds = 60
        XCTAssertEqual(page.reads, ["lifts", bench])
        page.answer(Self.answer("lifts"), of: "lifts")
        XCTAssertEqual(s.path, [], "all at once")
        page.answer(Self.answer(bench), of: bench)
        XCTAssertEqual(s.path, ["lifts", bench])
        XCTAssertEqual(stage.paths, [false])
        XCTAssertEqual(s.place?.page, bench)
        XCTAssertEqual(s.place?.at, "rows")
        s.retap()
        s.apply(Self.model(rev: 2) { $0["route"] = Self.route(["lifts"], n: 4) })
        XCTAssertEqual(s.path, [], "the page says it until it was read: once is enough")
    }

    /// A log was moved: the card goes over to its new day in one step, what is under it stays, and the old day is not asked
    /// for any more.
    func testAPlaceOnAnotherDayTakesTheCardAlong() {
        let s = store()
        opened(["pace", "day:2026-12-12"], in: s)
        s.apply(Self.model(rev: 2) { $0["route"] = Self.route(["day:2026-12-14"], n: 1) })
        XCTAssertEqual(page.reads, ["day:2026-12-14", "pace"])
        XCTAssertEqual(s.card?.key, "day:2026-12-12")
        page.answer(Self.answer("day:2026-12-14"), of: "day:2026-12-14")
        XCTAssertEqual(s.path, ["pace", "day:2026-12-14"])
        XCTAssertEqual(stage.paths, [false])
        // with no card up the path is the whole of it
        s.retap()
        s.apply(Self.model(rev: 3) { $0["route"] = Self.route(["day:2026-12-14"], n: 2) })
        page.answer(Self.answer("day:2026-12-14"), of: "day:2026-12-14")
        XCTAssertEqual(s.path, ["day:2026-12-14"])
    }

    /// A route goes as far as there are pages, and says nothing.
    func testAPlaceWhosePageIsGoneStopsBeforeIt() {
        let s = store(Self.model { $0["route"] = Self.route(["lifts", "lift:Gone", "goals"], n: 1) })
        s.pushSeconds = 60
        page.answer(.answered(.refused("stale")), of: "lift:Gone")
        page.answer(Self.answer("lifts"), of: "lifts")
        XCTAssertEqual(s.path, ["lifts"])
        XCTAssertTrue(page.toasts.isEmpty)
    }

    func testBeforeItIsNativeAPlaceWaits() {
        let s = ProgressStore()
        s.hooks.ask = { [page] in page.asked.append(($0, $1)) }
        s.apply(Self.model { $0["route"] = Self.route(["goals"], n: 1) })
        XCTAssertEqual(page.reads, [])
        s.native(true)
        XCTAssertEqual(page.reads, ["goals"])
    }

    // MARK: Ways back

    func testATapOnTheTabClosesTheCardThenThePagesThenGoesToTheTop() {
        let s = store()
        opened(["pace", "day:2026-12-12"], in: s)
        s.retap()
        XCTAssertEqual(s.path, ["pace"])
        s.retap()
        XCTAssertEqual(s.path, [])
        XCTAssertNil(s.place)
        s.retap()
        XCTAssertEqual(s.place?.animated, true)
        XCTAssertEqual(stage.paths, [true, true])
    }

    func testUIKitsOwnWayBackIsThePath() {
        let s = store()
        opened(["lifts", bench], in: s)
        s.stackIs(["lifts"])
        XCTAssertEqual(s.path, ["lifts"])
        XCTAssertEqual(stage.paths, [], "the stack went first")
        XCTAssertNotNil(s.opened(bench), "drawn until it has slid away")
        s.landed()
        XCTAssertNil(s.opened(bench))
    }

    func testTheReportNamesPagesByTheirKind() {
        let s = store()
        opened([bench], in: s)
        s.press(.page("records:Bench Press"), on: bench)
        let said = String(describing: s.describe())
        XCTAssertFalse(said.contains("Bench"), said)
        XCTAssertTrue(said.contains("lift"))
        XCTAssertTrue(said.contains("records"))
    }
}
#endif
