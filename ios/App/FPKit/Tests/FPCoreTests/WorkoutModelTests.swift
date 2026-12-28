import Foundation
import XCTest
import FPCore

/// WorkoutModel v1 (build 68): every file the page built (`Fixtures/workout`, spec 162's states) read whole, key by key (the
/// model written out again is the file), and what the decoder refuses or leaves out of a broken one.
final class WorkoutModelTests: XCTestCase {
    static func files() -> [URL] { FixtureFiles.files(in: "workout").filter { $0.lastPathComponent != "plates.json" } }
    static func model(_ name: String) throws -> WorkoutModel { try WorkoutModel.decode(utf8: FixtureFiles.data("workout/\(name).json")) }
    private func model(_ name: String) throws -> WorkoutModel { try Self.model(name) }

    /// The least an open workout can be, with `more` over it.
    static func least(_ more: [String: JSONValue] = [:]) -> JSONValue {
        let lift: JSONValue = ["key": "Plank", "name": "Plank", "state": "now", "plan": "1 set of 45 s", "sets": [["n": 1, "state": "now", "text": "45 s", "spoken": "Set 1, 45 seconds, next"]]]
        let at: JSONValue = ["lift": "Plank", "set": 0, "title": "Set 1 of 1", "n": 1, "load": ["text": "0", "unit": "lb", "step": 2.5, "least": 0, "most": 5000, "word": "Body weight"],
                             "count": ["text": "45", "step": 5, "least": 1, "word": "seconds", "one": "second"]]
        return .object(["v": 1, "id": 7, "started": 7, "title": "Core day", "state": "open", "count": ["done": 0, "of": 1, "text": "0 of 1 set"], "lifts": [lift], "at": at, "menu": [],
                        "button": ["title": "Log set 1", "short": "Log set", "tap": ["act": "log"]]].merging(more) { $1 })
    }
    private func least(_ more: [String: JSONValue] = [:]) throws -> WorkoutModel { try WorkoutModel(json: Self.least(more)) }

    // MARK: Whole files

