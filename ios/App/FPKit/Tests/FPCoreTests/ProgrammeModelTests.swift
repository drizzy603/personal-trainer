import Foundation
import XCTest
@testable import FPCore

/// What the page answers about the programme (build 69): every file it built (`Fixtures/programme`, `node tests/golden/dump-programme.js`)
/// read whole, key by key (what was read written out again is the file), the words the screen stands on typed by hand, and what
/// the decoder refuses or leaves out of a broken one.
final class ProgrammeModelTests: XCTestCase {
    private func json(_ name: String) throws -> JSONValue { try FixtureFiles.json("programme/\(name).json") }
    private func plan(_ name: String = "plan") throws -> ProgrammePlan { try ProgrammePlan(json: json(name)) }
    private func lift(_ name: String) throws -> ProgrammeLift { try ProgrammeLift(json: json(name)) }
    private func choice(_ name: String) throws -> ProgrammeChoice { try ProgrammeChoice(json: json(name)) }
    private func log(_ name: String) throws -> ProgrammeLog { try ProgrammeLog(json: json(name)) }

    /// One of the page's files with something else in it: what a page newer or odder than this build might send.
    private func changed(_ name: String, _ change: (inout [String: JSONValue]) -> Void) throws -> JSONValue {
        var o = try XCTUnwrap(json(name).object)
        change(&o)
        return .object(o)
    }

    // MARK: Whole files

