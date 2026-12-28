import Foundation
import XCTest
import FPCore

/// ProgressModel v1 (build 66): every hand-typed file in `Fixtures/progress/typed` read whole, key by key (the model
/// written out again is the file), and what the decoder leaves out of a broken one.
final class ProgressModelTests: XCTestCase {
    private func files() -> [URL] { FixtureFiles.files(in: "progress/typed") }

    private func page(_ name: String) throws -> ProgressPage {
        try ProgressPage(answer: FixtureFiles.json("progress/typed/\(name).json"))
    }

    private func main(_ blocks: [JSONValue], _ more: [String: JSONValue] = [:]) throws -> ProgressModel {
        try ProgressModel(json: .object(["v": 1, "blocks": .array(blocks)].merging(more) { $1 }))
    }

    /// One rows block with these rows.
    private func rows(_ rows: JSONValue...) throws -> (rows: [ProgressRow], skipped: [String]) {
        let m = try main([["kind": "rows", "id": "r", "rows": .array(rows)]])
        guard case .rows(let b)? = m.blocks.first else { return ([], m.skipped) }
        return (b.rows, m.skipped)
    }

    // MARK: Whole files

    /// Nothing is lost, nothing is made up: the model written out in the contract's words equals the file.
    func testEveryTypedFileIsReadWhole() throws {
        XCTAssertGreaterThanOrEqual(files().count, 12)
        for url in files() {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), name = url.lastPathComponent
            if json["ok"] != nil {
                let p = try ProgressPage(answer: json)
                XCTAssertEqual(p.skipped, [], name)
                XCTAssertEqual(ProgressOut.page(p).jsonText, json["page"]?.jsonText, name)
            } else {
                let m = try ProgressModel(json: json)
                XCTAssertEqual(m.skipped, [], name)
                XCTAssertEqual(m.tokens.rejected, [], name)
                var want = try XCTUnwrap(json.object)
                want["tokens"] = nil
                XCTAssertEqual(ProgressOut.model(m).jsonText, JSONValue.object(want).jsonText, name)
                XCTAssertEqual(m, try ProgressModel.decode(utf8: Data(contentsOf: url)), name)
            }
        }
    }

    /// The page's own files, as `_progressModel` and `_prgRead` build them: nothing in one is left out, but in the one that
    /// stands for logs nobody can read.
    func testEveryFileOfThePagesIsReadWithNothingLeftOut() throws {
        let files = FixtureFiles.files(in: "progress").filter { $0.pathExtension == "json" }
        XCTAssertGreaterThanOrEqual(files.count, 30)
        for url in files {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), name = url.lastPathComponent
            if json["ok"] != nil || json["page"] != nil || json["key"] != nil {
                let p = try ProgressPage(answer: json["page"] == nil ? .object(["ok": true, "page": json]) : json)
                XCTAssertEqual(p.skipped, [], name)
                XCTAssertFalse(p.blocks.isEmpty, name)
            } else {
                let m = try ProgressModel(json: json)
                XCTAssertEqual(m.skipped, [], name)
                XCTAssertEqual(m.tokens.rejected, [], name)
                XCTAssertFalse(m.blocks.isEmpty, name)
            }
        }
    }

    /// Between them the files hold a block of every kind of Progress' own, and the flag's list is those. (What joined with
    /// the native Log is in LogModelTests' files.)
    func testTheFilesHoldEveryKind() throws {
        XCTAssertEqual(ProgressModel.kinds, ["bars", "big", "curve", "empty", "log", "month", "note", "rows", "stepper", "tiles"])
        var seen = Set<String>()
        for url in files() {
            let json = try JSONText.parse(utf8: Data(contentsOf: url))
            let blocks = json["ok"] == nil ? try ProgressModel(json: json).blocks : try ProgressPage(answer: json).blocks
            seen.formUnion(blocks.map(\.kind))
        }
        XCTAssertEqual(seen.sorted(), ProgressModel.kinds)
    }

    func testTheMainScreen() throws {
        let m = try ProgressModel.decode(utf8: FixtureFiles.data("progress/typed/main.json"))
        XCTAssertEqual([m.v, m.rev, m.logs], [1, 7, 412])
        XCTAssertEqual(m.appearance, .light)
        XCTAssertEqual(m.today?.iso, "2026-12-18")
        XCTAssertEqual(m.pill, ProgressPill(text: "Week 9 of 12", tap: .page("week")))
        XCTAssertEqual(m.blocks.map(\.id), ["month", "tiles", "strength", "weeks", "running", "more", "backup"])
        guard case .month(let month) = m.blocks[0], case .rows(let strength) = m.blocks[2], case .rows(let backup) = m.blocks[6]
        else { return XCTFail("the blocks' kinds") }
        XCTAssertEqual(month.months.map(\.days.count), [31, 30, 31])
        XCTAssertEqual(month.months[2].days[4], [.run], "December 5")
        XCTAssertEqual(month.months[2].days[11], [.run, .activity], "December 12, the digit 6")
        XCTAssertEqual(month.months[2].share, .share(what: .month, key: "2026-12"))
        guard case .lift(let bench) = strength.rows[0], case .plain(let all) = strength.rows[4], case .plain(let now) = backup.rows[0]
        else { return XCTFail("the rows' kinds") }
        XCTAssertEqual(bench.spark?.last, 216)
        XCTAssertEqual(all.tap, .page("lifts"))
        XCTAssertEqual(now.tap, .act("backup", value: nil))
    }

    func testTheOthersAboveTheModel() throws {
        let lime = try ProgressModel.decode(utf8: FixtureFiles.data("progress/typed/main-lime.json"))
        XCTAssertEqual(lime.appearance, .dark)
        XCTAssertEqual(lime.tokens.color(.blkRun), RGBA(css: "#2bb673"))
        XCTAssertEqual(lime.picture, ProgressModel.Picture(what: .month, key: "2026-12", ready: true))
        XCTAssertEqual(lime.route, ProgressModel.Route(path: ["lift:Bench Press"], at: "lift.now", n: 4))
        let first = try ProgressModel.decode(utf8: FixtureFiles.data("progress/typed/main-empty.json"))
        XCTAssertNil(first.pill)
        guard case .empty(let e) = first.blocks[0] else { return XCTFail("empty first") }
        XCTAssertEqual(e.button, ProgressPill(text: "Go to Log", tap: .tab("log")))
        // a route with an entry that is no text names no place
        XCTAssertEqual(try main([], ["route": ["path": ["a", 3], "n": 2]]).route?.path, [])
        XCTAssertNil(try main([], ["picture": ["what": "dog", "key": "1", "state": "ready"]]).picture)
    }

    func testAPage() throws {
        let day = try page("page-day")
        XCTAssertEqual([day.key, day.title, day.prev, day.next], ["day:2026-12-17", "Thursday, December 17", "day:2026-12-16", nil])
        XCTAssertTrue(day.card)
        XCTAssertFalse(try page("page-lift").card)
        guard case .log(let log) = day.blocks[0] else { return XCTFail("a log") }
        XCTAssertEqual(log.mark, .workout)
        XCTAssertEqual(log.lines.map(\.sets.count), [4, 2, 3, 2, 2])
        XCTAssertEqual(log.move?.max.iso, "2026-12-18")
        guard case .curve(let c) = try page("page-lift").blocks[0] else { return XCTFail("a curve") }
        XCTAssertEqual(c.pts.count, 28)
        XCTAssertEqual(c.pts.filter(\.record).map(\.day.iso), ["2026-09-21", "2026-10-19", "2026-12-07"])
        XCTAssertEqual(c.goal, ProgressCurve.Goal(v: 225, text: "Goal 225 lb"))
        XCTAssertFalse(c.flip)
        guard case .curve(let pace) = try page("page-pace").blocks[0] else { return XCTFail("a curve") }
        XCTAssertTrue(pace.flip)
    }

    // MARK: Refused whole

    func testTheVersionIsStrict() {
        XCTAssertThrowsError(try ProgressModel(json: ["v": 2, "blocks": []])) { XCTAssertEqual($0 as? ProgressModel.DecodeError, .version(2)) }
        XCTAssertThrowsError(try ProgressModel(json: ["blocks": []])) { XCTAssertEqual($0 as? ProgressModel.DecodeError, .version(nil)) }
        XCTAssertThrowsError(try ProgressModel(json: [1])) { XCTAssertEqual($0 as? ProgressModel.DecodeError, .notAnObject) }
        XCTAssertThrowsError(try ProgressPage(answer: ["ok": true]))
        XCTAssertThrowsError(try ProgressPage(answer: ["ok": true, "page": ["title": "No key", "blocks": []]]))
    }

    // MARK: Left out and named

    /// A block that does not decode goes alone, and is named by its place and kind (never by an id: a lift's holds its
    /// name).
    func testAnUnknownKindBetweenKnownOnes() throws {
        let m = try main([["kind": "note", "id": "a", "text": "One"], ["kind": "wheel", "id": "w"], 7,
                          ["kind": "note", "text": "No id"], ["kind": "note", "id": "b", "text": "Two"]])
        XCTAssertEqual(m.blocks.map(\.id), ["a", "b"])
        XCTAssertEqual(m.skipped, ["blocks[1]: unknown kind wheel", "blocks[2]: not an object", "blocks[3] note: no id"])
    }

    func testRows() throws {
        let r = try rows(["title": "No id"], ["id": "a", "title": "A"], ["id": "b"], ["id": "c", "kind": "dial", "title": "C"], "x")
        XCTAssertEqual(r.rows.map(\.id), ["a"])
        XCTAssertEqual(r.skipped, ["blocks[0] rows: rows[0] no id", "blocks[0] rows: rows[2] no title",
                                   "blocks[0] rows: rows[3] unknown kind dial", "blocks[0] rows: rows[4] not an object"])
        let none = try rows()
        XCTAssertEqual(none.skipped, ["blocks[0] rows: no rows"])
        // a lift without its number has nothing to say, a goal without its act nowhere to go
        let odd = try rows(["id": "l", "kind": "lift", "title": "Bench"], ["id": "g", "kind": "goal", "title": "Bench"],
                           ["id": "m", "kind": "lift", "title": "Row", "num": "95", "spark": [90], "sub": ""])
        XCTAssertEqual(odd.rows.map(\.id), ["m"])
        guard case .lift(let l) = odd.rows[0] else { return XCTFail("a lift") }
        XCTAssertNil(l.spark, "one point is no curve")
        XCTAssertNil(l.sub)
        XCTAssertEqual(odd.skipped, ["blocks[0] rows: rows[0] no num", "blocks[0] rows: rows[1] no act"])
        // more than ten: the last ten; one that is no number: no curve, for a gap would be a lie
        let long = try rows(["id": "a", "kind": "lift", "title": "A", "num": "1", "spark": .array((0..<12).map { (i: Int) in .number(Double(i)) })],
                            ["id": "b", "kind": "lift", "title": "B", "num": "1", "spark": [1, "2", 3]])
        guard case .lift(let a) = long.rows[0], case .lift(let b) = long.rows[1] else { return XCTFail("lifts") }
        XCTAssertEqual(a.spark, (2..<12).map(Double.init))
        XCTAssertNil(b.spark)
        XCTAssertEqual(long.skipped, ["blocks[0] rows: rows[1] spark is not all numbers"])
    }

    func testAGoalsPart() throws {
        func part(_ v: JSONValue) throws -> Double? {
            guard case .goal(let g)? = try rows(["id": "g", "kind": "goal", "title": "G", "act": "goal.g", "part": v]).rows.first else { return -1 }
            return g.part
        }
        XCTAssertEqual(try part(0.5), 0.5)
        XCTAssertEqual(try part(1.7), 1)
        XCTAssertEqual(try part(-3), 0)
        XCTAssertNil(try part("0.5"))
    }

    /// A log dated ahead may go to `max` and no later.
    func testALogDatedAhead() throws {
        let p = try ProgressPage(json: ["key": "day:2026-12-28", "blocks": [["kind": "log", "id": "l", "mark": 1, "title": "Legs", "move": ["act": "m", "day": "2026-12-28", "max": "2026-12-18"]]]])
        guard case .log(let l)? = p.blocks.first else { return XCTFail("a log") }
        XCTAssertEqual(l.move?.day.iso, "2026-12-28")
        XCTAssertEqual(l.move?.max.iso, "2026-12-18")
    }

    /// A goal that is no text is not "no goal yet" without a word in the log.
    func testAGoalThatIsNoText() throws {
        let r = try rows(["id": "g", "kind": "goal", "title": "G", "act": "goal.g", "value": 225], ["id": "h", "kind": "goal", "title": "H", "act": "goal.h"])
        XCTAssertEqual(r.rows.map(\.id), ["g", "h"])
        XCTAssertEqual(r.skipped, ["blocks[0] rows: rows[0] value is no text"])
    }

    func testTaps() throws {
        func tap(_ t: JSONValue) throws -> (ProgressTap?, [String]) {
            let r = try rows(["id": "a", "title": "A", "tap": t])
            guard case .plain(let p)? = r.rows.first else { return (nil, ["no row"]) }
            return (p.tap, r.skipped)
        }
        XCTAssertEqual(try tap(["page": "goals"]).0, .page("goals"))
        XCTAssertEqual(try tap(["act": "week", "value": "10"]).0, .act("week", value: "10"))
        XCTAssertEqual(try tap(["open": "compare", "args": ["a": "x"]]).0, .open("compare", args: ["a": "x"]))
        XCTAssertEqual(try tap(["share": ["what": "workout", "key": "17"]]).0, .share(what: .workout, key: "17"))
        XCTAssertEqual(try tap(["tab": "log"]).0, .tab("log"))
        // the row stands and takes no press
        for bad: JSONValue in [["page": "a", "act": "b"], ["fly": "a"], ["tab": "attic"], ["share": ["what": "dog", "key": "1"]],
                               ["share": "month"], ["page": ""], ["page": 3], "goals", [:], ["act": "week", "value": 10]] {
            let (t, skipped) = try tap(bad)
            XCTAssertNil(t, bad.jsonText)
            XCTAssertEqual(skipped, ["blocks[0] rows: rows[0] unknown tap"], bad.jsonText)
        }
    }

    func testMonths() throws {
        func month(_ id: String, _ days: String) -> JSONValue { ["id": .string(id), "name": "M", "year": "2026", "days": .string(days), "big": "1", "words": "active day"] }
        let zeros = { (n: Int) in String(repeating: "0", count: n) }
        let m = try main([["kind": "month", "id": "month", "empty": "Nothing logged on", "months": [
            month("2028-02", zeros(29)), month("2026-02", zeros(29)), month("2026-04", zeros(29)), month("2026-13", zeros(31)),
            month("2026-05", zeros(30) + "8"), month("2026-06", zeros(29) + "7"),
        ]]])
        guard case .month(let b)? = m.blocks.first else { return XCTFail("a month") }
        XCTAssertEqual(b.months.map(\.id), ["2028-02", "2026-06"], "a wrong number of digits would put every day in another place")
        XCTAssertEqual(b.months[1].days.last, [.workout, .run, .activity])
        XCTAssertEqual(m.skipped, ["blocks[0] month: months[1] 29 days for 2026-02", "blocks[0] month: months[2] 29 days for 2026-04",
                                   "blocks[0] month: months[3] no month", "blocks[0] month: months[4] days are not digits 0 to 7"])
        XCTAssertEqual(try main([["kind": "month", "id": "month", "months": [month("2026-02", "0")]]]).skipped.last, "blocks[0] month: no months")
    }

    /// Three figures keep their places when one has nothing to say.
    func testFactsKeepTheirPlaces() throws {
        let m = try main([["kind": "month", "id": "month", "months": [["id": "2026-02", "name": "February", "year": "2026",
            "days": "0000000000000000000000000000", "big": "0", "words": "active days",
            "facts": [nil, ["4.1 km", "run"], ["", "records"], ["one", "too", "many"]]]]]])
        guard case .month(let b)? = m.blocks.first else { return XCTFail("a month") }
        XCTAssertEqual(b.months[0].facts, [nil, ProgressFact(value: "4.1 km", words: "run"), nil])
        XCTAssertEqual(m.skipped, [])
    }

    func testCurves() throws {
        func curve(_ pts: JSONValue, _ more: [String: JSONValue] = [:]) throws -> (ProgressCurve?, [String]) {
            let b: [String: JSONValue] = ["kind": "curve", "id": "c", "num": "1", "pts": pts]
            let m = try main([.object(b.merging(more) { $1 })])
            guard case .curve(let c)? = m.blocks.first else { return (nil, m.skipped) }
            return (c, m.skipped)
        }
        let a: JSONValue = ["2026-12-01", 5, "5", "A"], b: JSONValue = ["2026-12-08", 7, "7", "B", 1], c: JSONValue = ["2026-12-15", 6, "6", "C"]
        let good = try curve([a, ["2026-12-05", "x", "", ""], c, b, ["2026-02-30", 4, "4", "D"]])
        XCTAssertEqual(good.0?.pts.map(\.text), ["5", "7", "6"], "by day, whatever order they came in")
        XCTAssertEqual(good.1, ["blocks[0] curve: pts[1] no value", "blocks[0] curve: pts[4] no day"])
        XCTAssertEqual(try curve([a]).1, ["blocks[0] curve: fewer than two points"])
        // a range is offered while two points stand in it, and the chosen one must be there
        let r = try curve([a, b, c], ["range": "x", "ranges": [["id": "1w", "title": "1 week", "from": "2026-12-15"],
                                                              ["id": "2w", "title": "2 weeks", "from": "2026-12-08"], ["id": "all", "title": "All", "from": "2026-12-01"]]])
        XCTAssertEqual(r.0?.ranges.map(\.id), ["2w", "all"])
        XCTAssertEqual(r.0?.range, "all")
        XCTAssertEqual(r.1, ["blocks[0] curve: ranges[0] fewer than two points"])
    }

    func testBars() throws {
        let m = try main([["kind": "bars", "id": "b", "tabs": [
            ["id": "a", "title": "A", "unit": "km", "bars": [["v": 1, "text": "1", "words": "W"], ["text": "2"], ["v": -4, "text": "0", "words": "X"]], "ends": ["x"]],
            ["id": "n", "title": "None", "unit": "km", "bars": []],
        ]]])
        guard case .bars(let b)? = m.blocks.first else { return XCTFail("bars") }
        XCTAssertEqual(b.tabs.map(\.id), ["a"])
        XCTAssertEqual(b.tabs[0].bars.map(\.v), [1, 0], "a bar never hangs under its line")
        XCTAssertNil(b.tabs[0].ends)
        XCTAssertEqual(m.skipped, ["blocks[0] bars: tabs[0] bars[1] no value", "blocks[0] bars: tabs[1] no bars"])
    }

    func testTilesLogsAndSteppers() throws {
        let m = try main([
            ["kind": "tiles", "id": "t", "tiles": [["big": "1", "words": "w", "dots": "12"], ["words": "x"], ["big": "2", "words": "y", "dots": "1280740"]]],
            ["kind": "log", "id": "l", "mark": 9, "title": "Legs"],
            ["kind": "log", "id": "l", "mark": 1, "title": "Legs", "move": ["act": "m", "day": "nope", "max": "2026-12-24"], "remove": ["title": "Delete"]],
            ["kind": "stepper", "id": "s", "big": "Week 1", "up": ["act": "week", "value": "2"], "down": ["fly": "x", "spoken": "Back"]],
            ["kind": "empty", "id": "e"],
        ])
        XCTAssertEqual(m.blocks.map(\.kind), ["tiles", "log", "stepper"])
        guard case .tiles(let t) = m.blocks[0], case .log(let l) = m.blocks[1], case .stepper(let s) = m.blocks[2] else { return XCTFail("kinds") }
        XCTAssertNil(t.tiles[0].dots)
        XCTAssertEqual(t.tiles[1].dots, [.done(.workout), .done(.run), .planned, .none, .done(.workout), .done(.activity), .none])
        XCTAssertNil(l.move)
        XCTAssertNil(l.remove)
        XCTAssertNil(s.down)
        XCTAssertEqual(s.up, ProgressStepper.Side(tap: .act("week", value: "2"), spoken: ""))
        XCTAssertEqual(m.skipped, ["blocks[0] tiles: tiles[0] dots are not seven", "blocks[0] tiles: tiles[1] no figure",
                                   "blocks[1] log: no mark", "blocks[2] log: move has no day", "blocks[2] log: remove has no act",
                                   "blocks[3] stepper: down unknown tap", "blocks[4] empty: no words"])
    }

    // MARK: Days

    func testDays() throws {
        XCTAssertEqual(ProgressDay("1970-01-01")?.number, 0)
        XCTAssertEqual(ProgressDay("2026-12-18")?.number, 20805)
        XCTAssertEqual(ProgressDay("2028-02-29").map { [$0.year, $0.month, $0.day] }, [2028, 2, 29])
        for bad in ["2026-02-29", "2026-13-01", "2026-00-10", "2026-1-1", "26-01-01", "", "2026-12-18T10", "20a6-01-01"] { XCTAssertNil(ProgressDay(bad), bad) }
        // Monday 0: December 18, 2026 is a Friday, January 1, 1970 a Thursday, a day before it a Wednesday
        XCTAssertEqual([ProgressDay("2026-12-18")?.weekday, ProgressDay("1970-01-01")?.weekday, ProgressDay("1969-12-31")?.weekday], [4, 3, 2])
        XCTAssertEqual(ProgressDay(number: 20805).iso, "2026-12-18")
        for n in stride(from: -40000, through: 60000, by: 37) { XCTAssertEqual(ProgressDay(ProgressDay(number: n).iso)?.number, n) }
        XCTAssertEqual(ProgressDay("2026-12-17")?.words(today: ProgressDay("2026-12-24")), "Thursday, December 17")
        XCTAssertEqual(ProgressDay("2025-12-17")?.words(today: ProgressDay("2026-01-02")), "Wednesday, December 17, 2025", "the year when it is another")
        XCTAssertEqual(ProgressDay("2026-12-17")?.short, "Dec 17")
        XCTAssertEqual(ProgressDay.count(year: 2028, month: 2), 29)
    }
}

