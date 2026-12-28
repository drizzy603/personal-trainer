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
        var raised: [Bool] = []
        var shared: [(Data, String)] = []
        var tabs: [String] = []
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
        s.hooks.raised = { [page] in page.raised.append($0) }
        s.hooks.share = { [page] in page.shared.append(($0, $1)) }
        s.hooks.tab = { [page] in page.tabs.append($0) }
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

    /// Everything open: the stack's pages, then the card over them.
    private func open(_ s: ProgressStore) -> [String] { s.path + [s.card].compactMap { $0?.key } }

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
        XCTAssertEqual(s.path, ["pace"], "over the page it was opened on, and no screen of the stack")
        XCTAssertEqual(stage.paths, [true])
        XCTAssertEqual(page.raised, [true])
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
        XCTAssertEqual(open(s), keys)
        (page.asked, page.raised, stage.paths) = ([], [], [])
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
        XCTAssertEqual(open(s), ["pace", "day:2026-12-12"])
        // a day with nothing on it any more closes, the page under it stays
        s.apply(Self.model(rev: 4))
        page.answer(.answered(.refused("stale")), of: "day:2026-12-12")
        XCTAssertEqual(s.path, ["pace"])
        XCTAssertNil(s.card)
        XCTAssertEqual(stage.paths, [], "the stack has nothing to do with it")
        XCTAssertEqual(page.raised, [false])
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
        XCTAssertEqual(open(s), ["pace", "day:2026-12-14"])
        XCTAssertEqual(page.raised, [], "it never went down")
        // with no card up the path is the whole of it
        s.retap()
        s.apply(Self.model(rev: 3) { $0["route"] = Self.route(["day:2026-12-14"], n: 2) })
        page.answer(Self.answer("day:2026-12-14"), of: "day:2026-12-14")
        XCTAssertEqual(open(s), ["day:2026-12-14"])
        XCTAssertNil(s.place, "nothing to scroll")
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
        XCTAssertEqual(open(s), ["pace"])
        s.retap()
        XCTAssertEqual(s.path, [])
        XCTAssertNil(s.place)
        s.retap()
        XCTAssertEqual(s.place?.animated, true)
        XCTAssertEqual(stage.paths, [true])
    }

    // MARK: The card

    private let day = "day:2026-12-12"

    /// ‹ and › put the neighbour in the card's place with its answer, and the month behind goes along; a page behind a row of
    /// the card takes its place on the stack.
    func testTheCardGoesFromDayToDayAndGivesWayToAPage() {
        let s = store()
        opened([day], in: s)
        s.press(.page("day:2026-11-28"), on: day)
        XCTAssertEqual(open(s), [day], "until the answer")
        page.answer(Self.answer("day:2026-11-28"))
        XCTAssertEqual(open(s), ["day:2026-11-28"])
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"])
        XCTAssertEqual(page.raised, [], "one card all along")
        s.press(.page("day:2026-12-01"), on: "day:2026-11-28")
        page.answer(Self.answer("day:2026-12-01"))
        XCTAssertEqual(s.kept(on: nil).months, [:], "the newest month follows the calendar again")
        s.press(.page(bench), on: "day:2026-12-01")
        page.answer(Self.answer(bench))
        XCTAssertEqual(open(s), [bench])
        XCTAssertEqual(page.raised, [false])
        XCTAssertEqual(stage.paths, [true])
    }

    func testTheCardClosesAloneAndAPressOnTheListUnderItIsNothing() {
        let s = store()
        opened(["pace", day], in: s)
        s.press(.page("goals"), on: "pace")
        XCTAssertEqual(page.reads, [])
        s.press(.page("day:2026-12-11"), on: day)
        s.closeCard()
        page.answer(Self.answer("day:2026-12-11"))
        XCTAssertEqual(open(s), ["pace"], "nor does the neighbour come up after it")
        XCTAssertEqual(page.raised, [false])
        s.closeCard()
        XCTAssertEqual(page.raised, [false])
    }

    /// What one of the page's editors has changed is read when it closes, whether or not a model comes with it.
    func testWhatIsOpenIsReadAgainWhenAVisitEnds() {
        let s = store()
        opened(["pace", day], in: s)
        s.visit(true)
        XCTAssertEqual(page.reads, [])
        XCTAssertEqual(open(s), ["pace", day], "it stands behind the editor")
        s.visit(false)
        XCTAssertEqual(page.reads, ["pace", day])
        s.apply(Self.model(rev: 2))
        XCTAssertEqual(page.reads, ["pace", day])
        page.answer(Self.answer(day, text: "old"), of: day)
        page.answer(Self.answer(day, text: "new"), of: day)
        XCTAssertEqual(words(s, day), "new", "the model that came meanwhile has it read once more")
    }

    // MARK: What the views tell

    private var sent: [Intent] { page.asked.map(\.intent) }
    private let done = PageLink.Outcome.answered(.done(IntentReply(json: .object(["ok": true]))))
    private func no(_ why: String) -> PageLink.Outcome { .answered(.refused(why)) }

    /// An act is sent once until the page's word: a refusal, or the model after its answer.
    func testAnActIsSentOnceUntilItIsSettled() {
        let s = store()
        let a = s.actions(on: nil)
        a.press(.act("week", value: "7"))
        a.press(.act("week", value: "7"))
        a.press(.act("backup.later", value: nil))
        XCTAssertEqual(sent, [.progressAct(id: "week", value: "7"), .progressAct(id: "backup.later", value: nil)], "each its own")
        page.asked[0].done(done)
        a.press(.act("week", value: "7"))
        XCTAssertEqual(sent.count, 2, "answered: the model is on its way")
        s.apply(Self.model(rev: 2))
        a.press(.act("week", value: "8"))
        XCTAssertEqual(sent.last, .progressAct(id: "week", value: "8"))
        page.answer(no("stale"))
        XCTAssertTrue(page.toasts.isEmpty, "the page says why itself")
        a.press(.act("week", value: "8"))
        XCTAssertEqual(sent.count, 4)
        page.answer(.answered(.failed(.timeout)))
        XCTAssertEqual(page.toasts.map(\.text), [SettingsStore.notThrough])
        // no model follows what changed nothing
        s.settleSeconds = 0.01
        a.press(.act("week", value: "8"))
        page.answer(done)
        turn(until: "settled") { a.press(.act("week", value: "9")); return self.sent.last == .progressAct(id: "week", value: "9") }
    }

    func testALogIsMovedAndDeletedByItsOwnAct() {
        let s = store()
        opened([day], in: s)
        let a = s.actions(on: day)
        a.move("move:run:7:2026-12-12", ProgressDay("2026-12-10")!)
        a.remove("delete:run:7:2026-12-12")
        XCTAssertEqual(sent, [.progressAct(id: "move:run:7:2026-12-12", value: "2026-12-10"), .progressAct(id: "delete:run:7:2026-12-12", value: nil)])
        XCTAssertFalse(String(describing: s.describe()).contains(":7:"))
    }

    /// What was typed stands in its row until the page's word: gone at once with a refusal or a lost answer, and with one that
    /// has no model after it, because the goal was that already. What is typed again meanwhile goes after it.
    func testATypedGoalStandsUntilThePagesWord() {
        for end in [no("invalid"), .answered(.failed(.timeout)), done] {
            let s = store()
            page.asked = []
            opened(["goals"], in: s)
            s.apply(Self.model(rev: 2))
            let row: JSONValue = .object(["kind": "goal", "id": "row.bench", "act": "goal.bench", "title": "Bench", "value": "225", "unit": "lb",
                                          "keys": "decimal", "spoken": "Bench goal", "set": "Set a goal"])
            let rows: JSONValue = .object(["kind": "rows", "id": "g", "rows": .array([row])])
            page.answer(.answered(.done(IntentReply(json: .object(["ok": true, "page": .object(["key": "goals", "title": "Goals", "blocks": .array([rows])])])))))
            var k = s.kept(on: "goals")
            k.typed = ["row.bench": "225.0"]
            s.keep(k, on: "goals")
            s.typedSeconds = 0.03
            s.actions(on: "goals").goal("goal.bench", "225.0")
            XCTAssertEqual(sent.last, .progressAct(id: "goal.bench", value: "225.0"))
            XCTAssertEqual(s.kept(on: "goals").typed, ["row.bench": "225.0"])
            page.answer(end)
            if end != done { XCTAssertEqual(s.kept(on: "goals").typed, [:]) }
            turn(until: "the page's own words again") { s.kept(on: "goals").typed.isEmpty }
        }
        let s = store()
        page.asked = []
        s.actions(on: nil).goal("goal.bench", "1")
        s.visit(true)
        s.actions(on: nil).goal("goal.bench", "2")
        s.actions(on: nil).goal("goal.bench", "3")
        XCTAssertEqual(sent, [.progressAct(id: "goal.bench", value: "1")])
        page.answer(done)
        XCTAssertEqual(sent.last, .progressAct(id: "goal.bench", value: "3"), "the last one typed, a sheet of the page's over it or not")
    }

    /// One of the page's screens at a time, and nothing else is pressed until it is up.
    func testOneOfThePagesScreensAtATime() {
        let s = store()
        opened([day], in: s)
        s.press(.open("edit:run:7:2026-12-12", args: nil), on: day)
        s.press(.open("edit:run:8:2026-12-12", args: nil), on: day)
        s.press(.page("day:2026-12-11"), on: day)
        XCTAssertEqual(sent, [.progressOpen(id: "edit:run:7:2026-12-12", args: nil)])
        page.answer(done)
        s.press(.page("day:2026-12-11"), on: day)
        XCTAssertEqual(sent.count, 1, "it is on its way up")
        s.visit(true)
        s.visit(false)
        s.press(.open("edit:run:8:2026-12-12", args: nil), on: day)
        XCTAssertEqual(sent.last, .progressOpen(id: "edit:run:8:2026-12-12", args: nil))
        page.answer(no("stale"))
        XCTAssertEqual(page.toasts.map(\.text), ["Could not open it"])
        s.press(.open("edit:run:8:2026-12-12", args: nil), on: day)
        page.answer(no("busy"))
        XCTAssertEqual(page.toasts.count, 1)
        s.settleSeconds = 0.01
        s.press(.open("start", args: nil), on: day)
        page.answer(done)
        turn(until: "none came: the list is the owner's again") { s.press(.page("day:2026-12-11"), on: self.day); return self.page.reads.contains("day:2026-12-11") }
    }

    /// The two days picked go to the page, the earlier first, and stay picked until its screen has closed.
    /// The buttons stand under the days: pressed with the days gone above the screen, they come back in sight.
    func testToPickDaysTheMonthComesInSight() throws {
        let s = store()
        var k = s.kept(on: nil)
        k.months["month"] = "2026-11"
        s.keep(k, on: nil)
        XCTAssertNil(s.place)
        k.picks = []
        s.keep(k, on: nil)
        let p = try XCTUnwrap(s.place)
        XCTAssertEqual(p, ProgressStore.Place(seq: p.seq, page: nil, at: "month", animated: true, near: true))
        s.placed(p)
        k.picks = [ProgressDay("2026-12-10")!]
        s.keep(k, on: nil)
        XCTAssertNil(s.place, "once")
    }

    func testComparedDaysStayPickedUntilTheVisitEnds() {
        let a = ProgressDay("2026-12-10")!, b = ProgressDay("2026-12-12")!
        let s = store()
        func pick() {
            var k = s.kept(on: nil)
            k.picks = [b, a]
            s.keep(k, on: nil)
            s.actions(on: nil).compare(a, b)
        }
        pick()
        XCTAssertEqual(sent, [.progressOpen(id: "compare", args: ["a": "2026-12-10", "b": "2026-12-12"])])
        page.answer(no("invalid"))
        XCTAssertEqual(s.kept(on: nil).picks, [b, a], "another second day can be picked")
        XCTAssertTrue(page.toasts.isEmpty, "the page has said it")
        s.visit(true)
        s.visit(false)
        XCTAssertEqual(s.kept(on: nil).picks, [b, a], "a visit to something else")
        pick()
        // the page's sheet can be on screen before its answer is here
        s.visit(true)
        page.answer(done, of: nil)
        XCTAssertEqual(s.kept(on: nil).picks, [b, a])
        s.visit(false)
        XCTAssertNil(s.kept(on: nil).picks)
    }

    // MARK: A picture

    private func picture(_ key: String, _ state: String) -> (inout [String: JSONValue]) -> Void {
        { $0["picture"] = .object(["what": "month", "key": .string(key), "state": .string(state)]) }
    }

    /// Asked for, waited for in the models, read once and handed to the share sheet under the page's name.
    func testAPictureIsAskedForWaitedForAndReadOnce() {
        let s = store(Self.model(picture("2026-12", "ready")))
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        XCTAssertEqual(sent, [.progressShare(what: "month", key: "2026-12")])
        page.answer(done)
        s.apply(Self.model(rev: 2))
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        XCTAssertEqual(sent.count, 2, "whether it is being drawn is the page's to say")
        page.answer(no("busy"))
        page.asked.removeLast()
        s.apply(Self.model(rev: 3, picture("2026-11", "ready")))
        XCTAssertEqual(sent.count, 1, "another month's")
        s.apply(Self.model(rev: 4, picture("2026-12", "ready")))
        XCTAssertEqual(sent.last, .progressRead(what: "picture", key: "month:2026-12"))
        s.apply(Self.model(rev: 5, picture("2026-12", "ready")))
        XCTAssertEqual(sent.count, 2, "once")
        page.answer(.answered(.done(IntentReply(json: .object(["ok": true, "png": .string(Data([1, 2, 3]).base64EncodedString()), "name": "december.png"])))))
        XCTAssertEqual(page.shared.map(\.0), [Data([1, 2, 3])])
        XCTAssertEqual(page.shared.map(\.1), ["december.png"])
        XCTAssertTrue(page.toasts.isEmpty)
    }

    /// One the page could not make, one whose tab was left, one that never comes: nothing is shared, and nothing is waited for.
    func testAPictureThatDoesNotComeIsLetGoOf() {
        let ends: [(String, (ProgressStore) -> Void)] = [
            ("failed", { s in s.apply(Self.model(rev: 2, self.picture("2026-12", "failed"))) }),
            ("left", { s in s.left() }),
            ("its document went", { s in s.documentGone(keep: true) }),
            ("never", { _ in RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }),
        ]
        for (name, end) in ends {
            let s = store()
            page.asked = []
            s.drawSeconds = name == "never" ? 0.02 : 60
            s.press(.share(what: .month, key: "2026-12"), on: nil)
            page.answer(done)
            end(s)
            s.apply(Self.model(rev: 3, picture("2026-12", "ready")))
            XCTAssertEqual(sent, [.progressShare(what: "month", key: "2026-12")], name)
            XCTAssertTrue(page.toasts.isEmpty, "\(name): the page says it")
        }
        XCTAssertTrue(page.shared.isEmpty)
    }

    private func png(_ bytes: [UInt8]) -> PageLink.Outcome {
        .answered(.done(IntentReply(json: .object(["ok": true, "png": .string(Data(bytes).base64EncodedString()), "name": "a.png"]))))
    }

    /// One whose log went is in no model any more: the next Share is asked for all the same, and is the one waited for.
    func testAnotherPictureTakesThePlaceOfOneThatDoesNotCome() {
        let s = store()
        s.press(.share(what: .month, key: "2026-11"), on: nil)
        page.answer(done)
        s.apply(Self.model(rev: 2))
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        XCTAssertEqual(sent, [.progressShare(what: "month", key: "2026-11"), .progressShare(what: "month", key: "2026-12")])
        page.answer(done)
        s.apply(Self.model(rev: 3, picture("2026-11", "ready")))
        XCTAssertEqual(sent.count, 2, "the first one is nobody's now")
        s.apply(Self.model(rev: 4, picture("2026-12", "ready")))
        XCTAssertEqual(sent.last, .progressRead(what: "picture", key: "month:2026-12"))
    }

    /// With the app left a picture waits for the end of it: however long that takes, and wherever it was on its way.
    func testAPictureWaitsForTheOwnerToBeBack() {
        for step in ["not ready", "ready meanwhile", "being read"] {
            let s = store()
            page.asked = []
            page.shared = []
            s.drawSeconds = 0.05
            s.press(.share(what: .month, key: "2026-12"), on: nil)
            page.answer(done)
            if step == "being read" { s.apply(Self.model(rev: 2, picture("2026-12", "ready"))) }
            s.appLeft()
            if step == "ready meanwhile" { s.apply(Self.model(rev: 2, picture("2026-12", "ready"))) }
            if step == "being read" { page.answer(png([1])) }
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            XCTAssertTrue(page.shared.isEmpty, "\(step): nothing comes up over it")
            XCTAssertEqual(sent.count, step == "being read" ? 2 : 1, step)
            s.appBack()
            if step == "not ready" { s.apply(Self.model(rev: 3, picture("2026-12", "ready"))) }
            if step != "being read" {
                XCTAssertEqual(sent.last, .progressRead(what: "picture", key: "month:2026-12"), step)
                page.answer(png([1]))
            }
            XCTAssertEqual(page.shared.map(\.0), [Data([1])], step)
            s.appBack()
            XCTAssertEqual(page.shared.count, 1, "\(step): once")
        }
    }

    /// Share, then Edit at once: the log may have been corrected in the page's editor, so nothing drawn before that is shared,
    /// read already or not. The picture is asked for anew when the editor has closed, and comes up once.
    func testAPictureIsAskedForAnewAfterOneOfThePagesScreens() {
        let share = Intent.progressShare(what: "month", key: "2026-12")
        for step in ["not ready", "ready meanwhile", "being read"] {
            let s = store()
            page.asked = []
            page.shared = []
            s.drawSeconds = 0.05
            s.press(.share(what: .month, key: "2026-12"), on: nil)
            page.answer(done)
            if step == "being read" { s.apply(Self.model(rev: 2, picture("2026-12", "ready"))) }
            s.visit(true)
            if step == "ready meanwhile" { s.apply(Self.model(rev: 2, picture("2026-12", "ready"))) }
            if step == "being read" { page.answer(png([1])) }
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            let n = step == "being read" ? 2 : 1
            XCTAssertEqual(sent.count, n, step)
            s.visit(false)
            XCTAssertEqual(Array(sent.dropFirst(n)), [share], "\(step): asked for anew")
            // the save's own model: the page's word on the first one, from before it heard of the second
            s.apply(Self.model(rev: 3, picture("2026-12", "ready")))
            XCTAssertEqual(sent.count, n + 1, "\(step): the one from before is not read")
            page.answer(done)
            s.apply(Self.model(rev: 4))
            XCTAssertTrue(page.shared.isEmpty, "\(step): nor shared")
            s.apply(Self.model(rev: 5, picture("2026-12", "ready")))
            XCTAssertEqual(sent.last, .progressRead(what: "picture", key: "month:2026-12"), step)
            page.answer(png([2]))
            XCTAssertEqual(page.shared.map(\.0), [Data([2])], step)
            s.visit(true)
            s.visit(false)
            XCTAssertEqual(page.shared.count, 1, "\(step): once")
            XCTAssertEqual(sent.count, n + 2, "\(step): nobody waits for one any more")
        }
        XCTAssertTrue(page.toasts.isEmpty)
    }

    /// The editor closed before the page was done with the first one (`busy`): that one is of the log as it was too, and the
    /// new one is asked for as soon as the page is done with it. Nothing is asked for twice at once.
    func testAPictureStillBeingDrawnWhenThePagesScreenClosesIsAskedForAnewAfterIt() {
        let share = Intent.progressShare(what: "month", key: "2026-12")
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.visit(true)
        s.visit(false)
        XCTAssertEqual(sent, [share, share])
        s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
        XCTAssertEqual(sent, [share, share], "the page has not answered yet")
        page.answer(no("busy"))
        s.apply(Self.model(rev: 3, picture("2026-12", "ready")))
        XCTAssertEqual(sent, [share, share, share])
        page.answer(done)
        s.apply(Self.model(rev: 4))
        s.apply(Self.model(rev: 5, picture("2026-12", "ready")))
        XCTAssertEqual(sent, [share, share, share, .progressRead(what: "picture", key: "month:2026-12")])
        page.answer(png([3]))
        XCTAssertEqual(page.shared.map(\.0), [Data([3])])
        XCTAssertTrue(page.toasts.isEmpty)
    }

    /// `busy` with no picture under way: the page holds a second press off for 0.9 s after it has drawn one, and no model follows
    /// that. So it is asked once more a moment later, and no oftener.
    func testABusyPageThatDrawsNothingIsAskedOnceMore() {
        let share = Intent.progressShare(what: "month", key: "2026-12")
        let s = store()
        s.againSeconds = 0.05
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.visit(true)
        s.visit(false)
        page.answer(no("busy"))
        XCTAssertEqual(sent, [share, share])
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(sent, [share, share, share])
        page.answer(no("busy"))
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(sent.count, 3, "then it is drawing one, and its model is waited for")
        s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
        XCTAssertEqual(sent.count, 4)
        page.answer(done)
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(sent.count, 4, "nobody asks after a yes")
        // something came over it meanwhile: it is asked for when that has gone, and by that alone
        s.visit(true)
        s.visit(false)
        page.answer(no("busy"))
        s.visit(true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(sent.count, 5)
    }

    /// Two of the page's screens one after the other: what was asked for after the first is out of date again after the second.
    func testAPictureIsAskedForAnewAfterEveryOneOfThePagesScreens() {
        let share = Intent.progressShare(what: "month", key: "2026-12")
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        for n in 1...3 {
            XCTAssertEqual(sent, Array(repeating: share, count: n))
            page.answer(done)
            s.apply(Self.model(rev: n + 1))
            s.visit(true)
            s.visit(false)
        }
        page.answer(done)
        s.apply(Self.model(rev: 5, picture("2026-12", "ready")))
        page.answer(png([4]))
        XCTAssertEqual(page.shared.map(\.0), [Data([4])])
    }

    /// Its log went on the page's screen: there is no picture of it any more, and nothing to say.
    func testAPictureWhoseLogWentOnThePagesScreenIsLetGoOf() {
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.visit(true)
        s.visit(false)
        page.answer(no("stale"))
        s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
        s.visit(true)
        s.visit(false)
        XCTAssertEqual(sent.count, 2)
        XCTAssertTrue(page.shared.isEmpty)
        XCTAssertTrue(page.toasts.isEmpty)
    }

    /// Being read as the editor comes up, and its answer comes after the editor has closed: it is the old one all the same.
    func testAReadThatComesAfterThePagesScreenIsNobodys() {
        let share = Intent.progressShare(what: "month", key: "2026-12")
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
        let read = page.asked.removeLast()
        s.visit(true)
        s.visit(false)
        XCTAssertEqual(sent, [share, share])
        read.done(png([1]))
        XCTAssertTrue(page.shared.isEmpty)
        page.answer(done)
        read.done(png([1]))
        XCTAssertTrue(page.shared.isEmpty)
        s.apply(Self.model(rev: 3, picture("2026-12", "ready")))
        page.answer(png([2]))
        XCTAssertEqual(page.shared.map(\.0), [Data([2])])
    }

    /// Share again as the first one gets ready: the page has let go of that one, and a read of it would take the second away.
    func testAPictureIsNotReadWhileAnotherIsAskedFor() {
        let share = Intent.progressShare(what: "month", key: "2026-12")
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.apply(Self.model(rev: 2))
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        s.apply(Self.model(rev: 3, picture("2026-12", "ready")))
        XCTAssertEqual(sent, [share, share])
        page.answer(done)
        s.apply(Self.model(rev: 4))
        s.apply(Self.model(rev: 5, picture("2026-12", "ready")))
        page.answer(png([2]))
        XCTAssertEqual(page.shared.map(\.0), [Data([2])])
    }

    /// The page has nothing ready at a read (`stale`): the last model's word was on another one. The next model's is waited for.
    func testAPictureThatWasNotReadyAfterAllIsWaitedFor() {
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
        page.answer(no("stale"))
        s.apply(Self.model(rev: 3))
        s.apply(Self.model(rev: 4, picture("2026-12", "ready")))
        page.answer(png([2]))
        XCTAssertEqual(page.shared.map(\.0), [Data([2])])
        XCTAssertTrue(page.toasts.isEmpty)
    }

    /// The tab was left, or Progress became the page's own again, before the page had answered: its word comes too late to be
    /// waited for, or the share sheet would come up at some later time.
    func testAPictureAskedForAsTheTabIsLeftIsNobodys() {
        for (name, goes, comes) in [("the tab", { (s: ProgressStore) in s.left() }, { (_: ProgressStore) in }),
                                    ("native Progress", { s in s.native(false) }, { s in s.native(true) })] {
            let s = store()
            page.asked = []
            s.press(.share(what: .month, key: "2026-12"), on: nil)
            let share = page.asked.removeLast()
            goes(s)
            share.done(done)
            comes(s)
            page.asked = []
            s.visit(true)
            s.visit(false)
            s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
            XCTAssertFalse(sent.contains { $0.name.hasPrefix("progress.share") || $0 == .progressRead(what: "picture", key: "month:2026-12") }, name)
        }
        XCTAssertTrue(page.shared.isEmpty)
    }

    /// What was asked for on a tab that was left comes up nowhere, not after the editor over it either.
    func testAPictureThatWaitsGoesWithItsTab() {
        let s = store()
        s.press(.share(what: .month, key: "2026-12"), on: nil)
        page.answer(done)
        s.apply(Self.model(rev: 2, picture("2026-12", "ready")))
        s.visit(true)
        page.answer(png([1]))
        s.left()
        s.visit(false)
        XCTAssertTrue(page.shared.isEmpty)
    }

    func testATabIsAskedOfTheRoot() {
        let s = store()
        s.press(.tab("log"), on: nil)
        XCTAssertEqual(page.tabs, ["log"])
        XCTAssertTrue(sent.isEmpty)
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
