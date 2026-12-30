import Foundation
import XCTest
import FPCore

/// What the glass keeps of the native Log while models come: the place, the day, the folds, the scroll, the words typed.
final class LogKeptTests: XCTestCase {
    /// A Log of three places on this day of one week: Workout with its days, Run, Body.
    private func model(_ today: Int, days: ClosedRange<Int> = 21...27, places: [String] = ["workout", "run", "body"]) throws -> LogModel {
        func page(_ id: String) -> JSONValue { ["id": .string(id), "title": .string(id), "blocks": [["kind": "note", "id": "n", "text": "N"]]] }
        let iso = { (d: Int) in "2026-12-\(d)" }
        return try LogModel(json: ["v": 1, "today": .string(iso(today)), "places": .array(places.map { p in
            guard p == "workout" else { return ["id": .string(p), "name": .string(p), "first": .string(p), "pages": [page(p)]] }
            return ["id": "workout", "name": "Workout", "first": .string(iso(today)), "pages": .array(days.map { page(iso($0)) }),
                    "strip": ["days": .array(days.map { ["id": .string(iso($0)), "dow": "D", "num": "1", "word": "W"] })]]
        })])
    }

    private func form(_ key: String, _ fields: [JSONValue]) throws -> LogForm { try LogForm(json: ["key": .string(key), "title": "T", "fields": .array(fields)]) }
    private func text(_ id: String, _ value: String = "") -> JSONValue { ["id": .string(id), "kind": "text", "label": "L", "value": .string(value)] }
    private func date(_ day: Int) -> JSONValue { ["id": "date", "kind": "date", "label": "Date", "value": .string("2026-12-\(day)"), "max": .string("2026-12-\(day)"), "words": "Today"] }
    private func type(_ v: String) -> JSONValue { ["id": "type", "kind": "choice", "label": "T", "value": .string(v), "options": [["Yoga", "Yoga"], ["Hiking", "Hiking"]]] }

    // MARK: Places and days

    func testThePlaceAndTheDay() throws {
        let m = try model(22)
        var k = LogKept()
        XCTAssertEqual(k.name(in: m), "workout/2026-12-22")
        XCTAssertTrue(k.turn("2026-12-24", in: m))
        XCTAssertFalse(k.turn("2026-12-31", in: m), "no such day")
        XCTAssertTrue(k.go("run", in: m))
        XCTAssertFalse(k.go("run", in: m))
        XCTAssertFalse(k.go("sport:Yoga", in: m), "no such place")
        XCTAssertEqual(k.name(in: m), "run/run")
        XCTAssertTrue(k.go("workout", in: m))
        XCTAssertEqual(k.page(in: m).key, "2026-12-24", "on the day it was left on")
        k.go("body", in: m)
        k.settle(m)
        XCTAssertEqual(k.name(in: m), "body/body", "a new model leaves the glass where it is")
        k.home(in: m)
        XCTAssertEqual(k.name(in: m), "workout/2026-12-22")
    }

    /// The day on the glass goes along at midnight when it was today's, and stays when another was chosen.
    func testMidnight() throws {
        var today = LogKept(), other = LogKept(), next = LogKept()
        other.turn("2026-12-21", in: try model(22))
        next.turn("2026-12-23", in: try model(22))
        for d in [22, 23, 24] {
            let m = try model(d)
            today.settle(m); other.settle(m); next.settle(m)
            XCTAssertEqual(today.page(in: m).key, "2026-12-\(d)")
            XCTAssertEqual(other.page(in: m).key, "2026-12-21")
            XCTAssertEqual(next.page(in: m).key, "2026-12-\(max(d, 23))", "tomorrow, looked at, is today once it is here, and then follows")
        }
    }

    func testWhatIsGoneGivesWay() throws {
        var k = LogKept()
        let m = try model(22)
        k.turn("2026-12-21", in: m)
        k.go("body", in: m)
        let less = try model(23, days: 22...27, places: ["workout", "run"])
        k.settle(less)
        XCTAssertEqual(k.name(in: less), "workout/2026-12-23")
        k.settle(m)
        XCTAssertEqual(k.name(in: m), "workout/2026-12-22", "a place that came back does not pull the glass to it")
        k.turn("2026-12-24", in: m)
        k.settle(try model(22, places: ["run", "body"]))
        k.settle(m)
        XCTAssertEqual(k.name(in: m), "workout/2026-12-22", "nor does it come back on the day it was left on")
    }

    func testScrollAndFoldsByPage() throws {
        let m = try model(22)
        var k = LogKept()
        k.scroll = ["workout/2026-12-22": 120, "workout/2026-12-24": 80, "run/run": 40, "attic/a": 9]
        k.pages["workout/2026-12-22", default: ProgressKept()].open = ["list/Bench/0"]
        k.pages["attic/a"] = ProgressKept()
        k.settle(m)
        XCTAssertEqual(k.scroll, ["workout/2026-12-22": 120, "workout/2026-12-24": 80, "run/run": 40])
        XCTAssertEqual(k.pages.keys.sorted(), ["workout/2026-12-22"])
        XCTAssertEqual(k.pages["workout/2026-12-22"]?.open, ["list/Bench/0"])
        k.go("run", in: m)
        XCTAssertEqual(k.scroll["run/run"], 40, "a place is found as it was left")
        k.go("workout", in: m)
        k.turn("2026-12-24", in: m)
        XCTAssertNil(k.scroll["workout/2026-12-24"], "a day is turned to at its top")
        XCTAssertEqual(k.scroll["workout/2026-12-22"], 120)
    }

