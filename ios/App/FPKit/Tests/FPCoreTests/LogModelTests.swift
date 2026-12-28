import Foundation
import XCTest
import FPCore

/// LogModel v1 (build 67): every hand-typed file in `Fixtures/log/typed` read whole, key by key (the model written out again
/// is the file), and what the decoder leaves out of a broken one.
final class LogModelTests: XCTestCase {
    private func typed(_ prefix: String? = nil) -> [URL] {
        FixtureFiles.files(in: "log/typed").filter { u in
            let page = u.lastPathComponent.hasPrefix("page-"), form = u.lastPathComponent.hasPrefix("form-")
            return prefix == nil ? !page && !form : u.lastPathComponent.hasPrefix(prefix!)
        }
    }

    private func model(_ name: String) throws -> LogModel { try LogModel.decode(utf8: FixtureFiles.data("log/typed/\(name).json")) }

    /// A model of one place with one page of these blocks.
    private func one(_ blocks: [JSONValue], place: [String: JSONValue] = [:], page: [String: JSONValue] = [:], _ more: [String: JSONValue] = [:]) throws -> LogModel {
        let p: [String: JSONValue] = ["id": "a", "title": "A", "blocks": .array(blocks)]
        let q: [String: JSONValue] = ["id": "workout", "name": "Workout", "first": "a", "pages": [.object(p.merging(page) { $1 })]]
        return try LogModel(json: .object(["v": 1, "places": [.object(q.merging(place) { $1 })]].merging(more) { $1 }))
    }

    private func block(_ b: JSONValue) throws -> (ProgressBlock?, [String]) {
        let m = try one([b])
        return (m.places[0].pages[0].blocks.first, m.skipped.map { $0.replacingOccurrences(of: "places[0]: pages[0] ", with: "") })
    }

    // MARK: Whole files

