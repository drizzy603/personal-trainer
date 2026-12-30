import Foundation
import XCTest
import FPCore

/// What the glass keeps of an open workout while models come: the numbers under the finger, the exercise looked at, the
/// page's wishes it has followed; and the clocks.
final class WorkoutKeptTests: XCTestCase {
    /// Two exercises of three sets, `at` the set to be done next: what a test does not name is as at the start.
    private func model(id: Int = 7, boot: String = "a", lift: String? = "Row", set: Int = 0, n: Int = 1, load: JSONValue = ["text": "95", "unit": "lb", "step": 5, "least": 0, "most": 5000],
                       count: JSONValue = ["text": "8", "step": 1, "least": 1, "word": "reps", "one": "rep"], lifts: [String] = ["Row", "Curl"], _ more: [String: JSONValue] = [:]) throws -> WorkoutModel {
        let list = lifts.map { key -> JSONValue in ["key": .string(key), "name": .string(key), "state": .string(key == lift ? "now" : "todo"), "plan": "3 sets of 8", "sets": []] }
        var o: [String: JSONValue] = ["v": 1, "id": .number(Double(id)), "boot": .string(boot), "started": 0, "title": "Pull day", "state": "open", "lifts": .array(list),
                                      "button": ["title": "Log set 1", "tap": ["act": .string(lift == nil ? "finish" : "log")]]]
        if let lift { o["at"] = ["lift": .string(lift), "set": .number(Double(set)), "title": "Set 1 of 3", "n": .number(Double(n)), "load": load, "count": count] }
        return try WorkoutModel(json: .object(o.merging(more) { $1 }))
    }

    private func settled(_ m: WorkoutModel) -> WorkoutKept {
        var k = WorkoutKept()
        _ = k.settle(m)
        return k
    }

    // MARK: The numbers

    func testStepping() throws {
        let m = try model()
        var k = settled(m)
        XCTAssertEqual([k.fields.text(.load, m.at?.numbers), k.fields.text(.count, m.at?.numbers)], ["95", "8"])
        XCTAssertNil(k.fields.sent(.load), "nobody touched it: it is filed as it is stored")
        XCTAssertTrue(k.fields.step(.load, 1, m.at?.numbers))
        XCTAssertTrue(k.fields.step(.load, 1, m.at?.numbers))
        XCTAssertTrue(k.fields.step(.count, -1, m.at?.numbers))
        XCTAssertEqual([k.fields.text(.load, m.at?.numbers), k.fields.text(.count, m.at?.numbers)], ["105", "7"])
        XCTAssertEqual([k.fields.sent(.load), k.fields.sent(.count)], ["105", "7"])
        XCTAssertTrue(k.fields.step(.load, -1, m.at?.numbers) && k.fields.step(.load, -1, m.at?.numbers))
        XCTAssertEqual(k.fields.sent(.load), "95", "touched and put back is still what somebody said")
        // an odd number moves by the step too, to no scale of its own; in hundredths, so nothing drifts
        let kg = try model(load: ["text": "11.25", "unit": "kg", "step": 1.25, "least": 0, "most": 2250])
        k = settled(kg)
        for want in ["12.5", "13.75", "15"] { k.fields.step(.load, 1, kg.at?.numbers); XCTAssertEqual(k.fields.text(.load, kg.at?.numbers), want) }
        let tenth = try model(load: ["text": "0.1", "unit": "kg", "step": 0.1, "least": 0, "most": 2250])
        k = settled(tenth)
        for _ in 0..<9 { k.fields.step(.load, 1, tenth.at?.numbers) }
        XCTAssertEqual(k.fields.text(.load, tenth.at?.numbers), "1")
    }