    /// Two entries of one lift fold on their own.
    func testAnExercisesFold() throws {
        let p = try ProgressPage(json: ["key": "k", "blocks": [["kind": "exercises", "id": "l", "rows": [["id": "a", "title": "Bench"], ["id": "a", "title": "Bench"], ["id": "b", "title": "Row"]]]]])
        guard case .exercises(let e)? = p.blocks.first else { return XCTFail("exercises") }
        XCTAssertEqual((0..<3).map { ProgressKept.fold(e, $0) }, ["l/a/0", "l/a/1", "l/b/0"])
    }

    // MARK: Words

    func testWordsStayUntilTheyAreSavedOrCancelled() throws {
        let f = try form("run", [text("km", "5"), text("notes")])
        var k = LogKept()
        XCTAssertEqual(k.open(f)["km"].text, "5")
        k.put(away: "run")
        XCTAssertNil(k.drafts["run"], "nobody typed anything")
        k.open(f)
        k.type(.text("5"), into: "km", of: "run")
        k.put(away: "run")
        XCTAssertNil(k.drafts["run"], "nor is a field that says its own value again typed into")
        k.open(f)
        k.type(.text("5.2"), into: "km", of: "run")
        k.put(away: "run")
        // read again, planned otherwise by now: only the description is new
        let again = try form("run", [text("km", "8"), text("notes", "N"), text("shoes", "Old")])
        let d = k.open(again)
        XCTAssertEqual([d["km"].text, d["notes"].text, d["shoes"].text], ["5.2", "", "Old"])
        k.settle(try model(22))
        XCTAssertEqual(k.drafts["run"], d, "a model never writes into a form")
        k.drop("run")
        XCTAssertEqual(k.open(again)["km"].text, "8")
    }

    /// Yoga, no: Hiking. The day and the notes that were typed go along; what only yoga has does not, and the minutes nobody
    /// typed are hiking's own.
    func testAnotherTypeOfActivity() throws {
        var k = LogKept()
        k.open(try form("activity:Yoga", [type("Yoga"), text("minutes", "45"), text("f:Style"), date(22), text("notes")]))
        k.type(.text("Vinyasa"), into: "f:Style", of: "activity:Yoga")
        k.type(.text("In the park"), into: "notes", of: "activity:Yoga")
        k.type(.text("2026-12-20"), into: "date", of: "activity:Yoga")
        k.type(.text("Hiking"), into: "type", of: "activity:Yoga")
        let hiking = try form("activity:Hiking", [type("Hiking"), text("minutes", "120"), text("f:Climb"), date(22), text("notes")])
        let d = k.open(hiking, from: "activity:Yoga")
        XCTAssertEqual(d.values, ["type": .text("Hiking"), "minutes": .text("120"), "f:Climb": .text(""), "date": .text("2026-12-20"), "notes": .text("In the park")])
        XCTAssertEqual(d.touched, ["date", "notes"])
        XCTAssertEqual(k.drafts.keys.sorted(), ["activity:Hiking"])
        // minutes that were typed go along
        k.type(.text("50"), into: "minutes", of: "activity:Hiking")
        let yoga = k.open(try form("activity:Yoga", [type("Yoga"), text("minutes", "45"), text("f:Style"), date(22), text("notes")]), from: "activity:Hiking")
        XCTAssertEqual([yoga["minutes"].text, yoga["notes"].text, yoga["date"].text], ["50", "In the park", "2026-12-20"])
        // and what only yoga has stands there again, under its own chip
        XCTAssertEqual([yoga["f:Style"].text, yoga["type"].text], ["Vinyasa", "Yoga"])
        XCTAssertEqual(yoga.touched, ["date", "notes", "minutes", "f:Style"])
        XCTAssertEqual(k.drafts.keys.sorted(), ["activity:Yoga"])
    }

    /// Only while that sheet is up: saved, cancelled or put away, the types that were left in it are forgotten.
    func testATypeThatWasLeftIsForgottenWithTheSheet() throws {
        let yoga = try form("activity:Yoga", [type("Yoga"), text("minutes", "45"), text("f:Style"), text("notes")])
        let hiking = try form("activity:Hiking", [type("Hiking"), text("minutes", "120"), text("f:Climb"), text("notes")])
        for way in ["saved", "put away"] {
            var k = LogKept()
            k.open(yoga)
            k.type(.text("Vinyasa"), into: "f:Style", of: "activity:Yoga")
            k.open(hiking, from: "activity:Yoga")
            k.type(.text("300"), into: "f:Climb", of: "activity:Hiking")
            if way == "saved" { k.drop("activity:Hiking") } else { k.put(away: "activity:Hiking") }
            XCTAssertEqual(k.open(yoga)["f:Style"].text, "", way)
            XCTAssertEqual(k.open(hiking)["f:Climb"].text, way == "saved" ? "" : "300", way)
        }
    }