    /// Nothing is lost, nothing is made up. `odd` holds what a later page may send: a kind and a tap this build does not know.
    func testEveryTypedModelIsReadWhole() throws {
        XCTAssertEqual(typed().map { $0.deletingPathExtension().lastPathComponent }, ["before", "done", "nothing", "odd", "rest", "run", "under", "work"])
        for url in typed() {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), name = url.lastPathComponent
            let m = try LogModel(json: json)
            XCTAssertEqual(m.tokens.rejected, [], name)
            if name == "odd.json" {
                XCTAssertEqual(m.skipped, ["places[0]: pages[0] blocks[1] exercises: rows[4] unknown tap", "places[0]: pages[0] blocks[2]: unknown kind hologram"])
                continue
            }
            XCTAssertEqual(m.skipped, [], name)
            var want = try XCTUnwrap(json.object)
            want["tokens"] = nil
            XCTAssertEqual(LogOut.model(m).jsonText, JSONValue.object(want).jsonText, name)
        }
    }

    func testEveryTypedPageIsReadWhole() throws {
        XCTAssertEqual(typed("page-").count, 10)
        for url in typed("page-") {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), name = url.lastPathComponent
            let p = try ProgressPage(json: json)
            XCTAssertEqual(p.skipped, [], name)
            XCTAssertEqual(ProgressOut.page(p).jsonText, json.jsonText, name)
        }
    }

    /// Between them the files hold every kind that joined for the Log, and the list it tells the page is Progress' own and
    /// those. The workout's summary has one more of its own, which no flag names (build 68).
    func testTheFilesHoldEveryNewKind() throws {
        let joined = ["ask", "buttons", "coach", "exercises", "facts", "line", "notice"]
        XCTAssertEqual(LogModel.kinds, (ProgressModel.kinds + joined).sorted())
        XCTAssertEqual(ProgressBlock.kinds, (LogModel.kinds + ["records"]).sorted())
        var seen = Set<String>()
        for url in typed() { try LogModel.decode(utf8: Data(contentsOf: url)).places.forEach { $0.pages.forEach { seen.formUnion($0.blocks.map(\.kind)) } } }
        for url in typed("page-") { seen.formUnion(try ProgressPage(json: JSONText.parse(utf8: Data(contentsOf: url))).blocks.map(\.kind)) }
        XCTAssertTrue(seen.isSuperset(of: joined), "\(seen.sorted())")
        XCTAssertTrue(seen.isSubset(of: LogModel.kinds))
    }

    func testAWorkDay() throws {
        let m = try model("work")
        XCTAssertEqual(m.places.map(\.id), ["workout", "run", "body", "plus"])
        XCTAssertEqual(m.places.map(\.spoken), ["Workout", "Run", "Body", "Activities"])
        let w = m.places[0], strip = try XCTUnwrap(w.strip)
        XCTAssertEqual(strip.map(\.word), ["Push", "Run", "Pull", "Legs", "Rest", "Run", "Rest"])
        XCTAssertEqual(strip.filter(\.today).map(\.id), [w.first])
        XCTAssertNil(m.places[1].strip)
        let page = try XCTUnwrap(w.page(w.first))
        XCTAssertNil(page.back)
        XCTAssertEqual(page.line?.more?.tap, .page("thisweek"))
        guard case .act("start", _)? = page.float?.tap else { return XCTFail("\(String(describing: page.float))") }
        guard case .exercises(let e)? = page.blocks.first(where: { $0.kind == "exercises" }) else { return XCTFail("the list") }
        XCTAssertEqual(e.rows[0].figure, .number("195", unit: "lb"))
        XCTAssertEqual([e.rows[0].sub, e.rows[0].up], ["185 lb × 5 last time", "up 10 lb"])
        XCTAssertTrue(e.rows[0].gain)
        XCTAssertFalse(e.rows[0].folds)
        let other = try XCTUnwrap(w.pages.first { $0.key != w.first })
        XCTAssertEqual(other.back, "Back to today")
    }

    func testAWorkoutUnderWayAndADoneOne() throws {
        let u = try model("under"), page = try XCTUnwrap(u.places[0].page(u.places[0].first))
        guard case .exercises(let e)? = page.blocks.first(where: { $0.kind == "exercises" }) else { return XCTFail("the list") }
        XCTAssertEqual(e.rows.compactMap(\.state?.rawValue), ["done", "done", "next"])
        XCTAssertNotNil(page.float?.note)
        let d = try model("done"), done = try XCTUnwrap(d.places[0].page(d.places[0].first))
        guard case .exercises(let f)? = done.blocks.first(where: { $0.kind == "exercises" }) else { return XCTFail("the list") }
        XCTAssertTrue(f.rows.allSatisfy(\.folds))
        XCTAssertEqual(f.rows[0].more?.tap, .page("lift:Bench Press"))
        XCTAssertEqual(f.rows[0].mark, "Record")
    }

    // MARK: Refused whole

    func testTheVersionAndThePlacesAreStrict() {
        func fails(_ j: JSONValue, _ e: LogModel.DecodeError, line: UInt = #line) {
            XCTAssertThrowsError(try LogModel(json: j), line: line) { XCTAssertEqual($0 as? LogModel.DecodeError, e, line: line) }
        }
        fails(["v": 2, "places": []], .version(2))
        fails(["places": []], .version(nil))
        fails([1], .notAnObject)
        fails(["v": 1], .noPlaces)
        fails(["v": 1, "places": [["id": "a", "name": "A", "pages": []]]], .noPlaces)
    }

    // MARK: Left out and named

    func testPlaces() throws {
        func place(_ id: String, _ more: [String: JSONValue] = [:]) -> JSONValue {
            .object(["id": .string(id), "name": "N", "first": "p", "pages": [["id": "p", "blocks": []]]].merging(more) { $1 })
        }
        let m = try LogModel(json: ["v": 1, "places": [place("a"), 7, place("a"), place("b", ["name": ""]), place("c", ["first": "x"]), place("d", ["pages": [["title": "no id"]]]),
                                                       place("e"), place("f"), place("g"), place("h"), place("i")]])
        XCTAssertEqual(m.places.map(\.id), ["a", "c", "e", "f", "g", "h"])
        XCTAssertEqual(m.places[1].first, "p")
        XCTAssertEqual(m.skipped, ["places[1]: not an object", "places[2]: a place twice", "places[3]: no name", "places[4]: first names no page",
                                   "places[5]: pages[0] no id", "places[5]: no pages", "places[10]: more than 6 places"])
    }

    /// The strip comes as a list or in `days`; a day without its page would turn to nothing, and a day that comes twice
    /// is drawn once.
    func testTheStrip() throws {
        let days: JSONValue = [["id": "a", "dow": "Mon", "num": "21", "word": "Push", "rest": false], ["id": "z", "dow": "Tue"], ["dow": "Wed"], ["id": "a", "dow": "Thu", "word": "Twin"]]
        for strip in [days, ["days": days]] as [JSONValue] {
            let m = try one([], place: ["strip": strip])
            XCTAssertEqual(m.places[0].strip?.map(\.id), ["a"])
            XCTAssertEqual(m.places[0].strip?[0].spoken, "Mon 21 Push")
            XCTAssertEqual(m.skipped, ["places[0]: strip[1] no page", "places[0]: strip[2] no id", "places[0]: strip[3] a day twice"])
        }
        XCTAssertNil(try one([], place: ["strip": []]).places[0].strip)
        XCTAssertNil(try one([], place: ["strip": nil]).places[0].strip)
    }

    func testAPagesHeadAndFloat() throws {
        let m = try one([], page: ["line": ["text": "Monday, December 21", "more": ["text": "Week 1", "tap": ["fly": 1]]], "back": "", "float": ["title": "Start", "tap": ["warp": "x"]]])
        let p = m.places[0].pages[0]
        XCTAssertEqual([p.line?.text, p.line?.short], ["Monday, December 21", "Monday, December 21"])
        XCTAssertNil(p.line?.more)
        XCTAssertNil(p.back)
        XCTAssertNil(p.float)
        XCTAssertEqual(m.skipped, ["places[0]: pages[0] line: no words or unknown tap", "places[0]: pages[0] float: unknown tap"])
        let quiet = try one([], page: ["float": ["title": "Go on", "note": ", 7 of 16 sets", "tap": ["act": "resume"], "quiet": true]]).places[0].pages[0].float
        XCTAssertEqual([quiet?.title, quiet?.note], ["Go on", ", 7 of 16 sets"])
        XCTAssertEqual(quiet?.quiet, true)
    }

    func testTheRouteAndThePicture() throws {
        let m = try one([], ["route": ["place": "run", "day": "2026-12-22", "path": ["a", "b"], "form": "run", "at": "goal", "n": 3], "picture": ["what": "week", "key": "9", "state": "ready"]])
        XCTAssertEqual(m.route, LogModel.Route(place: "run", day: "2026-12-22", path: ["a", "b"], form: "run", at: "goal", n: 3))
        XCTAssertEqual(m.picture, ProgressModel.Picture(what: .week, key: "9", ready: true))
        XCTAssertEqual(try one([], ["route": ["path": ["a", 3], "n": 2]]).route, LogModel.Route(place: nil, day: nil, path: [], form: nil, at: nil, n: 2))
        XCTAssertNil(try one([], ["route": "run"]).route)
    }

    func testTheLogsTaps() throws {
        func tap(_ t: JSONValue) throws -> (ProgressTap?, [String]) {
            let (b, skipped) = try block(["kind": "rows", "id": "r", "rows": [["id": "a", "title": "A", "tap": t]]])
            guard case .rows(let r)? = b, case .plain(let p)? = r.rows.first else { return (nil, ["no row"]) }
            return (p.tap, skipped)
        }
        XCTAssertEqual(try tap(["day": "2026-12-22"]).0, .day("2026-12-22"))
        XCTAssertEqual(try tap(["place": "run"]).0, .place("run"))
        XCTAssertEqual(try tap(["form": "activity:Yoga"]).0, .form("activity:Yoga"))
        XCTAssertEqual(try tap(["tab": "coach", "chat": true]).0, .chat)
        XCTAssertEqual(try tap(["tab": "coach"]).0, .tab("coach"))
        XCTAssertEqual(try tap(["tab": "progress", "chat": true]).0, .tab("progress"), "only the Coach has a chat")
        for bad: JSONValue in [["day": "tomorrow"], ["day": "2026-12-22", "place": "run"], ["form": ""], ["place": 3], ["chat": true]] {
            let (t, skipped) = try tap(bad)
            XCTAssertNil(t, bad.jsonText)
            XCTAssertEqual(skipped, ["blocks[0] rows: rows[0] unknown tap"], bad.jsonText)
        }
    }

    func testExercises() throws {
        let (b, skipped) = try block(["kind": "exercises", "id": "l", "rows": [
            ["id": "a", "title": "A", "word": "Body weight", "sets": "3 sets", "joined": true], ["id": "b", "title": "B", "num": "5", "joined": true, "state": "paused"],
            ["id": "c"], ["id": "d", "title": "D", "joined": true, "lines": ["1 × 2", ""], "more": ["title": "All of D"]], ["id": "e", "title": "E", "note": "Slow"],
        ]])
        guard case .exercises(let e)? = b else { return XCTFail("exercises") }
        XCTAssertEqual(e.rows.map(\.id), ["a", "b", "d", "e"])
        XCTAssertEqual(e.rows.map(\.figure), [.word("Body weight"), .number("5", unit: ""), nil, nil])
        XCTAssertEqual(e.rows.map(\.joined), [false, true, false, false], "nothing stands above the first, nor above the one after a row left out")
        XCTAssertEqual((0..<4).map(e.leads), [true, false, false, false])
        XCTAssertEqual(e.rows[2].lines, ["1 × 2"])
        XCTAssertEqual(e.rows.map(\.folds), [false, false, true, false])
        XCTAssertEqual(skipped, ["blocks[0] exercises: rows[1] unknown state", "blocks[0] exercises: rows[2] no title", "blocks[0] exercises: rows[3] more: no words or unknown tap"])
        XCTAssertEqual(try block(["kind": "exercises", "id": "l", "rows": []]).1, ["blocks[0] exercises: no rows"])
    }

    func testTheSmallKinds() throws {
        func none(_ j: JSONValue, _ what: String, line: UInt = #line) throws {
            let (b, skipped) = try block(j)
            XCTAssertNil(b, line: line)
            XCTAssertEqual(skipped.last, "blocks[0] \(j["kind"]!.string!): \(what)", line: line)
        }
        let f: JSONValue = ["1", "set"]
        guard case (.facts(let facts)?, let more) = try block(["kind": "facts", "id": "f", "facts": [f, f, f, f, f, ["x"]]]) else { return XCTFail("facts") }
        XCTAssertEqual(facts.facts.count, 4)
        XCTAssertEqual(more, ["blocks[0] facts: facts[5] no figure", "blocks[0] facts: more than four facts"])
        try none(["kind": "facts", "id": "f"], "no facts")
        try none(["kind": "line", "id": "l", "tick": true], "no text")
        try none(["kind": "ask", "id": "a", "first": ["title": "Go"]], "no text")
        try none(["kind": "coach", "id": "c", "head": "Coach"], "no words")
        try none(["kind": "notice", "id": "n", "notices": [["id": "a"]]], "no notices")
        try none(["kind": "buttons", "id": "b", "buttons": [["title": "Go"]]], "no buttons")
        guard case (.line(let l)?, let lost) = try block(["kind": "line", "id": "l", "text": "Started", "action": ["title": "Discard", "tap": ["act": ""]]]) else { return XCTFail("line") }
        XCTAssertNil(l.action)
        XCTAssertEqual(lost, ["blocks[0] line: action unknown tap"])
        guard case (.coach(let c)?, _) = try block(["kind": "coach", "id": "c", "head": "Coach", "busy": true]) else { return XCTFail("coach") }
        XCTAssertTrue(c.busy)
    }

    /// The fields that joined on Progress' kinds, and what stands without them.
    func testTheNewFieldsOfOldKinds() throws {
        guard case .big(let b)? = try block(["kind": "big", "id": "b", "num": "5", "words": ["One", "", "Two"], "tick": true]).0 else { return XCTFail("big") }
        XCTAssertNil(b.words)
        XCTAssertEqual(b.lines, ["One", "Two"])
        XCTAssertTrue(b.tick)
        guard case .big(let old)? = try block(["kind": "big", "id": "b", "num": "5", "words": "One"]).0 else { return XCTFail("big") }
        XCTAssertEqual(old.words, "One")
        XCTAssertEqual(old.lines, [])
        let (r, skipped) = try block(["kind": "rows", "id": "r", "rows": [["id": "a", "title": "A", "button": ["title": "Go"], "remove": ["x": 1]], ["id": "b", "title": "B", "remove": ["act": "delete:weight:1"]]]])
        guard case .rows(let rows)? = r, case .plain(let a) = rows.rows[0], case .plain(let c) = rows.rows[1] else { return XCTFail("rows") }
        XCTAssertFalse(rows.bare || rows.large || a.tick)
        XCTAssertNil(a.button)
        XCTAssertNil(a.remove)
        XCTAssertEqual(c.remove, "delete:weight:1")
        XCTAssertEqual(skipped, ["blocks[0] rows: rows[0] button: no words or unknown tap", "blocks[0] rows: rows[0] remove has no act"])
    }

    /// No name of an id or a word of the owner's in what is logged.
    func testWhatIsLeftOutIsNamedWithoutTheOwnersWords() throws {
        let m = try one([["kind": "exercises", "id": "ex:My Lift", "rows": [["id": "ex:My Lift", "title": "My Lift", "tap": ["day": "My Day"]]]]], place: ["first": "My Page"])
        XCTAssertEqual(m.skipped.count, 2)
        XCTAssertFalse(m.skipped.contains { $0.contains("My") }, "\(m.skipped)")
    }
}