    /// Nothing is lost, nothing is made up.
    func testEveryPageBuiltWorkoutIsReadWhole() throws {
        XCTAssertEqual(Self.files().count, 28)
        for url in Self.files() {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), name = url.lastPathComponent
            let m = try WorkoutModel(json: json)
            XCTAssertEqual(m.tokens.rejected, [], name)
            XCTAssertEqual(m.skipped, [], name)
            var want = try XCTUnwrap(json.object)
            want["tokens"] = nil
            XCTAssertEqual(WorkoutOut.model(m).jsonText, JSONValue.object(want).jsonText, name)
        }
    }

    /// The summary is made of blocks the Log draws, and one of its own: the band of a record.
    func testEverySummaryIsMadeOfKnownBlocks() throws {
        var kinds = Set<String>()
        for url in Self.files() { try WorkoutModel.decode(utf8: Data(contentsOf: url)).end.map { kinds.formUnion($0.page.blocks.map(\.kind)) } }
        XCTAssertEqual(kinds, ["ask", "coach", "exercises", "facts", "line", "records"])
    }

    func testAnOpenOne() throws {
        let m = try model("record")
        XCTAssertEqual(m.state, .open)
        XCTAssertEqual(m.title, "Push day")
        XCTAssertEqual(m.started, Date(timeIntervalSince1970: 1_797_874_925))
        XCTAssertEqual(m.count, WorkoutModel.Count(done: 1, of: 16, text: "1 of 16 sets"))
        XCTAssertEqual(m.lifts.map(\.state), [.now, .todo, .todo, .todo, .todo])
        XCTAssertEqual(m.lifts[0].sets.map(\.state), [.done, .now, .todo, .todo])
        XCTAssertEqual(m.lifts[0].sets[0].mark, "Record")
        XCTAssertEqual(m.lifts[3].pair, WorkoutModel.Pair(with: "Triceps Pushdown", text: "Superset with Triceps Pushdown", first: true))
        let at = try XCTUnwrap(m.at)
        XCTAssertEqual([at.lift, at.title, at.load.text, at.load.unit, at.count.text], ["Bench Press", "Set 2 of 4", "195", "lb", "4"])
        XCTAssertEqual(at.set, 1)
        XCTAssertEqual(at.load.plates, PlateLine(bar: 45, sizes: [45, 35, 25, 10, 5, 2.5]))
        XCTAssertEqual(m.lift?.key, "Bench Press")
        let rest = try XCTUnwrap(m.rest)
        XCTAssertEqual(rest.total, 150)
        XCTAssertEqual(m.record, WorkoutModel.Record(title: "Record", text: "195 lb × 4. Your best was 190 lb."))
        XCTAssertEqual(rest.less.tap, .act("rest.less", value: rest.mark))
        XCTAssertEqual(m.effort?.options.map(\.title), ["0", "1", "2", "3", "4+"])
        XCTAssertEqual(m.ask?.chosen, "8")
        XCTAssertEqual(m.button.tap, .act("rest.skip", value: rest.mark))
        XCTAssertEqual(m.button.short, "Skip rest", "no shorter word: the title")
        XCTAssertEqual(m.menu.last?.red, true)
        XCTAssertNotNil(m.offer)
        XCTAssertNotNil(m.say)
        XCTAssertNil(m.end)
    }

    func testTheButtonThatLogsAndTheOneThatWaits() throws {
        let first = try model("first")
        XCTAssertTrue(first.logs, "its press is a set, not an act")
        XCTAssertEqual([first.button.title, first.button.short], ["Log set 1", "Log set"])
        XCTAssertFalse(try model("record").logs)
        let w = try model("waiting")
        XCTAssertEqual(w.state, .waiting)
        XCTAssertEqual(w.button.tap, .act("resume", value: nil))
        XCTAssertNil(w.lifts[0].menu)
    }

    func testTheSummary() throws {
        let m = try model("end"), end = try XCTUnwrap(m.end)
        XCTAssertEqual(m.state, .end)
        XCTAssertEqual(m.lifts, [])
        XCTAssertNil(m.lift)
        XCTAssertEqual(end.page.title, "Push day done")
        XCTAssertEqual(end.page.float?.tap, .act("done", value: nil))
        guard case .share(.workout, _)? = end.share?.tap else { return XCTFail("\(String(describing: end.share))") }
        XCTAssertEqual(m.button.tap, .act("done", value: nil), "the one thing to do there")
        XCTAssertEqual(end.page.line?.text, "1 of 5 workouts this week")
        XCTAssertNil(end.page.line?.more)
        guard case .facts(let f) = end.page.blocks[0], case .records(let r) = end.page.blocks[1] else { return XCTFail("\(end.page.blocks.map(\.kind))") }
        XCTAssertEqual(f.facts, [ProgressFact(value: "51", words: "minutes"), ProgressFact(value: "16", words: "sets"), ProgressFact(value: "10,230", words: "lb lifted")])
        XCTAssertEqual([f.big, f.up], [true, true])
        XCTAssertEqual(f.note, "1% more than last time")
        XCTAssertEqual(r.records, [ProgressRecords.Record(title: "Record, Bench Press", text: "195 lb × 4", note: "Your best was 190 lb.")])
        // less than last time is said in the quiet colour, and a first time has nothing to stand against
        for (name, note, up) in [("end-carry", "68% less than last time", false), ("end-first", nil, false)] as [(String, String?, Bool)] {
            guard case .facts(let f)? = try model(name).end?.page.blocks.first else { return XCTFail(name) }
            XCTAssertEqual(f.note, note, name)
            XCTAssertEqual(f.up, up, name)
        }
    }

    /// What VoiceOver hears of an exercise that is one of a pair, of a hold and of a carry comes whole from the page.
    func testOddLifts() throws {
        let held = try model("odd-held"), at = try XCTUnwrap(held.at)
        XCTAssertEqual([at.count.text, at.count.word, at.count.one, at.load.word], ["45", "seconds", "second", "Body weight"])
        XCTAssertEqual(at.count.step, 5)
        XCTAssertNil(at.load.plates)
        XCTAssertNil(try model("odd-carry").at?.count.word, "nobody says whether it is metres or steps")
        XCTAssertEqual(try model("odd-limit").at?.count.goal, "to the limit")
        XCTAssertEqual(try model("odd-limit").at?.count.text, "")
        XCTAssertEqual(try model("odd-body").at?.load.plus, true)
        XCTAssertEqual(try model("kg").at?.load.plates?.bar, 20)
    }

    /// What a set that is done can be put right by: its own numbers, moving as its exercise's do, and its effort.
    func testTheNumbersOfASetThatIsDone() throws {
        func lift(_ name: String, _ key: String) throws -> WorkoutModel.Lift { try XCTUnwrap(model(name).lifts.first { $0.key == key }) }
        let pull = try lift("odd-body", "Pull Up")
        let second = try XCTUnwrap(pull.numbers(of: 1)), first = try XCTUnwrap(pull.numbers(of: 0))
        XCTAssertEqual([second.load.text, second.count.text, first.load.text, first.count.text], ["10", "6", "0", "8"])
        XCTAssertEqual([second.load.plus, first.load.plus], [true, true])
        XCTAssertEqual([first.load.word, first.load.unit, first.count.word], ["Body weight", "lb", "reps"])
        XCTAssertEqual(second.load.step, 2.5)
        XCTAssertEqual(pull.sets[0].effort, "7")
        XCTAssertNil(pull.numbers(of: 2), "it is still to be done")
        XCTAssertNil(pull.numbers(of: 9))
        XCTAssertNil(pull.numbers(of: -1))
        let plank = try lift("odd-held", "Plank")
        XCTAssertEqual(plank.numbers(of: 0)?.count.text, "45")
        XCTAssertNil(plank.sets[0].effort, "nobody asks how hard a hold was")
        XCTAssertNil(try model("first").lifts[0].by, "nothing done yet")
        XCTAssertEqual(try model("kg").lifts[0].numbers(of: 0)?.load.plates?.bar, 20)
        XCTAssertNil(try model("waiting").lifts[0].numbers(of: 0), "put down: Resume comes first")
    }

    // MARK: Refused whole

    /// Without these there is nothing to stand on: the page's own workout screen has it.
    /// What stands in place of a 0, the line under a load and the word after a count, for whatever is in the field.
    func testTheWordsRoundTheNumbers() throws {
        func at(_ name: String) throws -> WorkoutModel.At { try XCTUnwrap(Self.model(name).at, name) }
        let bar = try at("first"), hand = try at("odd"), body = try at("odd-body"), held = try at("odd-held"), carry = try at("odd-carry")
        XCTAssertEqual(["0", "0.0", "", "5", "x"].map { bar.load.stands(for: $0) }, ["Your load", "Your load", nil, nil, nil])
        XCTAssertEqual(body.load.stands(for: "0"), "Body weight")
        XCTAssertEqual(["195", "45", "40", "0", "", "1x"].map { bar.load.under($0) }, ["45, 25 and 5 on each side", "Empty bar", "Lighter than the empty bar", nil, nil, nil], "a 0 is no weight on a bar")
        XCTAssertEqual(["30", "0"].map { hand.load.under($0) }, ["In each hand", nil])
        XCTAssertEqual(["10", "0"].map { body.load.under($0) }, ["On top of your body weight", nil])
        XCTAssertEqual([held.load.under("10"), carry.load.under("70")], [nil, nil])
        XCTAssertEqual(["4", "1", "", "0", "1.0"].map { bar.count.unit($0) }, ["reps", "rep", "reps", "reps", "rep"])
        XCTAssertEqual(["45", "1"].map { held.count.unit($0) }, ["seconds", "second"])
        XCTAssertEqual(carry.count.unit("40"), "", "nobody says whether it is metres or steps")
        XCTAssertEqual([bar.count.named, held.count.named, carry.count.named], ["Reps", "Seconds", "How many"])
    }

    func testWhatIsStrict() {
        func fails(_ j: JSONValue, _ e: WorkoutModel.DecodeError, line: UInt = #line) {
            XCTAssertThrowsError(try WorkoutModel(json: j), line: line) { XCTAssertEqual($0 as? WorkoutModel.DecodeError, e, line: line) }
        }
        fails([1], .notAnObject)
        fails(Self.least(["v": 2]), .version(2))
        fails(["state": "open"], .version(nil))
        fails(Self.least(["state": "paused"]), .state("paused"))
        fails(Self.least(["id": nil]), .lacks("id"))
        fails(Self.least(["lifts": []]), .lacks("lifts"))
        fails(Self.least(["lifts": [["key": "A"]]]), .lacks("lifts"))
        fails(Self.least(["button": nil]), .lacks("button"))
        fails(Self.least(["button": ["title": "Go", "tap": ["fly": "x"]]]), .lacks("button"))
        fails(Self.least(["state": "end"]), .lacks("end"))
        XCTAssertNoThrow(try WorkoutModel(json: Self.least()))
    }

    // MARK: The list's rows, and whose rest it is

    /// An exercise as one of the Log's rows: the page's figures, with the exercise's own name, tag and state.
    func testTheListsRows() throws {
        let m = try model("skipped"), rows = m.lifts.map(\.row)
        XCTAssertEqual(rows.map(\.title), ["Bench Press", "Overhead Press", "Incline Dumbbell Press", "Cable Fly", "Triceps Pushdown"])
        XCTAssertEqual(rows.map(\.state), [.done, .next, nil, nil, nil])
        XCTAssertEqual(rows.map(\.figure), ["195", "115", "60", "35", "55"].map { .number($0, unit: "lb") })
        XCTAssertEqual(rows.map(\.sub), ["185 lb × 5 last time", "1 of 3 sets done", "Skipped", "35 lb × 12 last time", "50 lb × 12 last time"])
        XCTAssertEqual(rows.map(\.up), ["up 10 lb", nil, nil, "same again", "up 5 lb"])
        XCTAssertEqual(rows.map(\.gain), [true, false, false, false, true])
        XCTAssertEqual(rows.map(\.mark), ["Record", nil, nil, nil, nil])
        XCTAssertEqual(rows.map(\.joined), [false, false, false, false, true], "the second of a pair, under its first")
        XCTAssertEqual(rows.map(\.folds), [false, false, false, false, false])
        XCTAssertEqual(rows.map(\.tag), [nil, nil, nil, nil, nil], "the tag says what comes first, and goes with the first set")
        XCTAssertEqual(try model("first").lifts.map(\.row.tag), ["Main lift", nil, nil, nil, nil])
        XCTAssertEqual(try model("odd-body").lifts.first { $0.key == "Pull Up" }?.row.figure, .number("+10", unit: "lb"))
        XCTAssertEqual(try model("odd-held").lifts.first { $0.key == "Plank" }?.row.figure, .word("Body weight"))
        // the other half stands elsewhere: nothing is joined
        let pair: JSONValue = ["with": "Row", "text": "Superset with Row", "half": "b"]
        let far = try least(["lifts": [["key": "Row", "name": "Row", "state": "todo"], ["key": "Plank", "name": "Plank", "state": "now"], ["key": "Curl", "name": "Curl", "state": "todo", "pair": pair]]])
        XCTAssertEqual(far.lifts.map(\.row.joined), [false, false, false])
        // a page that says none of it
        XCTAssertEqual(try least().lifts[0].row.sub, "1 set of 45 s")
        XCTAssertNil(try least().lifts[0].row.figure)
        XCTAssertEqual(try least(["lifts": [["key": "Plank", "name": "Plank", "state": "done", "plan": "p", "did": "2 sets of 45 s"]], "at": nil, "button": ["title": "Finish workout", "tap": ["act": "finish"]]]).lifts[0].row.sub, "2 sets of 45 s")
    }

    /// What can be done with an exercise that is only looked at.
    func testTheWayBackIntoAnExercise() throws {
        let m = try model("skipped")
        XCTAssertEqual(m.lifts.map { $0.again?.tap }, [.act("more:Bench Press", value: nil), nil, .act("take:Incline Dumbbell Press", value: nil), nil, nil])
        XCTAssertEqual([m.lifts[0].again?.title, m.lifts[2].again?.title].compactMap { $0 }.count, 2)
        XCTAssertNil(try model("waiting").lifts[0].again, "nothing can be done while it waits")
    }

    /// While the clock runs the sets of the exercise it follows stand there, whatever comes next.
    func testWhoseRestItIs() throws {
        XCTAssertEqual(try model("pair-b").rest?.after, "Triceps Pushdown")
        XCTAssertEqual(try model("pair-b").rested?.key, "Triceps Pushdown")
        XCTAssertEqual(try model("next-lift").rested?.key, "Bench Press")
        XCTAssertEqual(try model("next-lift").lift?.key, "Overhead Press")
        // a page that does not say: the one it asks about, else the one that is next
        let rest = try XCTUnwrap(JSONText.parse(utf8: FixtureFiles.data("workout/next-lift.json"))["rest"]?.object)
        var bare = rest
        bare["after"] = nil
        func without(_ more: [String: JSONValue]) throws -> WorkoutModel {
            let json = try JSONText.parse(utf8: FixtureFiles.data("workout/next-lift.json"))
            return try WorkoutModel(json: .object((json.object ?? [:]).merging(["rest": .object(bare)]) { $1 }.merging(more) { $1 }))
        }
        XCTAssertEqual(try without([:]).rested?.key, "Bench Press")
        XCTAssertEqual(try without(["ask": nil]).rested?.key, "Overhead Press")
        XCTAssertNil(try model("first").rested, "nobody rests")
    }

    // MARK: Left out and named

    func testLiftsAndSets() throws {
        let m = try least(["lifts": [["key": "Plank", "name": "Plank", "state": "now", "plan": "p", "sets": [["n": 1, "state": "now", "text": "45 s"], 4, ["n": 3, "state": "odd", "text": "x"]],
                                      "menu": [["id": "a", "title": "A", "tap": ["act": "a"]], ["id": "b", "title": "B", "tap": ["fly": "b"]], ["id": "c", "tap": ["act": "c"]]]],
                                     ["key": "Plank", "name": "Twice", "state": "todo", "sets": []], ["name": "No key"], ["key": "Row", "state": "todo"]],
                           "menu": [["id": "add", "title": "Add an exercise", "tap": ["open": "add"]], 5]])
        XCTAssertEqual(m.lifts.map(\.key), ["Plank"])
        // a set is told to the page by its place in the row: one that cannot be read keeps its own
        XCTAssertEqual(m.lifts[0].sets.map(\.n), [1, 2, 3])
        XCTAssertEqual(m.lifts[0].sets.map(\.state), [.now, .todo, .todo])
        XCTAssertEqual(m.lifts[0].sets.map(\.text), ["45 s", "", "x"])
        XCTAssertEqual(m.lifts[0].sets[0].spoken, "45 s", "said as it is written when the page says nothing else")
        XCTAssertEqual(m.lifts[0].sets[0].lines, ["45 s"])
        XCTAssertEqual(m.lifts[0].menu?.map(\.id), ["a"])
        XCTAssertEqual(m.menu.map(\.id), ["add"])
        XCTAssertEqual(m.skipped, ["lifts[0]: sets[1] not an object", "lifts[0]: sets[2] unknown state", "lifts[0]: menu[1] unknown tap", "lifts[0]: menu[2] no title",
                                   "lifts[1]: a lift twice", "lifts[2]: no key", "lifts[3]: no name", "menu[1]: not an object"])
    }

    /// An exercise in a state of a later page's is one to do: without it the set to be done next would hang in the air.
    func testAStateOfALaterPage() throws {
        let m = try least(["lifts": [["key": "Plank", "name": "Plank", "state": "paused", "plan": "p", "sets": [["n": 1, "state": "now", "text": "45 s"]]]]])
        XCTAssertEqual(m.lifts.map(\.state), [.todo])
        XCTAssertEqual(m.at?.lift, "Plank")
        XCTAssertEqual(m.skipped, ["lifts[0]: unknown state"])
    }

    /// The set to be done next names an exercise of the list and has both its numbers; else there is none, and what stands
    /// on it goes too. A button that logs it has nothing to log then: such a model is none.
    func testAtAndWhatStandsOnIt() throws {
        let rest: JSONValue = ["ends": 90_000, "total": 90, "head": "Next: Plank, set 1 of 1", "text": "45 s", "less": ["title": "− 15 s", "tap": ["act": "rest.less", "value": "7"]],
                               "more": ["title": "+ 30 s", "tap": ["act": "rest.more", "value": "7"]]]
        let ok = try least(["rest": rest])
        XCTAssertEqual(ok.rest?.ends, Date(timeIntervalSince1970: 90))
        XCTAssertEqual(ok.rest?.spoken, "Next: Plank, set 1 of 1, 45 s")
        XCTAssertEqual(ok.rest?.less.spoken, "− 15 s")
        XCTAssertEqual(ok.rest?.mark, "7")
        for (at, why) in [(["lift": "Row", "set": 0, "load": ["text": "0", "unit": "lb"], "count": [:]] as JSONValue, "at: no such lift"), (["lift": "Plank", "set": 0, "load": ["text": "0"]], "at: no unit"), (["lift": "Plank"], "at: no set"),
                          (["lift": "Plank", "set": 0, "load": ["text": "0", "unit": "lb"]], "at: no count"), (7, "at: not an object")] {
            XCTAssertThrowsError(try least(["at": at, "rest": rest]), why) { XCTAssertEqual($0 as? WorkoutModel.DecodeError, .lacks("at")) }
            let m = try least(["at": at, "rest": rest, "button": ["title": "Skip rest", "tap": ["act": "rest.skip", "value": "7"]]])
            XCTAssertNil(m.at, why)
            XCTAssertNil(m.rest, "\(why): a rest leads to a set")
            XCTAssertEqual(m.skipped, [why, "rest: no set to lead to"])
        }
        XCTAssertEqual(try least(["rest": ["total": 90]]).skipped, ["rest: no ends"])
        XCTAssertEqual(try least(["rest": ["ends": 90_000, "total": 90, "head": "Next", "text": "45 s", "less": ["title": "− 15 s"]]]).skipped, ["rest: no less"])
        // a step the page forgot is one, never none
        let bare = try least(["at": ["lift": "Plank", "set": 0, "load": ["text": "20", "unit": "lb"], "count": [:]]])
        XCTAssertEqual([bare.at?.load.step, bare.at?.load.least, bare.at?.load.most, bare.at?.count.step, bare.at?.count.least], [1, 0, 9999, 1, 0])
        XCTAssertEqual(bare.at?.title, "")
        XCTAssertEqual(bare.at?.count.text, "")
    }

    /// The few words Swift says by itself can be the page's too.
    func testWords() throws {
        XCTAssertEqual(try least().word("save", "Save"), "Save")
        let m = try least(["words": ["save": "Keep it", "remove": "", "odd": 4]])
        XCTAssertEqual([m.word("save", "Save"), m.word("remove", "Remove"), m.word("odd", "Odd")], ["Keep it", "Remove", "Odd"])
    }

    func testTheSummarysOwnBlocks() throws {
        func page(_ blocks: JSONValue) throws -> WorkoutModel {
            try least(["state": "end", "lifts": [], "at": nil, "button": nil, "end": ["page": ["title": "Done", "blocks": blocks, "float": ["title": "Done", "tap": ["act": "done"]]]]])
        }
        let m = try page([["kind": "records", "id": "r", "records": [["title": "Record, Row", "text": "95 lb × 8"], ["title": "Record, Curl"], 5]], ["kind": "records", "id": "s", "records": [["text": "95 lb"]]]])
        guard case .records(let r)? = m.end?.page.blocks.first else { return XCTFail() }
        XCTAssertEqual(r.records, [ProgressRecords.Record(title: "Record, Row", text: "95 lb × 8", note: nil)])
        XCTAssertEqual(m.end?.page.blocks.count, 1, "a band with nothing in it is none")
        XCTAssertEqual(m.skipped, ["end: blocks[0] records: records[1] no text", "end: blocks[0] records: records[2] no title", "end: blocks[1] records: records[0] no title", "end: blocks[1] records: no records"])
    }

    func testTheRest() throws {
        let odd = try least(["show": ["size": "huge", "n": 3], "ask": ["lift": "Plank", "set": 0, "text": "How many more?"], "effort": ["text": "How many more?", "options": [["title": "no value"]]],
                             "offer": ["text": "A buzz?", "yes": ["title": "Allow", "tap": ["act": "alerts", "value": "yes"]]], "say": ["n": 4], "picture": ["what": "poem", "key": "1", "state": "ready"]])
        XCTAssertNil(odd.show)
        XCTAssertNil(odd.effort)
        XCTAssertNil(odd.ask, "a question without an answer")
        XCTAssertNil(odd.offer)
        XCTAssertNil(odd.say)
        XCTAssertNil(odd.picture)
        XCTAssertEqual(odd.skipped, ["show: unknown size", "effort: options[0] no value", "effort: no options", "ask: no answers", "offer: no no", "say: no text"])
        let plates = try least(["at": ["lift": "Plank", "set": 0, "load": ["text": "20", "unit": "lb", "plates": ["bar": 45, "sizes": ["x"]]], "count": [:]]])
        XCTAssertNil(plates.at?.load.plates)
        XCTAssertEqual(plates.skipped, ["at: unknown plates"])
        // a set that is done and cannot be put right still stands in its row
        let by = try least(["lifts": [["key": "Plank", "name": "Plank", "state": "now", "sets": [["n": 1, "state": "done", "text": "45 s", "load": "0", "count": "45"]], "by": ["load": ["step": 5], "count": [:]]]]])
        XCTAssertNil(by.lifts[0].by)
        XCTAssertNil(by.lifts[0].numbers(of: 0))
        XCTAssertEqual(by.skipped, ["lifts[0]: by: no unit"])
    }
}