    /// Nothing is lost, nothing is made up.
    func testEveryPageBuiltAnswerIsReadWhole() throws {
        let files = FixtureFiles.files(in: "programme")
        XCTAssertEqual(files.map { $0.deletingPathExtension().lastPathComponent }.filter { !$0.contains("-") }, ["choose", "lift", "log", "plan"])
        XCTAssertEqual(files.count, 24)
        for url in files {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), name = url.deletingPathExtension().lastPathComponent
            let out: JSONValue, skipped: [String]
            switch name.split(separator: "-")[0] {
            case "plan": let p = try ProgrammePlan(json: json); (out, skipped) = (ProgrammeOut.plan(p), p.skipped)
            case "lift": let l = try ProgrammeLift(json: json); (out, skipped) = (ProgrammeOut.lift(l), l.skipped)
            case "choose": let c = try ProgrammeChoice(json: json); (out, skipped) = (ProgrammeOut.choice(c), c.skipped)
            default: let l = try ProgrammeLog(json: json); (out, skipped) = (ProgrammeOut.log(l), l.skipped)
            }
            XCTAssertEqual(skipped, [], name)
            XCTAssertEqual(out.jsonText, json.jsonText, name)
        }
    }

    // MARK: Where a key leads

    func testAPlace() {
        XCTAssertEqual(ProgrammePlace(key: "pg:plan"), .plan(week: nil, day: nil))
        XCTAssertEqual(ProgrammePlace(key: "pg:plan:5/Pull"), .plan(week: 5, day: "Pull"))
        XCTAssertEqual(ProgrammePlace(key: "pg:log:1791280800000:2026-10-06"), .log("1791280800000:2026-10-06"))
        for key in ["pg:plan", "pg:plan:12/Legs2", "pg:log:7:2026-10-06"] { XCTAssertEqual(ProgrammePlace(key: key)?.key, key) }
        for key in ["", "pg", "pg:", "plan", "pg:plan:", "pg:plan:5", "pg:plan:0/Push", "pg:plan:x/Push", "pg:plan:5/", "pg:plan:5/Push/Bench Press", "pg:log", "pg:log:", "pg:other", "lift:Bench Press", "schedule"] {
            XCTAssertNil(ProgrammePlace(key: key), key)
        }
    }

    // MARK: The whole of it

    func testTheWeeks() throws {
        let p = try plan()
        XCTAssertEqual([p.title, p.lead, p.by, p.unit], ["Your programme", "Week 3 of 12", "Built by your coach", "lb"])
        XCTAssertEqual(p.now, 3)
        XCTAssertEqual(p.day, "Push", "a Thursday")
        XCTAssertEqual(p.round, ProgrammePlan.Link(title: "Your next 12 weeks", sub: "Round 2 starts Mon, Dec 14", tap: .open("nextround", args: nil)))
        XCTAssertEqual(p.weeks.map(\.n), Array(1...12))
        // Pull stands as it stood; Bench Press goes up by 5 lb a week, and Overhead Press went from 95 to 100 in the third
        XCTAssertEqual(p.heavy["Pull"], [1, 1, 1, nil, 1, 1, 1, nil, 1, 1, 1, nil])
        XCTAssertEqual(p.heavy["Push"], [1, 1.007, 1.027, nil, 1.041, 1.048, 1.054, nil, 1.067, 1.074, 1.08, nil])
        XCTAssertEqual(p.weeks.filter(\.light).map(\.n), [4, 8, 12])
        XCTAssertEqual(p.weeks.filter(\.gone).map(\.n), [1, 2])
        XCTAssertEqual([p.week(3)?.say, p.week(3)?.note, p.week(4)?.say, p.week(4)?.note], ["Base block", "Leave two in the tank on every set.", "A lighter week", nil])
        XCTAssertEqual(p.week(3)?.days.map { "\($0.name), \($0.when)" }, ["Push, Monday and Thursday", "Pull, Tuesday", "Arms, Saturday"])
        XCTAssertNil(p.week(0))
        XCTAssertNil(p.week(13))
        XCTAssertNil(p.note)
        XCTAssertEqual([p.here, p.back, p.none], ["This week", "Back to this week", nil])
        // a programme made on a Thursday starts on Monday, and one that is over is no week of anybody's
        for (said, back) in [("Starts Monday", "Back to week 3"), ("Finished", "Back to week 3")] {
            let q = try ProgrammePlan(json: changed("plan") { $0["here"] = .string(said) })
            XCTAssertEqual([q.here, q.back], [said, back])
        }
        XCTAssertEqual(try plan("plan-kg").note, "Today\u{2019}s workout keeps the plan it started with.")
    }

    func testADay() throws {
        let p = try plan(), days = try XCTUnwrap(p.week(3)).days
        XCTAssertEqual(days[0].rows.map(\.load), [185, 30, 50, 100])
        XCTAssertEqual(days[1].rows.map(\.load), [135, nil, nil, 40, 20], "nothing to load, nothing to draw")
        XCTAssertEqual(days[0].rows.map(\.exercise.joined), [false, false, true, false], "Triceps Pushdown to the one over it, as on the Log")
        XCTAssertEqual(days[0].rows.map { ProgrammePlan.key(3, $0) }, ["3/Push/Bench Press", "3/Push/Cable Fly", "3/Push/Triceps Pushdown", "3/Push/Overhead Press"])
        XCTAssertEqual(days[0].foot.map(\.tap), [.act("order:3/Push", value: nil), .act("reset:3/Push", value: nil)])
        XCTAssertEqual(days[1].foot.map(\.say), ["Barbell Curl was taken off by you.", nil])
        XCTAssertEqual(days[0].rows.map(\.yours), [nil, nil, nil, "Changed by you"])
        XCTAssertEqual(days[1].rows.map(\.yours), [nil, nil, "Changed by you", "Added by you", nil], "Pull Up was made the main lift")
        XCTAssertEqual(days[0].rows.map(\.exercise.sub), ["225 lb by week 11", nil, nil, nil], "where it goes stands apart from whose it is")
        XCTAssertEqual(days.map { $0.last?.title }, ["Last workout", nil, nil])
        guard case .page(let key)? = days[0].last?.tap else { return XCTFail("the way to it") }
        XCTAssertTrue(key.hasPrefix("pg:log:"), key)
        XCTAssertEqual(p.weeks.filter { w in w.days.contains { $0.last != nil } }.map(\.n), [3], "in this week alone")
    }

    /// A day with nothing on it: what it could start with, and the Coach only where there is one.
    func testAnEmptyDay() throws {
        let p = try plan(), start = try XCTUnwrap(p.empty["Arms"])
        XCTAssertEqual(start.rows.map(\.title), ["Close Grip Bench Press", "Barbell Curl", "Skull Crushers", "Hammer Curl", "Cable Crunch"])
        XCTAssertEqual(start.coach?.tap, .open("coach:Arms", args: nil))
        let kg = try XCTUnwrap(plan("plan-kg").empty["Arms"])
        XCTAssertNil(kg.coach)
        XCTAssertEqual(kg.rows[1].figure, .number("22.5", unit: "kg"))
    }

    // MARK: One exercise

    func testOneExercise() throws {
        let l = try lift("lift"), e = try XCTUnwrap(l.edit)
        XCTAssertEqual([l.key, l.title, l.sub, l.sets], ["3/Push/Bench Press", "Bench Press", "Push, week 3", "4 sets of 6"])
        XCTAssertFalse(l.can, "nothing changed, nothing to save")
        XCTAssertNil(l.next)
        XCTAssertEqual([e.load.text, e.many.text, e.count.text], ["185", "4", "6"])
        XCTAssertEqual([e.many.unit("1"), e.many.unit("4"), e.many.unit("")], ["set", "sets", "sets"])
        XCTAssertEqual(e.load.under("185"), "45 and 25 on each side")
        XCTAssertFalse(e.fixed)
        XCTAssertEqual(e.effort?.options.map(\.title), ["0", "1", "2", "3", "4+"])
        XCTAssertEqual(l.menu.map(\.red), [false, false, true])
    }

    func testWhatIsTyped() throws {
        let l = try lift("lift-typed")
        XCTAssertTrue(l.can)
        XCTAssertEqual(l.next?.count, 12)
        XCTAssertEqual(l.asks.map(\.id), ["for", "same"])
        let bad = try lift("lift-bad")
        XCTAssertEqual(bad.bad, ProgrammeLift.Bad(field: "sets", text: "From 1 to 20 sets."))
        XCTAssertFalse(bad.can)
    }

    /// Of a week gone by nothing can be typed; a hold has no question about its effort, and a span of repetitions is read as it is.
    func testWhatCannotBeTyped() throws {
        let gone = try lift("lift-gone")
        XCTAssertNil(gone.edit)
        XCTAssertEqual([gone.over?.text, gone.over?.button?.title], ["Week 2 is over. A change starts in week 3.", "Change it from week 3 on"])
        XCTAssertEqual(gone.over?.button?.tap, .page("lift:3/Push/Bench Press"))
        XCTAssertEqual(gone.menu.count + gone.asks.count, 0)
        let held = try XCTUnwrap(lift("lift-held").edit)
        XCTAssertNil(held.effort)
        XCTAssertEqual(held.load.stands(for: held.load.text), "Body weight")
        XCTAssertEqual(try lift("lift-held").was, Array(repeating: nil, count: 12))
        let span = try XCTUnwrap(lift("lift-span").edit)
        XCTAssertEqual([try lift("lift-span").hint, try lift("lift").hint], ["Your coach set these reps.", nil])
        XCTAssertTrue(span.fixed)
        XCTAssertEqual(span.count.text, "12 to 15")
    }

    // MARK: A list to choose from

    func testAList() throws {
        let c = try choice("choose"), found = try choice("choose-found"), none = try choice("choose-none")
        XCTAssertEqual(c.lists.map(\.title), ["Works the same muscles", "You have done"])
        XCTAssertEqual(c.lists[0].rows[0], ProgrammeChoice.Row(id: "Arnold Press", title: "Arnold Press", sub: "Shoulders (dumbbells)", last: "35 lb last time", fig: .init(n: "35", unit: "lb", under: "last time"), off: nil))
        XCTAssertEqual(found.lists.map(\.title), [nil])
        XCTAssertEqual(found.lists[0].rows.prefix(2).map(\.off), ["On this day", nil])
        XCTAssertEqual(found.make, ProgrammeChoice.Make(id: "press", title: "Make \u{201C}press\u{201D} your own exercise"))
        XCTAssertEqual(none.none, "Nothing called \u{201C}qqq\u{201D}.")
    }

    // MARK: A workout that is filed

    func testAWorkoutThatIsFiled() throws {
        let l = try log("log"), bench = l.lifts[0]
        XCTAssertEqual(l.lifts.map(\.name), ["Bench Press", "Cable Fly", "Triceps Pushdown", "Plank"])
        XCTAssertEqual(l.add, .page("log:" + l.key))
        // a set's own numbers, in the fields its exercise is typed in
        let n = bench.numbers(bench.sets[2])
        XCTAssertEqual([n.load.text, n.load.unit, n.count.text, n.count.word], ["185", "lb", "5", "reps"])
        XCTAssertEqual(n.load.step, 5)
        XCTAssertEqual(bench.sets.map(\.effort), ["7", "8", "10"])
        XCTAssertNil(l.lifts[3].by.effort)
        XCTAssertNil(l.first)
        XCTAssertEqual(ProgrammeLog.key(l.key, lift: bench, set: bench.sets[2]), "1791280800000:2026-10-06/0/2", "as a press names it, by its places")
    }

    /// A lift that was left out: its first set, to be typed.
    func testALiftThatWasLeftOut() throws {
        let l = try log("log-left-out"), f = try XCTUnwrap(l.first)
        XCTAssertEqual([l.title, l.sub], ["Barbell Curl", "Set 1"])
        XCTAssertTrue(l.lifts.isEmpty)
        XCTAssertEqual([f.numbers.load.text, f.numbers.count.text], ["0", ""], "nothing to go by")
    }

    // MARK: A page newer or odder than this build

    func testAPartThatCannotBeReadIsLeftOutAlone() throws {
        let odd = try changed("plan") { o in
            var weeks = o["weeks"]?.array ?? [], w = weeks[2].object ?? [:], days = w["days"]?.array ?? [], push = days[0].object ?? [:], rows = push["rows"]?.array ?? []
            rows[1] = ["title": "No id"]
            rows[2] = "odd"
            push["rows"] = .array(rows)
            push["foot"] = [["word": "Dance", "tap": ["dance": "x"]]]
            days[0] = .object(push)
            days[1] = ["name": "No id"]
            w["days"] = .array(days)
            weeks[2] = .object(w)
            weeks[4] = nil
            o["weeks"] = .array(weeks)
            o["round"] = ["title": "Your next 12 weeks"]
            o["empty"] = ["Arms": ["rows": []], "Legs": "x"]
        }
        let p = try ProgrammePlan(json: odd)
        XCTAssertEqual(p.weeks.map(\.n), [1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12])
        XCTAssertEqual(p.week(5), nil)
        XCTAssertEqual(p.week(6)?.name, "Week 6")
        XCTAssertEqual(p.week(3)?.days.map(\.id), ["Push", "Arms"])
        XCTAssertEqual(p.week(3)?.days[0].rows.map(\.exercise.title), ["Bench Press", "Overhead Press"])
        XCTAssertNil(p.round)
        XCTAssertTrue(p.empty.isEmpty)
        XCTAssertEqual(p.skipped, ["weeks[2]: days[0] rows[1] no id", "weeks[2]: days[0] rows[2] not an object", "weeks[2]: days[0] foot[0] unknown tap", "weeks[2]: days[1] no id", "weeks[4]: not an object",
                                   "round: unknown tap", "empty.Arms: no rows", "empty.Legs: not an object"])
    }

    /// Without one of its numbers a lift is only read; a question, a row or the effort goes alone.
    func testALiftWithoutItsNumbersIsOnlyRead() throws {
        for (gone, what) in [("load", "no load"), ("many", "no many"), ("count", "no count")] {
            let l = try ProgrammeLift(json: changed("lift-typed") { $0[gone] = nil })
            XCTAssertNil(l.edit, gone)
            XCTAssertFalse(l.can, gone)
            XCTAssertEqual(l.skipped, ["edit: \(what)"], gone)
        }
        let odd = try ProgrammeLift(json: changed("lift") { o in
            o["asks"] = [["id": "for"], nil]
            o["menu"] = ["x"]
            o["effort"] = [:]
            o["coach"] = ["text": "The coach had"]
        })
        XCTAssertNotNil(odd.edit)
        XCTAssertNil(odd.edit?.effort)
        XCTAssertEqual(odd.asks.count + odd.menu.count, 0)
        XCTAssertEqual(odd.skipped, ["effort: no text", "asks[0]: no text", "asks[1]: not an object", "coach: not an object", "menu[0]: not an object"])
    }

    /// A set that cannot be read leaves the others their places.
    func testASetKeepsItsPlace() throws {
        let odd = try changed("log") { o in
            var lifts = o["lifts"]?.array ?? [], bench = lifts[0].object ?? [:], sets = bench["sets"]?.array ?? []
            sets[1] = "odd"
            bench["sets"] = .array(sets)
            lifts[0] = .object(bench)
            lifts[2] = ["name": "No place"]
            o["lifts"] = .array(lifts)
        }
        let l = try ProgrammeLog(json: odd), bench = l.lifts[0]
        XCTAssertEqual(l.lifts.map(\.name), ["Bench Press", "Cable Fly", "Plank"])
        XCTAssertEqual(bench.sets.map(\.n), [1, 3])
        XCTAssertEqual(ProgrammeLog.key(l.key, lift: l.lifts[2], set: l.lifts[2].sets[0]), "1791280800000:2026-10-06/3/0")
        XCTAssertEqual(l.skipped, ["lifts[0]: sets[1] not an object", "lifts[2]: no i"])
    }

    func testWithoutItsHeadThereIsNothing() throws {
        XCTAssertThrowsError(try ProgrammePlan(json: nil))
        XCTAssertThrowsError(try ProgrammePlan(json: changed("plan") { $0["weeks"] = [] }))
        XCTAssertThrowsError(try ProgrammePlan(json: changed("plan") { $0["now"] = nil }))
        XCTAssertThrowsError(try ProgrammeLift(json: changed("lift") { $0["key"] = nil }))
        XCTAssertThrowsError(try ProgrammeChoice(json: changed("choose") { $0["title"] = nil }))
        XCTAssertThrowsError(try ProgrammeLog(json: changed("log") { $0["lifts"] = [] }))
        XCTAssertThrowsError(try ProgrammeLog(json: changed("log-left-out") { $0["set"] = nil }))
    }

    /// How high each week's bar stands: by how heavy the day is in the working weeks beside each other, the lighter ones low.
    func testTheWeeksAsBars() throws {
        func bars(_ heavy: [Double?], of day: String = "Push") throws -> [Double] {
            try ProgrammePlan(json: changed("plan") {
                $0["weeks"] = .array(heavy.enumerated().map { ["n": .number(Double($0.offset + 1)), "light": .bool($0.element == nil)] })
                $0["heavy"] = ["Push": .array(heavy.map { $0.map { .number($0) } ?? nil }), "Pull": [1]]
                $0["now"] = 1
            }).bars(day, light: 12, least: 22, most: 44).map { ($0 * 10).rounded() / 10 }
        }
        XCTAssertEqual(try bars([1, 1.05, nil, 1.1]), [22, 33, 12, 44])
        XCTAssertEqual(try bars([1.2, 1.2, nil]), [33, 33, 12], "nothing between them: they stand in the middle")
        XCTAssertEqual(try bars([1, 1.02]), [27.5, 38.5], "a little more is drawn as a little more")
        XCTAssertEqual(try bars([nil, nil]), [12, 12], "nothing but lighter ones")
        XCTAssertEqual(try bars([1, 1.1, nil], of: "Pull"), [33, 33, 12], "a week nothing is said of stands in the middle")
        XCTAssertEqual(try bars([1, 1.1, nil], of: "Legs"), [33, 33, 12])
        XCTAssertEqual(try plan().bars("Push", light: 12, least: 22, most: 44).map { $0.rounded() }, [22, 24, 29, 12, 33, 35, 37, 12, 40, 42, 44, 12], "the staircase of the third day of the week")
    }

    /// What stands over a week in the bar.
    func testAWeeksOwnName() throws {
        let p = try plan()
        XCTAssertEqual([3, 7, 12].map { p.name($0) }, ["Week 3 of 12", "Week 7 of 12", "Week 12 of 12"])
    }

    /// The week it is is one of those there are.
    func testTheWeekItIs() throws {
        XCTAssertEqual(try ProgrammePlan(json: changed("plan") { $0["now"] = 40 }).now, 12)
        XCTAssertEqual(try ProgrammePlan(json: changed("plan") { $0["now"] = 0 }).now, 1)
    }
}

