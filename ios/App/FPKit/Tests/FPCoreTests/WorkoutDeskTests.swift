import Foundation
import XCTest
import FPCore

/// Which presses on the open workout count, what each asks of the page and what the answer means, on the workouts the page
/// built (`Fixtures/workout`) and at moments written down.
final class WorkoutDeskTests: XCTestCase {
    private typealias Order = WorkoutDesk.Order
    private let t0 = Date(timeIntervalSince1970: 1_797_875_000)
    private func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }
    private func model(_ name: String) throws -> WorkoutModel { try WorkoutModelTests.model(name) }
    /// One of the page's with something else in it.
    private func model(_ name: String, _ more: [String: JSONValue]) throws -> WorkoutModel {
        let json = try JSONText.parse(utf8: FixtureFiles.data("workout/\(name).json"))
        return try WorkoutModel(json: .object((json.object ?? [:]).merging(more) { $1 }))
    }
    /// The first exercise's first set as it reads after somebody put it right.
    private func putRight(_ name: String, _ more: [String: JSONValue]) throws -> WorkoutModel {
        let json = try JSONText.parse(utf8: FixtureFiles.data("workout/\(name).json"))
        var lifts = try XCTUnwrap(json["lifts"]?.array), lift = try XCTUnwrap(lifts[0].object), sets = try XCTUnwrap(lift["sets"]?.array)
        sets[0] = .object((sets[0].object ?? [:]).merging(more) { $1 })
        lift["sets"] = .array(sets)
        lifts[0] = .object(lift)
        return try model(name, ["lifts": .array(lifts)])
    }
    /// A desk that has stood for a while on that workout.
    private func desk(_ name: String) throws -> WorkoutDesk {
        var d = WorkoutDesk()
        _ = d.take(try model(name), now: at(-60))
        return d
    }

    private func set(_ id: String, _ lift: String, _ set: Int, seen: Int? = nil, load: String? = nil, count: String? = nil, value: String? = nil, _ nonce: String? = nil) -> Intent {
        .workoutSet(id: id, lift: lift, set: set, seen: seen, load: load, count: count, value: value, nonce: nonce)
    }
    private func asks(_ o: [Order]) -> [Intent] { o.compactMap { if case .ask(let i, _) = $0 { return i } else { return nil } } }
    private let press = "Overhead Press"

    // MARK: The big button

    func testASetIsLoggedOnce() throws {
        var d = try desk("first")
        XCTAssertFalse(d.buttonRests(at(0)))
        XCTAssertEqual(d.press(.button, now: at(0), nonce: "a"), [.feel(.set), .ask(set("log", "Bench Press", 0, "a"), .button(1)), .later(2, .late(1))])
        XCTAssertTrue(d.buttonRests(at(0.05)))
        XCTAssertEqual(d.press(.button, now: at(0.2), nonce: "b"), [], "one is on its way")
        XCTAssertEqual(d.answered(.button(1), .ok, now: at(0.06)), [])
        XCTAssertTrue(d.buttonRests(at(0.07)), "done, and its model is on its way")
        // the model: a record, a rest, and the button is another one
        XCTAssertEqual(d.take(try model("record"), now: at(0.1)), [.feel(.record), .say(try XCTUnwrap(model("record").say?.text))])
        XCTAssertEqual(d.press(.button, now: at(0.98), nonce: "c"), [], "what it does has just changed under the finger")
        XCTAssertTrue(d.buttonRests(at(0.99)))
        XCTAssertFalse(d.buttonRests(at(1.01)))
        let mark = try XCTUnwrap(d.model?.rest?.mark)
        XCTAssertEqual(asks(d.press(.button, now: at(1.1), nonce: "d")), [.workoutAct(id: "rest.skip", value: mark)])
        XCTAssertEqual(d.due(.late(1), now: at(2)), [], "that press came through")
    }

    /// A model about something else is no sign that a press came through: nobody hears of it, it is said, and pressed again it is
    /// the same press, which the page may have filed.
    func testAModelAboutSomethingElseIsNoAnswer() throws {
        var d = try desk("first")
        _ = d.press(.button, now: at(0), nonce: "a")
        _ = d.take(try model("first", ["then": "Next: Dips"]), now: at(0.1))
        XCTAssertEqual(d.due(.late(1), now: at(2)), [.failed])
        XCTAssertEqual(asks(d.press(.button, now: at(3), nonce: "b")), [set("log", "Bench Press", 0, "a")])
    }

    /// The model can be there before the answer is.
    func testTheModelBeforeTheAnswer() throws {
        var d = try desk("first")
        _ = d.press(.button, now: at(0), nonce: "a")
        _ = d.take(try model("record"), now: at(0.05))
        XCTAssertTrue(d.buttonRests(at(1.5)), "its answer is still out")
        XCTAssertEqual(d.due(.late(1), now: at(2)), [], "it plainly came through: nothing to say")
        XCTAssertFalse(d.buttonRests(at(2)))
        XCTAssertEqual(d.answered(.button(1), .ok, now: at(2.5)), [])
        // nor when it says otherwise
        for late in [WorkoutDesk.Answer.failed, .refused, .invalid(field: "count", words: "x")] {
            var e = try desk("first")
            _ = e.press(.button, now: at(0), nonce: "a")
            _ = e.take(try model("record"), now: at(0.05))
            XCTAssertEqual(e.answered(.button(1), late, now: at(1)), [], "\(late)")
            XCTAssertNil(e.refusal(.count))
        }
    }

    /// The next set is another press, whatever became of the one before: the page takes the same press twice for one, and a set
    /// would be lost.
    func testTheNextSetIsAnotherPress() throws {
        // its model came and its answer never did
        var d = try desk("skipped")
        XCTAssertEqual(asks(d.press(.button, now: at(0), nonce: "a")).count, 1)
        _ = d.take(try model("more"), now: at(0.1))
        XCTAssertEqual(d.due(.late(1), now: at(2)), [])
        let next = try XCTUnwrap(d.model?.at)
        XCTAssertEqual(asks(d.press(.button, now: at(3), nonce: "b")), [set("log", next.lift, next.set, "b")])
        // its answer came and no model: undone in the same breath, everything reads as before
        var e = try desk("first")
        _ = e.press(.button, now: at(0), nonce: "a")
        _ = e.answered(.button(1), .ok, now: at(0.1))
        XCTAssertEqual(asks(e.press(.button, now: at(3), nonce: "b")), [set("log", "Bench Press", 0, "b")])
    }

    /// The change a press made is the first model after it. The next one is another matter and rests nothing.
    func testTheChangeIsCountedOnce() throws {
        var d = try desk("record")
        _ = d.press(.tap(.act("skip:Cable Fly", value: nil)), now: at(0), nonce: "")
        _ = d.take(try model("record", ["then": "Next: Dips"]), now: at(0.3))
        XCTAssertTrue(d.rests(at(1.19)))
        _ = d.take(try model("record"), now: at(1.25))
        XCTAssertFalse(d.rests(at(1.26)))
    }

    /// A button that changes by itself rests too: Skip rest pressed as the clock runs out would log a set.
    func testAButtonThatChangedByItself() throws {
        var d = try desk("record")
        _ = d.take(try model("record", ["then": "Next: Dips"]), now: at(0))
        XCTAssertFalse(d.buttonRests(at(0)), "the same button")
        _ = d.take(try model("first"), now: at(1))
        XCTAssertTrue(d.buttonRests(at(1.89)))
        XCTAssertFalse(d.buttonRests(at(1.91)))
        // the next set's button is another one though it logs too, and another rest's though it skips one too
        for (name, logs) in [("skipped", true), ("more", true), ("record", false), ("answered", false)] {
            _ = d.take(try model(name), now: at(10))
            d.moved(to: .full, now: at(10))
            XCTAssertFalse(d.buttonRests(at(20)))
            XCTAssertEqual(d.model?.logs, logs, name)
        }
        _ = d.take(try model("skipped"), now: at(30))
        _ = d.take(try model("more"), now: at(40))
        XCTAssertTrue(d.buttonRests(at(40.8)))
        _ = d.take(try model("record"), now: at(50))
        _ = d.take(try model("answered"), now: at(60))
        XCTAssertTrue(d.buttonRests(at(60.8)))
    }

    /// An act the page answers without a new model (its question was answered with no) leaves the button free after 0.9 s.
    func testAnActThatCameToNothing() throws {
        var d = try desk("done")
        XCTAssertEqual(d.press(.button, now: at(0), nonce: "a"), [.ask(.workoutAct(id: "finish", value: nil), .button(1)), .later(2, .late(1))], "nothing to feel: no set was logged")
        _ = d.answered(.button(1), .ok, now: at(0.05))
        XCTAssertTrue(d.buttonRests(at(0.89)))
        XCTAssertFalse(d.buttonRests(at(0.91)))
        XCTAssertEqual(d.due(.late(1), now: at(2)), [])
    }

    func testNumbersGoAlongWhenTheyWereTouched() throws {
        var d = try desk("first")
        XCTAssertEqual(d.step(.load, 1, now: at(0)), [.later(0.4, .numbers(1))])
        XCTAssertEqual(d.step(.load, 1, now: at(0.2)), [.later(0.4, .numbers(2))])
        XCTAssertEqual(d.step(.count, -1, now: at(0.3)), [.later(0.4, .numbers(3))])
        XCTAssertEqual(d.text(.load), "205")
        XCTAssertEqual(d.due(.numbers(1), now: at(0.4)), [])
        XCTAssertEqual(d.due(.numbers(3), now: at(0.7)), [.ask(set("numbers", "Bench Press", 0, load: "205", count: "3"), .numbers)])
        XCTAssertEqual(d.due(.numbers(3), now: at(0.8)), [], "said once")
        XCTAssertEqual(asks(d.press(.button, now: at(1), nonce: "a")), [set("log", "Bench Press", 0, load: "205", count: "3", "a")])
    }

    /// Numbers that were about to be told go with the set itself.
    func testNumbersAreNotToldAfterTheSet() throws {
        var d = try desk("first")
        _ = d.step(.count, 1, now: at(0))
        XCTAssertEqual(asks(d.press(.button, now: at(0.1), nonce: "a")), [set("log", "Bench Press", 0, count: "5", "a")])
        XCTAssertEqual(d.due(.numbers(1), now: at(0.4)), [])
        // at its end a step says nothing
        var e = try desk("first")
        for _ in 0..<3 { XCTAssertEqual(e.step(.count, -1, now: at(0)).count, 1) }
        XCTAssertEqual(e.text(.count), "1")
        XCTAssertEqual(e.step(.count, -1, now: at(0)), [])
        // and those of the set before are told to nobody
        var f = try desk("first")
        _ = f.step(.count, 1, now: at(0))
        _ = f.take(try model("next-lift"), now: at(0.1))
        XCTAssertEqual(f.due(.numbers(1), now: at(0.4)), [])
        // a set that was refused took none along: what is right of them is told now
        var g = try desk("first")
        _ = g.step(.load, -1, now: at(0))
        g.begin(.count)
        g.type("", into: .count)
        _ = g.press(.button, now: at(0.1), nonce: "a")
        XCTAssertEqual(g.answered(.button(1), .invalid(field: "count", words: "x"), now: at(0.2)), [.say("x"), .later(0.4, .numbers(2))])
        XCTAssertEqual(asks(g.due(.numbers(2), now: at(0.6))), [set("numbers", "Bench Press", 0, load: "190")])
    }

    /// The page hears of a typed number once its field is left. Told while somebody types, the 2 of 200 would be the page's
    /// own number, and come back in place of the plan's when the field is emptied.
    func testTyping() throws {
        var d = try desk("first")
        d.begin(.load)
        d.type("197,5", into: .load)
        XCTAssertEqual(d.leave(.load), [.later(0.4, .numbers(1))])
        XCTAssertEqual(d.leave(.load), [], "left once")
        XCTAssertEqual(asks(d.due(.numbers(1), now: at(0.4))), [set("numbers", "Bench Press", 0, load: "197.5")])
        var e = try desk("first")
        e.begin(.load)
        e.type("2", into: .load)
        XCTAssertEqual(e.step(.count, 1, now: at(1)), [.later(0.4, .numbers(1))])
        XCTAssertEqual(asks(e.due(.numbers(1), now: at(1.4))), [set("numbers", "Bench Press", 0, count: "5")], "the other number, not half of this one")
        e.type("", into: .load)
        XCTAssertEqual(e.leave(.load), [], "left empty nothing was said")
        XCTAssertEqual(e.text(.load), "195")
        e.begin(.load)
        XCTAssertEqual(e.leave(.load), [], "nor by looking in")
        // logged with the keys still up, the field is judged there and then
        d = try desk("first")
        d.begin(.count)
        d.type("6.", into: .count)
        XCTAssertEqual(asks(d.press(.button, now: at(3.1), nonce: "a")), [set("log", "Bench Press", 0, count: "6", "a")])
        XCTAssertNil(d.kept.fields.typing)
        XCTAssertEqual(d.leave(.count), [], "and the field that loses the keys then has nothing more to tell")
        // typed on after that, it is under the fingers as before
        d = try desk("first")
        d.begin(.count)
        d.type("6", into: .count)
        _ = d.press(.button, now: at(3.1), nonce: "a")
        d.type("61", into: .count)
        _ = d.take(try model("next-lift"), now: at(3.2))
        XCTAssertEqual(d.text(.count), "61")
        // what is on its way may be no set: then a field is left as ever
        d = try desk("record")
        let next = try XCTUnwrap(d.model?.at)
        XCTAssertEqual(d.press(.button, now: at(3.2), nonce: "a").count, 2, "Skip rest")
        d.begin(.load)
        d.type("185", into: .load)
        XCTAssertEqual(d.leave(.load), [.later(0.4, .numbers(1))])
        XCTAssertEqual(asks(d.due(.numbers(1), now: at(3.8))), [set("numbers", next.lift, next.set, load: "185")])
        d.begin(.count)
        d.type("", into: .count)
        _ = d.leave(.count)
        XCTAssertEqual(d.text(.count), next.count.text)
        // a step while the keys are up is a whole number
        d = try desk("first")
        d.begin(.load)
        d.type("200", into: .load)
        XCTAssertEqual(d.step(.load, 1, now: at(5)), [.later(0.4, .numbers(1))])
        XCTAssertEqual(asks(d.due(.numbers(1), now: at(5.4))), [set("numbers", "Bench Press", 0, load: "205")])
    }

    /// The button files what stands there. In an emptied field nothing does: the page is told so and says what is missing,
    /// and the hand feels no set. Left with Done instead, the plan's number stands there again.
    func testAnEmptiedFieldIsNoNumber() throws {
        for (f, words) in [(WorkoutDesk.Field.load, "Type the load, or 0 for none."), (.count, "Say how many reps you did.")] {
            func gone(_ id: String, _ set: Int, seen: Int?, _ nonce: String?) -> Intent { self.set(id, "Bench Press", set, seen: seen, load: f == .load ? "" : nil, count: f == .count ? "" : nil, nonce) }
            var d = try desk("first")
            d.begin(f)
            d.type("", into: f)
            XCTAssertEqual(d.press(.button, now: at(0), nonce: "a"), [.ask(gone("log", 0, seen: nil, "a"), .button(1)), .later(2, .late(1))])
            XCTAssertEqual(d.answered(.button(1), .invalid(field: f.rawValue, words: words), now: at(0.1)), [.say(words), .later(0.4, .numbers(1))])
            XCTAssertEqual([d.text(f), d.refusal(f)], ["", words])
            XCTAssertEqual(d.leave(f), [])
            XCTAssertEqual([d.text(f), d.refusal(f)], [f == .load ? "195" : "4", nil])
            // the keys can go before the page has said it: its words stand under what they are about
            d.begin(f)
            d.type(" ", into: f)
            _ = d.press(.button, now: at(1), nonce: "b")
            XCTAssertEqual(d.leave(f), [])
            _ = d.answered(.button(2), .invalid(field: f.rawValue, words: words), now: at(1.1))
            XCTAssertEqual([d.text(f), d.refusal(f)], [" ", words])
            // nor does a row take its place while it is on its way
            _ = d.press(.button, now: at(3), nonce: "c")
            XCTAssertEqual(asks(d.press(.pick(press), now: at(3.01), nonce: "")), [.workoutAct(id: "go:" + press, value: nil)])
            XCTAssertEqual(d.text(f), " ")
            _ = d.answered(.button(3), .invalid(field: f.rawValue, words: words), now: at(3.1))
            d.begin(f)
            _ = d.leave(f)
            XCTAssertEqual([d.text(f), d.refusal(f)], [f == .load ? "195" : "4", nil])
            // on a correction's sheet the same: it does not close as if it had saved
            var e = try desk("next-lift")
            _ = e.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
            e.begin(f, .fix)
            e.type("", into: f, .fix)
            XCTAssertEqual(asks(e.press(.save, now: at(1), nonce: "")), [gone("fix", 1, seen: 4, nil)])
            _ = e.leave(f, .fix)
            _ = e.answered(.fix, .invalid(field: f.rawValue, words: words), now: at(1.1))
            XCTAssertEqual([e.text(f, .fix), e.refusal(f, .fix)], ["", words])
            e.begin(f, .fix)
            _ = e.leave(f, .fix)
            XCTAssertEqual([e.text(f, .fix), e.refusal(f, .fix)], [f == .load ? "195" : "4", nil])
            XCTAssertEqual(e.press(.save, now: at(2), nonce: ""), [])
            XCTAssertNil(e.fix)
        }
    }

    /// A page that starts again under the fingers has its numbers for the same set: what is being typed goes with the set all
    /// the same. Typed for another set, or in another unit, it does not.
    func testWhatIsTypedGoesWithItsSet() throws {
        func first(_ more: [String: JSONValue], boot: String = "b") throws -> WorkoutModel {
            let at = try XCTUnwrap(try JSONText.parse(utf8: FixtureFiles.data("workout/first.json"))["at"]?.object)
            return try model("first", ["boot": .string(boot), "rev": 900, "at": .object(at.merging(more) { $1 })])
        }
        let load = try XCTUnwrap(try JSONText.parse(utf8: FixtureFiles.data("workout/first.json"))["at"]?["load"]?.object)
        for (then, sent) in [(try first([:]), "185"), (try first(["n": 40]), "185"), (try first(["n": 40], boot: try model("first").boot), "185"), (try first(["set": 1, "n": 40]), nil),
                             (try first(["n": 40, "load": .object(load.merging(["unit": "kg"]) { $1 })]), nil)] as [(WorkoutModel, String?)] {
            var d = try desk("first")
            d.begin(.load)
            d.type("185", into: .load)
            _ = d.take(then, now: at(0))
            XCTAssertEqual(d.text(.load), "185", "never written into under the fingers")
            XCTAssertEqual(asks(d.press(.button, now: at(2), nonce: "a")), [set("log", "Bench Press", then.at?.set ?? 0, load: sent, "a")])
        }
    }

    /// Numbers that still wait for their moment go before whatever leads to another set: after it nobody would know whose they
    /// were.
    func testNumbersGoBeforeWhatMovesTheSet() throws {
        for (p, i) in [(WorkoutDesk.Press.pick(press), Intent.workoutAct(id: "go:" + press, value: nil)), (.tap(.act("skip:Bench Press", value: nil)), .workoutAct(id: "skip:Bench Press", value: nil)),
                       (.tap(.open("edit:Bench Press", args: nil)), .workoutOpen(id: "edit:Bench Press", args: nil))] {
            var d = try desk("first")
            _ = d.step(.load, 1, now: at(0))
            XCTAssertEqual(asks(d.press(p, now: at(0.2), nonce: "")), [set("numbers", "Bench Press", 0, load: "200"), i])
            XCTAssertEqual(d.due(.numbers(1), now: at(0.4)), [], "told")
            // and what is still being typed
            var t = try desk("first")
            t.begin(.load)
            t.type("185", into: .load)
            XCTAssertEqual(asks(t.press(p, now: at(0.2), nonce: "")), [set("numbers", "Bench Press", 0, load: "185"), i])
        }
        // nothing waits: nothing goes before it
        var e = try desk("first")
        _ = e.step(.load, 1, now: at(0))
        _ = e.due(.numbers(1), now: at(0.4))
        XCTAssertEqual(asks(e.press(.pick(press), now: at(0.5), nonce: "")).count, 1)
        // the big button's own act too
        var f = try desk("first")
        _ = f.step(.load, 1, now: at(0))
        _ = f.take(try model("first", ["rev": 900, "button": ["title": "Finish workout", "tap": ["act": "finish"]]]), now: at(-10))
        XCTAssertEqual(f.press(.button, now: at(0.2), nonce: "a").count, 3)
    }

    // MARK: Answers

    func testARefusedNumberStandsWithItsWords() throws {
        var d = try desk("odd-limit")
        let lift = try XCTUnwrap(d.model?.at?.lift), n = try XCTUnwrap(d.model?.at?.set)
        XCTAssertEqual(asks(d.press(.button, now: at(0), nonce: "a")), [set("log", lift, n, "a")])
        XCTAssertEqual(d.answered(.button(1), .invalid(field: "count", words: "Say how many reps you did."), now: at(0.05)), [.say("Say how many reps you did."), .later(0.4, .numbers(1))])
        XCTAssertEqual(d.refusal(.count), "Say how many reps you did.")
        XCTAssertNil(d.refusal(.load))
        XCTAssertFalse(d.buttonRests(at(0.06)), "nothing has changed: at once again")
        _ = d.step(.count, 1, now: at(0.3))
        XCTAssertNil(d.refusal(.count))
        XCTAssertEqual(asks(d.press(.button, now: at(0.5), nonce: "b")), [set("log", lift, n, count: "1", "b")], "nothing went in: a new press")
        XCTAssertEqual(d.answered(.button(2), .invalid(field: "mood", words: "No."), now: at(0.6)).first, .say("No."), "a field the glass does not know")
    }

    /// No answer in two seconds: the button is free again and says so, and the next press is the same one, not a second set.
    func testAnAnswerThatNeverCame() throws {
        var d = try desk("first")
        _ = d.press(.button, now: at(0), nonce: "a")
        XCTAssertTrue(d.buttonRests(at(1.99)))
        XCTAssertEqual(d.due(.late(1), now: at(2)), [.failed])
        XCTAssertFalse(d.buttonRests(at(2)))
        XCTAssertEqual(asks(d.press(.button, now: at(3), nonce: "b")), [set("log", "Bench Press", 0, "a")])
        XCTAssertEqual(d.answered(.button(2), .failed, now: at(3.1)), [.failed])
        XCTAssertEqual(asks(d.press(.button, now: at(4), nonce: "c")), [set("log", "Bench Press", 0, "a")])
        XCTAssertEqual(d.answered(.button(3), .ok, now: at(4.1)), [])
        // the same set again after a set was taken out is another press
        _ = d.take(try model("answered"), now: at(4.2))
        _ = d.take(try model("first"), now: at(6))
        XCTAssertEqual(asks(d.press(.button, now: at(8), nonce: "d")), [set("log", "Bench Press", 0, "d")])
    }

    /// A late answer to one press frees no other.
    func testAnAnswerToAnotherPress() throws {
        var d = try desk("first")
        _ = d.press(.button, now: at(0), nonce: "a")
        _ = d.due(.late(1), now: at(2))
        _ = d.take(try model("record"), now: at(2.1))
        XCTAssertEqual(d.press(.button, now: at(4), nonce: "b").count, 2)
        XCTAssertEqual(d.answered(.button(1), .failed, now: at(5)), [], "it is long over")
        XCTAssertTrue(d.buttonRests(at(5.5)))
        XCTAssertEqual(d.due(.late(2), now: at(6)), [.failed])
    }

    /// What another cause asked for stands: an answer ends its own press' rest and no other.
    func testAnAnswerEndsNoOtherRest() throws {
        for how in ["late", "failed", "refused", "invalid"] {
            var d = try desk("first")
            _ = d.press(.button, now: at(0), nonce: "a")
            _ = d.press(.list, now: at(0.5), nonce: "")
            XCTAssertEqual(d.sheet, .list)
            _ = d.press(.close, now: at(1.6), nonce: "")
            XCTAssertNil(d.sheet)
            switch how {
            case "late": XCTAssertEqual(d.due(.late(1), now: at(2)), [.failed])
            case "failed": _ = d.answered(.button(1), .failed, now: at(2))
            case "refused": _ = d.answered(.button(1), .refused, now: at(2))
            default: _ = d.answered(.button(1), .invalid(field: "load", words: "x"), now: at(2))
            }
            XCTAssertTrue(d.buttonRests(at(2.49)), "\(how): the sheet went 0.89 s ago")
            XCTAssertFalse(d.buttonRests(at(2.51)), how)
        }
    }

    /// Each press has two seconds of its own, and an answer of its own.
    func testAPressIsNotThePressBeforeIt() throws {
        var d = try desk("first")
        _ = d.press(.button, now: at(0), nonce: "a")
        XCTAssertEqual(d.answered(.button(1), .failed, now: at(0.5)), [.failed])
        XCTAssertEqual(d.press(.button, now: at(1), nonce: "b"), [.feel(.set), .ask(set("log", "Bench Press", 0, "a"), .button(2)), .later(2, .late(2))], "the same press again")
        XCTAssertEqual(d.due(.late(1), now: at(2)), [], "the first one's two seconds")
        XCTAssertEqual(d.answered(.button(1), .failed, now: at(2.1)), [])
        XCTAssertTrue(d.buttonRests(at(2.5)))
        XCTAssertEqual(d.due(.late(2), now: at(3)), [.failed])
        // and the numbers go on where a workout ends and another begins
        _ = d.take(try model("first", ["id": 9]), now: at(3.1))
        XCTAssertEqual(d.press(.button, now: at(5), nonce: "c").last, .later(2, .late(3)))
    }

    /// Pressed again with other numbers it is another press: taken for the first one, which the page may have filed after
    /// all, the new numbers would be lost without a word.
    func testAPressWithOtherNumbersIsAnother() throws {
        for f in WorkoutDesk.Field.allCases {
            var d = try desk("first")
            func log(_ nonce: String, touched: Bool) -> Intent { set("log", "Bench Press", 0, load: touched && f == .load ? "200" : nil, count: touched && f == .count ? "5" : nil, nonce) }
            _ = d.press(.button, now: at(0), nonce: "a")
            _ = d.due(.late(1), now: at(2))
            XCTAssertEqual(asks(d.press(.button, now: at(3), nonce: "b")), [log("a", touched: false)])
            _ = d.due(.late(2), now: at(5))
            _ = d.step(f, 1, now: at(5.5))
            XCTAssertEqual(asks(d.press(.button, now: at(6), nonce: "c")), [log("c", touched: true)])
            _ = d.due(.late(3), now: at(8))
            XCTAssertEqual(d.answered(.button(2), .ok, now: at(8.5)), [], "the press before it went in after all")
            XCTAssertEqual(asks(d.press(.button, now: at(9), nonce: "d")), [log("c", touched: true)], "of this one nobody knows yet")
        }
    }

    /// The iPhone's clock set back, by hand or by the network, ends every rest: none is longer than 0.9 s.
    func testAClockSetBack() throws {
        for back in [3600.0, 60, 5] {
            var d = try desk("first")
            XCTAssertEqual(d.press(.list, now: at(0), nonce: ""), [])
            XCTAssertEqual(d.press(.close, now: at(1), nonce: ""), [])
            XCTAssertTrue(d.rests(at(1.3)) && d.buttonRests(at(1.8)))
            let then = 1.1 - back
            XCTAssertFalse(d.rests(at(then)), "\(back) s back")
            XCTAssertFalse(d.buttonRests(at(then)))
            XCTAssertEqual(d.press(.button, now: at(then), nonce: "a").count, 3)
            // a rest asked for after it is as long as any
            _ = d.answered(.button(1), .ok, now: at(then + 0.05))
            _ = d.press(.tap(.act("skip:Bench Press", value: nil)), now: at(then + 1), nonce: "")
            XCTAssertTrue(d.rests(at(then + 1.89)))
            XCTAssertFalse(d.rests(at(then + 1.91)))
        }
    }

    /// Stale, busy, off: the page sends a model by itself or has said why. Nothing for the glass to say, and the button is
    /// free.
    func testARefusalWithoutWords() throws {
        var d = try desk("first")
        _ = d.press(.button, now: at(0), nonce: "a")
        XCTAssertEqual(d.answered(.button(1), .refused, now: at(0.1)), [])
        XCTAssertFalse(d.buttonRests(at(0.11)))
        XCTAssertEqual(d.answered(.numbers, .failed, now: at(0.2)), [], "numbers that did not come through go with the set")
        XCTAssertEqual(d.answered(.numbers, .invalid(field: "load", words: "Type the load, or 0 for none."), now: at(0.3)), [], "nor is somebody told off who is still at it")
        XCTAssertNil(d.refusal(.load))
    }

    /// While the page starts again its last model stands there, and nothing on it can be pressed.
    func testAPageThatStartsAgain() throws {
        var d = try desk("first")
        _ = d.step(.load, 1, now: at(0))
        _ = d.press(.open(lift: "Bench Press", set: 0), now: at(0), nonce: "")
        d.away()
        XCTAssertTrue(d.rests(at(50)))
        XCTAssertTrue(d.buttonRests(at(50)))
        XCTAssertEqual(d.press(.button, now: at(50), nonce: "a"), [])
        XCTAssertEqual(d.press(.tap(.act("rest.more", value: "1")), now: at(50), nonce: "a"), [])
        XCTAssertEqual(d.step(.load, 1, now: at(50)), [])
        XCTAssertEqual(d.due(.numbers(1), now: at(50)), [])
        XCTAssertEqual(d.text(.load), "200", "what stands on the glass stays")
        _ = d.take(try model("first", ["boot": "another"]), now: at(55))
        XCTAssertFalse(d.rests(at(56)))
        XCTAssertEqual(d.press(.button, now: at(56), nonce: "b").count, 3)
        // a press that was out when the page went is not waited for
        d.away()
        XCTAssertEqual(d.due(.late(1), now: at(58)), [], "the page that comes says what became of it")
        XCTAssertEqual(d.answered(.button(1), .failed, now: at(58)), [])
    }

    /// What somebody put there for the set that is next, just before the page went or while it was away, stands when it is
    /// back, and it is told; the set goes with it, and another set does not.
    func testNumbersThePageNeverHeardOf() throws {
        var d = try desk("first")
        let before = d.step(.load, 1, now: at(0))
        d.away()
        d.begin(.count)
        d.type("12", into: .count)
        for o in before + d.leave(.count) { if case .later(_, let token) = o { XCTAssertEqual(d.due(token, now: at(1)), [], "there is no page to tell") } }
        var again = d
        let orders = d.take(try model("first", ["boot": "another"]), now: at(5))
        XCTAssertEqual([d.text(.load), d.text(.count)], ["200", "12"])
        let tokens = orders.compactMap { if case .later(0.4, let t) = $0 { return t } else { return nil } }
        XCTAssertEqual(tokens.flatMap { asks(d.due($0, now: at(5.4))) }, [set("numbers", "Bench Press", 0, load: "200", count: "12")])
        XCTAssertEqual(asks(d.press(.button, now: at(6), nonce: "n")), [set("log", "Bench Press", 0, load: "200", count: "12", "n")])
        // the set had gone in before the page went: these were its numbers
        XCTAssertEqual(again.take(try model("record", ["boot": "another"]), now: at(5)).filter { if case .later = $0 { return true } else { return false } }, [])
        XCTAssertEqual([again.text(.load), again.text(.count)], ["195", "4"])
        // nothing was put there: nothing is told
        var untouched = try desk("first")
        untouched.away()
        for o in untouched.take(try model("first", ["boot": "another"]), now: at(5)) { if case .later(_, let t) = o { XCTAssertEqual(untouched.due(t, now: at(6)), []) } }
    }

    // MARK: Everything else

    func testTheAnswerAboutEffort() throws {
        var d = try desk("record")
        XCTAssertEqual(d.press(.effort("7"), now: at(0), nonce: ""), [.ask(set("effort", "Bench Press", 0, value: "7"), .other)])
        XCTAssertEqual(d.press(.effort("6"), now: at(0.1), nonce: ""), [], "the question about the other half of a pair may stand there now")
        XCTAssertEqual(d.press(.effort("6"), now: at(0.4), nonce: "").count, 1, "still asked: nobody's answer came")
        // answered it stands folded, until somebody opens it again
        let answered = try model("record", ["ask": ["lift": "Bench Press", "set": 0, "text": "How many more could you have done?", "chosen": "6", "said": "You had 4 or more left"]])
        _ = d.take(answered, now: at(0.5))
        XCTAssertEqual(d.press(.effort("9"), now: at(2), nonce: ""), [])
        XCTAssertEqual(d.press(.unfold, now: at(2), nonce: ""), [])
        XCTAssertTrue(d.kept.asks(answered))
        XCTAssertEqual(d.press(.effort("9"), now: at(2.5), nonce: "").count, 1)
        XCTAssertFalse(d.kept.asks(answered))
        _ = d.press(.unfold, now: at(4), nonce: "")
        XCTAssertTrue(d.rests(at(4.34)), "its answers come up under the finger")
        XCTAssertFalse(d.rests(at(4.36)))
        var none = try desk("first")
        XCTAssertEqual(none.press(.effort("7"), now: at(0), nonce: ""), [])
    }

    func testTheRestsStepsCountEach() throws {
        var d = try desk("record")
        let rest = try XCTUnwrap(d.model?.rest)
        for (tap, id) in [(rest.more.tap, "rest.more"), (rest.less.tap, "rest.less")] {
            for i in 0..<4 { XCTAssertEqual(d.press(.tap(tap), now: at(Double(i) * 0.1), nonce: ""), [.ask(.workoutAct(id: id, value: rest.mark), .other)]) }
        }
    }

    /// Rows and small buttons: what the first of two quick taps brought under the finger takes nothing for 0.35 s, and 0.9 s
    /// after one that takes something away or answers a question.
    func testTwoQuickTaps() throws {
        for (first, rest) in [("go:Cable Fly", 0.35), ("take:Cable Fly", 0.35), ("more:Bench Press", 0.35), ("try:Bench Press", 0.35), ("skip:Bench Press", 0.9), ("discard", 0.9), ("finish", 0.9), ("alerts", 0.9), ("nudge", 0.9),
                              ("carry:Bench Press", 0.9), ("all:Bench Press", 0.9)] {
            var d = try desk("record")
            XCTAssertEqual(asks(d.press(.tap(.act(first, value: nil)), now: at(0), nonce: "")), [.workoutAct(id: first, value: nil)])
            XCTAssertEqual(d.press(.tap(.act("go:" + press, value: nil)), now: at(rest - 0.02), nonce: ""), [], first)
            XCTAssertEqual(d.step(.load, 1, now: at(rest - 0.02)), [], "\(first): a stepper may stand there now")
            XCTAssertEqual(d.press(.button, now: at(rest - 0.02), nonce: ""), [], first)
            XCTAssertEqual(asks(d.press(.tap(.act("go:" + press, value: nil)), now: at(rest + 0.02), nonce: "")).count, 1, first)
        }
        // counted from the change it made, whenever that comes
        var d = try desk("record")
        _ = d.press(.tap(.act("skip:Bench Press", value: nil)), now: at(0), nonce: "")
        _ = d.take(try model("skipped"), now: at(1.5))
        XCTAssertTrue(d.rests(at(2.39)))
        XCTAssertFalse(d.rests(at(2.41)))
        _ = d.take(try model("skipped"), now: at(5))
        XCTAssertFalse(d.rests(at(5)), "a change of nobody's making")
        // a question that was answered with no: what comes long after it is none of its doing
        _ = d.press(.tap(.act("discard", value: nil)), now: at(10), nonce: "")
        _ = d.take(try model("skipped"), now: at(13))
        XCTAssertFalse(d.rests(at(13)))
    }

    /// What leads to another screen is a press like any: the second of two quick taps leads nowhere.
    func testWhatLeadsElsewhereRests() throws {
        for tap in [.open("edit:x", args: nil), .share(what: .workout, key: "17"), .page("lift:Bench Press"), .chat, .tab("progress")] as [ProgressTap] {
            var d = try desk("record")
            XCTAssertEqual(d.press(.tap(tap), now: at(0), nonce: "").count, 1)
            XCTAssertEqual(d.press(.tap(tap), now: at(0.34), nonce: ""), [], "\(tap)")
            XCTAssertEqual(d.press(.tap(tap), now: at(0.36), nonce: "").count, 1, "\(tap)")
        }
    }

    /// The rest ends by itself and the numbers stand where the clock stood.
    func testAnotherFaceRests() throws {
        var d = try desk("record")
        _ = d.take(try model("answered"), now: at(0))
        XCTAssertFalse(d.rests(at(0)), "one clock for another")
        _ = d.take(try model("first"), now: at(1))
        XCTAssertTrue(d.rests(at(1.34)))
        XCTAssertFalse(d.rests(at(1.36)))
        // it ends no longer one
        _ = d.press(.list, now: at(2), nonce: "")
        _ = d.take(try model("record"), now: at(2.1))
        XCTAssertTrue(d.rests(at(2.89)))
        XCTAssertFalse(d.rests(at(2.91)))
        // the summary comes up where the last button stood
        d = try desk("done")
        _ = d.take(try model("end"), now: at(0))
        XCTAssertTrue(d.rests(at(0.34)))
        XCTAssertFalse(d.rests(at(0.36)))
    }

    /// Another workout is another desk: no sheet stands over it, and its screen comes up under a finger.
    func testAnotherWorkout() throws {
        var d = try desk("next-lift")
        _ = d.press(.list, now: at(0), nonce: "")
        XCTAssertEqual(d.sheet, .list)
        _ = d.take(try model("next-lift", ["id": 9]), now: at(5))
        XCTAssertNil(d.sheet)
        XCTAssertTrue(d.rests(at(5.34)))
        XCTAssertFalse(d.rests(at(5.36)))
    }

    func testWhereATapLeads() throws {
        var d = try desk("record")
        XCTAssertEqual(asks(d.press(.tap(.open("cues:Bench Press", args: nil)), now: at(0), nonce: "")), [.workoutOpen(id: "cues:Bench Press", args: nil)])
        XCTAssertEqual(asks(d.press(.tap(.open("edit:x", args: ["a": "b"])), now: at(1), nonce: "")), [.workoutOpen(id: "edit:x", args: ["a": "b"])])
        XCTAssertEqual(asks(d.press(.tap(.share(what: .workout, key: "17")), now: at(2), nonce: "")), [.workoutShare(what: "workout", key: "17")])
        XCTAssertEqual(d.press(.tap(.chat), now: at(3), nonce: ""), [.go(.chat)])
        XCTAssertEqual(d.press(.tap(.page("lift:Bench Press")), now: at(4), nonce: ""), [.go(.page("lift:Bench Press"))])
        XCTAssertEqual(d.answered(.other, .failed, now: at(5)), [.failed])
        XCTAssertEqual(d.answered(.other, .refused, now: at(5)), [])
        XCTAssertEqual(d.press(.look("Cable Fly"), now: at(6), nonce: ""), [])
        XCTAssertEqual(d.lift?.key, "Cable Fly")
        XCTAssertEqual(d.press(.look(nil), now: at(6.2), nonce: ""), [], "too soon")
        XCTAssertEqual(d.lift?.key, "Cable Fly")
    }

    // MARK: Another exercise on the glass

    /// The big button leads back from an exercise that was only looked at, and asks nobody. Where it stood is the next set's
    /// button then, and that one waits as after any change: the second of two slow taps would log a set.
    func testTheButtonLeadsBack() throws {
        var d = try desk("skipped")
        XCTAssertFalse(d.leadsBack)
        XCTAssertEqual(d.press(.look("Cable Fly"), now: at(0), nonce: ""), [])
        XCTAssertTrue(d.leadsBack)
        XCTAssertTrue(d.buttonRests(at(0.89)), "it is another button")
        XCTAssertFalse(d.buttonRests(at(0.91)))
        XCTAssertEqual(d.press(.button, now: at(1), nonce: "a"), [], "nobody is asked")
        XCTAssertFalse(d.leadsBack)
        XCTAssertEqual(d.lift?.key, press)
        XCTAssertEqual(d.press(.button, now: at(1.8), nonce: "b"), [], "the set's button came up under the finger")
        XCTAssertEqual(asks(d.press(.button, now: at(1.95), nonce: "c")), [set("log", press, 1, "c")])
        // with nothing left it leads back to the page of all that is done, and only then finishes
        var e = try desk("done")
        _ = e.press(.look("Bench Press"), now: at(0), nonce: "")
        XCTAssertEqual(e.press(.button, now: at(1), nonce: "a"), [])
        XCTAssertNil(e.lift)
        XCTAssertEqual(asks(e.press(.button, now: at(2), nonce: "b")), [.workoutAct(id: "finish", value: nil)])
    }

    /// The exercise that is looked at in a rest becomes the next one, and the rest goes on: "Back to your rest" is "Skip rest"
    /// under the same finger.
    func testTheButtonThatLedBackToARest() throws {
        var d = try desk("record")
        _ = d.press(.look("Cable Fly"), now: at(0), nonce: "")
        _ = d.press(.tap(.act("take:Cable Fly", value: nil)), now: at(5), nonce: "")
        var next = try XCTUnwrap(JSONText.parse(utf8: FixtureFiles.data("workout/record.json"))["at"]?.object)
        next["lift"] = "Cable Fly"
        _ = d.take(try model("record", ["at": .object(next)]), now: at(5.2))
        XCTAssertFalse(d.leadsBack)
        XCTAssertFalse(d.rests(at(5.7)))
        XCTAssertEqual(d.press(.button, now: at(6), nonce: "a"), [], "the rest would be over")
        XCTAssertEqual(asks(d.press(.button, now: at(6.15), nonce: "b")).count, 1)
    }

    /// A row of the list, or a sweep to the side: an exercise with sets to do becomes the next one, by the page; one that is
    /// done or left out is looked at; the next one itself is where it leads back to.
    func testAnExerciseIsPicked() throws {
        var d = try desk("skipped")
        XCTAssertEqual(d.press(.pick("Cable Fly"), now: at(0), nonce: ""), [.ask(.workoutAct(id: "go:Cable Fly", value: nil), .other)])
        XCTAssertFalse(d.leadsBack)
        XCTAssertEqual(d.press(.pick("Bench Press"), now: at(0.3), nonce: ""), [], "the glass rests from it")
        XCTAssertFalse(d.leadsBack)
        for (n, key) in ["Bench Press", "Incline Dumbbell Press"].enumerated() {
            XCTAssertEqual(d.press(.pick(key), now: at(10 + Double(n)), nonce: ""), [])
            XCTAssertEqual(d.lift?.key, key, "done, or left out: there is nothing the page has to do")
        }
        XCTAssertEqual(d.press(.pick(press), now: at(20), nonce: ""), [])
        XCTAssertFalse(d.leadsBack)
        XCTAssertEqual(d.press(.pick(press), now: at(21), nonce: ""), [])
        XCTAssertFalse(d.rests(at(21)), "it is there: no press at all")
        XCTAssertEqual(d.press(.pick("Squat"), now: at(22), nonce: ""), [])
        XCTAssertEqual(d.lift?.key, press)
        // picked while another one is looked at: it stands there until the page has made the other the next one
        _ = d.press(.look("Bench Press"), now: at(30), nonce: "")
        XCTAssertEqual(asks(d.press(.pick("Cable Fly"), now: at(31), nonce: "")), [.workoutAct(id: "go:Cable Fly", value: nil)])
        XCTAssertEqual(d.lift?.key, "Bench Press")
        // one the watch or the page has finished meanwhile
        var e = try desk("done")
        XCTAssertEqual(e.press(.pick("Cable Fly"), now: at(0), nonce: ""), [])
        XCTAssertEqual(e.lift?.key, "Cable Fly")
        // put down or filed there is nothing to pick
        for name in ["waiting", "end"] {
            var w = try desk(name)
            XCTAssertEqual(w.press(.pick("Cable Fly"), now: at(0), nonce: ""), [], name)
            XCTAssertFalse(w.leadsBack, name)
        }
    }

    /// Small, or on its way: what was only looked at is forgotten, and the small bar's button is the next set's.
    func testTheOtherSizeForgetsWhatWasLookedAt() throws {
        var d = try desk("skipped")
        _ = d.press(.look("Cable Fly"), now: at(0), nonce: "")
        d.moved(to: .small, now: at(1))
        XCTAssertFalse(d.leadsBack)
        XCTAssertEqual(d.lift?.key, press)
    }

    /// To the limit the plan has no number, and the small bar no place to say one: its button leads to where there is one. So
    /// does whatever the page refuses.
    func testTheSmallBarHasNoPlaceForANumber() throws {
        var d = try desk("odd-limit")
        XCTAssertEqual(d.text(.count), "")
        d.moved(to: .small, now: at(-30))
        XCTAssertEqual(d.press(.button, now: at(0), nonce: "a"), [.size(.full)], "nothing to ask, nothing to feel")
        d.moved(to: .full, now: at(0.3))
        XCTAssertEqual(d.press(.button, now: at(1.1), nonce: "b"), [], "the full screen's button came up right under the finger")
        let at0 = try XCTUnwrap(d.model?.at)
        XCTAssertEqual(d.press(.button, now: at(2), nonce: "c"), [.ask(set("log", at0.lift, at0.set, "c"), .button(1)), .later(2, .late(1))], "there the page says what is missing, and no set is felt")
        XCTAssertEqual(d.answered(.button(1), .invalid(field: "count", words: "Say how many reps you did."), now: at(2.1)).first, .say("Say how many reps you did."))
        // refused while it is small
        var e = try desk("first")
        e.moved(to: .small, now: at(-30))
        XCTAssertEqual(asks(e.press(.button, now: at(0), nonce: "a")).count, 1)
        XCTAssertEqual(e.answered(.button(1), .invalid(field: "load", words: "Too heavy."), now: at(0.1)).prefix(2), [.say("Too heavy."), .size(.full)])
        // the next workout comes up where this one stands
        var f = try desk("first")
        f.moved(to: .small, now: at(-30))
        _ = f.take(try model("odd-limit", ["id": 5]), now: at(-20))
        XCTAssertEqual(f.press(.button, now: at(0), nonce: "a"), [.size(.full)])
    }

    // MARK: The sheets

    func testOneSheetAtATime() throws {
        var d = try desk("skipped")
        XCTAssertNil(d.sheet)
        XCTAssertEqual(d.press(.list, now: at(0), nonce: ""), [])
        XCTAssertEqual(d.sheet, .list)
        XCTAssertTrue(d.rests(at(0.89)), "its rows come up under the finger")
        XCTAssertFalse(d.rests(at(0.91)))
        XCTAssertEqual(d.press(.open(lift: "Bench Press", set: 0), now: at(1), nonce: ""), [])
        XCTAssertEqual(d.sheet, .fix)
        XCTAssertNotNil(d.fix)
        XCTAssertEqual(d.press(.numbers, now: at(2), nonce: ""), [])
        XCTAssertEqual(d.sheet, .next)
        XCTAssertNil(d.fix)
        XCTAssertEqual(d.press(.close, now: at(3), nonce: ""), [])
        XCTAssertNil(d.sheet)
        XCTAssertTrue(d.rests(at(3.34)))
        XCTAssertTrue(d.buttonRests(at(3.89)), "the big button is under the finger again")
        XCTAssertFalse(d.buttonRests(at(3.91)))
        // dragged away, or gone with the screen it lay on
        for (p, then) in [(WorkoutDesk.Press.list, 10.0), (.numbers, 20)] {
            _ = d.press(p, now: at(then), nonce: "")
            XCTAssertNotNil(d.sheet)
            d.sheetGone(now: at(then + 0.2))
            XCTAssertNil(d.sheet)
            XCTAssertTrue(d.buttonRests(at(then + 1)))
        }
    }

    /// A row of the list closes it, whatever it leads to.
    /// With nothing left to do the exercises can still be looked through; there is no next set to open.
    func testTheListWithNothingLeft() throws {
        var d = try desk("done")
        XCTAssertNil(d.model?.at)
        _ = d.press(.numbers, now: at(0), nonce: "")
        XCTAssertNil(d.sheet)
        _ = d.press(.list, now: at(1), nonce: "")
        XCTAssertEqual(d.sheet, .list)
    }

    func testARowClosesTheList() throws {
        for (key, asked) in [("Cable Fly", [Intent.workoutAct(id: "go:Cable Fly", value: nil)]), ("Bench Press", []), (press, [])] {
            var d = try desk("skipped")
            _ = d.press(.list, now: at(0), nonce: "")
            XCTAssertEqual(asks(d.press(.pick(key), now: at(1), nonce: "")), asked, key)
            XCTAssertNil(d.sheet, key)
            XCTAssertTrue(d.buttonRests(at(1.89)), key)
        }
    }

    /// The next set's numbers on their sheet are the ones outside it: every step counts at once, and the sheet stays while the
    /// clock runs out. With another set it goes.
    func testTheNextSetsSheet() throws {
        var d = try desk("record")
        _ = d.press(.numbers, now: at(0), nonce: "")
        XCTAssertEqual(d.step(.load, 1, now: at(1)), [.later(0.4, .numbers(1))])
        XCTAssertEqual(d.text(.load), "200")
        _ = d.take(try model("record", ["rest": .null, "button": ["title": "Log set 2", "short": "Log set", "tap": ["act": "log"]]]), now: at(2))
        XCTAssertEqual(d.sheet, .next, "the same set, and no clock any more")
        _ = d.take(try model("answered"), now: at(3))
        XCTAssertNil(d.sheet, "the watch logged it")
        // nothing is left, nothing is open
        for (from, to) in [("record", "done"), ("record", "waiting"), ("record", "end")] {
            for p in [WorkoutDesk.Press.numbers, .list] {
                var e = try desk(from)
                _ = e.press(p, now: at(0), nonce: "")
                XCTAssertNotNil(e.sheet)
                let m = try JSONText.parse(utf8: FixtureFiles.data("workout/\(to).json")), id = try model(from).id
                _ = e.take(try WorkoutModel(json: .object((m.object ?? [:]).merging(["id": .number(Double(id))]) { $1 })), now: at(1))
                XCTAssertEqual(e.sheet, to == "done" && p == .list ? .list : nil, "\(to)")
            }
        }
        var f = try desk("done")
        _ = f.press(.numbers, now: at(0), nonce: "")
        XCTAssertNil(f.sheet, "there is no next set")
        for name in ["waiting", "end"] {
            var w = try desk(name)
            _ = w.press(.list, now: at(0), nonce: "")
            XCTAssertNil(w.sheet, name)
        }
    }

    // MARK: A set put right

    func testASetPutRight() throws {
        var d = try desk("next-lift")
        let bench = try XCTUnwrap(d.model?.lifts.first), done = bench.done
        XCTAssertNil(d.fix)
        XCTAssertEqual(d.press(.open(lift: bench.key, set: 1), now: at(0), nonce: ""), [])
        let fix = try XCTUnwrap(d.fix)
        XCTAssertEqual([fix.lift, "\(fix.set)"], [bench.key, "1"])
        XCTAssertEqual([d.text(.load, .fix), d.text(.count, .fix), d.effort], ["195", "4", "8"])
        XCTAssertEqual(d.press(.save, now: at(0.3), nonce: ""), [], "the sheet has just come up")
        XCTAssertEqual(d.step(.load, -1, .fix, now: at(1)), [], "told to nobody before it is saved")
        XCTAssertEqual(d.text(.load, .fix), "190")
        XCTAssertEqual(d.text(.load), try model("next-lift").at?.load.text, "the next set's stays")
        XCTAssertEqual(d.press(.chosen("10"), now: at(1.1), nonce: ""), [])
        XCTAssertEqual(d.effort, "10")
        XCTAssertEqual(d.press(.save, now: at(2), nonce: ""), [.ask(set("fix", bench.key, 1, seen: done, load: "190", value: "10"), .fix)])
        XCTAssertEqual(d.press(.save, now: at(2.5), nonce: ""), [], "one is on its way")
        XCTAssertEqual(d.press(.remove, now: at(2.5), nonce: ""), [])
        XCTAssertNotNil(d.fix)
        XCTAssertEqual(d.answered(.fix, .ok, now: at(2.6)), [])
        XCTAssertNil(d.fix)
        XCTAssertTrue(d.rests(at(2.9)))
        XCTAssertFalse(d.rests(at(3)))
    }

    /// What was asked goes with the page: Save works again on the one that comes, and what a button came to is no matter of the sheet.
    func testSaveOnThePageThatComes() throws {
        var d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        _ = d.step(.count, 1, .fix, now: at(1))
        let save = set("fix", "Bench Press", 1, seen: 4, count: "5")
        XCTAssertEqual(asks(d.press(.save, now: at(2), nonce: "")), [save])
        XCTAssertTrue(d.asking)
        d.away()
        XCTAssertFalse(d.asking)
        _ = d.take(try model("next-lift", ["boot": "another"]), now: at(5))
        XCTAssertEqual(asks(d.press(.save, now: at(7), nonce: "")), [save])
        d = try desk("first")
        _ = d.take(try model("next-lift", ["rest": .null]), now: at(0))
        _ = d.press(.button, now: at(2), nonce: "a")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(2.1), nonce: "")
        XCTAssertEqual(d.answered(.button(1), .failed, now: at(3)), [.failed])
        XCTAssertEqual(d.fix?.failed, false)
    }

    /// Save, and the button that takes a set out: the next press waits, and what is tried again says no more that it failed.
    func testThePressesOnTheSheetRest() throws {
        for (press, rest) in [(.save, 0.35), (.remove, 0.9)] as [(WorkoutDesk.Press, Double)] {
            var d = try desk("next-lift")
            _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
            _ = d.step(.count, 1, .fix, now: at(1))
            _ = d.press(press, now: at(2), nonce: "")
            XCTAssertTrue(d.rests(at(2 + rest - 0.01)), "\(press)")
            XCTAssertFalse(d.rests(at(2 + rest + 0.01)), "\(press)")
            _ = d.answered(.fix, .failed, now: at(4))
            XCTAssertEqual(d.fix?.failed, true)
            XCTAssertEqual(asks(d.press(press, now: at(5), nonce: "")).count, 1)
            XCTAssertEqual(d.fix?.failed, false, "\(press)")
        }
    }

    /// The keys are in a field from the moment they come up, whatever is typed there: numbers the page puts there meanwhile wait.
    func testTheKeysComeUp() throws {
        var d = try desk("first")
        _ = d.step(.load, 1, now: at(0))
        d.begin(.load)
        var there = try XCTUnwrap(try JSONText.parse(utf8: FixtureFiles.data("workout/first.json"))["at"]?.object)
        there["n"] = 2
        _ = d.take(try model("first", ["at": .object(there)]), now: at(1))
        XCTAssertEqual(d.text(.load), "200")
        // those of the sheet are the sheet's
        d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        d.begin(.count, .fix)
        XCTAssertEqual(d.fix?.fields.typing, .count)
        XCTAssertNil(d.kept.fields.typing)
    }

    /// The effort alone was said wrong.
    func testOnlyTheEffortPutRight() throws {
        var d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        _ = d.press(.chosen("10"), now: at(1), nonce: "")
        XCTAssertEqual(asks(d.press(.save, now: at(2), nonce: "")), [set("fix", "Bench Press", 1, seen: 4, value: "10")])
        // said wrong and right again there is nothing to save, and the sheet goes
        d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        _ = d.press(.chosen("10"), now: at(1), nonce: "")
        _ = d.press(.chosen("8"), now: at(1.5), nonce: "")
        XCTAssertEqual(d.press(.save, now: at(2), nonce: ""), [])
        XCTAssertNil(d.fix)
    }

    /// Save with the keys still up: what stands in the field goes, typed to its end.
    func testSaveWhileANumberIsTyped() throws {
        for (typed, sent) in [("8.", "8"), ("07", "7"), ("82,5", "82.5")] {
            var d = try desk("next-lift")
            _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
            d.begin(.load, .fix)
            d.type(typed, into: .load, .fix)
            guard case .workoutSet(_, _, _, _, let load, _, _, _)? = asks(d.press(.save, now: at(2), nonce: "")).first else { return XCTFail("nothing was asked") }
            XCTAssertEqual(load, sent)
            XCTAssertEqual(d.text(.load, .fix), sent)
        }
    }

    func testASheetLeftAsItWas() throws {
        var d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        XCTAssertEqual(d.press(.save, now: at(1), nonce: ""), [], "nothing was touched: nothing to ask")
        XCTAssertNil(d.fix)
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(2), nonce: "")
        _ = d.step(.load, 1, .fix, now: at(3))
        XCTAssertEqual(d.press(.close, now: at(4), nonce: ""), [])
        XCTAssertNil(d.fix)
        XCTAssertTrue(d.rests(at(4.3)))
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(5), nonce: "")
        XCTAssertEqual(d.text(.load, .fix), "195", "what was typed there is forgotten")
        _ = d.press(.chosen("10"), now: at(6), nonce: "")
        _ = d.press(.chosen("8"), now: at(7), nonce: "")
        XCTAssertEqual(d.press(.save, now: at(8), nonce: ""), [], "and back to what it was")
        XCTAssertNil(d.fix)
        // a hold is asked nothing, so nothing can be said of it
        var held = try desk("odd-held")
        let plank = try XCTUnwrap(held.model?.lifts.first { $0.key == "Plank" })
        XCTAssertNil(plank.sets[0].effort)
        _ = held.press(.open(lift: "Plank", set: 0), now: at(0), nonce: "")
        XCTAssertNotNil(held.fix)
        _ = held.press(.chosen("8"), now: at(1), nonce: "")
        XCTAssertNil(held.effort)
        XCTAssertEqual(held.press(.save, now: at(2), nonce: ""), [])
        // only a set that is done can be put right
        for (lift, n) in [(press, 0), ("Squat", 0), ("Bench Press", 9), ("Bench Press", -1)] {
            var e = try desk("next-lift")
            XCTAssertEqual(e.press(.open(lift: lift, set: n), now: at(0), nonce: ""), [])
            XCTAssertNil(e.fix, lift)
        }
    }

    /// The sheet slides up under the finger that pressed the set, and down from under the one that pressed Save, with the big
    /// button where that was.
    func testTheSheetComesAndGoesUnderTheFinger() throws {
        for way in ["save", "nothing touched", "close", "refused", "gone", "dragged"] {
            var d = try desk("first")
            _ = d.take(try model("more", ["rev": .number(9)]), now: at(-30))
            _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
            XCTAssertNotNil(d.fix, way)
            XCTAssertEqual(d.press(.remove, now: at(0.85), nonce: ""), [], "it has only just come")
            _ = d.press(.close, now: at(0.85), nonce: "")
            XCTAssertNotNil(d.fix, way)
            XCTAssertEqual(d.step(.load, 1, .fix, now: at(0.85)), [])
            XCTAssertEqual(d.text(.load, .fix), "195", way)
            if way == "save" || way == "refused" { _ = d.step(.load, 1, .fix, now: at(1)) }
            switch way {
            case "close": _ = d.press(.close, now: at(2), nonce: "")
            case "gone": _ = d.take(try model("first", ["rev": .number(10), "boot": "b"]), now: at(2))   // the set was taken out elsewhere
            case "dragged": d.sheetGone(now: at(2))
            default: _ = d.press(.save, now: at(2), nonce: "")
            }
            if way == "save" || way == "refused" { _ = d.answered(.fix, way == "save" ? .ok : .refused, now: at(2.05)) }
            XCTAssertNil(d.fix, way)
            XCTAssertEqual(d.press(.button, now: at(2.85), nonce: "a"), [], "\(way): the second tap of two")
            XCTAssertEqual(asks(d.press(.button, now: at(3), nonce: "b")).count, 1, way)
        }
    }

    func testARefusedCorrection() throws {
        var d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        d.begin(.count, .fix)
        d.type("0", into: .count, .fix)
        XCTAssertEqual(asks(d.press(.save, now: at(2), nonce: "")), [set("fix", "Bench Press", 1, seen: 4, count: "0")])
        XCTAssertEqual(d.answered(.fix, .invalid(field: "count", words: "Say how many reps you did."), now: at(2.1)), [.say("Say how many reps you did.")])
        XCTAssertEqual(d.refusal(.count, .fix), "Say how many reps you did.")
        XCTAssertNil(d.refusal(.count))
        _ = d.step(.count, 1, .fix, now: at(3))
        XCTAssertNil(d.refusal(.count, .fix))
        XCTAssertEqual(asks(d.press(.save, now: at(4), nonce: "")).count, 1)
        XCTAssertTrue(d.asking)
        XCTAssertEqual(d.answered(.fix, .failed, now: at(5)), [.failed])
        XCTAssertFalse(d.asking)
        XCTAssertEqual(d.fix?.failed, true, "the sheet stays with what was typed, and says so")
        _ = d.press(.save, now: at(6), nonce: "")
        XCTAssertEqual(d.fix?.failed, false, "until it is tried again")
        XCTAssertEqual(d.answered(.fix, .refused, now: at(7)), [.failed], "the sets have changed under it")
        XCTAssertNil(d.fix)
        // closed before its answer: only a failure is still worth a word
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(10), nonce: "")
        _ = d.step(.count, 1, .fix, now: at(11))
        _ = d.press(.save, now: at(12), nonce: "")
        _ = d.press(.close, now: at(12.5), nonce: "")
        XCTAssertNil(d.fix)
        XCTAssertEqual(d.answered(.fix, .invalid(field: "count", words: "x"), now: at(12.6)), [.failed])
    }

    /// A finger that drags the sheet away is no press: it goes whatever rests, and what it asked is not asked again.
    func testTheSheetDraggedAway() throws {
        var d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        XCTAssertTrue(d.rests(at(0.4)))
        d.sheetGone(now: at(0.4))
        XCTAssertNil(d.fix)
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(2), nonce: "")
        XCTAssertEqual(d.text(.load, .fix), "195")
        d.sheetGone(now: at(3))
        XCTAssertFalse(d.asking)
        // the page is starting again: Cancel still closes it, and nothing else on it counts
        _ = d.press(.open(lift: "Bench Press", set: 1), now: at(5), nonce: "")
        _ = d.step(.load, 1, .fix, now: at(6))
        d.away()
        XCTAssertEqual(d.press(.save, now: at(7), nonce: ""), [])
        XCTAssertEqual(d.press(.remove, now: at(7), nonce: ""), [])
        XCTAssertEqual(d.text(.load, .fix), "200")
        _ = d.press(.close, now: at(7), nonce: "")
        XCTAssertNil(d.fix)
        _ = d.take(try model("next-lift", ["rev": .number(99)]), now: at(8))
        // none is up: nothing to rest from
        d.sheetGone(now: at(10))
        XCTAssertFalse(d.rests(at(10)))
        XCTAssertFalse(d.buttonRests(at(10)))
    }

    /// An answer that comes after its sheet has gone is no word about the next one.
    func testAnAnswerForASheetThatHasGone() throws {
        for late in [WorkoutDesk.Answer.ok, .refused, .failed, .invalid(field: "count", words: "x")] {
            var d = try desk("next-lift")
            _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
            _ = d.step(.count, 1, .fix, now: at(1))
            XCTAssertEqual(asks(d.press(.save, now: at(2), nonce: "")).count, 1)
            _ = d.press(.close, now: at(2.5), nonce: "")
            _ = d.press(.open(lift: "Bench Press", set: 2), now: at(4), nonce: "")
            _ = d.step(.load, 1, .fix, now: at(5))
            XCTAssertEqual(d.answered(.fix, late, now: at(5.1)), late == .ok ? [] : [.failed], "\(late)")
            XCTAssertEqual(d.fix?.set, 2, "\(late): the other set's sheet stands")
            XCTAssertEqual(d.text(.load, .fix), "200")
            XCTAssertNil(d.refusal(.count, .fix))
            XCTAssertEqual(d.fix?.failed, false)
            // and its own save is heard
            XCTAssertEqual(asks(d.press(.save, now: at(6), nonce: "")), [set("fix", "Bench Press", 2, seen: 4, load: "200")])
            _ = d.answered(.fix, .ok, now: at(6.1))
            XCTAssertNil(d.fix, "\(late)")
        }
        // the page that was asked is gone: it owes nothing any more
        var e = try desk("next-lift")
        _ = e.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
        _ = e.press(.remove, now: at(1), nonce: "")
        _ = e.press(.close, now: at(2), nonce: "")
        e.away()
        _ = e.take(try model("next-lift", ["boot": "b", "rev": .number(1)]), now: at(3))
        _ = e.press(.open(lift: "Bench Press", set: 1), now: at(5), nonce: "")
        _ = e.press(.remove, now: at(6), nonce: "")
        _ = e.answered(.fix, .ok, now: at(6.1))
        XCTAssertNil(e.fix)
    }

    func testASetTakenOut() throws {
        var d = try desk("next-lift")
        _ = d.press(.open(lift: "Bench Press", set: 0), now: at(0), nonce: "")
        XCTAssertEqual(d.press(.remove, now: at(1), nonce: ""), [.ask(set("remove", "Bench Press", 0, seen: 4), .fix)])
        XCTAssertEqual(d.answered(.fix, .ok, now: at(1.1)), [])
        XCTAssertNil(d.fix)
        XCTAssertEqual(d.press(.open(lift: "Bench Press", set: 0), now: at(1.9), nonce: ""), [], "the next set stands there now")
        XCTAssertNil(d.fix)
        _ = d.press(.open(lift: "Bench Press", set: 0), now: at(2.1), nonce: "")
        XCTAssertNotNil(d.fix)
    }

    /// Taken out though the answer never came: another set of the same numbers stands in its place now, and pressed again
    /// Remove would take that one too. With fewer sets done nobody can tell which one the sheet is about.
    func testASetTakenOutAfterAll() throws {
        let json = try JSONText.parse(utf8: FixtureFiles.data("workout/next-lift.json"))
        var lifts = try XCTUnwrap(json["lifts"]?.array), bench = try XCTUnwrap(lifts[0].object), sets = try XCTUnwrap(bench["sets"]?.array)
        XCTAssertEqual(Set(sets.map { "\($0["load"]?.string ?? "")x\($0["count"]?.string ?? "")" }), ["195x4"], "all alike")
        sets.removeLast()
        bench["sets"] = .array(sets)
        lifts[0] = .object(bench)
        let fewer = try model("next-lift", ["rev": 900, "lifts": .array(lifts)])
        for p in [WorkoutDesk.Press.remove, .save] {
            var d = try desk("next-lift")
            _ = d.press(.open(lift: "Bench Press", set: 1), now: at(0), nonce: "")
            _ = d.step(.count, 1, .fix, now: at(1))
            XCTAssertEqual(asks(d.press(p, now: at(2), nonce: "")).count, 1)
            XCTAssertEqual(d.answered(.fix, .failed, now: at(3)), [.failed])
            XCTAssertNotNil(d.fix)
            _ = d.take(fewer, now: at(4))
            XCTAssertNil(d.fix)
        }
    }

    /// The sheet stands while its set reads as it did when it was opened; sets that come after it are no matter.
    func testAModelWhileTheSheetIsUp() throws {
        var d = try desk("record")
        _ = d.press(.open(lift: "Bench Press", set: 0), now: at(0), nonce: "")
        _ = d.step(.count, 1, .fix, now: at(1))
        _ = d.take(try model("next-lift"), now: at(2))
        XCTAssertEqual(d.text(.count, .fix), "5")
        XCTAssertEqual(asks(d.press(.save, now: at(4), nonce: "")), [set("fix", "Bench Press", 0, seen: 4, count: "5")])
        // put right somewhere else, or gone
        for (name, other) in [("another load", try putRight("record", ["load": "190"])), ("another count", try putRight("record", ["count": "5"])), ("none done", try model("first")), ("filed", try model("end")), ("put down", try model("waiting"))] {
            var e = try desk("record")
            _ = e.press(.open(lift: "Bench Press", set: 0), now: at(0), nonce: "")
            XCTAssertNotNil(e.fix)
            _ = e.take(other, now: at(1))
            XCTAssertNil(e.fix, name)
        }
        // answered elsewhere, its effort alone is no other set
        var f = try desk("record")
        _ = f.press(.open(lift: "Bench Press", set: 0), now: at(0), nonce: "")
        _ = f.take(try putRight("record", ["effort": "10"]), now: at(1))
        XCTAssertNotNil(f.fix)
    }

    // MARK: The clock

    func testTheRestIsOver() throws {
        var d = try desk("record")
        let r = try XCTUnwrap(d.model?.rest)
        XCTAssertEqual(d.tick(now: r.ends.addingTimeInterval(-0.5)), [])
        XCTAssertEqual(d.tick(now: r.ends), [.feel(.done), .ask(.workoutAct(id: "rest.over", value: r.mark), .quiet)])
        XCTAssertEqual(d.tick(now: r.ends.addingTimeInterval(0.5)), [], "felt once")
        XCTAssertEqual(d.tick(now: r.ends.addingTimeInterval(1)), [], "said once")
        XCTAssertEqual(d.answered(.quiet, .failed, now: r.ends), [], "nobody pressed anything")
        // back in the app long after it ran out: its alert has buzzed then
        var late = try desk("record")
        XCTAssertEqual(late.tick(now: r.ends.addingTimeInterval(30)), [.ask(.workoutAct(id: "rest.over", value: r.mark), .quiet)])
        var none = try desk("first")
        XCTAssertEqual(none.tick(now: at(1_000_000)), [])
        var waiting = try desk("waiting")
        XCTAssertEqual(waiting.tick(now: at(1_000_000)), [])
        var gone = try desk("record")
        gone.away()
        XCTAssertEqual(gone.tick(now: r.ends), [.feel(.done)], "the page is starting: it hears of nothing, the hand does")
        XCTAssertEqual(gone.tick(now: r.ends.addingTimeInterval(1)), [])
        _ = gone.take(try model("record"), now: r.ends.addingTimeInterval(2))
        XCTAssertEqual(asks(gone.tick(now: r.ends.addingTimeInterval(2))).count, 1, "and now it can be told")
    }

    /// Made longer as its clock ran out it is not over.
    func testARestMadeLongerAtItsEnd() throws {
        var d = try desk("record")
        let r = try XCTUnwrap(d.model?.rest)
        var longer = try XCTUnwrap(try JSONText.parse(utf8: FixtureFiles.data("workout/record.json"))["rest"]?.object)
        longer["ends"] = .number((r.ends.timeIntervalSince1970 + 30) * 1000)
        XCTAssertEqual(d.take(try model("record", ["rest": .object(longer)]), now: r.ends.addingTimeInterval(0.1)), [])
        XCTAssertEqual(d.tick(now: r.ends.addingTimeInterval(0.2)), [])
        XCTAssertEqual(d.tick(now: r.ends.addingTimeInterval(30)).first, .feel(.done))
    }

    /// The page's own clock can say it first: the rest is over all the same, and it is felt. One that was skipped is not.
    func testTheRestIsOverByThePagesWord() throws {
        let r = try XCTUnwrap(try desk("record").model?.rest), then = try model("record", ["rest": .null])
        for (after, felt) in [(0, true), (0.9, true), (-0.1, false), (-60, false), (30, false)] as [(Double, Bool)] {
            var d = try desk("record")
            let now = r.ends.addingTimeInterval(after)
            XCTAssertEqual(d.take(then, now: now).contains(.feel(.done)), felt, "\(after)")
            XCTAssertEqual(d.tick(now: now.addingTimeInterval(0.1)), [], "\(after): it is gone")
        }
        // felt by the clock already
        var d = try desk("record")
        _ = d.tick(now: r.ends)
        XCTAssertFalse(d.take(then, now: r.ends.addingTimeInterval(0.1)).contains(.feel(.done)))
    }

    // MARK: Sizes, the first model and the end

    func testASizeThePageAsksForAndOneTheOwnerTook() throws {
        var d = WorkoutDesk()
        let first = try model("first")
        XCTAssertEqual(d.take(first, now: at(0)).contains(.size(.full)), first.show != nil)
        XCTAssertTrue(d.buttonRests(at(0.5)), "it comes up where Start was pressed")
        XCTAssertEqual(d.take(first, now: at(1)), [])
        // the small bar pressed: the full screen's button comes up right where the finger is
        d.moved(to: .full, now: at(10))
        XCTAssertTrue(d.buttonRests(at(10.89)))
        XCTAssertEqual(d.press(.tap(.act("go:" + press, value: nil)), now: at(10.3), nonce: ""), [])
        XCTAssertFalse(d.buttonRests(at(10.91)))
        XCTAssertEqual(d.press(.tap(.act("go:" + press, value: nil)), now: at(10.4), nonce: "").count, 1)
    }

    /// Before the first model there is nothing to press.
    func testNothingYet() {
        var d = WorkoutDesk()
        XCTAssertTrue(d.rests(at(0)))
        XCTAssertEqual(d.press(.button, now: at(0), nonce: "a"), [])
        XCTAssertEqual(d.tick(now: at(0)), [])
        XCTAssertEqual(d.text(.load), "")
        XCTAssertNil(d.lift)
    }

    /// A record is felt once, and never when a page that starts again tells of it anew.
    func testARecordIsFeltOnce() throws {
        var d = try desk("first")
        XCTAssertTrue(d.take(try model("record"), now: at(0)).contains(.feel(.record)))
        XCTAssertFalse(d.take(try model("answered"), now: at(1)).contains(.feel(.record)))
        XCTAssertFalse(d.take(try model("record"), now: at(2)).contains(.feel(.record)))
        var began = WorkoutDesk()
        XCTAssertFalse(began.take(try model("record"), now: at(0)).contains(.feel(.record)))
        XCTAssertFalse(began.take(try model("answered"), now: at(0)).contains(.feel(.record)))
    }

    func testTheEnd() throws {
        var d = try desk("done")
        XCTAssertEqual(asks(d.press(.button, now: at(0), nonce: "a")), [.workoutAct(id: "finish", value: nil)])
        let end = try model("end")
        XCTAssertTrue(d.take(end, now: at(0.2)).contains(.feel(.done)))
        XCTAssertFalse(d.take(end, now: at(0.3)).contains(.feel(.done)))
        XCTAssertEqual(d.press(.button, now: at(1), nonce: "b"), [], "Done stands where Finish stood")
        _ = d.answered(.button(1), .ok, now: at(0.3))
        XCTAssertEqual(asks(d.press(.button, now: at(1.2), nonce: "c")), [.workoutAct(id: "done", value: nil)])
        // begun on the summary there is nothing to feel
        var e = WorkoutDesk()
        XCTAssertFalse(e.take(end, now: at(0)).contains(.feel(.done)))
    }

    /// Nothing the glass writes about itself into the log holds a word of the owner's.
    func testWhatIsLogged() throws {
        var d = try desk("first")
        _ = d.step(.load, 1, now: at(0))
        for o in d.press(.button, now: at(0.1), nonce: "secret") { XCTAssertFalse(o.word.contains("Bench") || o.word.contains("200") || o.word.contains("secret"), o.word) }
        d = try desk("first")
        XCTAssertEqual(d.press(.tap(.act("skip:Bench Press", value: nil)), now: at(5), nonce: "").map(\.word), ["ask workout.act skip"])
        XCTAssertEqual([Order.feel(.record), .say("Set 1 logged."), .size(.small), .later(2, .late(1)), .failed, .go(.chat)].map(\.word), ["feel record", "say", "size small", "later", "failed", "go"])
    }
}