/// The model written out again as the page's keys: what `testEveryPageBuiltWorkoutIsReadWhole` holds against the file.
enum WorkoutOut {
    typealias Out = ProgressOut
    static func n(_ v: Int) -> JSONValue { .number(Double(v)) }
    static func ms(_ d: Date) -> JSONValue { .number((d.timeIntervalSince1970 * 1000).rounded()) }

    static func model(_ m: WorkoutModel) -> JSONValue {
        Out.object([
            ("v", n(m.v)), ("rev", n(m.rev)), ("boot", Out.s(m.boot)), ("room", Out.s(m.room.id)), ("paper", .bool(m.paper)), ("dynTypeOn", .bool(m.dynTypeOn)), ("id", n(m.id)),
            ("show", m.show.map { ["size": .string($0.size.rawValue), "n": n($0.n)] }), ("title", Out.s(m.title)), ("started", ms(m.started)), ("state", Out.s(m.state.rawValue)),
            ("count", ["done": n(m.count.done), "of": n(m.count.of), "text": .string(m.count.text)]), ("menu", Out.list(m.menu, row)), ("lifts", Out.list(m.lifts, lift)),
            ("at", m.at.map(at)), ("then", Out.s(m.then)), ("rest", m.rest.map(rest)),
            ("ask", m.ask.map { a in
                Out.object([("lift", Out.s(a.lift)), ("set", n(a.set)), ("text", Out.s(a.text)), ("chosen", Out.s(a.chosen)), ("said", Out.s(a.said))])
            }),
            ("effort", m.effort.map { e in
                Out.object([("text", Out.s(e.text)), ("options", Out.list(e.options) { ["value": .string($0.value), "title": .string($0.title), "spoken": .string($0.spoken)] })])
            }),
            ("record", m.record.map { ["title": .string($0.title), "text": .string($0.text)] }),
            ("words", m.words.isEmpty ? JSONValue?.none : .object(m.words.mapValues { .string($0) })),
            ("offer", m.offer.map { ["text": .string($0.text), "yes": Out.button($0.yes), "no": Out.button($0.no)] }), ("watch", m.watch.map { ["text": .string($0)] }),
            ("button", m.end != nil ? JSONValue?.none : Out.object([("title", Out.s(m.button.title)), ("short", m.button.short == m.button.title ? JSONValue?.none : Out.s(m.button.short)), ("tap", Out.tap(m.button.tap))])),
            ("say", m.say.map { ["text": .string($0.text), "n": n($0.n)] }),
            ("end", m.end.map { e in
                var p = Out.page(e.page).object ?? [:]
                p["key"] = nil
                p["line"] = e.page.line.map { l in Out.object([("text", Out.s(l.text)), ("short", l.short == l.text ? JSONValue?.none : Out.s(l.short))]) }
                p["share"] = e.share.map(Out.button)
                return ["page": .object(p)]
            }),
        ])
    }

