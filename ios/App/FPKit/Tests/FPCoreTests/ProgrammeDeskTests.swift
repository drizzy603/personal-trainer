import Foundation
import XCTest
@testable import FPCore

/// The programme on the glass (build 69): which press counts, what it asks of the page, and what each answer does, in every order
/// the answers can come in. What the page answers is the page's own (`Fixtures/programme`).
final class ProgrammeDeskTests: XCTestCase {
    private typealias Desk = ProgrammeDesk
    private var desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
    private var now = Date(timeIntervalSince1970: 1000)
    private let bench = "3/Push/Bench Press", press = "3/Push/Overhead Press", key = "1791280800000:2026-10-06"

    override func setUp() {
        desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
        now = Date(timeIntervalSince1970: 1000)
    }

    // MARK: The page

    private struct NothingOfTheKind: Error {}

    /// What a read is answered with.
    private func reply(_ what: String, _ file: String) throws -> Desk.Answer { .ok(.object(["ok": true, what: try FixtureFiles.json("programme/\(file).json")])) }

    /// The one intent among the orders and who asked for it.
    private func asked(_ orders: [Desk.Order], file: StaticString = #filePath, line: UInt = #line) throws -> (Intent, Desk.Source) {
        XCTAssertEqual(orders.count, 1, "\(orders)", file: file, line: line)
        guard case .ask(let intent, let source)? = orders.first else { throw NothingOfTheKind() }
        return (intent, source)
    }

    private func after(_ seconds: Double) { now = now.addingTimeInterval(seconds) }

    /// The screen up and its programme read.
    private func open() throws {
        let orders = desk.shown()
        XCTAssertEqual(orders.first, .ask(.programmeAt(key: desk.place.key), .quiet))
        let (_, source) = try asked(Array(orders.dropFirst()))
        let what = desk.place.key.hasPrefix("pg:log") ? "log" : "plan"
        XCTAssertEqual(desk.answered(source, try reply(what, what), now: now), [])
        after(1)
    }

    /// An exercise open, with the file the page answers.
    private func lift(_ key: String, _ file: String) throws {
        let (intent, source) = try asked(desk.press(.lift(key), now: now))
        XCTAssertEqual(intent, .programmeRead(what: "lift", key: key, fields: nil, text: nil))
        XCTAssertNil(desk.lift?.read, "its numbers are on the way")
        XCTAssertEqual(desk.answered(source, try reply("lift", file), now: now), [])
        after(1)
    }

    // MARK: Coming and going

    func testTheScreenComesUpOnThisWeekAndToday() throws {
        try open()
        XCTAssertEqual([desk.week, desk.plan?.now], [3, 3])
        XCTAssertEqual(desk.day, "Push")
        XCTAssertEqual(desk.shownDay?.rows.count, 4)
        XCTAssertEqual(desk.gone(), [.ask(.programmeAt(key: ""), .quiet)])
        XCTAssertEqual(desk.moved(logs: 8), [], "it stands on no stack: nothing is asked for it")
    }

    func testAKeyOfADayOpensThere() throws {
        desk = Desk(place: .plan(week: 5, day: "Pull"), seed: "s", logs: 7)
        try open()
        XCTAssertEqual(desk.week, 5)
        XCTAssertEqual(desk.shownDay?.id, "Pull")
        // a week the programme has not: this one
        desk = Desk(place: .plan(week: 40, day: "Pull"), seed: "s", logs: 7)
        try open()
        XCTAssertEqual([desk.week], [3])
        XCTAssertEqual(desk.day, "Push")
    }

    func testAnotherWeekAndDayAskNothing() throws {
        try open()
        XCTAssertEqual(desk.press(.week(11), now: now), [])
        XCTAssertEqual(desk.press(.day("Pull"), now: now), [])
        XCTAssertEqual(desk.week, 11)
        XCTAssertEqual(desk.shownDay?.name, "Pull")
        XCTAssertEqual(desk.press(.week(13), now: now), [])
        XCTAssertEqual(desk.week, 11, "there is no week 13")
    }

