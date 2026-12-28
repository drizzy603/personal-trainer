import Foundation
import XCTest
import FPCore

/// A set in words, put together from the numbers under the finger: the page's own words, before the page has heard of them.
final class WorkoutWordsTests: XCTestCase {
    private func model(_ name: String) throws -> WorkoutModel { try WorkoutModelTests.model(name) }

    /// Every set of the page's whose numbers there are reads the same put together here.
    func testTheyAreThePagesOwn() throws {
        var next = 0, done = 0
        for url in WorkoutModelTests.files() {
            let m = try WorkoutModel.decode(utf8: Data(contentsOf: url)), name = url.lastPathComponent
            func same(_ n: WorkoutModel.Numbers, _ s: WorkoutModel.Set, _ who: String) {
                XCTAssertEqual(WorkoutWords.lines(n, load: n.load.text, count: n.count.text), s.lines, who)
                XCTAssertEqual(WorkoutWords.line(n, load: n.load.text, count: n.count.text), s.text, who)
                XCTAssertTrue(s.spoken.contains(", " + WorkoutWords.spoken(n, load: n.load.text, count: n.count.text)), "\(who): \(s.spoken)")
            }
            if let at = m.at, let l = m.lift, l.sets.indices.contains(at.set) {
                same(at.numbers, l.sets[at.set], name + ", next")
                next += 1
                if m.rest != nil { XCTAssertEqual(WorkoutWords.line(at.numbers, load: at.load.text, count: at.count.text), m.rest?.text, name) }
            }
            for l in m.lifts { for (i, s) in l.sets.enumerated() { if let n = l.numbers(of: i) { same(n, s, "\(name), \(l.key) \(i)"); done += 1 } } }
        }
        XCTAssertGreaterThan(next, 20)
        XCTAssertGreaterThan(done, 70)
    }

    /// The same numbers after a step or a key.
    func testWhatIsTouched() throws {
        let bench = try XCTUnwrap(model("first").at?.numbers), held = try XCTUnwrap(model("odd-held").at?.numbers), pull = try XCTUnwrap(model("odd-body").at?.numbers)
        let limit = try XCTUnwrap(model("odd-limit").at?.numbers), range = try XCTUnwrap(model("odd").at?.numbers), carry = try XCTUnwrap(model("odd-carry").at?.numbers), open = try XCTUnwrap(model("odd-open").at?.numbers)
        for (n, load, count, lines, line, spoken) in [
            (bench, "200", "4", ["200 lb", "4 reps"], "200 lb × 4", "200 lb, 4 reps"),
            (bench, "102.5", "1", ["102.5 lb", "1 rep"], "102.5 lb × 1", "102.5 lb, 1 rep"),
            (bench, "102,5", "4", ["102.5 lb", "4 reps"], "102.5 lb × 4", "102.5 lb, 4 reps"),
            (bench, "195.", "4", ["195 lb", "4 reps"], "195 lb × 4", "195 lb, 4 reps"),
            (bench, "0", "4", ["4 reps"], "4 reps", "4 reps"),
            (bench, "", "4", ["4 reps"], "4 reps", "4 reps"),
            (bench, "195", "", ["195 lb"], "195 lb", "195 lb"),
            (bench, "", "", [], "", ""),
            (pull, "0", "8", ["8 reps"], "8 reps", "8 reps"),
            (pull, "12.5", "8", ["+12.5 lb", "8 reps"], "+12.5 lb × 8", "+12.5 lb, 8 reps"),
            (held, "0", "50", ["50 s"], "50 s", "50 seconds"),
            (held, "0", "1", ["1 s"], "1 s", "1 second"),
            (held, "25", "45", ["25 lb", "45 s"], "25 lb × 45 s", "25 lb, 45 seconds"),
            (carry, "75", "40", ["75 lb", "40"], "75 lb × 40", "75 lb, 40"),
            (carry, "0", "40", ["40"], "40", "40"),
            (open, "20", "15", ["20 lb", "15 reps"], "20 lb × 15", "20 lb, 15 reps"),
            (limit, "140", "", ["140 lb", "to the limit"], "140 lb to the limit", "140 lb to the limit"),
            (limit, "0", "", ["To the limit"], "To the limit", "To the limit"),
            (limit, "135", "14", ["135 lb", "14 reps"], "135 lb × 14", "135 lb, 14 reps"),
            (range, "30", "", ["30 lb", "8 to 10 reps"], "30 lb × 8 to 10", "30 lb, 8 to 10 reps"),
            (range, "0", "", ["8 to 10 reps"], "8 to 10 reps", "8 to 10 reps"),
        ] as [(WorkoutModel.Numbers, String, String, [String], String, String)] {
            XCTAssertEqual(WorkoutWords.lines(n, load: load, count: count), lines)
            XCTAssertEqual(WorkoutWords.line(n, load: load, count: count), line)
            XCTAssertEqual(WorkoutWords.spoken(n, load: load, count: count), spoken)
        }
    }

    /// Beside the line − and + move the number that stands first in it.
    func testWhichNumberStandsFirst() throws {
        for (name, first) in [("first", WorkoutFields.Field.load), ("odd-held", .count), ("odd-body", .load), ("odd-open", .count), ("odd-carry", .load), ("odd-limit", .load)] {
            let at = try XCTUnwrap(model(name).at), line = WorkoutWords.line(at.numbers, load: at.load.text, count: at.count.text)
            XCTAssertEqual(WorkoutWords.first(load: at.load.text), first, "\(name): \(line)")
            XCTAssertEqual(line.contains(" " + at.load.unit), first == .load, line)
        }
        XCTAssertEqual(WorkoutWords.first(load: ""), .count)
    }

    /// Where the plan is no one number the set's title says it too: what stands in the field is where the owner begins.
    func testThePlanInTheTitle() throws {
        XCTAssertEqual(try model("odd").at.map { WorkoutWords.title($0) }, "Set 1 of 2, 8 to 10 reps")
        XCTAssertEqual(try model("odd-limit").at.map { WorkoutWords.title($0) }, "Set 1 of 2, to the limit")
        XCTAssertEqual(try model("first").at.map { WorkoutWords.title($0) }, "Set 1 of 4")
        func title(_ goal: String, _ word: String?) throws -> String {
            let count: JSONValue = .object(["text": "8", "step": 1, "least": 1, "goal": .string(goal)].merging(word.map { ["word": .string($0)] } ?? [:]) { $1 })
            let at: JSONValue = ["lift": "Plank", "set": 0, "title": "Set 1 of 1", "n": 1, "load": ["text": "0", "unit": "lb"], "count": count]
            return try XCTUnwrap(WorkoutModel(json: WorkoutModelTests.least(["at": at])).at.map { WorkoutWords.title($0) })
        }
        XCTAssertEqual(try title("30 to 45", "seconds"), "Set 1 of 1, 30 to 45 seconds")
        XCTAssertEqual(try title("8 or more", "reps"), "Set 1 of 1, 8 or more reps")
        XCTAssertEqual(try title("20 to 30", nil), "Set 1 of 1, 20 to 30")
        XCTAssertEqual(try title("8 each side", "reps"), "Set 1 of 1, 8 each side", "words of its own need none")
    }
}
