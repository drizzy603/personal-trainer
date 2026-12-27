#if os(iOS)
import Foundation
import XCTest
import FPCore
@testable import FPUI

/// The store of the tabs drawn from blocks, told it is the Log's (build 67): it asks the page in the Log's words, and its
/// main screen is several, a page for each place and day, which the page hears of. Everything the two tabs do alike is
/// ProgressStoreTests' to hold.
@MainActor
final class LogStoreTests: XCTestCase {
    /// The Log's model as the page would send it (typed by hand), changed.
    nonisolated static func json(_ name: String = "work", rev: Int = 1, boot: String = "b1", _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> JSONValue {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/log/typed/\(name).json")
        var o = try! JSONText.parse(utf8: Data(contentsOf: file)).object!
        o["rev"] = .number(Double(rev))
        o["boot"] = .string(boot)
        change(&o)
        return .object(o)
    }

    /// What was asked, but where the glass is.
    private var asked: [Intent] = []
    /// Where the page was told the glass is.
    private var ats: [String] = []
    private var atAnswer: PageLink.Outcome = .answered(.done(IntentReply(json: ["ok": true])))
    private var toasts: [String] = []
    private var shared: [String] = []
    private var answers: [String: JSONValue] = [:]

    private func store(_ json: JSONValue = LogStoreTests.json()) throws -> ProgressStore {
        let s = ProgressStore(tab: .log)
        s.hooks.ask = { [weak self] intent, done in
            if case .logAt(let place, let day, let path, let form) = intent {
                XCTAssertNil(form)
                self?.ats.append(([place, day].compactMap { $0 } + (path ?? [])).joined(separator: " "))
                return done(self?.atAnswer ?? .notLinked)
            }
            self?.asked.append(intent)
            guard case .logRead(let what, _, _, _) = intent else { return done(.answered(.done(IntentReply(json: ["ok": true])))) }
            done(.answered(self?.answers[what].map { .done(IntentReply(json: $0)) } ?? .refused("stale")))
        }
        s.hooks.toast = { [weak self] in self?.toasts.append($0.text) }
        s.hooks.share = { [weak self] in self?.shared.append($1) }
        s.restSeconds = 0
        s.native(true)
        s.apply(try LogModel(json: json))
        return s
    }

    /// Today's page of the first place, which is where a cold start opens.
    func testItsFirstScreenIsThePageTheFirstPlaceOpensOn() throws {
        let m = try LogModel(json: Self.json())
        let page = try XCTUnwrap(m.places[0].page(m.places[0].first))
        XCTAssertFalse(page.blocks.isEmpty)
        let s = try store()
        XCTAssertEqual(s.model?.title, page.title)
        XCTAssertEqual(s.model?.blocks, page.blocks)
        XCTAssertNil(s.model?.pill)
        XCTAssertEqual(s.model?.today, m.today)
    }

    /// Every press and every read is one of the Log's own intents: Progress' page would refuse them, or worse, answer.
    func testItAsksInTheLogsOwnWords() throws {
        let s = try store()
        answers["page"] = ["ok": true, "page": ["key": "thisweek", "title": "This week", "blocks": []]]
        s.press(.act("skip:2026-12-24:Legs", value: nil), on: nil)
        s.press(.page("thisweek"), on: nil)
        XCTAssertEqual(s.path, ["thisweek"])
        s.press(.share(what: .week, key: "2026-12-21"), on: "thisweek")
        s.press(.open("build:Arms", args: nil), on: "thisweek")
        XCTAssertEqual(asked, [.logAct(id: "skip:2026-12-24:Legs", value: nil), .logRead(what: "page", key: "thisweek", fields: nil, text: nil),
                               .logShare(what: "week", key: "2026-12-21"), .logOpen(id: "build:Arms", args: nil)])
    }

    /// The picture is read by the Log's own read; one without a name of the page's has the tab's.
    func testItsPictureIsReadAndNamedAsTheLogs() throws {
        let s = try store()
        s.press(.share(what: .workout, key: "7"), on: nil)
        answers["picture"] = ["ok": true, "png": .string(Data([1, 2, 3]).base64EncodedString())]
        s.apply(try LogModel(json: Self.json(rev: 2) { $0["picture"] = ["what": "workout", "key": "7", "state": "ready"] }))
        XCTAssertEqual(asked.last, .logRead(what: "picture", key: "workout:7", fields: nil, text: nil))
        XCTAssertEqual(shared, ["log.png"])
    }

    // MARK: The places and the days

    private let today = "workout 2026-12-21"

    /// What stands on the glass: its place and page.
    private func glass(_ s: ProgressStore) -> String { (s.model as? LogModel).map { s.glass.name(in: $0) } ?? "none" }

    func testThePageHearsWhereTheGlassIsOnceAMove() throws {
        let s = try store()
        XCTAssertEqual(ats, [today], "as it came up")
        s.apply(try LogModel(json: Self.json(rev: 2)))
        XCTAssertEqual(ats.count, 1, "a model that moves nothing says nothing")
        s.head(.day("2026-12-23"))
        XCTAssertEqual(glass(s), "workout/2026-12-23")
        XCTAssertEqual(s.title, "Pull day")
        s.head(.day("2026-12-23"))
        s.head(.place("run"))
        XCTAssertEqual(s.title, "Run")
        s.head(.place("run"))
        s.head(.place("workout"))
        XCTAssertEqual(ats, [today, "workout 2026-12-23", "run", "workout 2026-12-23"], "the place was left on that day")
        s.head(.day("2027-01-01"))
        s.head(.place("sport:Judo"))
        XCTAssertEqual(ats.count, 4, "no such day, no such place")
        answers["page"] = ["ok": true, "page": ["key": "thisweek", "title": "This week", "blocks": []]]
        s.press(.page("thisweek"), on: nil)
        s.stackIs([])
        XCTAssertEqual(ats.suffix(2), ["workout 2026-12-23 thisweek", "workout 2026-12-23"])
        XCTAssertEqual(asked, [.logRead(what: "page", key: "thisweek", fields: nil, text: nil)])
    }

    /// Away from the tab nothing is said; back on it, and in another document, where it stands is said again.
    func testANewDocumentAndAnotherVisitHearItAgain() throws {
        let s = try store()
        s.head(.day("2026-12-23"))
        s.native(false)
        s.native(true)
        XCTAssertEqual(ats.count, 3)
        s.documentGone(keep: true)
        s.apply(try LogModel(json: Self.json(boot: "b2")))
        XCTAssertEqual(ats, [today, "workout 2026-12-23", "workout 2026-12-23", "workout 2026-12-23"], "and stands where it stood")
        // the page's own Log was up while its document was replaced
        s.native(false)
        s.documentGone(keep: false)
        s.apply(try LogModel(json: Self.json(boot: "b3")))
        s.native(true)
        XCTAssertEqual(glass(s), "workout/2026-12-23")
    }

    /// The page did not hear it: it is told again with the next model, and never twice in a row for nothing.
    func testAWordThatDidNotArriveIsSaidAgain() throws {
        atAnswer = .answered(.failed(.timeout))
        let s = try store()
        XCTAssertEqual(ats.count, 1)
        atAnswer = .answered(.done(IntentReply(json: ["ok": true])))
        s.apply(try LogModel(json: Self.json(rev: 2)))
        s.apply(try LogModel(json: Self.json(rev: 3)))
        XCTAssertEqual(ats, [today, today])
    }

    /// A day pressed on the page or on one over it: the page over it closes, and a day that another place holds turns that.
    func testADayPressedOnAPageTurnsToItAndClosesThePage() throws {
        let s = try store()
        answers["page"] = ["ok": true, "page": ["key": "else", "title": "Another workout", "blocks": []]]
        s.head(.place("run"))
        s.press(.page("else"), on: nil)
        XCTAssertEqual(s.path, ["else"])
        s.press(.day("2026-12-24"), on: nil)
        XCTAssertEqual(s.path, ["else"], "a press on the screen under it is late")
        s.press(.day("2026-12-24"), on: "else")
        XCTAssertEqual(s.path, [])
        XCTAssertEqual(glass(s), "workout/2026-12-24")
        s.press(.place("body"), on: nil)
        XCTAssertEqual(glass(s), "body/body")
        s.visit(true)
        s.head(.place("run"))
        s.press(.place("run"), on: nil)
        XCTAssertEqual(glass(s), "body/body", "nothing under a sheet of the page's is pressed")
    }

    /// The tab pressed again closes what lies over the main screen, then turns to today's page, at its top.
    func testTheTabPressedAgain() throws {
        let s = try store()
        answers["page"] = ["ok": true, "page": ["key": "day:2026-12-22", "title": "Tuesday", "card": true, "blocks": []]]
        s.head(.day("2026-12-22"))
        s.press(.page("day:2026-12-22"), on: nil)
        XCTAssertNotNil(s.card)
        s.retap()
        XCTAssertNil(s.card)
        XCTAssertEqual(glass(s), "workout/2026-12-22")
        XCTAssertNil(s.place)
        s.retap()
        XCTAssertEqual(glass(s), "workout/2026-12-21")
        XCTAssertEqual(s.place?.animated, true)
        XCTAssertNil(try XCTUnwrap(s.place).at)
        XCTAssertEqual(ats, [today, "workout 2026-12-22", "workout 2026-12-22 day:2026-12-22", "workout 2026-12-22", today])
    }

    /// A workout took the Log over: it comes back on today's page, in its place, with nothing over it.
    func testAfterAWorkoutItIsTodaysPage() throws {
        let s = try store()
        answers["page"] = ["ok": true, "page": ["key": "workout:Pull", "title": "Pull day", "blocks": []]]
        s.head(.day("2026-12-23"))
        s.press(.page("workout:Pull"), on: nil)
        s.native(false)
        s.takenBack()
        XCTAssertEqual([glass(s)] + s.path, ["workout/2026-12-21"])
        s.native(true)
        XCTAssertEqual(ats.last, today)
        s.head(.place("run"))
        s.native(false)
        s.takenBack()
        XCTAssertEqual(glass(s), "run/run")
    }

    // MARK: Routes

    private func routed(_ route: JSONValue, rev: Int = 2, change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> LogModel {
        try LogModel(json: Self.json(rev: rev) { $0["route"] = route; change(&$0) })
    }

    /// All of a route comes together, once, and the page hears it has been followed: the same route goes with every model
    /// until then.
    func testARouteIsFollowedWholeAndOnce() throws {
        answers["page"] = ["ok": true, "page": ["key": "thisweek", "title": "This week", "blocks": []]]
        let s = try store()
        let route: JSONValue = ["place": "workout", "day": "2026-12-23", "path": ["thisweek"], "n": 1]
        s.apply(try routed(route))
        XCTAssertEqual([glass(s)] + s.path, ["workout/2026-12-23", "thisweek"])
        XCTAssertEqual(ats, [today, "workout 2026-12-23 thisweek"])
        s.stackIs([])
        s.apply(try routed(route, rev: 3))
        XCTAssertEqual(s.path, [], "followed already")
        s.apply(try routed(["place": "run", "at": "recent", "path": [], "n": 2], rev: 4))
        XCTAssertEqual(glass(s), "run/run")
        XCTAssertEqual(s.place?.at, "recent")
        // to where it already stands: the page waits for the word all the same
        s.apply(try routed(["place": "run", "path": [], "n": 3], rev: 5))
        XCTAssertEqual(ats.suffix(2), ["run", "run"])
        // without a place it opens its pages where the glass stands
        s.apply(try routed(["path": ["thisweek"], "n": 4], rev: 6))
        XCTAssertEqual([glass(s)] + s.path, ["run/run", "thisweek"])
        s.stackIs([])
        // a place without a day is today's page of it, also when it was left on another; a day that is gone too
        s.apply(try routed(["place": "workout", "path": [], "n": 5], rev: 7))
        XCTAssertEqual(glass(s), "workout/2026-12-21")
        s.head(.day("2026-12-23"))
        s.apply(try routed(["place": "workout", "day": "2026-11-02", "path": [], "n": 6], rev: 8))
        XCTAssertEqual(glass(s), "workout/2026-12-21")
    }

    /// It waits for its pages, and nothing of it shows before; a page that is not there ends it where it is.
    func testARoutesPlaceWaitsForItsPages() throws {
        let s = try store()
        var owed: ((PageLink.Outcome) -> Void)?
        let ask = s.hooks.ask
        s.hooks.ask = { intent, done in if case .logRead = intent { owed = done } else { ask(intent, done) } }
        s.apply(try routed(["place": "body", "path": ["weighins"], "n": 1]))
        XCTAssertEqual(glass(s), "workout/2026-12-21")
        XCTAssertEqual(ats, [today], "not there yet")
        owed?(.answered(.refused("stale")))
        XCTAssertEqual([glass(s)] + s.path, ["body/body"])
        XCTAssertEqual(ats, [today, "body"])
    }

    /// Asked for while the tab was another's: followed as the native Log is back.
    func testARouteWhileTheTabWasNotNative() throws {
        let s = try store()
        s.native(false)
        s.apply(try routed(["place": "run", "path": [], "n": 1]))
        XCTAssertEqual(ats, [today])
        s.native(true)
        XCTAssertEqual(ats, [today, "run"])
    }

    // MARK: What is kept

    /// The day on the glass follows midnight when it was today's, and stays when it was not.
    func testMidnight() throws {
        func tuesday(_ rev: Int) throws -> LogModel {
            try LogModel(json: Self.json(rev: rev) { o in
                o["today"] = "2026-12-22"
                var places = o["places"]!.array!, first = places[0].object!
                first["first"] = "2026-12-22"
                places[0] = .object(first)
                o["places"] = .array(places)
            })
        }
        let s = try store()
        s.apply(try tuesday(2))
        XCTAssertEqual(glass(s), "workout/2026-12-22")
        XCTAssertEqual(ats, [today, "workout 2026-12-22"])
        let t = try store()
        t.head(.day("2026-12-24"))
        t.apply(try tuesday(2))
        XCTAssertEqual(glass(t), "workout/2026-12-24")
    }

    func testEachPageKeepsItsOwnFolds() throws {
        let s = try store()
        var k = s.kept(on: nil)
        k.open.insert("Bench Press")
        s.keep(k, on: nil)
        s.head(.day("2026-12-23"))
        XCTAssertTrue(s.kept(on: nil).open.isEmpty)
        s.head(.day("2026-12-21"))
        XCTAssertEqual(s.kept(on: nil).open, ["Bench Press"])
    }

    /// The days a workout can go to are a card from the first frame, answered or not.
    func testTheDaysToMoveToAreACard() throws {
        let s = try store()
        s.hooks.ask = { _, _ in }
        s.pushSeconds = 0
        s.press(.page("move:2026-12-23"), on: nil)
        let up = expectation(description: "up")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { up.fulfill() }
        wait(for: [up], timeout: 5)
        XCTAssertEqual(s.card?.key, "move:2026-12-23")
        XCTAssertEqual(s.path, [])
    }

    // MARK: Two quick taps

    /// A notice put away brings the next one's button under the finger: the second tap of two is not for it. The same thing
    /// pressed twice, and presses that changed nothing, are what they were.
    func testTheSecondOfTwoQuickTapsPressesNothingThatHasJustCome() throws {
        let s = try store()
        s.restSeconds = 60
        s.press(.act("notice:a.quiet", value: nil), on: nil)
        s.press(.act("notice:b.quiet", value: nil), on: nil)
        XCTAssertEqual(asked.count, 2, "nothing came between them")
        s.apply(try LogModel(json: Self.json(rev: 2) { o in
            var places = o["places"]!.array!, first = places[0].object!, pages = first["pages"]!.array!, page = pages[0].object!
            page["blocks"] = .array(Array(page["blocks"]!.array!.dropFirst()))
            pages[0] = .object(page)
            first["pages"] = .array(pages)
            places[0] = .object(first)
            o["places"] = .array(places)
        }))
        s.press(.act("notice:c.quiet", value: nil), on: nil)
        XCTAssertEqual(asked.count, 2)
        s.press(.act("notice:b.quiet", value: nil), on: nil)
        XCTAssertEqual(asked.count, 3, "what the last one pressed")
        // the week's days are pressed as quickly as one likes
        for d in ["2026-12-22", "2026-12-23", "2026-12-24"] { s.head(.day(d)) }
        XCTAssertEqual(glass(s), "workout/2026-12-24")
        s.press(.act("move:x", value: nil), on: nil)
        XCTAssertEqual(asked.count, 3)
        s.restSeconds = 0
        s.press(.act("move:x", value: nil), on: nil)
        XCTAssertEqual(asked.count, 4)
    }

    // MARK: The button over the bar

    func testHowFarAButtonStandsOverTheBar() throws {
        let s = try store()
        var told = 0
        s.hooks.floated = { told += 1 }
        XCTAssertEqual(s.over, 0)
        s.floated(70, on: nil)
        s.floated(70, on: nil)
        XCTAssertEqual(s.over, 70)
        XCTAssertEqual(told, 1)
        answers["page"] = ["ok": true, "page": ["key": "thisweek", "title": "This week", "blocks": []]]
        s.press(.page("thisweek"), on: nil)
        XCTAssertEqual(s.over, 0, "the page over it has none")
        XCTAssertEqual(told, 2)
        s.stackIs([])
        XCTAssertEqual(s.over, 70)
        answers["page"] = ["ok": true, "page": ["key": "day:2026-12-22", "title": "Tuesday", "card": true, "blocks": []]]
        s.press(.page("day:2026-12-22"), on: nil)
        XCTAssertEqual(s.over, 0, "the card lies over it")
    }

    /// Nothing of the owner's: a sport's name is one, a day is another.
    func testTheReportNamesNoSportAndNoDay() throws {
        let s = try store(Self.json { o in
            var places = o["places"]!.array!
            places.append(["id": "sport:Judo", "name": "Judo", "first": "sport:Judo", "pages": [["id": "sport:Judo", "title": "Judo", "blocks": []]]])
            o["places"] = .array(places)
        })
        s.head(.day("2026-12-23"))
        func main() throws -> [String: Any] { try XCTUnwrap(s.describe()["main"] as? [String: Any]) }
        XCTAssertEqual(try main()["day"] as? String, "another")
        s.head(.place("sport:Judo"))
        XCTAssertEqual(try main()["place"] as? String, "sport")
        XCTAssertEqual(try main()["day"] as? String, "none")
        let all = "\(s.describe())"
        XCTAssertFalse(all.contains("Judo") || all.contains("2026-12"), all)
    }
}
#endif