/// The model written out again in the contract's words, an unset field left out.
enum ProgressOut {
    typealias Fields = [(String, JSONValue?)]
    static func object(_ f: Fields) -> JSONValue { .object(Dictionary(uniqueKeysWithValues: f.compactMap { k, v in v.map { (k, $0) } })) }
    static func s(_ v: String?) -> JSONValue? { v.map { .string($0) } }
    static func yes(_ v: Bool) -> JSONValue? { v ? .some(true) : .none }
    static func list<T>(_ v: [T], _ f: (T) -> JSONValue) -> JSONValue { .array(v.map(f)) }
    static func some<T>(_ v: [T], _ f: (T) -> JSONValue) -> JSONValue? { v.isEmpty ? .none : .some(list(v, f)) }

    static func model(_ m: ProgressModel) -> JSONValue {
        object([("v", .number(Double(m.v))), ("rev", .number(Double(m.rev))), ("boot", s(m.boot)), ("room", s(m.room.id)), ("paper", .bool(m.paper)),
                ("dynTypeOn", .bool(m.dynTypeOn)), ("today", s(m.today?.iso)), ("logs", .number(Double(m.logs))), ("title", s(m.title)),
                ("pill", m.pill.map { object([("text", s($0.text)), ("tap", tap($0.tap))]) }), ("blocks", list(m.blocks, block)),
                ("picture", m.picture.map { object([("what", s($0.what.rawValue)), ("key", s($0.key)), ("state", s($0.ready ? "ready" : "failed"))]) }),
                ("route", m.route.map { object([("path", list($0.path) { .string($0) }), ("at", s($0.at)), ("n", .number(Double($0.n)))]) })])
    }