    /// A press never goes the other way, and at an end it does nothing.
    func testTheEnds() throws {
        let m = try model(load: ["text": "2.5", "unit": "lb", "step": 5, "least": 0, "most": 10], count: ["text": "2", "step": 5, "least": 1])
        var k = settled(m)
        XCTAssertTrue(k.fields.step(.load, -1, m.at?.numbers))
        XCTAssertEqual(k.fields.text(.load, m.at?.numbers), "0")
        XCTAssertFalse(k.fields.step(.load, -1, m.at?.numbers))
        XCTAssertTrue(k.fields.step(.load, 1, m.at?.numbers) && k.fields.step(.load, 1, m.at?.numbers))
        XCTAssertFalse(k.fields.step(.load, 1, m.at?.numbers))
        XCTAssertEqual(k.fields.text(.load, m.at?.numbers), "10")
        XCTAssertTrue(k.fields.step(.count, -1, m.at?.numbers))
        XCTAssertEqual(k.fields.text(.count, m.at?.numbers), "1")
        XCTAssertFalse(k.fields.step(.count, -1, m.at?.numbers))
        // over the most: typed there, or the page's own
        let over = try model(load: ["text": "12", "unit": "lb", "step": 5, "least": 0, "most": 10])
        k = settled(over)
        XCTAssertFalse(k.fields.step(.load, 1, over.at?.numbers))
        XCTAssertEqual(k.fields.text(.load, over.at?.numbers), "12")
        XCTAssertNil(k.fields.sent(.load), "a press that did nothing said nothing")
    }

    /// To the limit nobody has said a number yet: + begins with the least that makes sense, − leaves it empty.
    func testFromNothing() throws {
        let m = try model(count: ["text": "", "step": 1, "least": 1, "goal": "to the limit"]), held = try model(count: ["text": "", "step": 5, "least": 1, "word": "seconds"])
        var k = settled(m)
        XCTAssertFalse(k.fields.step(.count, -1, m.at?.numbers))
        XCTAssertEqual(k.fields.text(.count, m.at?.numbers), "")
        XCTAssertTrue(k.fields.step(.count, 1, m.at?.numbers))
        XCTAssertEqual(k.fields.sent(.count), "1")
        k = settled(held)
        XCTAssertTrue(k.fields.step(.count, 1, held.at?.numbers))
        XCTAssertEqual(k.fields.sent(.count), "5")
    }

    func testTyping() throws {
        let m = try model()
        var k = settled(m)
        k.fields.begin(.load)
        k.fields.type("1", into: .load)
        k.fields.type("102,5", into: .load)
        XCTAssertEqual(k.fields.text(.load, m.at?.numbers), "102,5", "as it is typed")
        XCTAssertEqual(k.fields.sent(.load), "102,5", "logged while the keys are up it goes as it stands")
        XCTAssertNil(k.fields.told(.load), "and nobody else hears of it before the field is left")
        XCTAssertTrue(k.fields.leave(.load))
        XCTAssertEqual([k.fields.sent(.load), k.fields.told(.load)], ["102.5", "102.5"])
        XCTAssertFalse(k.fields.leave(.load), "nothing was typed since")
        for (typed, stands) in [("007", "7"), ("7.", "7"), (" 12 ", "12"), ("0", "0"), (",5", "0.5"), ("12.50", "12.5")] {
            k.fields.begin(.load); k.fields.type(typed, into: .load); k.fields.leave(.load)
            XCTAssertEqual(k.fields.text(.load, m.at?.numbers), stands, typed)
        }
        // emptied, there is no number; left like that the page's own stands there again and nothing was said
        for blank in ["", " "] {
            k.fields.begin(.load); k.fields.type(blank, into: .load)
            XCTAssertEqual(k.fields.text(.load, m.at?.numbers), blank)
            XCTAssertEqual(k.fields.sent(.load), "")
            XCTAssertNil(k.fields.told(.load))
            k.fields.refuse(.load, "Type the load, or 0 for none.")
            XCTAssertFalse(k.fields.leave(.load))
            XCTAssertEqual(k.fields.text(.load, m.at?.numbers), "95")
            XCTAssertNil(k.fields.sent(.load))
            XCTAssertNil(k.fields.refusal(.load), "of the page's own number nothing is wrong")
        }
        // what is no number stays as typed: the page says what is wrong with it
        k.fields.begin(.load); k.fields.type("1.2.3", into: .load); k.fields.leave(.load)
        XCTAssertEqual(k.fields.sent(.load), "1.2.3")
        // a field nobody typed in
        k.fields.begin(.count); k.fields.leave(.count)
        XCTAssertNil(k.fields.sent(.count))
        // a step takes the keys' number along
        k.fields.begin(.load); k.fields.type("100", into: .load)
        XCTAssertTrue(k.fields.step(.load, 1, m.at?.numbers))
        XCTAssertEqual(k.fields.text(.load, m.at?.numbers), "105")
        k.fields.type("abc", into: .load)
        XCTAssertTrue(k.fields.step(.load, 1, m.at?.numbers), "from what cannot be read it counts on from the page's")
        XCTAssertEqual(k.fields.text(.load, m.at?.numbers), "100")
    }