/// The model written out again in the contract's words, an unset field left out.
private enum LogOut {
    static func model(_ m: LogModel) -> JSONValue {
        typealias P = ProgressOut
        return P.object([
            ("v", .number(Double(m.v))), ("rev", .number(Double(m.rev))), ("boot", P.s(m.boot)), ("room", P.s(m.room.id)), ("paper", .bool(m.paper)),
            ("dynTypeOn", .bool(m.dynTypeOn)), ("today", P.s(m.today?.iso)), ("logs", .number(Double(m.logs))),
            ("places", P.list(m.places) { p in
                P.object([("id", P.s(p.id)), ("name", P.s(p.name)), ("spoken", p.spoken == p.name ? nil : P.s(p.spoken)), ("first", P.s(p.first)),
                          ("strip", p.strip.map { ["days": P.list($0) { d in
                              P.object([("id", P.s(d.id)), ("dow", P.s(d.dow)), ("num", P.s(d.num)), ("word", P.s(d.word)), ("done", P.yes(d.done)), ("out", P.yes(d.out)),
                                        ("rest", P.yes(d.rest)), ("today", P.yes(d.today)), ("spoken", P.s(d.spoken))])
                          }] }),
                          ("pages", P.list(p.pages) { g in
                              var o = P.page(g).object ?? [:]
                              o["id"] = o["key"]
                              o["key"] = nil
                              o["back"] = P.s(g.back)
                              o["line"] = g.line.map { l in
                                  P.object([("text", P.s(l.text)), ("short", P.s(l.short)), ("more", l.more.map { P.object([("text", P.s($0.text)), ("tap", P.tap($0.tap))]) })])
                              }
                              return .object(o)
                          })])
            }),
        ])
    }
}
