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
    /// What the page answers a read, by what is read ("page"), or by that and its key ("form:run"); none: stale.
    private var answers: [String: JSONValue] = [:]
    /// What it says to a save or a fill, the oldest first (none: {ok: true}); `owed` instead while the answers are held back.
    private var says: [JSONValue] = []
    private var hold = false
    private var owed: [(JSONValue) -> Void] = []
    private var formed = 0
    /// Each time the form came or went: whether the list came back under the finger by the owner's own hand.
    private var backs: [Bool] = []

    private func store(_ json: JSONValue = LogStoreTests.json()) throws -> ProgressStore {
        let s = ProgressStore(tab: .log)
        s.hooks.ask = { [weak self] intent, done in
            if case .logAt(let place, let day, let path, let form) = intent {
                self?.ats.append(([place, day].compactMap { $0 } + (path ?? []) + (form.map { ["form", $0] } ?? [])).joined(separator: " "))
                return done(self?.atAnswer ?? .notLinked)
            }
            self?.asked.append(intent)
            let answer = { (json: JSONValue?) in done(.answered(json.map { .done(IntentReply(json: $0)) } ?? .refused("stale"))) }
            if self?.hold == true { return self!.owed.append(answer) }
            guard case .logRead(let what, let key, _, _) = intent else { return answer(["ok": true]) }
            answer(self?.answers[what + ":" + key] ?? self?.answers[what])
        }
        s.hooks.said = { [weak self] intent, done in
            self?.asked.append(intent)
            let answer = { (json: JSONValue) in
                let reply = IntentReply(json: json)
                if json == "timeout" { done(.answered(.failed(.timeout)), nil) } else { done(.answered(IntentOutcome.classify(reply: reply)), reply) }
            }
            if self?.hold == true { self?.owed.append(answer) } else { answer(self?.says.isEmpty == false ? self!.says.removeFirst() : ["ok": true]) }
        }
        s.hooks.formed = { [weak self] back in
            self?.formed += 1
            self?.backs.append(back)
        }
        s.forms.checkSeconds = 0.02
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

    // MARK: Forms

    /// A form as the page describes it (typed by hand), in the page's answer.
    private func form(_ name: String, _ change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> JSONValue {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/log/typed/form-\(name).json")
        var o = try XCTUnwrap(JSONText.parse(utf8: Data(contentsOf: file)).object)
        change(&o)
        return ["ok": true, "form": .object(o)]
    }

    private func rest(_ seconds: TimeInterval = 0.08) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    /// What stands in the form on the glass.
    private func words(_ s: ProgressStore, _ field: String) -> String { s.form.flatMap { s.glass.drafts[$0.key]?[field].text } ?? "no form" }

    /// A run's form up, from its place.
    private func run(_ s: ProgressStore) throws {
        answers["form:run"] = try form("run")
        s.head(.place("run"))
        s.press(.form("run"), on: nil)
        XCTAssertEqual(s.form?.key, "run")
    }

    /// The page is asked for the form, it comes up as described, and the page hears that it is on the glass and that it went.
    func testAFormIsReadAndComesUp() throws {
        let s = try store()
        s.head(.place("run"))
        s.press(.form("run"), on: nil)
        XCTAssertNil(s.form, "none to be had")
        XCTAssertEqual(toasts, [ProgressStore.notOpened])
        answers["form:weight"] = try form("weight")
        hold = true
        s.press(.form("weight"), on: nil)
        s.press(.form("weight"), on: nil)
        XCTAssertEqual(asked.suffix(2), [.logRead(what: "form", key: "run", fields: nil, text: nil), .logRead(what: "form", key: "weight", fields: nil, text: nil)], "read once")
        XCTAssertEqual(formed, 0)
        owed.removeFirst()(answers["form:weight"]!)
        hold = false
        XCTAssertEqual(s.form?.form.title, "Log my weight")
        XCTAssertEqual(s.form?.state.live, s.form?.form.live)
        XCTAssertNotNil(s.form?.state.live)
        XCTAssertEqual(words(s, "weight"), "180.4", "what the page put in it")
        XCTAssertEqual(formed, 1)
        XCTAssertEqual(ats.last, "run form weight")
        s.press(.form("weight"), on: nil)
        XCTAssertEqual(asked.count, 2, "it is up")
        s.formActions.cancel()
        XCTAssertNil(s.form)
        XCTAssertEqual(formed, 2)
        XCTAssertEqual(ats.last, "run")
        // a visit of the page's is on: nothing of the iPhone's comes up over it
        s.visit(true)
        s.press(.form("weight"), on: nil)
        s.openForm("weight", pressed: false)
        XCTAssertNil(s.form)
        XCTAssertEqual(asked.count, 2)
    }

    /// The line under the figures is asked for once the keys rest, with everything as it stands, and an answer to older
    /// words says nothing.
    func testTheLineUnderTheFiguresFollowsWhatIsTyped() throws {
        let s = try store()
        try run(s)
        XCTAssertNil(s.form?.state.live)
        let n = asked.count
        s.formActions.type(.text("28"), "time")
        s.formActions.type(.text("2830"), "time")
        XCTAssertEqual(asked.count, n, "not at every key")
        hold = true
        rest()
        XCTAssertEqual(asked.count, n + 1, "once")
        guard case .logRead("check", "run", let fields?, nil) = asked.last else { return XCTFail("\(String(describing: asked.last))") }
        XCTAssertEqual(fields["time"], "28:30", "as a clock")
        XCTAssertEqual(fields["km"], "5")
        XCTAssertEqual(fields["date"], "2026-12-21")
        XCTAssertEqual(fields["notes"], "")
        s.formActions.type(.text("5,2"), "km")
        owed.removeFirst()(["ok": true, "live": "5:42 per km"])
        XCTAssertNil(s.form?.state.live, "of the words before")
        rest()
        guard case .logRead("check", "run", let next?, nil) = asked.last else { return XCTFail("\(String(describing: asked.last))") }
        XCTAssertEqual(next["km"], "5.2", "with a point")
        owed.removeFirst()(["ok": true, "live": "5:29 per km, 1 s faster than your goal"])
        XCTAssertEqual(s.form?.state.live, "5:29 per km, 1 s faster than your goal")
        s.formActions.type(.text(""), "time")
        rest()
        owed.removeFirst()(["ok": true, "live": ""])
        XCTAssertNil(s.form?.state.live, "nothing to say")
        // the same again is no key
        s.formActions.type(.text(""), "time")
        rest()
        XCTAssertTrue(owed.isEmpty)
    }

    /// Save sends all of it with a nonce that stays until it is filed; what the page finds wrong is said at its field, each
    /// time anew, and every word stays. Filed, the form and its words go.
    func testSaving() throws {
        let s = try store()
        try run(s)
        s.formActions.type(.text("Canal path"), "notes")
        s.formActions.type(.text(""), "km")
        hold = true
        s.formActions.save()
        s.formActions.save()
        guard case .logSave("run", let fields, let nonce) = asked.last else { return XCTFail("\(String(describing: asked.last))") }
        XCTAssertEqual(asked.filter { $0.name == "log.save" }.count, 1, "once while it is on its way")
        XCTAssertEqual(fields["notes"], "Canal path")
        XCTAssertFalse(nonce.isEmpty)
        XCTAssertEqual(s.form?.state.saving, true)
        s.formActions.type(.text("9"), "km")
        XCTAssertEqual(words(s, "km"), "", "what is on its way is what is saved")
        rest()
        XCTAssertEqual(owed.count, 1, "and no line is asked for meanwhile")
        owed.removeFirst()(["ok": false, "error": "invalid", "field": "km", "text": "How far was it?"])
        hold = false
        XCTAssertEqual(s.form?.state, LogFormState(live: nil, fault: .init(field: "km", text: "How far was it?", n: 1), saving: false, filling: false))
        XCTAssertEqual(words(s, "notes"), "Canal path")
        says = [["ok": false, "error": "invalid", "field": "km", "text": "How far was it?"],
                ["ok": false, "error": "failed", "text": "There is no room left to save this."], "timeout", ["ok": false, "error": "off"]]
        var faults: [LogFormState.Fault?] = []
        for _ in says {
            s.formActions.save()
            faults.append(s.form?.state.fault)
            XCTAssertEqual(s.form?.state.saving, false)
        }
        XCTAssertEqual(faults, [.init(field: "km", text: "How far was it?", n: 2), .init(field: nil, text: "There is no room left to save this.", n: 3),
                                .init(field: nil, text: SettingsStore.notThrough, n: 4), .init(field: nil, text: SettingsStore.notThrough, n: 5)])
        let saves = asked.compactMap { i -> String? in if case .logSave(_, _, let n) = i { return n } else { return nil } }
        XCTAssertEqual(Set(saves), [nonce], "the same log, however often it is sent")
        XCTAssertEqual(saves.count, 5)
        XCTAssertEqual(words(s, "notes"), "Canal path")
        let n = formed
        s.formActions.save()
        XCTAssertNil(s.form, "filed")
        XCTAssertNil(s.glass.drafts["run"])
        XCTAssertEqual(formed, n + 1)
        XCTAssertEqual(ats.last, "run")
        XCTAssertTrue(toasts.isEmpty, "the page says what was saved")
        // the next one is another log
        s.press(.form("run"), on: nil)
        XCTAssertEqual(words(s, "notes"), "")
        s.formActions.save()
        guard case .logSave(_, _, let other) = asked.last else { return XCTFail() }
        XCTAssertNotEqual(other, nonce)
        // no line of the store's holds a word that was typed
        let all = "\(s.describe()) \(s.events)"
        XCTAssertFalse(all.contains("Canal") || all.contains("How far"), all)
    }

    /// Filed after its sheet went: the words go all the same, and nothing is said into a form that is not there.
    func testAnAnswerAfterTheSheetWent() throws {
        for answer in [["ok": true], ["ok": false, "error": "invalid", "field": "km", "text": "How far was it?"]] as [JSONValue] {
            let s = try store()
            try run(s)
            s.formActions.type(.text("Canal path"), "notes")
            hold = true
            s.formActions.save()
            s.visit(true)
            XCTAssertNil(s.form)
            owed.removeFirst()(answer)
            hold = false
            XCTAssertEqual(s.glass.drafts["run"] == nil, answer == ["ok": true])
            XCTAssertNil(s.form)
        }
    }

    /// Whatever takes the Log's screen away closes the form and keeps what was typed; Cancel lets it go, and so does a
    /// form nobody typed into. A model or another document changes nothing in it.
    func testWhatClosesAFormKeepsItsWords() throws {
        let ways: [(String, (ProgressStore) -> Void)] = [
            ("a drag", { $0.formDragged() }), ("the page's tab", { $0.native(false); $0.native(true) }), ("another tab", { $0.left() }),
            ("a visit", { $0.visit(true); $0.visit(false) }), ("a workout", { $0.native(false); $0.takenBack(); $0.native(true) }),
        ]
        for (way, go) in ways {
            let s = try store()
            try run(s)
            s.formActions.type(.text("Canal path"), "notes")
            s.apply(try LogModel(json: Self.json(rev: 2)))
            s.documentGone(keep: true)
            s.apply(try LogModel(json: Self.json(boot: "b2")))
            XCTAssertEqual(words(s, "notes"), "Canal path", "a model, another document")
            XCTAssertEqual(ats.last, "run form run", "which hears it is up")
            let n = formed, lines = asked.count
            go(s)
            XCTAssertNil(s.form, way)
            XCTAssertEqual(formed, n + 1, way)
            XCTAssertEqual(backs.last, way == "a drag", "\(way): only the owner's own hand gives the list back to the finger")
            rest()
            XCTAssertFalse(asked.suffix(from: lines).contains { $0.arguments["what"] == "check" }, "\(way): no line for a form that went")
            s.head(.place("run"))
            s.press(.form("run"), on: nil)
            XCTAssertEqual(words(s, "notes"), "Canal path", way)
            XCTAssertEqual(words(s, "km"), "5", "\(way): and the form's own")
            rest()
            XCTAssertEqual(asked.last?.name, "log.read", "\(way): its line is asked for, of the words that stand in it")
            s.formActions.cancel()
            XCTAssertNil(s.glass.drafts["run"], way)
            s.press(.form("run"), on: nil)
            s.formDragged()
            XCTAssertNil(s.glass.drafts["run"], "\(way): nothing typed, nothing kept")
        }
        // torn down, nothing is left of any of it
        let s = try store()
        try run(s)
        s.formActions.type(.text("Canal path"), "notes")
        s.tearDown()
        XCTAssertNil(s.form)
        XCTAssertTrue(s.glass.drafts.isEmpty)
    }

    /// Another type of activity is another form: its own fields, the words the two share kept, under one nonce. Its words are
    /// found again from the button that first opened it.
    func testAnotherTypeOfActivity() throws {
        let s = try store()
        answers["form:activity:Pickleball"] = try form("activity")
        answers["form:activity:CrossFit"] = try form("crossfit")
        s.press(.form("activity:Pickleball"), on: nil)
        s.formActions.type(.text("90"), "minutes")
        s.formActions.type(.text("Anna"), "f:Partner")
        says = [["ok": false, "error": "invalid", "field": "minutes", "text": "How long was it?"]]
        s.formActions.save()
        s.formActions.type(.text("Judo"), "type")
        XCTAssertEqual(asked.last, .logRead(what: "form", key: "activity:Judo", fields: nil, text: nil))
        XCTAssertEqual(s.form?.key, "activity:Pickleball", "none to be had")
        XCTAssertEqual(words(s, "type"), "Pickleball")
        XCTAssertEqual(s.form?.state.fault, .init(field: nil, text: ProgressStore.notOpened, n: 2), "said in the form: a toast would lie under its sheet")
        XCTAssertTrue(toasts.isEmpty)
        hold = true
        s.formActions.type(.text("CrossFit"), "type")
        XCTAssertEqual(words(s, "type"), "CrossFit", "chosen at once")
        s.formActions.save()
        XCTAssertEqual(owed.count, 1, "nothing is saved between two forms")
        owed.removeFirst()(answers["form:activity:CrossFit"]!)
        hold = false
        XCTAssertEqual(s.form?.key, "activity:CrossFit")
        XCTAssertNil(s.form?.state.fault)
        // only what was typed is held here: what else goes from one type to the next is the draft's own rule
        XCTAssertEqual([words(s, "type"), words(s, "minutes")], ["CrossFit", "90"])
        XCTAssertNil(s.glass.drafts["activity:Pickleball"])
        XCTAssertEqual(ats.last, "workout 2026-12-21 form activity:CrossFit")
        s.formActions.save()
        let saves = asked.compactMap { i -> String? in if case .logSave(let key, _, let n) = i { return key + " " + n } else { return nil } }
        XCTAssertEqual(saves.map { $0.split(separator: " ")[0] }, ["activity:Pickleball", "activity:CrossFit"])
        XCTAssertEqual(Set(saves.map { $0.split(separator: " ")[1] }).count, 1, "one log")
        // back to its own type while the other one's form is on its way
        s.press(.form("activity:Pickleball"), on: nil)
        s.formActions.type(.text("60"), "minutes")
        hold = true
        s.formActions.type(.text("CrossFit"), "type")
        s.formActions.type(.text("Pickleball"), "type")
        owed.removeFirst()(answers["form:activity:CrossFit"]!)
        hold = false
        XCTAssertEqual(s.form?.key, "activity:Pickleball")
        // changed, dragged away, and opened again by the button it was opened with
        s.formActions.type(.text("CrossFit"), "type")
        s.formDragged()
        s.press(.form("activity:Pickleball"), on: nil)
        XCTAssertEqual(s.form?.key, "activity:CrossFit")
        XCTAssertEqual(words(s, "minutes"), "60")
        s.formActions.cancel()
        s.press(.form("activity:Pickleball"), on: nil)
        XCTAssertEqual(s.form?.key, "activity:Pickleball", "let go, it is its own again")
    }

    /// "Describe it": the words go to the page with what stands in the form, what it found goes into the fields, and what
    /// it could not do is said at the field.
    func testDescribeIt() throws {
        let s = try store()
        answers["form:activity:CrossFit"] = try form("crossfit")
        answers["form:activity:Pickleball"] = try form("activity")
        s.press(.form("activity:CrossFit"), on: nil)
        s.formActions.type(.text("Felt strong"), "notes")
        says = [["ok": true, "fields": ["minutes": "7", "f:Workout": "Fran", "f:Gone": "x", "describe": "x"]]]
        hold = true
        s.formActions.fill("Fran in 6:40")
        s.formActions.fill("Fran in 6:40")
        hold = false
        XCTAssertEqual(s.form?.state.filling, true)
        guard case .logRead("fill", "activity:CrossFit", let fields?, "Fran in 6:40") = asked.last else { return XCTFail("\(String(describing: asked.last))") }
        XCTAssertEqual(asked.filter { $0.arguments["what"] == "fill" }.count, 1, "once while it reads")
        XCTAssertEqual(fields["notes"], "Felt strong")
        owed.removeFirst()(says.removeFirst())
        XCTAssertEqual(s.form?.state.filling, false)
        XCTAssertEqual([words(s, "minutes"), words(s, "f:Workout"), words(s, "notes"), words(s, "describe")], ["7", "Fran", "Felt strong", ""])
        XCTAssertEqual(s.form.flatMap { s.glass.drafts[$0.key]?.touched.contains("minutes") }, true, "as if typed")
        rest()
        XCTAssertEqual(asked.last?.arguments["what"], "check")
        says = [["ok": false, "error": "failed", "text": "Nothing found to fill in. Add a duration or a detail."], ["ok": false, "error": "stale"]]
        s.formActions.fill("x")
        XCTAssertEqual(s.form?.state.fault, .init(field: "describe", text: "Nothing found to fill in. Add a duration or a detail.", n: 1))
        s.formActions.fill("x")
        XCTAssertEqual(s.form?.state.fault, .init(field: "describe", text: SettingsStore.notThrough, n: 2))
        // an answer for the form that was there before
        hold = true
        s.formActions.fill("An hour")
        let late = owed.removeFirst()
        hold = false
        s.formActions.type(.text("Pickleball"), "type")
        XCTAssertEqual(s.form?.key, "activity:Pickleball")
        late(["ok": true, "fields": ["minutes": "60"]])
        XCTAssertEqual(words(s, "minutes"), "7", "what was typed went along, and nothing came after it")
        XCTAssertEqual(s.form?.state.filling, false)
        let all = "\(s.describe()) \(s.events)"
        XCTAssertFalse(all.contains("Fran") || all.contains("Felt"), all)
    }

    /// A link in a form: the form goes, the page's screen comes, and when that has gone the form is there again with its
    /// words. A screen of the page's that the form did not ask for closes it for good.
    func testALinkInAFormGivesItBackAfterItsVisit() throws {
        let s = try store()
        answers["form:activity:Pickleball"] = try form("activity")
        s.press(.form("activity:Pickleball"), on: nil)
        s.formActions.type(.text("90"), "minutes")
        s.formActions.open(.open("fields:Pickleball", args: nil))
        XCTAssertNil(s.form, "the sheet first")
        XCTAssertEqual(asked.last, .logOpen(id: "fields:Pickleball", args: nil))
        s.visit(true)
        let n = asked.count
        s.visit(false)
        XCTAssertEqual(asked.suffix(from: n).first, .logRead(what: "form", key: "activity:Pickleball", fields: nil, text: nil), "read anew: its fields may be others")
        XCTAssertEqual(s.form?.key, "activity:Pickleball")
        XCTAssertEqual(words(s, "minutes"), "90")
        // not its own
        s.visit(true)
        XCTAssertNil(s.form)
        s.visit(false)
        XCTAssertNil(s.form, "the page's own sheet gives nothing back")
        XCTAssertEqual(s.glass.drafts["activity:Pickleball"]?["minutes"].text, "90")
        // no screen came of it
        s.press(.form("activity:Pickleball"), on: nil)
        let ask = s.hooks.ask
        s.hooks.ask = { intent, done in if case .logOpen = intent { done(.answered(.refused("stale"))) } else { ask(intent, done) } }
        s.formActions.open(.open("fields:Pickleball", args: nil))
        XCTAssertEqual(s.form?.key, "activity:Pickleball", "there again")
        XCTAssertEqual(toasts, [ProgressStore.notOpened])
        // one that came long after is another's
        s.hooks.ask = ask
        s.formActions.open(.open("fields:Pickleball", args: nil))
        s.forms.back?.at = Date(timeIntervalSinceNow: -10)
        s.visit(true)
        s.visit(false)
        XCTAssertNil(s.form)
    }

    /// A route's form comes up over its place, once.
    func testARoutesForm() throws {
        answers["form:run"] = try form("run")
        let s = try store()
        s.apply(try routed(["place": "run", "path": [], "form": "run", "n": 1]))
        XCTAssertEqual(glass(s), "run/run")
        XCTAssertEqual(s.form?.key, "run")
        XCTAssertEqual(ats.last, "run form run")
        s.formActions.cancel()
        s.apply(try routed(["place": "run", "path": [], "form": "run", "n": 1], rev: 3))
        XCTAssertNil(s.form, "followed already")
    }

    // MARK: What a sheet of the page's leaves behind

    /// Two notices of one kind share an id: once the one that was pressed has made way for the next, the same press again
    /// is for something that has just come under the finger. Other blocks changing leave it what it was.
    func testANoticeThatTookAnothersPlaceIsNotPressedByTheSameTap() throws {
        func model(_ rev: Int, _ title: String?) throws -> LogModel {
            try LogModel(json: Self.json(rev: rev) { o in
                var places = o["places"]!.array!, first = places[0].object!, pages = first["pages"]!.array!, page = pages[0].object!
                var blocks = page["blocks"]!.array!
                if let title {
                    let i = try! XCTUnwrap(blocks.firstIndex { $0["kind"] == "notice" })
                    var block = blocks[i].object!, notices = block["notices"]!.array!, notice = notices[0].object!
                    notice["title"] = .string(title)
                    notices[0] = .object(notice)
                    block["notices"] = .array(notices)
                    blocks[i] = .object(block)
                } else {
                    blocks.removeLast()
                }
                page["blocks"] = .array(blocks)
                pages[0] = .object(page)
                first["pages"] = .array(pages)
                places[0] = .object(first)
                o["places"] = .array(places)
            })
        }
        let s = try store()
        s.restSeconds = 60
        let tap = ProgressTap.act("notice:progression.quiet", value: nil)
        s.press(tap, on: nil)
        s.apply(try model(2, nil))
        s.press(tap, on: nil)
        XCTAssertEqual(asked.count, 2, "the notice is the one that was pressed")
        s.apply(try model(3, "Bench Press is ready for 5 lb more"))
        s.press(tap, on: nil)
        XCTAssertEqual(asked.count, 2, "another one stands there")
        s.restSeconds = 0
        s.press(tap, on: nil)
        XCTAssertEqual(asked.count, 3, "after a moment it is pressed as any")
    }

    /// The same on a page: the list of notices moves up under the finger when its answer comes.
    func testAPagesOwnBlocksCountAsNewUnderTheFinger() throws {
        func page(_ ids: [String]) -> JSONValue {
            ["ok": true, "page": ["key": "notices", "title": "For you", "blocks": [["kind": "notice", "id": "notice", "notices": .array(ids.map {
                ["id": .string($0), "title": .string("About " + $0), "quiet": ["title": "Not now", "tap": ["act": .string("notice:\($0).quiet")]]]
            })]]]]
        }
        let s = try store()
        answers["page"] = page(["progression", "carry"])
        s.press(.page("notices"), on: nil)
        s.restSeconds = 60
        s.press(.act("notice:progression.quiet", value: nil), on: "notices")
        answers["page"] = page(["carry"])
        s.visit(true)
        s.visit(false)
        XCTAssertEqual(s.opened("notices")?.page?.blocks.count, 1)
        let n = asked.count
        s.press(.act("notice:carry.quiet", value: nil), on: "notices")
        XCTAssertEqual(asked.count, n, "the next one came under the finger")
    }

    /// Share, then the editor: the picture drawn before it may be of the log as it was. It is asked for anew once the editor
    /// has closed, and the one from before is never read.
    func testAWorkoutsPictureIsAskedForAnewAfterAnEditor() throws {
        func picture(_ rev: Int) throws -> LogModel { try LogModel(json: Self.json(rev: rev) { $0["picture"] = ["what": "workout", "key": "7", "state": "ready"] }) }
        let s = try store()
        let share = Intent.logShare(what: "workout", key: "7")
        s.press(.share(what: .workout, key: "7"), on: nil)
        s.press(.open("edit:session:7:2026-12-21", args: nil), on: nil)
        s.visit(true)
        s.apply(try picture(2))
        XCTAssertEqual(asked, [share, .logOpen(id: "edit:session:7:2026-12-21", args: nil)], "not read under the editor")
        hold = true
        s.visit(false)
        XCTAssertEqual(asked.last, share, "asked for anew")
        XCTAssertEqual(asked.count, 3)
        s.apply(try picture(3))
        XCTAssertEqual(asked.count, 3, "the page's word on the one from before")
        owed.removeFirst()(["ok": true])
        hold = false
        s.apply(try LogModel(json: Self.json(rev: 4)))
        answers["picture"] = ["ok": true, "png": .string(Data([2]).base64EncodedString())]
        s.apply(try picture(5))
        XCTAssertEqual(asked.last, .logRead(what: "picture", key: "workout:7", fields: nil, text: nil))
        XCTAssertEqual(shared, ["log.png"], "once")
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