/// What was read, written out again in the contract's words, an unset field left out.
enum ProgrammeOut {
    typealias Out = ProgressOut
    typealias W = WorkoutOut

    static func link(_ l: ProgrammePlan.Link) -> JSONValue { Out.object([("title", Out.s(l.title)), ("sub", Out.s(l.sub)), ("tap", Out.tap(l.tap))]) }

    static func row(_ r: ProgressExercises.Row, load: Double? = nil, yours: String? = nil) -> JSONValue {
        var o = W.listed(r).object ?? [:]
        o.merge(Out.object([("id", Out.s(r.id)), ("title", Out.s(r.title)), ("tag", Out.s(r.tag)), ("joined", Out.yes(r.joined)), ("n", load.map { .number($0) }), ("yours", Out.s(yours))]).object ?? [:]) { $1 }
        return .object(o)
    }

    static func plan(_ p: ProgrammePlan) -> JSONValue {
        Out.object([
            ("title", Out.s(p.title)), ("lead", Out.s(p.lead)), ("by", Out.s(p.by)), ("now", W.n(p.now)), ("here", Out.s(p.here == "This week" ? nil : p.here)), ("day", Out.s(p.day)), ("today", Out.s(p.today)), ("unit", Out.s(p.unit)), ("heavy", .object(p.heavy.mapValues(loads))), ("note", Out.s(p.note)), ("none", Out.s(p.none)), ("round", p.round.map(link)),
            ("weeks", Out.list(p.weeks) { w in
                Out.object([("n", W.n(w.n)), ("name", Out.s(w.name)), ("say", Out.s(w.say)), ("note", Out.s(w.note)), ("light", Out.yes(w.light)), ("gone", Out.yes(w.gone)), ("days", Out.list(w.days) { d in
                    Out.object([("id", Out.s(d.id)), ("name", Out.s(d.name)), ("when", Out.s(d.when)), ("rows", Out.list(d.rows) { row($0.exercise, load: $0.load, yours: $0.yours) }), ("last", d.last.map(link)),
                                ("foot", Out.some(d.foot) { f in Out.object([("say", Out.s(f.say)), ("word", Out.s(f.word)), ("tap", Out.tap(f.tap))]) })])
                })])
            }),
            ("empty", p.empty.isEmpty ? JSONValue?.none : .object(p.empty.mapValues { s in Out.object([("say", Out.s(s.say)), ("rows", Out.list(s.rows) { row($0) }), ("coach", s.coach.map(link))]) })),
        ])
    }