    /// The week it is moves on; the one somebody looks at stays.
    func testTheWeekThatIsFollowed() throws {
        func turned() throws -> Desk.Answer {
            var o = try XCTUnwrap(FixtureFiles.json("programme/plan.json").object)
            o["now"] = 4
            return .ok(.object(["ok": true, "plan": .object(o)]))
        }
        for looked in [3, 7] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            _ = desk.press(.week(looked), now: now)
            let (_, source) = try asked(desk.again())
            _ = desk.answered(source, try turned(), now: now)
            XCTAssertEqual(desk.week, looked == 3 ? 4 : 7)
        }
    }

    /// Off takes the screen along whatever is under way, and so does a programme or a workout that is no more.
    func testWhatTakesTheScreenAway() throws {
        for code in ["off", "stale"] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            let (_, source) = try asked(Array(desk.shown().dropFirst()))
            XCTAssertEqual(desk.answered(source, .refused(code, field: nil, words: nil), now: now), [.leave], code)
        }
        XCTAssertEqual(desk.answered(.quiet, .refused("off", field: nil, words: nil), now: now), [.leave])
        for none in [Desk.Answer.refused("bad-args", field: nil, words: nil), .refused("stale", field: nil, words: nil), .failed] { XCTAssertEqual(desk.answered(.quiet, none, now: now), [], "nobody pressed anything") }
    }

    // MARK: Another place in its day

    private var shown: [String] { desk.shownDay?.rows.map(\.exercise.title) ?? [] }
    private let order = ["Bench Press", "Cable Fly", "Triceps Pushdown", "Overhead Press"]
    private let pairFirst = ["Cable Fly", "Triceps Pushdown", "Bench Press", "Overhead Press"]

    /// What was let go stands there at once, and stays there until the page's own order comes.
    func testAnExerciseIsTakenToAnotherPlace() throws {
        try open()
        XCTAssertEqual(shown, order)
        XCTAssertTrue(desk.movable)
        let (intent, source) = try asked(desk.press(.place(from: 1, to: 0), now: now))
        guard case .programmeAct("place:3/Push/Cable Fly", "0", nil, _) = intent else { return XCTFail("\(intent)") }
        XCTAssertEqual(shown, pairFirst)
        XCTAssertFalse(desk.movable, "one after the other")
        XCTAssertEqual(desk.press(.place(from: 0, to: 2), now: now), [])
        XCTAssertEqual(shown, pairFirst)
        // another day and another week have their own order
        _ = desk.press(.week(4), now: now)
        XCTAssertEqual(shown, order)
        _ = desk.press(.week(3), now: now)
        let pull = desk.plan?.week(3)?.days.first { $0.id == "Pull" }
        _ = desk.press(.day("Pull"), now: now)
        XCTAssertEqual(desk.shownDay, pull)
        _ = desk.press(.day("Push"), now: now)

        let (again, reads) = try asked(desk.answered(source, .ok(.object(["ok": true])), now: now))
        XCTAssertEqual(again, .programmeRead(what: "plan", key: "", fields: nil, text: nil))
        XCTAssertEqual(shown, pairFirst, "the newer programme is on its way")
        // the page's own order, whatever it is
        XCTAssertEqual(desk.answered(reads, try reply("plan", "plan"), now: now), [])
        XCTAssertEqual(shown, order)
        XCTAssertTrue(desk.movable)
    }

    /// It is named by its first exercise, wherever the pair before it puts it among the rows; one alone has nowhere to go.
    func testWhichOneIsMoved() throws {
        try open()
        guard case .programmeAct("place:3/Push/Overhead Press", "0", nil, _) = try asked(desk.press(.place(from: 2, to: 0), now: now)).0 else { return XCTFail("the last one") }
        XCTAssertEqual(shown, ["Overhead Press", "Bench Press", "Cable Fly", "Triceps Pushdown"])

        var o = try XCTUnwrap(FixtureFiles.json("programme/plan.json").object)
        guard case .array(var weeks)? = o["weeks"], var week = weeks[2].object, case .array(var days)? = week["days"], var push = days[0].object, case .array(let rows)? = push["rows"] else { return XCTFail("a day") }
        push["rows"] = .array([rows[0]])
        days[0] = .object(push)
        week["days"] = .array(days)
        weeks[2] = .object(week)
        o["weeks"] = .array(weeks)
        desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
        _ = desk.answered(try asked(Array(desk.shown().dropFirst())).1, .ok(.object(["ok": true, "plan": .object(o)])), now: now)
        XCTAssertEqual(shown, ["Bench Press"])
        XCTAssertFalse(desk.movable)
    }

    /// What the page said before it heard of the move does not take it back.
    func testAnOlderAnswerLeavesItWhereItWasPut() throws {
        try open()
        let (_, older) = try asked(desk.again())
        let (_, source) = try asked(desk.press(.place(from: 1, to: 0), now: now))
        XCTAssertEqual(desk.answered(older, try reply("plan", "plan"), now: now), [])
        XCTAssertEqual(shown, pairFirst)
        XCTAssertEqual(desk.answered(source, .failed, now: now), [.failed])
        XCTAssertEqual(shown, order)
    }

    /// The finger has held the very thing it moves: no rest is asked of it, and none but the short one comes after it.
    func testAMoveIsNoSecondTap() throws {
        try open()
        XCTAssertEqual(desk.press(.lift(bench), now: now).count, 1)
        _ = desk.press(.close, now: now.addingTimeInterval(1))
        now = now.addingTimeInterval(1.01)
        let (_, source) = try asked(desk.press(.place(from: 0, to: 1), now: now))
        _ = desk.answered(source, .ok(.object(["ok": true])), now: now)
        XCTAssertEqual(desk.press(.lift(bench), now: now.addingTimeInterval(0.3)), [])
        XCTAssertEqual(desk.press(.lift(bench), now: now.addingTimeInterval(0.36)).count, 1)
    }

    /// What the tools ask of it: how many presses counted, whether an answer is on its way, whether the screen lies still.
    func testWhatCountedAndWhatIsOnItsWay() throws {
        XCTAssertFalse(desk.waits)
        _ = desk.shown()
        XCTAssertTrue(desk.waits, "the programme is being read")
        setUp()
        try open()
        XCTAssertFalse(desk.waits)
        XCTAssertEqual(desk.presses, 0)
        _ = desk.press(.week(5), now: now)
        XCTAssertEqual(desk.presses, 1, "another week is on the glass, though nothing is asked")
        _ = desk.press(.week(5), now: now)
        XCTAssertEqual(desk.presses, 1, "the same week again is nothing")
        _ = desk.press(.week(3), now: now)
        let (_, read) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(desk.presses, 3)
        XCTAssertTrue(desk.waits)
        XCTAssertEqual([desk.rests(now.addingTimeInterval(0.34)), desk.rests(now.addingTimeInterval(0.36))], [true, false])
        _ = desk.press(.lift(press), now: now.addingTimeInterval(0.2))
        XCTAssertEqual(desk.presses, 3, "too early")
        _ = desk.answered(read, try reply("lift", "lift"), now: now)
        XCTAssertFalse(desk.waits)
        after(1)
        _ = desk.press(.save, now: now)
        XCTAssertEqual(desk.presses, 3, "nothing is typed")
        _ = desk.type("180", .load)
        _ = desk.press(.save, now: now)
        XCTAssertEqual(desk.presses, 4)
        XCTAssertTrue(desk.waits, "it is being saved")
        setUp()
        try open()
        _ = desk.press(.tap(.act("main:" + press, value: nil)), now: now)
        XCTAssertTrue(desk.waits, "nothing is read, and a press is at work")
    }

    /// Nothing came of it: it stands where it stood.
    func testAMoveThatComesToNothing() throws {
        let ends: [(Desk.Answer, [Desk.Order])] = [(.failed, [.failed]), (.refused("failed", field: nil, words: nil), []), (.refused("busy", field: nil, words: nil), []), (.refused("bad-args", field: nil, words: nil), [.failed]),
                                                   (.refused("invalid", field: nil, words: "No."), [.say("No.")])]
        for (end, orders) in ends {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            let (_, source) = try asked(desk.press(.place(from: 1, to: 0), now: now))
            XCTAssertEqual(shown, pairFirst)
            XCTAssertEqual(desk.answered(source, end, now: now), orders)
            XCTAssertEqual(shown, order, "\(end)")
            XCTAssertTrue(desk.movable)
        }
    }

    func testWhatCannotBeMoved() throws {
        XCTAssertFalse(desk.movable, "nothing is read yet")
        try open()
        XCTAssertEqual(desk.press(.place(from: 1, to: 1), now: now), [])
        XCTAssertEqual(desk.press(.place(from: 3, to: 0), now: now), [], "there are three places")
        XCTAssertEqual(desk.press(.place(from: 0, to: 3), now: now), [])
        _ = desk.press(.week(2), now: now)
        XCTAssertFalse(desk.movable, "that week is over")
        XCTAssertEqual(desk.press(.place(from: 1, to: 0), now: now), [])
        _ = desk.press(.week(3), now: now)
        _ = desk.press(.day("Arms"), now: now)
        XCTAssertFalse(desk.movable, "an empty day")
        _ = desk.press(.day("Push"), now: now)
        XCTAssertTrue(desk.movable)
        XCTAssertEqual(desk.press(.tap(.page("add:3/Push")), now: now).count, 1)
        XCTAssertFalse(desk.movable, "a list lies over the day")
        after(1)
        _ = desk.press(.close, now: now)
        XCTAssertTrue(desk.movable)
        after(1)
        _ = desk.press(.lift(bench), now: now)
        XCTAssertFalse(desk.movable, "its numbers lie over the day")
    }

    func testAFirstReadThatFailsCanBeTriedAgain() throws {
        for (place, what) in [(.plan(week: nil, day: nil), "plan"), (.log(key), "log")] as [(ProgrammePlace, String)] {
            desk = Desk(place: place, seed: "s", logs: 7)
            let (_, source) = try asked(Array(desk.shown().dropFirst()))
            XCTAssertEqual(desk.answered(source, .failed, now: now), [])
            XCTAssertTrue(desk.missing, what)
            let (_, second) = try asked(desk.again())
            XCTAssertEqual(desk.answered(second, try reply(what, what), now: now), [])
            XCTAssertFalse(desk.missing, what)
            // with something to show, a later one that fails changes nothing
            let (_, third) = try asked(desk.again())
            XCTAssertEqual(desk.answered(third, .failed, now: now), [])
            XCTAssertFalse(desk.missing, what)
            XCTAssertEqual([desk.plan != nil, desk.log != nil], [what == "plan", what == "log"])
        }
    }

    // MARK: Read again

    func testAChangeIsReadOnceItIsKnown() throws {
        XCTAssertEqual(desk.moved(logs: 6), [], "it is not on the glass yet: the first read is still to come")
        XCTAssertEqual(desk.moved(logs: 7), [])
        try open()
        XCTAssertEqual(desk.moved(logs: 7), [])
        let (intent, source) = try asked(desk.moved(logs: 8))
        XCTAssertEqual(intent, .programmeRead(what: "plan", key: "", fields: nil, text: nil))
        // three more while it is out are one more
        for n in 9...11 { XCTAssertEqual(desk.moved(logs: n), []) }
        let (_, second) = try asked(desk.answered(source, try reply("plan", "plan"), now: now))
        XCTAssertNotEqual(second, source)
        XCTAssertEqual(desk.answered(second, try reply("plan", "plan"), now: now), [])
        XCTAssertEqual(desk.moved(logs: 11), [], "nothing new since")
    }

    /// The page has it for itself again: its model says nothing of it any more, and the answer takes the screen along.
    func testThePieceIsSwitchedOff() throws {
        try open()
        let (_, source) = try asked(desk.moved(logs: nil))
        XCTAssertEqual(desk.answered(source, .refused("off", field: nil, words: nil), now: now), [.leave])
    }

    /// Another tab is in front: the page answers off for this one, and it stays where it is.
    func testBehindAnotherTab() throws {
        try open()
        try lift(bench, "lift")
        let (_, read) = try asked(desk.step(.load, 1, now: now))
        let (_, act) = try asked(desk.press(.save, now: now))
        desk.away()
        XCTAssertEqual(desk.answered(read, .refused("off", field: nil, words: nil), now: now), [])
        XCTAssertEqual(desk.answered(act, .refused("off", field: nil, words: nil), now: now), [])
        XCTAssertEqual(desk.moved(logs: 8), [], "nothing is asked meanwhile")
        XCTAssertEqual(desk.lift?.text(.load), "190", "what was typed is still there")
        // back in front: all of it is read again, the open exercise with what was typed
        let back: [Intent] = desk.shown().compactMap { if case .ask(let i, _) = $0 { return i } else { return nil } }
        XCTAssertEqual(back, [
            .programmeAt(key: "pg:plan"), .programmeRead(what: "plan", key: "", fields: nil, text: nil), .programmeRead(what: "lift", key: bench, fields: ["load": "190"], text: nil),
        ])
        // a press whose answer comes later is still settled, and one that came to nothing still said
        let (_, late) = try asked(desk.press(.save, now: now))
        _ = desk.gone()
        XCTAssertEqual(desk.answered(late, .failed, now: now), [.failed])
    }

    /// What lies on top and had no answer yet when the tab was left is asked for again.
    func testAListThatWasWaitedForIsAskedForAgain() throws {
        try open()
        _ = desk.press(.tap(.page("add:3/Push")), now: now)
        desk.away()
        XCTAssertEqual(desk.shown().last, .ask(.programmeRead(what: "choose", key: "add:3/Push", fields: nil, text: nil), .read(.choose, 4)))
        try openLog()
        let (_, source) = try asked(desk.press(.tap(.page("log:\(key)")), now: now))
        _ = desk.answered(source, try reply("choose", "choose-log"), now: now)
        after(1)
        _ = desk.press(.pick("Overhead Press"), now: now)
        desk.away()
        let back = desk.shown()
        XCTAssertEqual(back.last, .ask(.programmeRead(what: "log", key: key, fields: nil, text: "Overhead Press"), .read(.first, 5)))
        // what is there is there: the page under it alone is read again
        guard case .ask(_, let first)? = back.last else { throw NothingOfTheKind() }
        _ = desk.answered(first, try reply("log", "log-left-out"), now: now)
        desk.away()
        XCTAssertEqual(desk.shown().count, 2, "a set with its numbers")
        try openLog()
        let (_, list) = try asked(desk.press(.tap(.page("log:\(key)")), now: now))
        _ = desk.answered(list, try reply("choose", "choose-log"), now: now)
        desk.away()
        XCTAssertEqual(desk.shown().count, 2, "a list as it is asked for")
    }

    /// A list that has gone, however it went, with an answer still on its way: nobody is told what came of it.
    func testAListThatWentWaitsForNothing() throws {
        let ways: [(String, String, String, Desk.Press)] = [("closed", "add:3/Push", "choose-add", .close), ("pulled away", "add:3/Push", "choose-add", .dragged), ("added", "add:3/Push", "choose-found", .pick("press")),
                                                            ("another in its place", "swap:" + press, "choose", .pick("Arnold Press")), ("one for an empty day", "add:3/Arms", "", .pick("Preacher Curl")),
                                                            ("one that was left out", "log:\(key)", "choose-log", .pick("Overhead Press"))]
        for (way, page, file, press) in ways {
            desk = Desk(place: page.hasPrefix("log:") ? .log(key) : .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            let (_, source) = try asked(desk.press(.tap(.page(page)), now: now))
            let row: JSONValue = .object(["id": "Preacher Curl", "title": "Preacher Curl", "last": ""])
            _ = desk.answered(source, file.isEmpty ? .ok(.object(["ok": true, "choose": .object(["key": .string(page), "title": "Add to Arms", "by": [], "lists": [.object(["rows": [row]])]])])) : try reply("choose", file), now: now)
            XCTAssertNotNil(desk.list?.read, way)
            let (_, late) = try asked(desk.look("curl"))
            after(1)
            for case .ask(.programmeAct, let act) in desk.press(press, now: now) { _ = desk.answered(act, .ok(["ok": true]), now: now) }
            XCTAssertNil(desk.list, way)
            XCTAssertEqual(desk.answered(late, .refused("stale", field: nil, words: nil), now: now), [], way)
        }
    }

    /// A list whose first answer comes to nothing has nothing to show and goes, with a word. One that stands stays as it is, and the
    /// next letter asks again.
    func testAListThatNeverCame() throws {
        for none in [Desk.Answer.failed, .refused("failed", field: nil, words: nil), .ok(["ok": true, "choose": ["key": "add:3/Push"]])] {
            try open()
            let (_, source) = try asked(desk.press(.tap(.page("add:3/Push")), now: now))
            XCTAssertNotNil(desk.list)
            XCTAssertEqual(desk.answered(source, none, now: now), [.failed])
            XCTAssertNil(desk.list)
        }
        try open()
        let (_, old) = try asked(desk.press(.tap(.page("swap:" + press)), now: now))
        XCTAssertEqual(desk.answered(old, .refused("stale", field: nil, words: nil), now: now), [.gone])
        XCTAssertNil(desk.list, "what it was about is not there any more")
        after(1)
        let (_, first) = try asked(desk.press(.tap(.page("add:3/Push")), now: now))
        _ = desk.answered(first, try reply("choose", "choose-add"), now: now)
        let (_, look) = try asked(desk.look("d"))
        XCTAssertEqual(desk.answered(look, .failed, now: now), [])
        XCTAssertEqual([desk.list?.read?.key, desk.list?.text], ["add:3/Push", "d"])
        XCTAssertEqual(try asked(desk.look("di")).0, .programmeRead(what: "choose", key: "add:3/Push", fields: nil, text: "di"))
    }

    /// Another list is opened before the first one has come: the first is nobody's.
    func testAnotherList() throws {
        try open()
        let (_, first) = try asked(desk.press(.tap(.page("swap:" + press)), now: now))
        after(1)
        let (_, second) = try asked(desk.press(.tap(.page("add:3/Push")), now: now))
        XCTAssertEqual(desk.answered(first, try reply("choose", "choose"), now: now), [])
        XCTAssertNil(desk.list?.read)
        _ = desk.answered(second, try reply("choose", "choose-add"), now: now)
        XCTAssertEqual(desk.list?.read?.key, "add:3/Push")
    }

    func testAnAnswerNobodyWaitsForChangesNothing() throws {
        try open()
        let (_, source) = try asked(desk.press(.lift(bench), now: now))
        after(1)
        XCTAssertEqual(desk.press(.close, now: now), [])
        XCTAssertNil(desk.lift)
        XCTAssertEqual(desk.answered(source, try reply("lift", "lift"), now: now), [])
        XCTAssertNil(desk.lift)
        XCTAssertEqual(desk.answered(.act(99), .failed, now: now), [])
        XCTAssertEqual(desk.answered(.read(.plan, 99), .refused("off", field: nil, words: nil), now: now), [])
    }

    // MARK: One exercise

    func testAnExerciseIsTypedAndSaved() throws {
        try open()
        try lift(bench, "lift")
        XCTAssertEqual(Desk.Field.allCases.map { desk.lift?.text($0) }, ["185", "4", "6"])
        XCTAssertEqual(desk.lift?.can, false, "nothing to save")
        XCTAssertEqual(desk.press(.save, now: now), [])

        let (first, source) = try asked(desk.step(.load, 1, now: now))
        XCTAssertEqual(first, .programmeRead(what: "lift", key: bench, fields: ["load": "190"], text: nil))
        XCTAssertEqual(desk.lift?.text(.load), "190", "at once")
        // what is typed while its answer is out is asked once, all of it
        for order in [desk.step(.load, 1, now: now), desk.step(.sets, 1, now: now), desk.type("5", .count)] { XCTAssertEqual(order, []) }
        XCTAssertEqual(desk.lift?.current, false)
        let (second, last) = try asked(desk.answered(source, try reply("lift", "lift-typed"), now: now))
        XCTAssertEqual(second, .programmeRead(what: "lift", key: bench, fields: ["load": "195", "sets": "5", "count": "5"], text: nil))
        XCTAssertEqual(desk.lift?.current, false, "its sentence is about the numbers of a moment ago")
        XCTAssertEqual(desk.lift?.can, true, "but they can be saved before it comes")
        XCTAssertEqual(desk.answered(last, try reply("lift", "lift-typed"), now: now), [])
        XCTAssertEqual(desk.lift?.read?.say, "5 sets of 5 at 195 lb from week 3 on, up to 230 lb by week 11. Weeks 9 to 11 have 5 sets of 4. Lighter weeks keep their own sets and reps.")

        let (save, act) = try asked(desk.press(.save, now: now))
        XCTAssertEqual(save, .programmeAct(id: "save:" + bench, value: nil, fields: ["load": "195", "sets": "5", "count": "5"], nonce: "s-\(try number(act))"))
        XCTAssertEqual(desk.working, "save:" + bench)
        // one at a time: nothing else is opened over it or begun meanwhile, and only its own answer counts
        after(1)
        for p in [Desk.Press.save, .lift(press), .tap(.page("swap:" + press)), .tap(.open("nextround", args: nil)), .tap(.act("off:" + press, value: nil))] { XCTAssertEqual(desk.press(p, now: now), [], "\(p)") }
        XCTAssertEqual([desk.lift?.key, desk.list?.key], [bench, nil])
        XCTAssertEqual(desk.answered(.act(99), .ok(["ok": true]), now: now), [])
        XCTAssertEqual(desk.working, "save:" + bench)
        let (again, _) = try asked(desk.answered(act, .ok(["ok": true]), now: now))
        XCTAssertEqual(again, .programmeRead(what: "plan", key: "", fields: nil, text: nil))
        XCTAssertNil(desk.lift)
        XCTAssertNil(desk.working)
        after(0.4)
        XCTAssertEqual(desk.press(.lift(press), now: now).count, 1, "a save moves nothing: the next one opens as after any press")
    }

    private func number(_ s: Desk.Source) throws -> Int {
        guard case .act(let n) = s else { throw NothingOfTheKind() }
        return n
    }

    func testTheStepsEnd() throws {
        try open()
        try lift(bench, "lift")
        _ = desk.type("20", .sets)
        XCTAssertEqual(desk.lift?.text(.sets), "20")
        _ = desk.answered(.read(.lift, 3), try reply("lift", "lift-typed"), now: now)
        XCTAssertEqual(desk.lift?.current, true)
        XCTAssertEqual(desk.step(.sets, 1, now: now), [], "the most there can be")
        XCTAssertEqual(desk.lift?.text(.sets), "20")
        _ = desk.type("1", .sets)
        _ = desk.step(.sets, -1, now: now)
        XCTAssertEqual(desk.lift?.text(.sets), "1")
        _ = desk.type("3", .load)
        _ = desk.step(.load, -1, now: now)
        XCTAssertEqual(desk.lift?.text(.load), "0", "never under it")
        _ = desk.type("", .load)
        _ = desk.step(.load, -1, now: now)
        XCTAssertEqual(desk.lift?.text(.load), "")
        _ = desk.step(.load, 1, now: now)
        XCTAssertEqual(desk.lift?.text(.load), "5")
        _ = desk.type("102,5", .load)
        _ = desk.step(.load, 1, now: now)
        XCTAssertEqual(desk.lift?.text(.load), "107.5")
    }

    /// What stands there anyway, chosen or typed, is no change; a span is read and nothing is typed over it.
    func testWhatIsNoChange() throws {
        try open()
        try lift(bench, "lift")
        XCTAssertEqual(desk.type("185", .load), [])
        XCTAssertEqual(desk.answer("8", "effort", now: now), [])
        XCTAssertEqual(desk.answer("on", "for", now: now), [])
        XCTAssertEqual(desk.lift?.fields, [:])
        XCTAssertEqual(try asked(desk.answer("only", "for", now: now)).0, .programmeRead(what: "lift", key: bench, fields: ["for": "only"], text: nil))
        XCTAssertEqual(desk.lift?.answer("for"), "only")
        // typed over and back again: what stands there is what was typed last
        _ = desk.type("190", .load)
        _ = desk.type("185", .load)
        XCTAssertEqual(desk.lift?.text(.load), "185")
        _ = desk.press(.close, now: now)
        after(1)
        try lift("3/Pull/Reverse Fly", "lift-span")
        XCTAssertEqual(desk.step(.count, 1, now: now), [])
        XCTAssertEqual(desk.type("12", .count), [])
        XCTAssertEqual(desk.lift?.text(.count), "12 to 15")
        XCTAssertEqual(desk.lift?.fields, [:])
    }

    func testAWeekGoneByIsOnlyRead() throws {
        try open()
        try lift("2/Push/Bench Press", "lift-gone")
        XCTAssertEqual(desk.step(.load, 1, now: now), [])
        XCTAssertEqual(desk.type("200", .load), [])
        XCTAssertEqual(desk.press(.save, now: now), [])
        XCTAssertEqual(desk.lift?.can, false)
    }

    /// It says where a change begins, and the button there goes to that week with the exercise open.
    func testFromAWeekGoneByToTheOneItIs() throws {
        try open()
        _ = desk.press(.week(2), now: now)
        try lift("2/Push/Bench Press", "lift-gone")
        XCTAssertEqual(desk.lift?.read?.week, 2)
        let to = try XCTUnwrap(desk.lift?.read?.over?.button?.tap)
        let (intent, source) = try asked(desk.press(.tap(to), now: now))
        XCTAssertEqual(intent, .programmeRead(what: "lift", key: bench, fields: nil, text: nil))
        XCTAssertEqual(desk.week, 3)
        XCTAssertEqual(desk.lift?.key, bench)
        XCTAssertEqual(desk.press(.tap(to), now: now), [], "the second of two quick taps")
        XCTAssertEqual(desk.answered(source, try reply("lift", "lift"), now: now), [])
        XCTAssertNotNil(desk.lift?.read?.edit)
    }

    /// What the page has against a number stands under it until another is typed.
    func testARefusedNumber() throws {
        try open()
        try lift(bench, "lift")
        let (_, source) = try asked(desk.type("0", .sets))
        XCTAssertEqual(desk.answered(source, try reply("lift", "lift-bad"), now: now), [])
        XCTAssertEqual(desk.lift?.bad, ProgrammeLift.Bad(field: "sets", text: "From 1 to 20 sets."))
        XCTAssertEqual(desk.press(.save, now: now), [], "it can't be saved")
        let (_, second) = try asked(desk.type("5", .sets))
        XCTAssertNil(desk.lift?.bad)
        // pressed before the page has judged it: the page's word comes with the answer
        let (_, act) = try asked(desk.press(.save, now: now))
        XCTAssertEqual(desk.answered(act, .refused("invalid", field: "load", words: "Type the weight, or 0 for none."), now: now), [])
        XCTAssertEqual(desk.lift?.bad?.field, "load")
        XCTAssertEqual(desk.answered(second, try reply("lift", "lift-typed"), now: now), [])
        XCTAssertEqual(desk.lift?.bad?.field, "load", "until something else stands there")
        _ = desk.step(.load, 1, now: now)
        XCTAssertNil(desk.lift?.bad)
        // what was said against one is not said against the one that takes its place
        after(1)
        let (_, again) = try asked(desk.press(.save, now: now))
        _ = desk.answered(again, .refused("invalid", field: "load", words: "Up to 5,000 lb."), now: now)
        XCTAssertNotNil(desk.lift?.bad)
        let (_, list) = try asked(desk.press(.tap(.page("swap:" + bench)), now: now))
        _ = desk.answered(list, try reply("choose", "choose"), now: now)
        after(1)
        var coach = desk
        _ = desk.press(.pick("Arnold Press"), now: now)
        XCTAssertEqual(desk.lift?.fields["swap"], "Arnold Press")
        XCTAssertNil(desk.lift?.bad)
        // nor against the Coach's own
        _ = coach.press(.close, now: now)
        XCTAssertNotNil(coach.lift?.bad)
        after(1)
        let (_, back) = try asked(coach.press(.tap(.act("coach:" + bench, value: nil)), now: now))
        _ = coach.answered(back, .ok(["ok": true]), now: now)
        XCTAssertNil(coach.lift?.bad)
    }

    func testAnExerciseThatIsNotThereAnyMore() throws {
        try open()
        let (_, source) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(desk.answered(source, .refused("stale", field: nil, words: nil), now: now), [.gone])
        XCTAssertNil(desk.lift)
        after(1)
        let (_, second) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(desk.answered(second, .failed, now: now), [.failed])
        XCTAssertNil(desk.lift, "with nothing to show it goes again")
        after(1)
        try lift(bench, "lift")
        let (_, third) = try asked(desk.step(.load, 1, now: now))
        XCTAssertEqual(desk.answered(third, .failed, now: now), [], "what stands there stays")
        XCTAssertEqual(desk.lift?.text(.load), "190")
    }

    /// Another one is opened while the first one's numbers are on their way: they are nobody's.
    func testAnotherExerciseBeforeTheFirstHasItsNumbers() throws {
        try open()
        let (_, first) = try asked(desk.press(.lift(bench), now: now))
        after(1)
        let (_, second) = try asked(desk.press(.lift(press), now: now))
        XCTAssertEqual(desk.answered(first, try reply("lift", "lift"), now: now), [])
        XCTAssertNil(desk.lift?.read)
        _ = desk.answered(second, try reply("lift", "lift-flat"), now: now)
        XCTAssertEqual(desk.lift?.read?.title, "Overhead Press")
        // its menu's list while the numbers of the open one are out: the new one's are asked for, the old one's are nobody's
        after(1)
        let (_, third) = try asked(desk.step(.load, 1, now: now))
        let (_, list) = try asked(desk.press(.tap(.page("swap:" + bench)), now: now))
        _ = desk.answered(list, try reply("choose", "choose"), now: now)
        after(1)
        let (swap, _) = try asked(desk.press(.pick("Arnold Press"), now: now))
        XCTAssertEqual(swap, .programmeRead(what: "lift", key: bench, fields: ["swap": "Arnold Press"], text: nil))
        XCTAssertEqual(desk.answered(third, try reply("lift", "lift-flat"), now: now), [])
        XCTAssertNil(desk.lift?.read)
    }

    /// One that was open with its numbers and is gone by a change closes without a word: the change has its own, and its Undo.
    func testTheOpenOneGoesByAChange() throws {
        try open()
        try lift(bench, "lift")
        let orders = desk.moved(logs: 8)
        XCTAssertEqual(orders.count, 2)
        for case .ask(.programmeRead(what: "lift", _, _, _), let source) in orders { XCTAssertEqual(desk.answered(source, .refused("stale", field: nil, words: nil), now: now), []) }
        XCTAssertNil(desk.lift)
    }

    // MARK: A press at work

    /// Nobody answered: the same press again carries the same number, so it can be done once at most; another one is another.
    func testAPressNobodyAnsweredIsTheSamePress() throws {
        try open()
        try lift(bench, "lift")
        _ = desk.step(.load, 1, now: now)
        func nonce(_ orders: [Desk.Order]) throws -> (String, Desk.Source) {
            let (intent, source) = try asked(orders)
            guard case .programmeAct(_, _, _, let n) = intent else { throw NothingOfTheKind() }
            return (n, source)
        }
        let (first, a) = try nonce(desk.press(.save, now: now))
        XCTAssertEqual(desk.answered(a, .failed, now: now), [.failed])
        XCTAssertNotNil(desk.lift, "it is all still there")
        let (second, b) = try nonce(desk.press(.save, now: now))
        XCTAssertEqual(second, first)
        XCTAssertEqual(desk.answered(b, .failed, now: now), [.failed])
        _ = desk.step(.load, 1, now: now)
        let (third, c) = try nonce(desk.press(.save, now: now))
        XCTAssertNotEqual(third, first)
        // and the first one's numbers typed once more are not that lost press: another one has come between
        XCTAssertEqual(desk.answered(c, .failed, now: now), [.failed])
        _ = desk.step(.load, 1, now: now)
        let (between, d) = try nonce(desk.press(.save, now: now))
        XCTAssertEqual(desk.answered(d, .refused("busy", field: nil, words: nil), now: now), [])
        _ = desk.step(.load, -1, now: now)
        let (once, e) = try nonce(desk.press(.save, now: now))
        XCTAssertFalse([first, third, between].contains(once))
        // refused is done with: the next one is new
        XCTAssertEqual(desk.answered(e, .refused("invalid", field: "load", words: "No."), now: now), [])
        let (fourth, _) = try nonce(desk.press(.save, now: now))
        XCTAssertNotEqual(fourth, once)
    }

    /// The page had done it after all, and somebody took it back: the same press is a new one once that was read.
    func testTheSamePressOnceItWasTakenBack() throws {
        try open()
        let off = Desk.Press.tap(.act("off:" + bench, value: nil))
        func nonce(_ orders: [Desk.Order]) throws -> (String, Desk.Source) {
            let (intent, source) = try asked(orders)
            guard case .programmeAct(_, _, _, let n) = intent else { throw NothingOfTheKind() }
            return (n, source)
        }
        let (first, a) = try nonce(desk.press(off, now: now))
        XCTAssertEqual(desk.answered(a, .failed, now: now), [.failed])
        // a model that comes meanwhile says that something changed, not yet what: until it is read the press may be that one
        let (_, read) = try asked(desk.moved(logs: 8))
        let (second, b) = try nonce(desk.press(off, now: now))
        XCTAssertEqual(second, first)
        XCTAssertEqual(desk.answered(b, .failed, now: now), [.failed])
        // one read before that change says nothing of it
        XCTAssertEqual(desk.moved(logs: 9), [])
        let (_, newer) = try asked(desk.answered(read, try reply("plan", "plan"), now: now))
        XCTAssertEqual(try nonce(desk.press(off, now: now)).0, first)
        desk = { var d = desk; _ = d.answered(newer, .failed, now: now); return d }()
    }

    /// The same with its Undo pressed before the wait for the answer was over: then too the next press is one of its own, once the
    /// page was read after that wait.
    func testTheSamePressOnceItWasTakenBackInTheWait() throws {
        try open()
        let off = Desk.Press.tap(.act("off:" + bench, value: nil))
        let (first, a) = try asked(desk.press(off, now: now))
        for logs in [8, 9] { _ = desk.answered(try asked(desk.moved(logs: logs)).1, try reply("plan", "plan"), now: now) }
        let orders = desk.answered(a, .failed, now: now)
        XCTAssertEqual(orders.first, .failed)
        let (read, source) = try asked(Array(orders.dropFirst()))
        XCTAssertEqual(read, .programmeRead(what: "plan", key: "", fields: nil, text: nil))
        _ = desk.answered(source, try reply("plan", "plan"), now: now)
        XCTAssertNotEqual(try asked(desk.press(off, now: now)).0, first)
    }

    func testTheSamePressOnceAllOfItWasRead() throws {
        for (answer, same) in [(try reply("plan", "plan"), false), (.failed, true)] as [(Desk.Answer, Bool)] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            let off = Desk.Press.tap(.act("off:" + bench, value: nil))
            let (first, a) = try asked(desk.press(off, now: now))
            _ = desk.answered(a, .failed, now: now)
            _ = desk.answered(try asked(desk.moved(logs: 8)).1, answer, now: now)
            let again = try asked(desk.press(off, now: now)).0
            XCTAssertEqual(again == first, same, "\(answer)")
        }
    }

    /// What tells whether a lost press was done is the whole page, read after a change: neither the exercise that is open nor a page
    /// that is read with nothing changed.
    func testTheSamePressUntilThen() throws {
        try open()
        try lift(bench, "lift")
        let off = Desk.Press.tap(.act("off:" + press, value: nil))
        func pressed() throws -> Intent {
            let (intent, source) = try asked(desk.press(off, now: now))
            XCTAssertEqual(desk.answered(source, .failed, now: now), [.failed])
            return intent
        }
        func read(_ orders: [Desk.Order], _ which: String) throws {
            for case .ask(.programmeRead(let what, _, _, _), let source) in orders where what == which { XCTAssertEqual(desk.answered(source, try reply(what, what), now: now), []) }
        }
        let first = try pressed()
        desk.away()
        let back = desk.shown()
        try read(back, "plan")
        try read(back, "lift")
        XCTAssertEqual(try pressed(), first, "nothing has changed")
        let news = desk.moved(logs: 8)
        try read(news, "lift")
        XCTAssertEqual(try pressed(), first, "the exercise says nothing of it")
        try read(news, "plan")
        XCTAssertNotEqual(try pressed(), first)
    }

    func testWhatARefusalDoes() throws {
        for (code, orders) in [("busy", []), ("failed", []), ("off", [.leave]), ("bad-args", [.failed]), ("odd", [.failed])] as [(String, [Desk.Order])] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            try lift(bench, "lift")
            let (_, act) = try asked(desk.press(.tap(.act("main:" + press, value: nil)), now: now))
            XCTAssertEqual(desk.answered(act, .refused(code, field: nil, words: nil), now: now), orders, code)
            XCTAssertNotNil(desk.lift, code)
            XCTAssertNil(desk.working, code)
        }
        after(1)
        let (_, act) = try asked(desk.press(.tap(.act("main:" + press, value: nil)), now: now))
        let orders = desk.answered(act, .refused("stale", field: nil, words: nil), now: now)
        XCTAssertEqual(orders.first, .gone)
        XCTAssertNil(desk.lift, "what it stood on is not there any more")
        XCTAssertEqual(orders.count, 2, "and the programme is read again")
        desk.away()
        try open()
        let (_, list) = try asked(desk.press(.tap(.page("add:3/Push")), now: now))
        _ = desk.answered(list, try reply("choose", "choose-found"), now: now)
        after(1)
        let (_, add) = try asked(desk.press(.pick("press"), now: now))
        XCTAssertEqual(desk.answered(add, .refused("stale", field: nil, words: nil), now: now).first, .gone)
        XCTAssertNil(desk.list)
    }

    // MARK: Two quick taps

    func testWhatAPressPutUnderTheFingerRests() throws {
        try open()
        _ = desk.press(.lift(bench), now: now)
        after(0.3)
        XCTAssertEqual(desk.press(.close, now: now), [])
        XCTAssertNotNil(desk.lift, "the second of two quick taps")
        after(0.06)
        XCTAssertEqual(desk.press(.close, now: now), [])
        XCTAssertNil(desk.lift)
        // the exercise that took the list's place under a second tap: its − and + and its questions lie still, too
        after(1)
        try lift(press, "lift-coach")
        let (_, list) = try asked(desk.press(.tap(.page("swap:" + press)), now: now))
        _ = desk.answered(list, try reply("choose", "choose"), now: now)
        after(1)
        let (_, other) = try asked(desk.press(.pick("Arnold Press"), now: now))
        _ = desk.answered(other, try reply("lift", "lift-swap"), now: now)
        after(0.3)
        XCTAssertEqual(desk.step(.load, 1, now: now) + desk.answer("only", "for", now: now), [])
        XCTAssertEqual(desk.lift?.fields, ["swap": "Arnold Press"])
        after(0.06)
        XCTAssertEqual(desk.step(.load, 1, now: now).count, 1)
        _ = desk.press(.dragged, now: now)
        // one taken off: the row behind it has moved up, and rests longer, from the change on
        after(1)
        let (_, act) = try asked(desk.press(.tap(.act("off:" + bench, value: nil)), now: now))
        after(2)
        _ = desk.answered(act, .ok(["ok": true]), now: now)
        after(0.8)
        XCTAssertEqual(desk.press(.lift(press), now: now), [])
        XCTAssertNil(desk.lift)
        XCTAssertEqual(desk.press(.week(5), now: now), [])
        XCTAssertEqual(desk.week, 5, "looking somewhere else never rests")
        after(0.11)
        XCTAssertEqual(desk.press(.lift(press), now: now).count, 1)
    }

    /// Whatever came up or went under the finger lies still for a moment, however it came or went.
    func testWhatCameUpOrWentRests() throws {
        func rests(_ what: String, line: UInt = #line) {
            XCTAssertTrue(desk.rests(now.addingTimeInterval(0.34)), what, line: line)
            XCTAssertFalse(desk.rests(now.addingTimeInterval(0.36)), what, line: line)
            after(1)
        }
        try open()
        try lift(bench, "lift")
        _ = desk.press(.dragged, now: now)
        rests("pulled away")
        try lift(bench, "lift")
        _ = desk.press(.close, now: now)
        rests("closed")
        _ = desk.press(.tap(.page("add:3/Push")), now: now)
        rests("a list")
        _ = desk.press(.close, now: now)
        rests("a list closed")
        _ = desk.press(.tap(.open("nextround", args: nil)), now: now)
        rests("a screen of the page's")
        _ = try find("Preacher Curl")
        rests("the day under the list")
        try openLog()
        let (_, source) = try asked(desk.press(.tap(.page("log:\(key)")), now: now))
        _ = desk.answered(source, try reply("choose", "choose-log"), now: now)
        after(1)
        _ = desk.press(.pick("Overhead Press"), now: now)
        rests("a set in the list's place")
    }

    func testTheOpenOneClosesByItsOwnRow() throws {
        try open()
        try lift(bench, "lift")
        XCTAssertEqual(desk.press(.lift(bench), now: now), [])
        XCTAssertNil(desk.lift)
    }

    // MARK: The menu, the foot of a day

    func testTheMenusActs() throws {
        // what is left open after each: the exercise stays where it is still about it
        for (id, stays) in [("main:" + bench, true), ("place:" + bench, true), ("coach:" + bench, true), ("off:" + bench, false), ("reset:3/Push", true), ("order:3/Push", true), ("back:3/Pull/Barbell Curl", true)] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            try lift(bench, "lift")
            _ = desk.step(.load, 1, now: now)
            let (intent, act) = try asked(desk.press(.tap(.act(id, value: id.hasPrefix("place") ? "1" : nil)), now: now))
            XCTAssertEqual(intent, .programmeAct(id: id, value: id.hasPrefix("place") ? "1" : nil, fields: nil, nonce: "s-\(try number(act))"))
            let orders = desk.answered(act, .ok(["ok": true]), now: now)
            XCTAssertEqual(desk.lift != nil, stays, id)
            XCTAssertEqual(desk.lift?.fields, stays ? (id.hasPrefix("coach") ? [:] : ["load": "190"]) : nil, id)
            XCTAssertTrue(orders.contains { if case .ask(.programmeRead(let what, _, _, _), _) = $0 { return what == "plan" } else { return false } }, id)
        }
    }

    func testAScreenOfThePages() throws {
        try open()
        XCTAssertEqual(desk.press(.tap(.open("nextround", args: nil)), now: now), [.ask(.programmeOpen(id: "nextround"), .screen)])
        XCTAssertEqual(desk.answered(.screen, .ok(["ok": true]), now: now), [])
        XCTAssertEqual(desk.answered(.screen, .failed, now: now), [.failed])
        XCTAssertEqual(desk.answered(.screen, .refused("busy", field: nil, words: nil), now: now), [])
        XCTAssertEqual(desk.answered(.screen, .refused("stale", field: nil, words: nil), now: now).first, .gone)
        after(1)
        for tap in [ProgressTap.tab("coach"), .page("day:2026-10-06")] { XCTAssertEqual(desk.press(.tap(tap), now: now), [], "no such thing stands on this screen") }
        XCTAssertNil(desk.list)
    }

    // MARK: The list

    func testAnExerciseInPlaceOfAnother() throws {
        try open()
        try lift(press, "lift-flat")
        _ = desk.step(.load, 1, now: now)
        _ = desk.answer("only", "for", now: now)
        let (list, source) = try asked(desk.press(.tap(.page("swap:" + press)), now: now))
        XCTAssertEqual(list, .programmeRead(what: "choose", key: "swap:" + press, fields: nil, text: nil))
        XCTAssertEqual(desk.press(.pick("Arnold Press"), now: now), [], "it is not there yet")
        _ = desk.answered(source, try reply("choose", "choose"), now: now)
        after(1)
        XCTAssertEqual(desk.press(.pick("Hula Hoop"), now: now), [], "no row of it")
        _ = desk.press(.pick("Arnold Press"), now: now)
        XCTAssertNil(desk.list)
        XCTAssertEqual(desk.lift?.fields, ["swap": "Arnold Press", "for": "only"], "its own numbers, for as long as was said")
        XCTAssertEqual(desk.lift?.settled, false)
        XCTAssertEqual(desk.step(.load, 1, now: now), [], "the old one's number is not the new one's")
        XCTAssertEqual(desk.type("40", .load), [])
        XCTAssertEqual(desk.lift?.fields, ["swap": "Arnold Press", "for": "only"])
        XCTAssertEqual(desk.lift?.can, false)
        after(1)
        XCTAssertEqual(desk.press(.save, now: now), [])
    }

    func testASwapIsReadAndSaved() throws {
        try open()
        try lift(press, "lift-coach")
        let (_, source) = try asked(desk.press(.tap(.page("swap:" + press)), now: now))
        _ = desk.answered(source, try reply("choose", "choose"), now: now)
        after(1)
        let (read, second) = try asked(desk.press(.pick("Arnold Press"), now: now))
        XCTAssertEqual(read, .programmeRead(what: "lift", key: press, fields: ["swap": "Arnold Press"], text: nil))
        _ = desk.answered(second, try reply("lift", "lift-swap"), now: now)
        XCTAssertEqual(desk.lift?.read?.title, "Arnold Press")
        XCTAssertEqual(desk.lift?.text(.load), "35")
        after(1)
        XCTAssertEqual(try asked(desk.press(.save, now: now)).0, .programmeAct(id: "save:" + press, value: nil, fields: ["swap": "Arnold Press"], nonce: "s-\(5)"))
    }

    /// The new one's numbers never came: a word, and the one that was there can be worked with again.
    func testASwapWhoseNumbersNeverCame() throws {
        for answer in [Desk.Answer.failed, .refused("bad-args", field: nil, words: nil)] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            try lift(press, "lift-coach")
            let (_, source) = try asked(desk.press(.tap(.page("swap:" + press)), now: now))
            _ = desk.answered(source, try reply("choose", "choose"), now: now)
            after(1)
            let (_, read) = try asked(desk.press(.pick("Arnold Press"), now: now))
            XCTAssertEqual(desk.answered(read, answer, now: now), [.failed])
            after(1)
            XCTAssertEqual([desk.lift?.settled, desk.lift?.current], [true, true])
            XCTAssertEqual(desk.lift?.read?.title, "Overhead Press")
            XCTAssertEqual(try asked(desk.step(.load, 1, now: now)).0, .programmeRead(what: "lift", key: press, fields: ["load": desk.lift?.text(.load) ?? ""], text: nil))
        }
    }

    func testWhatIsLookedFor() throws {
        try open()
        let (_, source) = try asked(desk.press(.tap(.page("add:3/Push")), now: now))
        XCTAssertEqual(desk.look("p"), [])
        XCTAssertEqual(desk.look("pr"), [])
        XCTAssertEqual(desk.look("press"), [])
        let (read, second) = try asked(desk.answered(source, try reply("choose", "choose-add"), now: now))
        XCTAssertEqual(read, .programmeRead(what: "choose", key: "add:3/Push", fields: nil, text: "press"), "once, with all of it")
        XCTAssertEqual(desk.list?.read?.lists.first?.title, "Fits this day", "better than nothing")
        XCTAssertEqual(desk.list?.current, false)
        _ = desk.answered(second, try reply("choose", "choose-found"), now: now)
        XCTAssertEqual(desk.list?.current, true)
        XCTAssertEqual(desk.look("press"), [], "the same word")
        after(1)
        XCTAssertEqual(desk.press(.pick("Bench Press"), now: now), [], "on this day already")
        let (add, act) = try asked(desk.press(.pick("press"), now: now))
        XCTAssertEqual(add, .programmeAct(id: "add:3/Push", value: "press", fields: nil, nonce: "s-\(try number(act))"), "a name of the owner's own is picked as a row is")
        XCTAssertNotNil(desk.list, "until it is there")
        XCTAssertEqual(desk.answered(act, .refused("invalid", field: nil, words: "press is on Push already."), now: now), [.say("press is on Push already.")])
        let (_, retry) = try asked(desk.press(.pick("press"), now: now))
        _ = desk.answered(retry, .ok(["ok": true]), now: now)
        XCTAssertNil(desk.list)
    }

    // MARK: An empty day

    func testAnEmptyDay() throws {
        try open()
        XCTAssertEqual(desk.ticked("Arms"), ["Close Grip Bench Press", "Barbell Curl", "Skull Crushers", "Hammer Curl", "Cable Crunch"], "all of them")
        for name in ["Skull Crushers", "Cable Crunch", "Hammer Curl", "Hammer Curl"] { XCTAssertEqual(desk.press(.tick(day: "Arms", name: name), now: now), []) }
        XCTAssertEqual(desk.ticked("Arms"), ["Close Grip Bench Press", "Barbell Curl", "Hammer Curl"], "in the page's order")
        let (build, act) = try asked(desk.press(.build(day: "Arms"), now: now))
        XCTAssertEqual(build, .programmeAct(id: "build:3/Arms", value: #"["Close Grip Bench Press","Barbell Curl","Hammer Curl"]"#, fields: nil, nonce: "s-\(try number(act))"))
        _ = desk.answered(act, .ok(["ok": true]), now: now)
        XCTAssertEqual(desk.ticked("Arms").count, 5, "all of them again, should the day be empty once more")
        after(1)
        for name in desk.ticked("Arms") { _ = desk.press(.tick(day: "Arms", name: name), now: now) }
        XCTAssertEqual(desk.ticked("Arms"), [])
        XCTAssertEqual(desk.press(.build(day: "Arms"), now: now), [], "none of them")
        XCTAssertEqual(desk.ticked("Push"), [], "no empty day")
    }

    /// One chosen from the list for the empty day, and what is asked then.
    private func find(_ name: String) throws -> (Intent, Desk.Source) {
        after(1)
        let (_, source) = try asked(desk.press(.tap(.page("add:3/Arms")), now: now))
        let row: JSONValue = .object(["id": .string(name), "title": .string(name), "last": "New for you"])
        _ = desk.answered(source, .ok(["ok": true, "choose": .object(["key": "add:3/Arms", "title": "Add to Arms", "by": [], "lists": [.object(["rows": [row]])]])]), now: now)
        after(1)
        return try asked(desk.press(.pick(name), now: now))
    }

    /// The plan that words its row is late: it is on all the same, and goes along when the button is pressed. Where that read came to
    /// nothing somebody is told, for no row shows what was chosen.
    func testAnotherOneWhosePlanIsLate() throws {
        try open()
        let (_, read) = try find("Preacher Curl")
        XCTAssertEqual(desk.ticked("Arms"), ["Close Grip Bench Press", "Barbell Curl", "Skull Crushers", "Hammer Curl", "Cable Crunch", "Preacher Curl"])
        var late = desk
        XCTAssertEqual(late.answered(read, .failed, now: now), [.failed])
        XCTAssertEqual(late.ticked("Arms").last, "Preacher Curl")
        after(1)
        let (build, act) = try asked(desk.press(.build(day: "Arms"), now: now))
        XCTAssertEqual(build, .programmeAct(id: "build:3/Arms", value: #"["Close Grip Bench Press","Barbell Curl","Skull Crushers","Hammer Curl","Cable Crunch","Preacher Curl"]"#, fields: nil, nonce: "s-\(try number(act))"))
        // off again before its row has come
        _ = late.press(.tick(day: "Arms", name: "Preacher Curl"), now: now)
        XCTAssertFalse(late.ticked("Arms").contains("Preacher Curl"))
    }

    /// The words over an empty day are there as soon as it is empty in one week: where it holds something, one more is one more, and
    /// so it is on an empty day the page has no words for.
    func testAnotherOneWhereSomethingStands() throws {
        for (day, words) in [("Push", ["Arms", "Push"]), ("Arms", [])] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            var o = try XCTUnwrap(FixtureFiles.json("programme/plan.json").object), empty: [String: JSONValue] = [:]
            for d in words { empty[d] = o["empty"]?["Arms"] }
            o["empty"] = .object(empty)
            _ = desk.answered(try asked(Array(desk.shown().dropFirst())).1, .ok(.object(["ok": true, "plan": .object(o)])), now: now)
            after(1)
            let (_, source) = try asked(desk.press(.tap(.page("add:3/" + day)), now: now))
            _ = desk.answered(source, try reply("choose", "choose-found"), now: now)
            after(1)
            guard case .programmeAct(let id, let name, nil, _) = try asked(desk.press(.pick("press"), now: now)).0 else { return XCTFail(day) }
            XCTAssertEqual([id, name], ["add:3/" + day, "press"])
        }
    }

    /// One found in the list joins those that are ticked: nothing stands on the day until its button is pressed. The page words its
    /// row, and is told of it at every read until then.
    func testAnotherOneForAnEmptyDay() throws {
        try open()
        _ = desk.press(.tick(day: "Arms", name: "Cable Crunch"), now: now)
        func plan(_ more: [String]) throws -> Desk.Answer {
            var o = try XCTUnwrap(FixtureFiles.json("programme/plan.json").object), empty = try XCTUnwrap(o["empty"]?.object), arms = try XCTUnwrap(empty["Arms"]?.object)
            arms["rows"] = .array(try XCTUnwrap(arms["rows"]?.array) + more.map { .object(["id": .string("ex:" + $0), "title": .string($0), "word": "Your weight", "sets": "3 sets of 10"]) })
            empty["Arms"] = .object(arms)
            o["empty"] = .object(empty)
            return .ok(.object(["ok": true, "plan": .object(o)]))
        }
        let (read, source) = try find("Preacher Curl")
        XCTAssertEqual(read, .programmeRead(what: "plan", key: "", fields: ["Arms": "Preacher Curl"], text: nil))
        XCTAssertNil(desk.list)
        XCTAssertNil(desk.working, "nothing is written yet")
        _ = desk.answered(source, try plan(["Preacher Curl"]), now: now)
        XCTAssertEqual(desk.ticked("Arms"), ["Close Grip Bench Press", "Barbell Curl", "Skull Crushers", "Hammer Curl", "Preacher Curl"], "what was off stays off")
        // one of the suggestions, found there as well: it is on
        let (second, again) = try find("Cable Crunch")
        XCTAssertEqual(second, .programmeRead(what: "plan", key: "", fields: ["Arms": "Preacher Curl\nCable Crunch"], text: nil))
        _ = desk.answered(again, try plan(["Preacher Curl"]), now: now)
        XCTAssertEqual(desk.ticked("Arms").count, 6)
        // picked once more it is there once
        let (same, twice) = try find("Preacher Curl")
        XCTAssertEqual(same, second)
        _ = desk.answered(twice, try plan(["Preacher Curl"]), now: now)
        XCTAssertEqual(desk.ticked("Arms").count, 6)
        let (third, later) = try asked(desk.again())
        XCTAssertEqual(third, second, "whenever it is read")
        _ = desk.answered(later, try plan(["Preacher Curl"]), now: now)
        after(1)
        let (build, act) = try asked(desk.press(.build(day: "Arms"), now: now))
        XCTAssertEqual(build, .programmeAct(id: "build:3/Arms", value: #"["Close Grip Bench Press","Barbell Curl","Skull Crushers","Hammer Curl","Cable Crunch","Preacher Curl"]"#, fields: nil, nonce: "s-\(try number(act))"))
        XCTAssertEqual(try asked(desk.answered(act, .ok(["ok": true]), now: now)).0, .programmeRead(what: "plan", key: "", fields: nil, text: nil), "they are on the day now")
    }

    // MARK: A workout that is filed

    private func openLog() throws {
        desk = Desk(place: .log(key), seed: "s", logs: 7)
        try open()
    }

    func testASetIsPutRight() throws {
        try openLog()
        XCTAssertEqual(desk.press(.set(lift: 0, set: 2), now: now), [], "all of it is there already")
        XCTAssertEqual([desk.set?.name, desk.set?.text(.load), desk.set?.text(.count), desk.set?.effort], ["Bench Press", "185", "5", "10"])
        XCTAssertEqual(desk.set?.can, false)
        after(1)
        XCTAssertEqual(desk.step(.count, 1, now: now), [])
        XCTAssertEqual(desk.answer("9", "effort", now: now), [])
        XCTAssertEqual(desk.type("185", .load), [])
        XCTAssertEqual(desk.set?.can, true)
        after(1)
        let (save, act) = try asked(desk.press(.save, now: now))
        XCTAssertEqual(save, .programmeAct(id: "log.set:\(key)/0/2", value: nil, fields: ["count": "6", "effort": "9", "was": "Set 3, 185 lb, 5 reps, to the limit"], nonce: "s-\(try number(act))"), "only what is another number now, and the words it stood there with")
        after(1)
        XCTAssertEqual(desk.press(.set(lift: 1, set: 0), now: now), [])
        XCTAssertEqual(desk.set?.name, "Bench Press", "no other one while it is at work")
        XCTAssertEqual(desk.answered(act, .refused("invalid", field: "count", words: "Say how many reps, 200 at most."), now: now), [])
        XCTAssertEqual(desk.set?.bad?.text, "Say how many reps, 200 at most.")
        XCTAssertEqual(desk.step(.count, -1, now: now), [])
        XCTAssertNil(desk.set?.bad)
        let (_, second) = try asked(desk.press(.save, now: now))
        let (again, _) = try asked(desk.answered(second, .ok(["ok": true]), now: now))
        XCTAssertNil(desk.set)
        XCTAssertEqual(again, .programmeRead(what: "log", key: key, fields: nil, text: nil))
    }

    /// Changed and changed back: Save has nothing to file and only closes.
    func testASetChangedBack() throws {
        try openLog()
        _ = desk.press(.set(lift: 0, set: 0), now: now)
        _ = desk.step(.load, 1, now: now)
        _ = desk.step(.load, -1, now: now)
        XCTAssertEqual(desk.set?.can, false)
        after(1)
        XCTAssertEqual(desk.press(.save, now: now), [])
        XCTAssertNil(desk.set)
    }

    func testASetIsTakenOut() throws {
        try openLog()
        _ = desk.press(.set(lift: 1, set: 1), now: now)
        XCTAssertEqual(desk.press(.less, now: now), [], "the sheet came up under the finger")
        after(0.4)
        let (less, act) = try asked(desk.press(.less, now: now))
        XCTAssertEqual(less, .programmeAct(id: "log.less:\(key)/1/1", value: nil, fields: ["was": "Set 2, 30 lb, 10 reps, 2 more possible"], nonce: "s-\(try number(act))"))
        _ = desk.answered(act, .ok(["ok": true]), now: now)
        XCTAssertNil(desk.set)
    }

    /// One that was forgotten: it begins with the numbers of the last one, and an untouched number is filed as that one's.
    func testASetIsAdded() throws {
        try openLog()
        XCTAssertEqual(desk.press(.set(lift: 0, set: 4), now: now), [], "the one after the next")
        XCTAssertNil(desk.set)
        XCTAssertEqual(desk.press(.set(lift: 0, set: 3), now: now), [])
        XCTAssertEqual([desk.set?.name, desk.set?.text(.load), desk.set?.text(.count), desk.set?.effort], ["Bench Press", "185", "5", "10"])
        XCTAssertEqual(desk.set?.isNew, true)
        XCTAssertEqual(desk.set?.can, true, "as it stands")
        after(1)
        XCTAssertEqual(desk.press(.less, now: now), [], "there is nothing to take out")
        _ = desk.step(.sets, 1, now: now)
        XCTAssertEqual(desk.set?.fields, [:], "a set is one")
        _ = desk.step(.count, 1, now: now)
        let (save, act) = try asked(desk.press(.save, now: now))
        XCTAssertEqual(save, .programmeAct(id: "log.set:\(key)/0/3", value: nil, fields: ["count": "6", "was": "Set 3, 185 lb, 5 reps, to the limit"], nonce: "s-\(try number(act))"))
        _ = desk.answered(act, .ok(["ok": true]), now: now)
        XCTAssertNil(desk.set)
        after(1)
        _ = desk.press(.set(lift: 0, set: 3), now: now)
        after(1)
        let (same, _) = try asked(desk.press(.save, now: now))
        guard case .programmeAct(_, _, let fields, _) = same else { return XCTFail("\(same)") }
        XCTAssertEqual(fields, ["was": "Set 3, 185 lb, 5 reps, to the limit"], "one more just like it")
    }

    /// Both of a menu's rows: a list of what it could have been, and the whole exercise with its sets.
    func testTheMenuOfAnExerciseThatIsFiled() throws {
        try openLog()
        let rows = try XCTUnwrap(desk.log?.lifts.first?.menu)
        XCTAssertEqual(rows.map(\.title), ["This was another exercise", "Take it out of this workout"])
        XCTAssertEqual(rows.map(\.red), [false, true])
        let (list, _) = try asked(desk.press(.tap(rows[0].tap), now: now))
        XCTAssertEqual(list, .programmeRead(what: "choose", key: "log:\(key)/0", fields: nil, text: nil))
        _ = desk.press(.close, now: now + 1)
        after(2)
        let (out, _) = try asked(desk.press(.tap(rows[1].tap), now: now))
        guard case .programmeAct(let id, _, _, _) = out else { return XCTFail("\(out)") }
        XCTAssertEqual(id, "log.out:\(key)/0")
    }

    /// A day's last workout is another page of the programme: the stack's to push, and nothing is asked here.
    func testTheLastWorkoutIsAnotherPage() throws {
        try open()
        let tap = try XCTUnwrap(desk.shownDay?.last).tap
        XCTAssertEqual(desk.press(.tap(tap), now: now), [.push("pg:log:" + key)])
        XCTAssertEqual(desk.press(.tap(tap), now: now), [], "the second of two quick taps")
        after(1)
        XCTAssertEqual(desk.press(.tap(.page("pg:plan:7/Pull")), now: now), [.push("pg:plan:7/Pull")])
        after(1)
        XCTAssertEqual(desk.press(.tap(.page("week")), now: now), [], "a page of Progress is none of its own")
    }

    /// What stands on the sheet over a page, its answer there or not.
    func testWhatStandsOnTheSheet() throws {
        try openLog()
        XCTAssertFalse(desk.over)
        _ = desk.press(.set(lift: 0, set: 0), now: now)
        XCTAssertTrue(desk.over, "a set")
        _ = desk.press(.close, now: now + 1)
        XCTAssertFalse(desk.over)
        after(2)
        _ = desk.press(.tap(try XCTUnwrap(desk.log?.lifts.first?.menu.first).tap), now: now)
        XCTAssertTrue(desk.over, "a list that is on its way")
        _ = desk.press(.close, now: now + 1)
        XCTAssertFalse(desk.over)
        desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
        try open()
        XCTAssertFalse(desk.over)
        _ = desk.press(.lift(bench), now: now)
        XCTAssertEqual(desk.over, Desk.liftOnSheet, "an exercise")
    }

    /// Its numbers are those of the last one: with other numbers there it would file what stands nowhere any more.
    func testASetToBeAddedAfterAnotherLast() throws {
        try openLog()
        _ = desk.press(.set(lift: 0, set: 3), now: now)
        let (_, source) = try asked(desk.again())
        var o = try XCTUnwrap(FixtureFiles.json("programme/log.json").object), lifts = try XCTUnwrap(o["lifts"]?.array), first = try XCTUnwrap(lifts[0].object), sets = try XCTUnwrap(first["sets"]?.array)
        var last = try XCTUnwrap(sets[2].object)
        last["count"] = "6"
        sets[2] = .object(last)
        first["sets"] = .array(sets)
        lifts[0] = .object(first)
        o["lifts"] = .array(lifts)
        _ = desk.answered(source, .ok(.object(["ok": true, "log": .object(o)])), now: now)
        XCTAssertNil(desk.set)
    }

    /// The set after the last is another one once a set has come or gone elsewhere.
    func testASetToBeAddedToAnotherCount() throws {
        try openLog()
        _ = desk.press(.set(lift: 0, set: 3), now: now)
        let (_, source) = try asked(desk.again())
        _ = desk.answered(source, try reply("log", "log"), now: now)
        XCTAssertNotNil(desk.set, "nothing changed")
        let (_, second) = try asked(desk.again())
        var o = try XCTUnwrap(FixtureFiles.json("programme/log.json").object), lifts = try XCTUnwrap(o["lifts"]?.array), bench = try XCTUnwrap(lifts[0].object)
        bench["sets"] = .array(Array(try XCTUnwrap(bench["sets"]?.array).prefix(2)))
        lifts[0] = .object(bench)
        o["lifts"] = .array(lifts)
        _ = desk.answered(second, .ok(.object(["ok": true, "log": .object(o)])), now: now)
        XCTAssertNil(desk.set)
    }

    /// The workout was changed elsewhere: the open set stays only while it is that set.
    func testASetThatIsAnotherOneNow() throws {
        try openLog()
        _ = desk.press(.set(lift: 0, set: 1), now: now)
        let (_, source) = try asked(desk.again())
        _ = desk.answered(source, try reply("log", "log"), now: now)
        XCTAssertNotNil(desk.set)
        let (_, second) = try asked(desk.again())
        var o = try XCTUnwrap(FixtureFiles.json("programme/log.json").object), lifts = try XCTUnwrap(o["lifts"]?.array), bench = try XCTUnwrap(lifts[0].object)
        bench["sets"] = .array(Array(try XCTUnwrap(bench["sets"]?.array).prefix(1)))
        lifts[0] = .object(bench)
        o["lifts"] = .array(lifts)
        _ = desk.answered(second, .ok(.object(["ok": true, "log": .object(o)])), now: now)
        XCTAssertNil(desk.set)
    }

    /// Undo of "Take it out" under an open set: another exercise stands in its place, with the very same set. The sheet names one
    /// exercise, and a Save changes no other.
    func testASetOfAnotherExerciseThatLooksTheSame() throws {
        try openLog()
        let whole = try XCTUnwrap(FixtureFiles.json("programme/log.json").object), one = try XCTUnwrap(whole["lifts"]?.array?.first?.object)
        func log(_ names: [String]) -> Desk.Answer {
            var o = whole
            o["lifts"] = .array(names.enumerated().map { i, name in .object(one.merging(["i": .number(Double(i)), "name": .string(name)]) { $1 }) })
            return .ok(.object(["ok": true, "log": .object(o)]))
        }
        _ = desk.answered(try asked(desk.again()).1, log(["Hammer Curl"]), now: now)
        _ = desk.press(.set(lift: 0, set: 1), now: now)
        XCTAssertEqual(desk.set?.name, "Hammer Curl")
        _ = desk.answered(try asked(desk.again()).1, log(["Hammer Curl"]), now: now)
        XCTAssertNotNil(desk.set)
        _ = desk.answered(try asked(desk.again()).1, log(["Dumbbell Curl", "Hammer Curl"]), now: now)
        XCTAssertNil(desk.set)
    }

    func testWhatItReallyWas() throws {
        try openLog()
        let (_, source) = try asked(desk.press(.tap(.page("log:\(key)/2")), now: now))
        _ = desk.answered(source, try reply("choose", "choose-log"), now: now)
        after(1)
        let (name, act) = try asked(desk.press(.pick("Overhead Press"), now: now))
        XCTAssertEqual(name, .programmeAct(id: "log.name:\(key)/2", value: "Overhead Press", fields: ["was": "Triceps Pushdown"], nonce: "s-\(try number(act))"))
        _ = desk.answered(act, .ok(["ok": true]), now: now)
        XCTAssertNil(desk.list)
    }

    func testOneThatWasLeftOut() throws {
        try openLog()
        let (_, source) = try asked(desk.press(.tap(.page("log:\(key)")), now: now))
        _ = desk.answered(source, try reply("choose", "choose-log"), now: now)
        after(1)
        let (read, first) = try asked(desk.press(.pick("Overhead Press"), now: now))
        XCTAssertEqual(read, .programmeRead(what: "log", key: key, fields: nil, text: "Overhead Press"))
        XCTAssertNil(desk.list)
        after(1)
        _ = desk.type("95", .load)
        XCTAssertEqual(desk.set?.fields, [:], "there is no field yet")
        XCTAssertEqual(desk.set?.can, false)
        XCTAssertEqual(desk.press(.save, now: now), [], "its numbers are on the way")
        _ = desk.answered(first, try reply("log", "log-left-out"), now: now)
        after(1)
        XCTAssertEqual([desk.set?.name, desk.set?.text(.load), desk.set?.text(.count)], ["Overhead Press", "0", ""])
        _ = desk.type("95", .load)
        _ = desk.type("8", .count)
        let (save, act) = try asked(desk.press(.save, now: now))
        XCTAssertEqual(save, .programmeAct(id: "log.lift:\(key)", value: "Overhead Press", fields: ["load": "95", "count": "8"], nonce: "s-\(try number(act))"))
        // why it cannot be stands on its sheet; with the sheet gone it is said
        let no = Desk.Answer.refused("invalid", field: "count", words: "Say how many reps, 200 at most.")
        var gone = desk
        XCTAssertEqual(desk.answered(act, no, now: now), [])
        XCTAssertEqual(desk.set?.bad?.text, "Say how many reps, 200 at most.")
        _ = gone.press(.dragged, now: now)
        XCTAssertNil(gone.set)
        XCTAssertEqual(gone.answered(act, no, now: now), [.say("Say how many reps, 200 at most.")])
        let (_, second) = try asked(desk.press(.save, now: now))
        _ = desk.answered(second, .ok(["ok": true]), now: now)
        XCTAssertNil(desk.set)
    }

    /// One that was done before stands as it was done then, and Save files it as it stands: what the sheet shows is what is filed.
    func testOneThatWasLeftOutAndWasDoneBefore() throws {
        try openLog()
        let (_, source) = try asked(desk.press(.tap(.page("log:\(key)")), now: now))
        _ = desk.answered(source, try reply("choose", "choose-log"), now: now)
        after(1)
        let (read, first) = try asked(desk.press(.pick("Arnold Press"), now: now))
        XCTAssertEqual(read, .programmeRead(what: "log", key: key, fields: nil, text: "Arnold Press"))
        _ = desk.answered(first, try reply("log", "log-known"), now: now)
        after(1)
        XCTAssertEqual([desk.set?.text(.load), desk.set?.text(.count)], ["35", "10"])
        XCTAssertEqual(desk.set?.ask?.options.count, 5, "and how hard it was can be said")
        XCTAssertEqual(desk.set?.can, true, "nothing has to be typed")
        let (save, act) = try asked(desk.press(.save, now: now))
        XCTAssertEqual(save, .programmeAct(id: "log.lift:\(key)", value: "Arnold Press", fields: [:], nonce: "s-\(try number(act))"))
        _ = desk.answered(act, .ok(["ok": true]), now: now)
        XCTAssertNil(desk.set)
    }

    // MARK: Any order

    /// The least a page can be: it answers a read with the very fields it was asked with, and does a press once for its nonce.
    private struct Page {
        var done: [String: Intent] = [:]
        var twice = 0
        static let plan = try? FixtureFiles.json("programme/plan.json")

        static func words(_ f: [String: String]?) -> String { (f ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ") }

        mutating func answer(_ i: Intent) -> ProgrammeDesk.Answer {
            switch i {
            case .programmeRead("plan", _, _, _): return .ok(.object(["ok": true, "plan": Self.plan ?? .null]))
            case .programmeRead("lift", let key, let f, _):
                func number(_ id: String, _ own: String, _ more: [String: JSONValue]) -> JSONValue { .object(["text": .string(f?[id] ?? own), "step": 1, "least": 0].merging(more) { $1 }) }
                let said = Self.words(f)
                return .ok(.object(["ok": true, "lift": .object([
                    "key": .string(key ?? ""), "title": .string((key ?? "") + " " + (f?["swap"] ?? "")), "sub": "", "sets": "", "was": [], "load": number("load", "100", ["unit": "lb", "most": 900]),
                    "many": number("sets", "4", ["word": "sets", "one": "set", "most": 20]), "count": number("count", "6", ["word": "reps", "one": "rep"]), "say": .string(said), "can": .bool(!said.isEmpty),
                ])]))
            case .programmeRead("choose", let key, _, let text):
                return .ok(.object(["ok": true, "choose": .object(["key": .string(key ?? ""), "title": .string("of " + (text ?? "")), "by": [], "lists": [["rows": [["id": "Dips", "title": "Dips", "last": ""], ["id": "Rows", "title": "Rows", "last": ""]]]]])]))
            case .programmeAct(_, _, _, let nonce):
                if done[nonce] != nil { twice += 1 } else { done[nonce] = i }
                return .ok(["ok": true])
            default: return .ok(["ok": true])
            }
        }
    }

    /// Whatever is pressed and typed, and however late, lost or out of order the answers come: once all is quiet, what the page
    /// said last is about what stands there; what somebody typed is never lost or put back; one press is at work at a time,
    /// and none is ever done twice.
    func testAnyOrderOfPressesAndAnswers() throws {
        continueAfterFailure = false
        var tally: [String: Int] = [:]
        for walk in 1...600 {
            var seed = UInt64(walk) &* 0x9E37_79B9_7F4A_7C15
            func roll(_ n: Int) -> Int {
                seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
                return Int(seed % UInt64(n))
            }
            var desk = Desk(place: .plan(week: nil, day: nil), seed: "w\(walk)", logs: 7), page = Page(), out: [(Intent, Desk.Source)] = [], typed: [String: String] = [:], story: [String] = [], acts = 0, missed = 0
            var now = Date(timeIntervalSince1970: 1000)
            func take(_ orders: [Desk.Order]) {
                for case .ask(let i, let s) in orders {
                    out.append((i, s))
                    if case .act = s { acts += 1 }
                }
                XCTAssertLessThanOrEqual(out.filter { if case .act = $0.1 { return true } else { return false } }.count, 1, "walk \(walk): \(story)")
            }
            /// The page does what it was asked and says so; does it and its answer is lost; never hears of it; or refuses.
            func settle(_ k: Int, _ how: Int) {
                let (intent, source) = out.remove(at: k), was = desk.lift, acts: Bool = { if case .act = source { return true } else { return false } }()
                var answer = Desk.Answer.failed, saves = false
                if case .programmeAct(let id, _, _, _) = intent { saves = id.hasPrefix("save:") }
                switch how {
                case 0: _ = page.answer(intent)
                case 1: break
                case 2: answer = .refused("failed", field: nil, words: nil)
                case 3: answer = .refused("stale", field: nil, words: nil)
                case 4 where acts: answer = .refused("invalid", field: "load", words: "No.")
                case 5 where acts: answer = .refused("busy", field: nil, words: nil)
                default: answer = page.answer(intent)
                }
                if acts, 1...5 ~= how { missed += 1 }
                if acts || was != nil { tally["\(acts ? "act" : "read") \(how < 6 ? how : 6)", default: 0] += 1 }
                let orders = desk.answered(source, answer, now: now), at = "walk \(walk): \(story.suffix(14))"
                take(orders)
                // what was typed stays; only one that was to take its place, and has no numbers, goes again, and that is said
                if let l = desk.lift, let was, l.key == was.key, l.fields != was.fields { XCTAssertEqual([l.settled, orders.contains(.failed)], [true, true], "an answer moved what was typed, " + at) }
                if let l = desk.lift, let r = l.read { XCTAssertTrue(r.title.hasPrefix(l.key), "\(r.title) under \(l.key), " + at) }
                guard acts else { return }
                XCTAssertNil(desk.working, at)
                switch answer {
                case .refused("invalid", _, _): XCTAssertTrue(saves && desk.lift?.bad?.text == "No." || orders == [.say("No.")], "why it was refused, " + at)
                case .refused("stale", _, _): XCTAssertEqual([desk.lift == nil, desk.list == nil, orders.first == .gone], [true, true, true], at)
                case .refused: XCTAssertEqual(orders, [], at); XCTAssertEqual(desk.lift, was, at)
                // said, and what stands there read once more where something changed in the wait
                case .failed: XCTAssertEqual(orders.first, .failed, at); XCTAssertTrue(orders.dropFirst().allSatisfy { if case .ask(.programmeRead, _) = $0 { return true } else { return false } }, at); XCTAssertEqual(desk.lift, was, at)
                case .ok: if saves { XCTAssertNil(desk.lift, at) }
                }
            }
            take(desk.shown())
            for _ in 0..<60 {
                now = now.addingTimeInterval(Double(roll(8)) * 0.15)
                let before = desk.lift?.key, pressed = desk.presses
                defer { if desk.presses > pressed, let last = story.last { tally[last, default: 0] += 1 } }
                switch roll(16) {
                case 0: story.append("lift"); take(desk.press(.lift(["3/Push/A", "3/Push/B"][roll(2)]), now: now))
                case 1, 2: story.append("step"); take(desk.step(Desk.Field.allCases[roll(3)], roll(2) * 2 - 1, now: now))
                case 3: story.append("type"); take(desk.type(["", "5", "77", "x"][roll(4)], Desk.Field.allCases[roll(3)]))
                case 4, 10: story.append("save"); take(desk.press(.save, now: now))
                case 5: story.append("list"); if let k = desk.lift?.key { take(desk.press(.tap(.page("swap:" + k)), now: now)) }
                case 6, 11: story.append("pick"); take(desk.press(.pick(["Dips", "Rows"][roll(2)]), now: now))
                case 7: story.append("look"); take(desk.look(["", "d", "di"][roll(3)]))
                case 8: story.append("close"); take(desk.press(roll(2) == 0 ? .close : .dragged, now: now))
                case 9:
                    if roll(4) > 0 { story.append("moved"); take(desk.moved(logs: roll(1000))) } else {
                        story.append("away")
                        desk.away()
                        for k in out.indices.reversed() where roll(2) == 0 {
                            let (i, source) = out.remove(at: k), done: Bool = { if case .programmeAct = i { return true } else { return false } }()
                            XCTAssertEqual(desk.answered(source, .refused("off", field: nil, words: nil), now: now), [], "walk \(walk): \(story)")
                            if done { acts -= 1 }
                        }
                        XCTAssertEqual(desk.moved(logs: roll(1000)), [])
                        take(desk.shown())
                    }
                default: if !out.isEmpty { story.append("answer"); settle(roll(out.count), roll(14)) }
                }
                if before != desk.lift?.key { typed = [:] }
                typed = desk.lift?.fields ?? [:]
            }
            while !out.isEmpty { settle(0, 9) }
            // a read may have come to nothing just before: with one more, and one more letter in the list, all of it is said
            take(desk.again())
            if let l = desk.list { take(desk.look(l.text + "p")) }
            while !out.isEmpty { settle(0, 9) }
            if let l = desk.lift {
                XCTAssertTrue(l.current, "walk \(walk): \(story)")
                XCTAssertEqual(l.read?.say ?? "", Page.words(typed), "walk \(walk): \(story)")
                XCTAssertEqual(l.read?.title, l.key + " " + (typed["swap"] ?? ""), "walk \(walk): another one's numbers: \(story)")
                for f in Desk.Field.allCases { XCTAssertEqual(l.text(f), typed[f.rawValue] ?? ["load": "100", "sets": "4", "count": "6"][f.rawValue], "walk \(walk)") }
            }
            if let l = desk.list { XCTAssertEqual([l.current, l.read?.title == "of " + l.text], [true, true], "walk \(walk): \(story)") }
            XCTAssertNil(desk.working, "walk \(walk)")
            XCTAssertEqual(page.done.count + page.twice + missed, acts, "walk \(walk): each press reached the page")
        }
        for k in 0...6 { for w in ["act", "read"] where w == "act" || k < 4 { XCTAssertGreaterThan(tally["\(w) \(k)"] ?? 0, 5, "\(w) \(k): \(tally)") } }
        for (k, n) in ["save": 150, "pick": 50, "list": 300] { XCTAssertGreaterThan(tally[k] ?? 0, n, "\(k): \(tally)") }
    }

    /// A workout on file as the page keeps it. Each set has words of its own, whatever its numbers: a correction can be followed to the
    /// very set that stood on the glass when it was pressed.
    private struct Filed {
        struct Set: Equatable { var id: Int, load: String, count: String }
        struct Lift: Equatable { var name: String, sets: [Set] }

        var lifts = [Lift(name: "Bench", sets: [Set(id: 1, load: "100", count: "5"), Set(id: 2, load: "100", count: "5"), Set(id: 3, load: "90", count: "8")]),
                     Lift(name: "Rows", sets: [Set(id: 4, load: "80", count: "8"), Set(id: 5, load: "80", count: "8")]), Lift(name: "Press", sets: [Set(id: 6, load: "50", count: "10")])]
        var before: [Lift]?
        var last = 6, logs = 7
        var done: [String: ProgrammeDesk.Answer] = [:]
        /// What was meant, and what the page changed for it.
        var hits: [(verb: String, meant: String, hit: String)] = []
        static let by = (try? FixtureFiles.json("programme/log.json"))?["lifts"]?.array?.first?["by"] ?? .null

        static func json(_ s: Set, _ n: Int) -> JSONValue { ["n": .number(Double(n + 1)), "text": .string("#\(s.id)"), "lines": [.string("#\(s.id)")], "load": .string(s.load), "count": .string(s.count), "spoken": .string("Set \(n + 1), #\(s.id) \(s.load) \(s.count)")] }

        var log: JSONValue {
            .object(["key": "7:2026-10-06", "title": "Push", "sub": "", "lifts": .array(lifts.enumerated().map { i, l in
                .object(["i": .number(Double(i)), "name": .string(l.name), "by": Self.by, "sets": .array(l.sets.enumerated().map { Self.json($1, $0) })])
            })])
        }

        mutating func change(_ to: [Lift]) { (before, lifts, logs) = (lifts, to, logs + 1) }

        /// It works its messages off one after the other, as they are sent; a press by its number once.
        mutating func answer(_ i: Intent, meant: String) -> ProgrammeDesk.Answer {
            switch i {
            case .programmeRead("log", _, _, let name?):
                return .ok(["ok": true, "log": .object(["key": "7:2026-10-06", "title": .string(name), "by": Self.by, "set": ["n": 1, "text": "", "lines": [""], "load": "0", "count": "", "spoken": ""]])])
            case .programmeRead("log", _, _, _): return .ok(["ok": true, "log": log])
            case .programmeRead("choose", let key, _, let text):
                return .ok(.object(["ok": true, "choose": .object(["key": .string(key ?? ""), "title": .string("of " + (text ?? "")), "by": [], "lists": [["rows": .array(["Dips", "Fly", "Curl"].map { ["id": .string($0), "title": .string($0), "last": ""] })]]])]))
            case .programmeAct(let id, let value, let fields, let nonce):
                if let was = done[nonce] { return was }
                let out = act(id, value, fields ?? [:], meant)
                if case .ok = out { done[nonce] = out }
                return out
            default: return .ok(["ok": true])
            }
        }

        private mutating func act(_ id: String, _ value: String?, _ f: [String: String], _ meant: String) -> ProgrammeDesk.Answer {
            let verb = String(id.prefix { $0 != ":" }), at = id.split(separator: "/").dropFirst().compactMap { Int($0) }, stale = ProgrammeDesk.Answer.refused("stale", field: nil, words: nil), ok = ProgrammeDesk.Answer.ok(["ok": true])
            var to = lifts
            if verb == "log.lift" {
                guard let value, !to.contains(where: { $0.name == value }) else { return .refused("invalid", field: nil, words: "It is in this workout already.") }
                guard let n = f["count"], !n.isEmpty else { return .refused("invalid", field: "count", words: "Say how many reps you did.") }
                last += 1
                to.append(Lift(name: value, sets: [Set(id: last, load: f["load"] ?? "0", count: n)]))
                hits.append((verb, meant, value))
                change(to)
                return ok
            }
            guard let i = at.first, to.indices.contains(i) else { return stale }
            switch verb {
            case "log.out":
                if let value, value != to[i].name { return stale }
                hits.append((verb, meant, to[i].name))
                guard to.count > 1 else { return .refused("invalid", field: nil, words: "It is the only exercise.") }
                to.remove(at: i)
            case "log.name":
                if let was = f["was"], was != to[i].name { return stale }
                guard let value, !to.contains(where: { $0.name == value }) else { return .refused("invalid", field: nil, words: "It is in this workout already.") }
                hits.append((verb, meant, to[i].name))
                to[i].name = value
            case "log.set", "log.less":
                guard at.count == 2, at[1] <= to[i].sets.count, verb == "log.set" || at[1] < to[i].sets.count else { return stale }
                let new = at[1] == to[i].sets.count, n = new ? at[1] - 1 : at[1]
                if let was = f["was"], Self.json(to[i].sets[n], n)["spoken"]?.string != was { return stale }
                hits.append((verb, meant, (new ? "after " : "") + "#\(to[i].sets[n].id)"))
                if verb == "log.less" {
                    guard to.count > 1 || to[i].sets.count > 1 else { return .refused("invalid", field: nil, words: "It is the last set.") }
                    to[i].sets.remove(at: n)
                    if to[i].sets.isEmpty { to.remove(at: i) }
                } else {
                    var s = to[i].sets[n]
                    if new { last += 1; s.id = last }
                    s.load = f["load"] ?? s.load
                    s.count = f["count"] ?? s.count
                    if new { to[i].sets.append(s) } else { to[i].sets[n] = s }
                }
            default: return stale
            }
            change(to)
            return ok
        }
    }

    /// Whatever is pressed on a workout that is filed, however late its answers come, and with an Undo in between: a press changes the
    /// set and the exercise that stood under the finger, or nothing; and once all is quiet the glass has what is on file.
    func testAnyOrderOnAFiledWorkout() throws {
        continueAfterFailure = false
        var worked: [String: Int] = [:], undone = 0
        for walk in 1...600 {
            var seed = UInt64(walk) &* 0x9E37_79B9_7F4A_7C15
            func roll(_ n: Int) -> Int {
                seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
                return Int(seed % UInt64(n))
            }
            var desk = Desk(place: .log("7:2026-10-06"), seed: "f\(walk)", logs: 7), page = Filed(), out: [(Desk.Source, Desk.Answer)] = [], story: [String] = [], meant = "", now = Date(timeIntervalSince1970: 1000)
            func take(_ orders: [Desk.Order]) {
                for case .ask(let i, let s) in orders {
                    // its answer is on the way, comes to nothing after it was done, or it never got there
                    let lost = roll(12)
                    let answer = lost == 0 ? Desk.Answer.failed : page.answer(i, meant: meant)
                    out.append((s, lost == 1 ? .failed : answer))
                    if case .act = s { story.append("[\(i.name) \(meant)]") }
                }
                for h in page.hits { XCTAssertEqual(h.hit, h.meant, "walk \(walk): \(story.suffix(14))") }
            }
            func settle(_ k: Int) {
                let (source, answer) = out.remove(at: k), was = desk.set
                take(desk.answered(source, answer, now: now))
                if let s = desk.set, let was, s.name == was.name, s.at == was.at { XCTAssertEqual(s.fields, was.fields, "walk \(walk): an answer moved what was typed: \(story.suffix(14))") }
            }
            take(desk.shown())
            for _ in 0..<70 {
                now = now.addingTimeInterval(Double(roll(8)) * 0.15)
                let lifts = desk.log?.lifts ?? [], l = lifts.isEmpty ? nil : lifts[roll(lifts.count)]
                switch roll(21) {
                case 0, 1, 2:
                    guard let l, desk.set == nil, desk.list == nil else { break }
                    let n = roll(l.sets.count + 1), say = n < l.sets.count ? l.sets[n].text : "after " + l.sets[n - 1].text
                    take(desk.press(.set(lift: l.i, set: n), now: now))
                    if desk.set != nil { meant = say; story.append("open \(say)") }
                case 3, 4: story.append("type"); take(desk.type(["", "5", "77"][roll(3)], roll(2) == 0 ? .load : .count))
                case 5: story.append("step"); take(desk.step(roll(2) == 0 ? .load : .count, roll(2) * 2 - 1, now: now))
                case 6, 7: story.append("save"); take(desk.press(.save, now: now))
                case 8: story.append("less"); take(desk.press(.less, now: now))
                case 9: story.append("close"); take(desk.press(roll(2) == 0 ? .close : .dragged, now: now))
                case 10:
                    guard let l, desk.set == nil, desk.list == nil else { break }
                    let was = desk.press(.tap(roll(2) == 0 ? .act("log.out:7:2026-10-06/\(l.i)", value: l.name) : .page("log:7:2026-10-06/\(l.i)")), now: now)
                    if !was.isEmpty { meant = l.name }
                    story.append("menu of \(l.name)")
                    take(was)
                case 11:
                    guard desk.set == nil, desk.list == nil else { break }
                    story.append("add")
                    take(desk.press(.tap(.page("log:7:2026-10-06")), now: now))
                case 12:
                    let id = ["Dips", "Fly", "Curl"][roll(3)], adds = desk.list?.key == "log:7:2026-10-06"
                    if desk.list != nil, adds { meant = id }
                    story.append("pick \(id)")
                    take(desk.press(.pick(id), now: now))
                case 13:
                    // the toast's Undo is the shell's: the page takes its last change back, and its next model says so
                    if roll(2) == 0, let b = page.before { undone += 1; story.append("undo"); page.lifts = b; page.before = nil; page.logs += 1 }
                    take(desk.moved(logs: page.logs))
                default: if !out.isEmpty { story.append("answer"); settle(roll(out.count)) }
                }
            }
            take(desk.moved(logs: page.logs + 1))
            while !out.isEmpty { settle(0) }
            for h in page.hits { worked[h.verb, default: 0] += 1 }
            XCTAssertNil(desk.working, "walk \(walk)")
            // a read may have been lost at the very end: one more look, which is not
            func glass() -> [[String]] { (desk.log?.lifts ?? []).map { [$0.name] + $0.sets.map(\.text) } }
            let file = page.lifts.map { l in [l.name] + l.sets.map { "#\($0.id)" } }
            for _ in 0..<40 where glass() != file { take(desk.again()); while !out.isEmpty { settle(0) } }
            XCTAssertEqual(glass(), file, "walk \(walk): \(story.suffix(14))")
        }
        for v in ["log.set", "log.less", "log.name", "log.out", "log.lift"] { XCTAssertGreaterThan(worked[v] ?? 0, 25, "\(v): \(worked)") }
        XCTAssertGreaterThan(undone, 200)
    }

    func testOneThatWasLeftOutHasNoNumbers() throws {
        try openLog()
        let (_, source) = try asked(desk.press(.tap(.page("log:\(key)")), now: now))
        _ = desk.answered(source, try reply("choose", "choose-log"), now: now)
        after(1)
        let (_, first) = try asked(desk.press(.pick("Overhead Press"), now: now))
        XCTAssertEqual(desk.answered(first, .failed, now: now), [.failed])
        XCTAssertNil(desk.set)
    }

    // MARK: What was typed and not saved

    /// A sheet pulled down, and another exercise's row, are no Cancel: what was typed stands there again when that exercise is
    /// opened again. Cancel and a Save end it.
    func testWhatWasTypedComesBack() throws {
        try open()
        try lift(bench, "lift")
        let (_, typed) = try asked(desk.type("195", .load))
        XCTAssertEqual(desk.press(.dragged, now: now), [])
        XCTAssertNil(desk.lift)
        XCTAssertEqual(desk.answered(typed, try reply("lift", "lift-typed"), now: now), [], "nobody waits for it")
        XCTAssertNil(desk.lift)
        after(1)
        let (again, source) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(again, .programmeRead(what: "lift", key: bench, fields: ["load": "195"], text: nil))
        XCTAssertEqual(desk.lift?.fields, ["load": "195"])
        XCTAssertEqual(desk.answered(source, try reply("lift", "lift-typed"), now: now), [])
        XCTAssertEqual(desk.lift?.can, true)
        after(1)
        // another row in its place
        let (_, other) = try asked(desk.press(.lift(press), now: now))
        XCTAssertEqual(desk.lift?.fields, [:], "what is typed is that exercise's own")
        _ = desk.answered(other, try reply("lift", "lift-flat"), now: now)
        after(1)
        let (_, back) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(desk.lift?.fields, ["load": "195"])
        _ = desk.answered(back, try reply("lift", "lift-typed"), now: now)
        after(1)
        // Cancel
        XCTAssertEqual(desk.press(.close, now: now), [])
        after(1)
        let (anew, _) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(anew, .programmeRead(what: "lift", key: bench, fields: nil, text: nil))
    }

    /// A read that came to nothing costs nobody what they typed.
    func testWhatWasTypedOutlivesAFailedRead() throws {
        try open()
        try lift(bench, "lift")
        let (_, typed) = try asked(desk.type("195", .load))
        _ = desk.answered(typed, try reply("lift", "lift-typed"), now: now)
        XCTAssertEqual(desk.press(.dragged, now: now), [])
        after(1)
        let (_, lost) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(desk.answered(lost, .failed, now: now), [.failed])
        XCTAssertNil(desk.lift)
        after(1)
        let (again, _) = try asked(desk.press(.lift(bench), now: now))
        XCTAssertEqual(again, .programmeRead(what: "lift", key: bench, fields: ["load": "195"], text: nil))
    }

    /// One that went by a change and came back by its Undo stands as the programme has it.
    func testWhatWasTypedGoesWithTheExercise() throws {
        try open()
        for gone in ["read", "press"] {
            try lift(bench, "lift")
            let (_, typed) = try asked(desk.type("195", .load))
            _ = desk.answered(typed, try reply("lift", "lift-typed"), now: now)
            _ = desk.press(.dragged, now: now)
            after(1)
            let (_, back) = try asked(desk.press(.lift(bench), now: now))
            if gone == "read" {
                XCTAssertEqual(desk.answered(back, .refused("stale", field: nil, words: nil), now: now), [.gone], gone)
            } else {
                _ = desk.answered(back, try reply("lift", "lift-typed"), now: now)
                after(1)
                let (_, saved) = try asked(desk.press(.save, now: now))
                XCTAssertEqual(desk.answered(saved, .refused("stale", field: nil, words: nil), now: now).first, .gone, gone)
            }
            XCTAssertNil(desk.lift, gone)
            after(1)
            let (anew, source) = try asked(desk.press(.lift(bench), now: now))
            XCTAssertEqual(anew, .programmeRead(what: "lift", key: bench, fields: nil, text: nil), gone)
            _ = desk.answered(source, try reply("lift", "lift"), now: now)
            after(1)
            XCTAssertEqual(desk.press(.close, now: now), [], gone)
            XCTAssertNil(desk.lift, gone)
            after(1)
        }
    }

    func testASaveEndsWhatWasTyped() throws {
        try open()
        try lift(bench, "lift")
        let (_, typed) = try asked(desk.type("195", .load))
        _ = desk.answered(typed, try reply("lift", "lift-typed"), now: now)
        let (_, saved) = try asked(desk.press(.save, now: now))
        _ = desk.answered(saved, .ok(["ok": true]), now: now)
        after(1)
        _ = desk.press(.lift(bench), now: now)
        XCTAssertEqual(desk.lift?.fields, [:])
    }

    /// Pulled away while its Save was at work: that one went through, and nothing of it is left to be saved once more.
    func testASaveThatOutlivesItsSheet() throws {
        for (answer, kept) in [(Desk.Answer.ok(["ok": true]), [:]), (.failed, ["load": "195"])] as [(Desk.Answer, [String: String])] {
            desk = Desk(place: .plan(week: nil, day: nil), seed: "s", logs: 7)
            try open()
            try lift(bench, "lift")
            let (_, typed) = try asked(desk.type("195", .load))
            _ = desk.answered(typed, try reply("lift", "lift-typed"), now: now)
            let (_, saved) = try asked(desk.press(.save, now: now))
            _ = desk.press(.dragged, now: now)
            _ = desk.answered(saved, answer, now: now)
            after(1)
            _ = desk.press(.lift(bench), now: now)
            XCTAssertEqual(desk.lift?.fields, kept)
        }
    }

    /// The whole sheet is pulled away, whatever stands on it.
    func testPulledAwayWithTheListOnIt() throws {
        try open()
        try lift(press, "lift-flat")
        _ = desk.press(.tap(.page("swap:" + press)), now: now)
        XCTAssertEqual(desk.press(.dragged, now: now), [], "a finger that pulls is no second tap: it needs no rest")
        XCTAssertNil(desk.list)
        XCTAssertNil(desk.lift)
        try openLog()
        _ = desk.press(.set(lift: 0, set: 1), now: now)
        _ = desk.type("190", .load)
        _ = desk.press(.dragged, now: now)
        XCTAssertNil(desk.set)
        after(1)
        _ = desk.press(.set(lift: 0, set: 1), now: now)
        XCTAssertEqual(desk.set?.fields, [:], "a set's two numbers are typed anew")
    }

    /// The top of what lies there goes first.
    func testCloseTakesTheTopOne() throws {
        try open()
        try lift(press, "lift-flat")
        _ = desk.press(.tap(.page("swap:" + press)), now: now)
        after(1)
        _ = desk.press(.close, now: now)
        XCTAssertNil(desk.list)
        XCTAssertNotNil(desk.lift)
        after(1)
        _ = desk.press(.close, now: now)
        XCTAssertNil(desk.lift)
    }
}