    /// A figure typed for one kind of activity never lands in another kind's field of the same name: 12.5 miles on the bike
    /// are no 12.5 metres in the pool.
    func testAFigureOfOneTypeStaysThere() throws {
        func distance(_ unit: String, _ value: String = "") -> JSONValue { ["id": "f:distance", "kind": "number", "label": "Distance", "value": .string(value), "unit": .string(unit)] }
        var k = LogKept()
        k.open(try form("activity:Cycling", [type("Cycling"), text("minutes", "60"), distance("mi"), text("notes")]))
        k.type(.text("12.5"), into: "f:distance", of: "activity:Cycling")
        let swimming = try form("activity:Swimming", [type("Swimming"), text("minutes", "30"), distance("m"), text("notes")])
        let d = k.open(swimming, from: "activity:Cycling")
        XCTAssertEqual(d["f:distance"].text, "")
        XCTAssertEqual(d.fields(swimming, today: nil)["f:distance"], "")
        XCTAssertEqual(d.touched, [])
    }

    /// Words that wait in the other type's form give way only to words that were typed.
    func testAnotherTypeWithWordsOfItsOwn() throws {
        var k = LogKept()
        let hiking = try form("activity:Hiking", [type("Hiking"), text("minutes", "120"), text("notes")])
        k.open(hiking)
        k.type(.text("90"), into: "minutes", of: "activity:Hiking")
        k.type(.text("Old"), into: "notes", of: "activity:Hiking")
        k.open(try form("activity:Yoga", [type("Yoga"), text("minutes", "45"), text("notes")]))
        k.type(.text("New"), into: "notes", of: "activity:Yoga")
        let d = k.open(hiking, from: "activity:Yoga")
        XCTAssertEqual([d["minutes"].text, d["notes"].text], ["90", "New"])
    }

    /// A day nobody chose is today when it is saved, over midnight too; one that was chosen stays.
    func testADayThatWentStale() throws {
        var k = LogKept()
        let today = ProgressDay("2026-12-23")
        let f = try form("run", [text("km", "5"), date(22)])
        var d = k.open(f)
        XCTAssertEqual(d.fields(f, today: today)["date"], "2026-12-23")
        XCTAssertEqual(d.fields(f, today: nil)["date"], "2026-12-22")
        XCTAssertEqual(k.open(try form("run", [text("km"), date(23)]))["date"].text, "2026-12-23", "read again the day after")
        k.open(f)
        k.type(.text("2026-12-21"), into: "date", of: "run")
        d = k.open(f)
        XCTAssertEqual(d.fields(f, today: today)["date"], "2026-12-21")
        // put back by hand to the day it had: chosen all the same
        k.type(.text("2026-12-22"), into: "date", of: "run")
        XCTAssertEqual(k.drafts["run"]?.fields(f, today: today)["date"], "2026-12-22")
    }

    func testWhatASaveSends() throws {
        let f = try LogForm(json: ["key": "k", "fields": [
            ["id": "km", "kind": "number", "label": "Km", "value": "5"], ["id": "time", "kind": "time", "label": "Time", "value": ""],
            ["id": "min", "kind": "stepper", "label": "M", "value": "45", "step": "5"], ["id": "moves", "kind": "moves", "label": "M", "value": [["name": "Row", "reps": "9"]]],
            ["id": "l", "kind": "link", "label": "L", "value": "", "tap": ["open": "x"]]]])
        var k = LogKept()
        k.open(f)
        XCTAssertEqual(k.drafts["k"]?.fields(f, today: nil), ["km": "5", "time": "", "min": "45", "moves": [["name": "Row", "reps": "9", "load": ""]]])
        k.type(.text("5,2"), into: "km", of: "k")
        k.type(.text("28"), into: "time", of: "k")
        XCTAssertEqual(k.drafts["k"]?.fields(f, today: nil)["km"], "5.2")
        XCTAssertEqual(k.drafts["k"]?.fields(f, today: nil)["time"], "28:00")
    }

    /// What a description cannot hold any more gives way to its own.
    func testAValueThatDoesNotFit() throws {
        var k = LogKept()
        let choice = { (o: [String], v: String) -> JSONValue in ["id": "a", "kind": "choice", "label": "A", "value": .string(v), "options": .array(o.map { [.string($0), .string($0)] })] }
        k.open(try form("k", [choice(["x", "y"], "x"), date(22)]))
        k.type(.text("y"), into: "a", of: "k")
        k.type(.text("2026-12-22"), into: "date", of: "k")
        XCTAssertEqual(k.open(try form("k", [choice(["x", "z"], "z"), date(21)])).values, ["a": .text("z"), "date": .text("2026-12-21")])
        XCTAssertEqual(k.drafts["k"]?.touched, [])
        XCTAssertEqual(k.open(try form("k", [["id": "a", "kind": "moves", "label": "A", "value": []]])).values, ["a": .moves([])])
    }
}