    static func options(_ o: [WorkoutModel.Effort.Option]) -> JSONValue { Out.list(o) { ["value": .string($0.value), "title": .string($0.title), "spoken": .string($0.spoken)] } }

    static func loads(_ l: [Double?]) -> JSONValue { .array(l.map { $0.map { .number($0) } ?? nil }) }

    static func lift(_ l: ProgrammeLift) -> JSONValue {
        var count = l.edit.map { W.count($0.count, text: true).object ?? [:] }
        if l.edit?.fixed == true { count?["fixed"] = true }
        return Out.object([
            ("key", Out.s(l.key)), ("title", Out.s(l.title)), ("sub", Out.s(l.sub)), ("was", loads(l.was)), ("next", l.next.map(loads)), ("reads", Out.list(l.reads) { .string($0) }), ("ends", l.ends.isEmpty ? JSONValue?.none : Out.list(l.ends) { .string($0) }), ("foot", Out.s(l.foot)), ("none", Out.s(l.none)), ("over", l.over.map { v in Out.object([("text", Out.s(v.text)), ("button", v.button.map(Out.button))]) }), ("sets", Out.s(l.sets)), ("say", Out.s(l.say)), ("hint", Out.s(l.hint)), ("can", Out.yes(l.can)),
            ("load", l.edit.map { W.load($0.load, text: true) }), ("count", count.map { .object($0) }),
            ("many", l.edit.map { e in
                Out.object([("text", Out.s(e.many.text)), ("step", .number(e.many.step)), ("least", .number(e.many.least)), ("most", .number(e.many.most)), ("word", Out.s(e.many.word)), ("one", Out.s(e.many.one))])
            }),
            ("effort", l.edit?.effort.map { e in Out.object([("text", Out.s(e.text)), ("line", Out.s(e.line)), ("value", Out.s(e.value)), ("options", options(e.options))]) }),
            ("asks", Out.some(l.asks) { a in
                Out.object([("id", Out.s(a.id)), ("text", Out.s(a.text)), ("value", Out.s(a.value)), ("options", Out.list(a.options) { o in Out.object([("value", Out.s(o.value)), ("title", Out.s(o.title)), ("short", Out.s(o.short))]) })])
            }),
            ("coach", l.coach.map { ["text": .string($0.text), "button": Out.button($0.button)] }), ("bad", l.bad.map { ["field": .string($0.field), "text": .string($0.text)] }),
            ("menu", Out.some(l.menu) { r in Out.object([("title", Out.s(r.title)), ("tap", Out.tap(r.tap)), ("red", Out.yes(r.red))]) }),
        ])
    }