    static func page(_ p: ProgressPage) -> JSONValue {
        object([("key", s(p.key)), ("title", s(p.title)), ("card", yes(p.card)), ("prev", s(p.prev)), ("next", s(p.next)), ("blocks", list(p.blocks, block)),
                ("float", p.float.map(button))])
    }

    static func tap(_ t: ProgressTap?, spoken: String? = nil) -> JSONValue? {
        guard let t else { return nil }
        var f: Fields = [("spoken", s(spoken))]
        switch t {
        case .page(let k): f.append(("page", s(k)))
        case .act(let id, let v): f += [("act", s(id)), ("value", s(v))]
        case .open(let id, let args): f += [("open", s(id)), ("args", args)]
        case .share(let what, let key): f.append(("share", object([("what", s(what.rawValue)), ("key", s(key))])))
        case .tab(let id): f.append(("tab", s(id)))
        case .chat: f += [("tab", "coach"), ("chat", true)]
        case .day(let id): f.append(("day", s(id)))
        case .place(let id): f.append(("place", s(id)))
        case .form(let key): f.append(("form", s(key)))
        }
        return object(f)
    }

    static func fact(_ f: ProgressFact?) -> JSONValue { f.map { [.string($0.value), .string($0.words)] } ?? nil }

    static func block(_ b: ProgressBlock) -> JSONValue {
        let head: Fields = [("kind", s(b.kind)), ("id", s(b.id))]
        switch b {
        case .month(let m):
            return object(head + [
                ("months", list(m.months) { n in
                    object([("id", s(n.id)), ("name", s(n.name)), ("year", s(n.year)), ("days", s(n.days.map { String($0.rawValue) }.joined())), ("big", s(n.big)),
                            ("words", s(n.words)), ("facts", list(n.facts, fact)), ("share", tap(n.share))])
                }),
                ("legend", list(m.legend) { [.number(Double($0.kind.rawValue)), .string($0.words)] }), ("empty", s(m.empty)),
                ("compare", m.compare.map { object([("title", s($0.title)), ("first", s($0.first)), ("second", s($0.second)), ("cancel", s($0.cancel))]) }),
                ("shareTitle", s(m.shareTitle))])
        case .tiles(let t):
            return object(head + [("tiles", list(t.tiles) { x in
                object([("id", s(x.id)), ("big", s(x.big)), ("words", s(x.words)), ("note", s(x.note)), ("dots", s(x.dots.map { $0.map(dot).joined() })), ("tap", tap(x.tap))])
            }), ("bare", yes(t.bare))])
        case .rows(let r):
            return object(head + [("head", s(r.head)), ("sub", s(r.sub)), ("foot", s(r.foot)), ("rows", list(r.rows, row)),
                                  ("bare", yes(r.bare)), ("large", yes(r.large))])
        case .bars(let b):
            return object(head + [("head", s(b.head)), ("tabs", list(b.tabs) { t in
                object([("id", s(t.id)), ("title", s(t.title)), ("unit", s(t.unit)), ("foot", s(t.foot)), ("ends", t.ends.map { [.string($0.first), .string($0.last)] }),
                        ("bars", list(t.bars) { object([("v", .number($0.v)), ("text", s($0.text)), ("words", s($0.words)), ("mark", yes($0.mark))]) })])
            })])
        case .curve(let c):
            return object(head + [
                ("num", s(c.num)), ("unit", s(c.unit)), ("words", s(c.words)), ("least", .number(c.least)), ("flip", yes(c.flip)), ("tip", s(c.tip)), ("mark", s(c.mark)),
                ("pts", list(c.pts) { .array([.string($0.day.iso), .number($0.v), .string($0.text), .string($0.words)] + ($0.record ? [1] : [])) }),
                ("goal", c.goal.map { object([("v", .number($0.v)), ("text", s($0.text))]) }), ("range", s(c.range)),
                ("ranges", list(c.ranges) { object([("id", s($0.id)), ("title", s($0.title)), ("from", s($0.from.iso)), ("words", s($0.words))]) })])
        case .big(let b):
            return object(head + [("num", s(b.num)), ("unit", s(b.unit)), ("words", s(b.words) ?? some(b.lines) { .string($0) }),
                                  ("part", b.part.map { .number($0) }), ("tick", yes(b.tick))])
        case .log(let l):
            return object(head + [
                ("mark", .number(Double(l.mark.rawValue))), ("title", s(l.title)), ("sub", s(l.sub)), ("note", s(l.note)), ("facts", some(l.facts) { fact($0) }),
                ("lines", some(l.lines) { x in
                    object([("title", s(x.title)), ("tag", s(x.tag)), ("sub", s(x.sub)), ("value", s(x.value)), ("sets", some(x.sets) { .string($0) }), ("note", s(x.note))])
                }),
                ("share", tap(l.share)), ("edit", tap(l.edit)),
                ("move", l.move.map { object([("act", s($0.act)), ("day", s($0.day.iso)), ("max", s($0.max.iso))]) }),
                ("remove", l.remove.map { object([("act", s($0.act)), ("title", s($0.title)), ("ask", s($0.ask)), ("text", s($0.text)), ("yes", s($0.yes))]) })])
        case .stepper(let x):
            return object(head + [("big", s(x.big)), ("words", s(x.words)), ("foot", s(x.foot)),
                                  ("down", tap(x.down?.tap, spoken: x.down?.spoken)), ("up", tap(x.up?.tap, spoken: x.up?.spoken))])
        case .note(let n): return object(head + [("text", s(n.text)), ("centred", yes(n.centred))])
        case .empty(let e):
            return object(head + [("title", s(e.title)), ("text", s(e.text)), ("button", e.button.map(pill))])
        case .exercises(let e):
            return object(head + [("rows", list(e.rows) { r in
                var f: Fields = [("id", s(r.id)), ("title", s(r.title)), ("tag", s(r.tag)), ("sets", s(r.sets)), ("sub", s(r.sub)), ("up", s(r.up)), ("gain", yes(r.gain)),
                                 ("state", s(r.state?.rawValue)), ("mark", s(r.mark)), ("joined", yes(r.joined)), ("lines", some(r.lines) { .string($0) }),
                                 ("note", s(r.note)), ("more", r.more.map(pill)), ("tap", tap(r.tap))]
                switch r.figure {
                case .number(let n, let unit)?: f += [("num", s(n)), ("unit", s(unit))]
                case .word(let w)?: f.append(("word", s(w)))
                case nil: break
                }
                return object(f)
            })])
        case .facts(let f): return object(head + [("facts", list(f.facts) { fact($0) }), ("big", yes(f.big)), ("note", s(f.note)), ("up", yes(f.up))])
        case .records(let r): return object(head + [("records", list(r.records) { object([("title", s($0.title)), ("text", s($0.text)), ("note", s($0.note))]) })])
        case .line(let l): return object(head + [("text", s(l.text)), ("tick", yes(l.tick)), ("action", l.action.map(button))])
        case .ask(let a): return object(head + [("text", s(a.text)), ("note", s(a.note)), ("first", a.first.map(button)), ("quiet", a.quiet.map(button))])
        case .coach(let c):
            return object(head + [("head", s(c.head)), ("text", s(c.text)), ("busy", yes(c.busy)), ("hide", tap(c.hide)), ("ask", c.ask.map(pill))])
        case .notice(let n):
            return object(head + [("notices", list(n.notices) { x in
                object([("id", s(x.id)), ("title", s(x.title)), ("text", s(x.text)), ("facts", some(x.facts) { fact($0) }), ("first", x.first.map(button)), ("quiet", x.quiet.map(button))])
            }), ("more", n.more.map(pill))])
        case .buttons(let b): return object(head + [("buttons", list(b.buttons, button))])
        }
    }