    static func row(_ r: WorkoutModel.Row) -> JSONValue { Out.object([("id", Out.s(r.id)), ("title", Out.s(r.title)), ("tap", Out.tap(r.tap)), ("tone", r.red ? "red" : JSONValue?.none)]) }

    static func lift(_ l: WorkoutModel.Lift) -> JSONValue {
        Out.object([
            ("key", Out.s(l.key)), ("name", Out.s(l.name)), ("state", Out.s(l.state.rawValue)), ("tag", Out.s(l.tag)), ("last", Out.s(l.last)), ("plan", Out.s(l.plan)), ("did", Out.s(l.did)),
            ("pair", l.pair.map { ["with": .string($0.with), "text": .string($0.text), "half": $0.first ? "a" : "b"] }), ("warm", Out.some(l.warm) { .string($0) }), ("menu", l.menu.map { Out.list($0, row) }),
            ("by", l.by.map { ["load": load($0.load, text: false), "count": count($0.count, text: false)] }), ("row", listed(l.row)),
            ("sets", Out.list(l.sets) { s in
                Out.object([("n", n(s.n)), ("state", Out.s(s.state.rawValue)), ("text", Out.s(s.text)), ("load", Out.s(s.load)), ("count", Out.s(s.count)), ("effort", Out.s(s.effort)), ("mark", Out.s(s.mark)),
                            ("lines", Out.some(s.lines) { .string($0) }), ("wrist", Out.s(s.wrist)), ("extra", Out.yes(s.extra)), ("spoken", Out.s(s.spoken))])
            }),
        ])
    }