    static func choice(_ c: ProgrammeChoice) -> JSONValue {
        Out.object([
            ("key", Out.s(c.key)), ("title", Out.s(c.title)), ("by", Out.list(c.by) { .string($0) }), ("none", Out.s(c.none)), ("make", c.make.map { ["id": .string($0.id), "title": .string($0.title)] }),
            ("lists", Out.list(c.lists) { l in
                Out.object([("title", Out.s(l.title)), ("rows", Out.list(l.rows) { r in
                    Out.object([("id", Out.s(r.id)), ("title", Out.s(r.title)), ("sub", Out.s(r.sub)), ("last", Out.s(r.last)), ("fig", r.fig.map { Out.object([("n", Out.s($0.n)), ("unit", Out.s($0.unit)), ("under", Out.s($0.under))]) }), ("off", Out.s(r.off))])
                })])
            }),
        ])
    }

    static func by(_ b: ProgrammeLog.By) -> JSONValue {
        Out.object([("load", W.load(b.load, text: false)), ("count", W.count(b.count, text: false)), ("effort", b.effort.map { ["text": .string($0.text), "options": options($0.options)] })])
    }

    static func set(_ s: ProgrammeLog.Set) -> JSONValue {
        Out.object([("n", W.n(s.n)), ("text", Out.s(s.text)), ("lines", Out.list(s.lines) { .string($0) }), ("load", Out.s(s.load)), ("count", Out.s(s.count)), ("effort", Out.s(s.effort)), ("left", Out.s(s.left)), ("spoken", Out.s(s.spoken))])
    }

    static func log(_ l: ProgrammeLog) -> JSONValue {
        Out.object([
            ("key", Out.s(l.key)), ("title", Out.s(l.title)), ("sub", Out.s(l.sub)), ("say", Out.s(l.say)), ("add", Out.tap(l.add)), ("by", l.first.map { by($0.by) }), ("set", l.first.map { set($0.set) }),
            ("lifts", Out.some(l.lifts) { x in Out.object([("i", W.n(x.i)), ("name", Out.s(x.name)), ("by", by(x.by)), ("sets", Out.list(x.sets, set)), ("menu", Out.some(x.menu) { r in Out.object([("title", Out.s(r.title)), ("tap", Out.tap(r.tap)), ("red", Out.yes(r.red))]) })]) }),
        ])
    }
}