    // MARK: Models

    /// What was typed or stepped stands until the page puts other numbers there, whatever else changes.
    func testANumberStandsUntilThePagePutsAnother() throws {
        let m = try model()
        var k = settled(m)
        k.fields.step(.load, 1, m.at?.numbers); k.fields.step(.count, 1, m.at?.numbers)
        _ = k.settle(try model(load: ["text": "90", "unit": "lb", "step": 5, "least": 0, "most": 5000], ["then": "Next: Curl"]))
        XCTAssertEqual([k.fields.sent(.load), k.fields.sent(.count)], ["100", "9"])
        for other in [try model(n: 2), try model(set: 1), try model(lift: "Curl"), try model(lift: nil)] {
            var j = k
            _ = j.settle(other)
            XCTAssertNil(j.fields.sent(.load)); XCTAssertNil(j.fields.sent(.count))
        }
    }

    /// A field that has the keys is never written into. Left, it takes the page's number when that has changed meanwhile:
    /// what was typed was for the set before.
    func testAModelWhileSomebodyTypes() throws {
        let m = try model(), next = try model(set: 1, load: ["text": "100", "unit": "lb", "step": 5, "least": 0, "most": 5000])
        var k = settled(m)
        k.fields.step(.count, 1, m.at?.numbers)
        k.fields.begin(.load); k.fields.type("110", into: .load)
        _ = k.settle(next)
        XCTAssertEqual(k.fields.text(.load, next.at?.numbers), "110")
        XCTAssertNil(k.fields.sent(.load), "it was typed for the set before")
        _ = k.settle(try model(set: 1, n: 2))
        XCTAssertNil(k.fields.sent(.load), "and stays that, whatever the page does with this one's numbers")
        XCTAssertNil(k.fields.told(.load))
        XCTAssertNil(k.fields.sent(.count))
        k.fields.leave(.load)
        XCTAssertEqual(k.fields.text(.load, next.at?.numbers), "100")
        // typed on after the change it is for the new set
        k = settled(m)
        k.fields.begin(.load); k.fields.type("11", into: .load)
        _ = k.settle(next)
        k.fields.type("110", into: .load)
        XCTAssertEqual(k.fields.sent(.load), "110")
        k.fields.leave(.load)
        XCTAssertEqual(k.fields.text(.load, next.at?.numbers), "110")
        // left before the change, it goes with its set
        k = settled(m)
        k.fields.begin(.load); k.fields.type("110", into: .load); k.fields.leave(.load)
        _ = k.settle(next)
        XCTAssertEqual(k.fields.text(.load, next.at?.numbers), "100")
        // the keys go from one field to the other, and the new one is heard first
        k = settled(m)
        k.fields.begin(.count); k.fields.begin(.load); k.fields.leave(.count)
        XCTAssertEqual(k.fields.typing, .load)
        // the set is gone with its field
        k = settled(m)
        k.fields.begin(.load); k.fields.type("11", into: .load)
        _ = k.settle(try model(lift: nil))
        XCTAssertNil(k.fields.typing)
    }

    /// Said once each, and each boot counts from 1 anew.
    func testThePagesWishes() throws {
        func says(_ k: inout WorkoutKept, _ boot: String, _ show: Int?, _ say: Int?, id: Int = 7) throws -> [String?] {
            var more: [String: JSONValue] = [:]
            if let show { more["show"] = ["size": "full", "n": .number(Double(show))] }
            if let say { more["say"] = ["text": .string("Set \(say) logged."), "n": .number(Double(say))] }
            let w = k.settle(try model(id: id, boot: boot, more))
            return [w.size?.rawValue, w.say]
        }
        var k = WorkoutKept()
        XCTAssertEqual(try says(&k, "a", 1, nil), ["full", nil])
        XCTAssertEqual(try says(&k, "a", 1, 1), [nil, "Set 1 logged."])
        XCTAssertEqual(try says(&k, "a", 1, 1), [nil, nil])
        XCTAssertEqual(try says(&k, "a", 2, 2), ["full", "Set 2 logged."])
        XCTAssertEqual(try says(&k, "a", 1, 1), [nil, nil], "an old one is no wish")
        XCTAssertEqual(try says(&k, "b", nil, nil), [nil, nil])
        XCTAssertEqual(try says(&k, "b", 1, 1), ["full", "Set 1 logged."])
        XCTAssertEqual(try says(&k, "b", 2, nil, id: 8), ["full", nil])
        XCTAssertEqual(try says(&k, "b", 2, 2, id: 8), [nil, "Set 2 logged."])
    }