    static func pill(_ p: ProgressPill) -> JSONValue { object([("title", s(p.text)), ("tap", tap(p.tap))]) }

    static func button(_ b: ProgressButton) -> JSONValue { object([("title", s(b.title)), ("note", s(b.note)), ("quiet", yes(b.quiet)), ("tap", tap(b.tap))]) }

    static func dot(_ d: ProgressTiles.Dot) -> String {
        switch d {
        case .none: return "0"
        case .planned: return "8"
        case .done(let k): return String(k.rawValue)
        }
    }

    static func row(_ r: ProgressRow) -> JSONValue {
        switch r {
        case .plain(let p):
            return object([("id", s(p.id)), ("title", s(p.title)), ("sub", s(p.sub)), ("value", s(p.value)), ("icon", s(p.icon)), ("won", yes(p.won)), ("tap", tap(p.tap)),
                           ("tick", yes(p.tick)), ("tag", s(p.tag)), ("under", s(p.under)), ("button", p.button.map(pill)), ("remove", p.remove.map { object([("act", s($0))]) })])
        case .lift(let l):
            return object([("id", s(l.id)), ("kind", "lift"), ("title", s(l.title)), ("sub", s(l.sub)), ("spark", l.spark.map { list($0) { .number($0) } }),
                           ("num", s(l.num)), ("unit", s(l.unit)), ("change", s(l.change)), ("tap", tap(l.tap))])
        case .goal(let g):
            return object([("id", s(g.id)), ("kind", "goal"), ("title", s(g.title)), ("sub", s(g.sub)), ("unit", s(g.unit)), ("value", s(g.value)),
                           ("keys", s(g.keys.rawValue)), ("spoken", s(g.spoken)), ("set", s(g.set)), ("part", g.part.map { .number($0) }), ("act", s(g.act))])
        }
    }
}