    /// What the page says of a row: its name, its tag and its state are the exercise's own.
    static func listed(_ r: ProgressExercises.Row) -> JSONValue {
        var num: String?, unit: String?, word: String?
        switch r.figure {
        case .number(let n, let u)?: (num, unit) = (n, u)
        case .word(let w)?: word = w
        case nil: break
        }
        return Out.object([("num", Out.s(num)), ("unit", Out.s(unit)), ("word", Out.s(word)), ("sets", Out.s(r.sets)), ("sub", Out.s(r.sub)), ("up", Out.s(r.up)), ("gain", Out.yes(r.gain)), ("mark", Out.s(r.mark))])
    }

    static func load(_ l: WorkoutModel.Load, text: Bool) -> JSONValue {
        Out.object([("text", text ? Out.s(l.text) : JSONValue?.none), ("unit", Out.s(l.unit)), ("step", .number(l.step)), ("least", .number(l.least)), ("most", .number(l.most)), ("word", Out.s(l.word)),
                    ("plus", Out.yes(l.plus)), ("plates", l.plates.map { ["bar": .number($0.bar), "sizes": .array($0.sizes.map { .number($0) })] }), ("each", Out.s(l.each))])
    }

    static func count(_ c: WorkoutModel.Reps, text: Bool) -> JSONValue {
        Out.object([("text", text ? Out.s(c.text) : JSONValue?.none), ("step", .number(c.step)), ("least", .number(c.least)), ("word", Out.s(c.word)), ("one", Out.s(c.one)), ("goal", Out.s(c.goal))])
    }

    static func at(_ a: WorkoutModel.At) -> JSONValue {
        Out.object([
            ("lift", Out.s(a.lift)), ("set", n(a.set)), ("title", Out.s(a.title)), ("n", n(a.n)),
            ("load", load(a.load, text: true)), ("count", count(a.count, text: true)),
            ("hint", a.hint.map { ["text": .string($0.text), "button": Out.button($0.button)] }),
        ])
    }

    static func rest(_ r: WorkoutModel.Rest) -> JSONValue {
        func step(_ s: WorkoutModel.Step) -> JSONValue { Out.object([("title", Out.s(s.title)), ("spoken", Out.s(s.spoken)), ("tap", Out.tap(s.tap))]) }
        return Out.object([("ends", ms(r.ends)), ("total", .number(r.total)), ("after", Out.s(r.after)), ("head", Out.s(r.head)), ("text", Out.s(r.text)), ("spoken", Out.s(r.spoken)),
                           ("less", step(r.less)), ("more", step(r.more))])
    }
}