    /// Another workout is a new one, and so is a page that started again: what was sent stands in its draft.
    func testWhatIsForgotten() throws {
        let m = try model()
        var k = settled(m)
        k.fields.step(.load, 1, m.at?.numbers); k.look("Curl", in: m)
        for other in [try model(id: 8), try model(boot: "b", set: 1)] {
            var j = k
            XCTAssertFalse(j.settle(other).tell)
            XCTAssertNil(j.fields.sent(.load))
            XCTAssertNil(j.looked)
        }
        // a page that starts again finds the glass as it stands: it may never have heard of the number
        XCTAssertTrue(k.settle(try model(boot: "b")).tell)
        XCTAssertNotNil(k.fields.sent(.load))
        XCTAssertEqual(k.looked, "Curl")
        // its numbers are counted from 1 anew: at the next model they are no others than those it was put over
        let later = try model(n: 3)
        k = settled(later)
        k.fields.step(.load, 1, later.at?.numbers)
        XCTAssertTrue(k.settle(try model(boot: "b")).tell)
        _ = k.settle(try model(boot: "b", ["then": "x"]))
        XCTAssertNotNil(k.fields.sent(.load))
    }

    func testTheExerciseLookedAt() throws {
        let m = try model()
        var k = settled(m)
        XCTAssertEqual(k.lift(in: m)?.key, "Row")
        XCTAssertFalse(k.look("Squat", in: m), "no such exercise")
        XCTAssertFalse(k.look("Row", in: m), "it is the one on the glass")
        XCTAssertTrue(k.look("Curl", in: m))
        XCTAssertEqual(k.lift(in: m)?.key, "Curl")
        _ = k.settle(try model(["then": "x"]))
        XCTAssertEqual(k.lift(in: m)?.key, "Curl", "a model about something else leaves it there")
        XCTAssertTrue(k.look(nil, in: m))
        XCTAssertNil(k.looked)
        // a set logged, another exercise next, or this one gone: back to what is next
        for other in [try model(set: 1), try model(lift: "Curl"), try model(lift: nil), try model(lifts: ["Row"])] {
            k.look("Curl", in: m)
            _ = k.settle(other)
            XCTAssertNil(k.looked)
            XCTAssertEqual(k.lift(in: other)?.key, other.at?.lift)
            _ = k.settle(m)
        }
        // nothing left to do: none is next, and any can be looked at
        let done = try model(lift: nil)
        _ = k.settle(done)
        XCTAssertNil(k.lift(in: done))
        XCTAssertTrue(k.look("Row", in: done))
        XCTAssertEqual(k.lift(in: done)?.key, "Row")
    }

    /// The question that was answered stands folded; opened again it stays open until it is answered or goes.
    func testTheQuestionOpenedAgain() throws {
        func ask(_ set: Int, said: String?) -> [String: JSONValue] {
            var a: [String: JSONValue] = ["lift": "Row", "set": .number(Double(set)), "text": "How many more?", "chosen": "8"]
            if let said { a["said"] = .string(said) }
            return ["ask": .object(a), "effort": ["text": "How many more?", "options": [["value": "8", "title": "2"]]]]
        }
        let open = try model(ask(0, said: nil)), folded = try model(ask(0, said: "You had 2 left"))
        var k = settled(open)
        XCTAssertTrue(k.asks(open), "not answered yet")
        _ = k.settle(folded)
        XCTAssertFalse(k.asks(folded))
        k.unfold(in: folded)
        XCTAssertTrue(k.asks(folded))
        _ = k.settle(try model(ask(0, said: "You had 2 left").merging(["then": "x"]) { $1 }))
        XCTAssertTrue(k.asks(folded))
        k.answered()
        XCTAssertFalse(k.asks(folded))
        k.unfold(in: folded)
        _ = k.settle(try model(ask(1, said: "You had 1 left")))
        XCTAssertFalse(k.asks(try model(ask(1, said: "You had 1 left"))), "another set's")
        XCTAssertFalse(k.asks(try model()))
        _ = k.settle(folded)
        XCTAssertFalse(k.asks(folded), "and the first one's, back after a set was taken out, is folded")
        // the same after another exercise's first set
        k.unfold(in: folded)
        var other = ask(0, said: "You had 2 left")
        other["ask"] = ["lift": "Curl", "set": 0, "text": "How many more?", "chosen": "8", "said": "You had 2 left"]
        _ = k.settle(try model(other))
        XCTAssertFalse(k.asks(try model(other)))
        _ = k.settle(folded)
        XCTAssertFalse(k.asks(folded))
    }

    /// "Say how many reps you did." stands under its field until something is put there.
    func testARefusal() throws {
        let m = try model()
        var k = settled(m)
        k.fields.refuse(.count, "Say how many reps you did.")
        XCTAssertEqual(k.fields.refusal(.count), "Say how many reps you did.")
        XCTAssertNil(k.fields.refusal(.load))
        _ = k.settle(m)
        XCTAssertNotNil(k.fields.refusal(.count))
        k.fields.step(.load, 1, m.at?.numbers)
        XCTAssertNotNil(k.fields.refusal(.count), "the other field")
        k.fields.step(.count, 1, m.at?.numbers)
        XCTAssertNil(k.fields.refusal(.count))
        k.fields.refuse(.load, "Type the load, or 0 for none.")
        k.fields.begin(.load); k.fields.type("1", into: .load)
        XCTAssertNil(k.fields.refusal(.load))
        k.fields.refuse(.load, "Type the load, or 0 for none.")
        _ = k.settle(try model(set: 1))
        XCTAssertNil(k.fields.refusal(.load))
    }

    // MARK: The clocks

    func testTheRestsClock() {
        let end = Date(timeIntervalSince1970: 1000)
        func at(_ s: Double) -> Date { end.addingTimeInterval(-s) }
        for (left, seconds, text, spoken) in [(108.0, 108, "1:48", "1 minute 48 seconds left"), (107.2, 108, "1:48", "1 minute 48 seconds left"), (107.0, 107, "1:47", "1 minute 47 seconds left"),
                                              (60, 60, "1:00", "1 minute left"), (59.01, 60, "1:00", "1 minute left"), (9, 9, "0:09", "9 seconds left"), (1, 1, "0:01", "1 second left"),
                                              (0.4, 1, "0:01", "1 second left"), (605, 605, "10:05", "10 minutes 5 seconds left"), (120, 120, "2:00", "2 minutes left"), (61, 61, "1:01", "1 minute 1 second left"),
                                              (0, 0, "Go", "Your rest is over"), (-3, 0, "Go", "Your rest is over")] {
            let c = WorkoutClock(ends: end, now: at(left))
            XCTAssertEqual(c.seconds, seconds, "\(left)")
            XCTAssertEqual([c.text, c.spoken], [text, spoken], "\(left)")
        }
        XCTAssertEqual(WorkoutClock.part(ends: end, total: 150, now: at(75)), 0.5)
        XCTAssertEqual(WorkoutClock.part(ends: end, total: 150, now: at(200)), 1, "a clock set back")
        XCTAssertEqual(WorkoutClock.part(ends: end, total: 150, now: at(-1)), 0)
        XCTAssertEqual(WorkoutClock.part(ends: end, total: 0, now: at(5)), 0)
        // a timer that fires a hair early has reached its second: else the digits would stand for another one
        XCTAssertEqual(WorkoutClock(ends: end, now: at(107.0005)).seconds, 107)
        XCTAssertEqual(WorkoutClock(ends: end, now: at(0.0005)).text, "Go")
        // the next moment the digits change
        XCTAssertEqual(WorkoutClock(ends: end, now: at(107.2)).next.timeIntervalSince1970, 1000 - 107, accuracy: 0.001)
        XCTAssertEqual(WorkoutClock(ends: end, now: at(107)).next.timeIntervalSince1970, 1000 - 106, accuracy: 0.001)
        XCTAssertEqual(WorkoutClock(ends: end, now: at(0.4)).next.timeIntervalSince1970, 1000, accuracy: 0.001)
    }

    func testTheMinutesSinceTheStart() {
        let start = Date(timeIntervalSince1970: 1000)
        for (s, text) in [(0.0, "Just started"), (59.9, "Just started"), (60, "1 minute"), (119, "1 minute"), (120, "2 minutes"), (4320, "72 minutes"), (-30, "Just started")] {
            XCTAssertEqual(WorkoutClock.since(start, now: start.addingTimeInterval(s)), text, "\(s)")
        }
    }
}
