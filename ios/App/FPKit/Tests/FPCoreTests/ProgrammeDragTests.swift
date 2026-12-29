import Foundation
import XCTest
@testable import FPCore

/// An exercise of a day that is held and taken to another place (build 69): which one the finger has, where the others stand
/// meanwhile, and where it is let go. The heights are a phone's: 60 for a row, 120 for the two of a superset.
final class ProgrammeDragTests: XCTestCase {
    private let heights: [Double] = [60, 120, 60]

    private func day(_ id: String) throws -> ProgrammePlan.Day {
        let plan = try ProgrammePlan(json: FixtureFiles.json("programme/plan.json"))
        return try XCTUnwrap(plan.week(3)?.days.first { $0.id == id })
    }

    // Bench Press, Cable Fly with Triceps Pushdown, Overhead Press
    func testASupersetIsOnePlace() throws {
        XCTAssertEqual(try day("Push").places, [0..<1, 1..<3, 3..<4])
        XCTAssertEqual(try day("Pull").places.count, 5)
        XCTAssertEqual(try day("Arms").places, [])
    }

    func testTheDayWithAPlaceMoved() throws {
        let push = try day("Push")
        func names(_ d: ProgrammePlan.Day) -> [String] { d.rows.map(\.exercise.title) }
        XCTAssertEqual(names(push.moved(1, to: 0)), ["Cable Fly", "Triceps Pushdown", "Bench Press", "Overhead Press"])
        XCTAssertEqual(names(push.moved(0, to: 2)), ["Cable Fly", "Triceps Pushdown", "Overhead Press", "Bench Press"])
        XCTAssertEqual(names(push.moved(2, to: 1)), ["Bench Press", "Overhead Press", "Cable Fly", "Triceps Pushdown"])
        XCTAssertEqual(push.moved(1, to: 1), push)
        XCTAssertEqual(push.moved(7, to: 0), push, "there is no such place")
        XCTAssertEqual(push.moved(0, to: 3), push)
        XCTAssertEqual(push.moved(0, to: 2).foot, push.foot)
    }

    func testWhatTheFingerHas() {
        func held(_ y: Double) -> Int? { ProgrammeDrag(at: y, heights: heights)?.from }
        XCTAssertEqual([held(0), held(59), held(61), held(179), held(181), held(239)], [0, 0, 1, 1, 2, 2])
        XCTAssertNil(held(-1))
        XCTAssertNil(held(241), "under the last one")
        XCTAssertNil(ProgrammeDrag(at: 10, heights: [60]), "one alone has nowhere to go")
        XCTAssertNil(ProgrammeDrag(at: 10, heights: []))
    }

    /// The first one goes down: past the pair once its lower edge is past the pair's middle (120), past the last one's (210).
    func testDownPastTheOthers() throws {
        var d = try XCTUnwrap(ProgrammeDrag(at: 30, heights: heights))
        XCTAssertEqual([d.to, d.place(0), d.place(1), d.place(2)], [0, 0, 1, 2])
        d.move(59)
        XCTAssertEqual(d.to, 0)
        XCTAssertEqual([d.shift(0), d.shift(1), d.shift(2)], [59, 0, 0])
        d.move(61)
        XCTAssertEqual([d.to, d.place(0), d.place(1), d.place(2)], [1, 1, 0, 2])
        XCTAssertEqual([d.shift(0), d.shift(1), d.shift(2)], [61, -60, 0])
        XCTAssertEqual(d.landing, 120)
        d.move(151)
        XCTAssertEqual([d.to, d.place(0), d.place(1), d.place(2)], [2, 2, 0, 1])
        XCTAssertEqual([d.shift(0), d.shift(1), d.shift(2)], [151, -60, -60])
        XCTAssertEqual(d.landing, 180)
        var down = d
        down.land()
        XCTAssertEqual([down.shift(0), down.shift(1), down.shift(2)], [180, -60, -60])
        // and back again, by the same way
        d.move(20)
        XCTAssertEqual(d.to, 0)
        XCTAssertEqual(d.landing, 0)
    }

    /// The pair goes up or down as one, and the others make room for the two of it.
    func testThePairGoesAsOne() throws {
        var d = try XCTUnwrap(ProgrammeDrag(at: 170, heights: heights))
        d.move(31)
        XCTAssertEqual(d.to, 2)
        XCTAssertEqual([d.shift(0), d.shift(1), d.shift(2)], [0, 31, -120])
        XCTAssertEqual(d.landing, 60)
        d.move(-31)
        XCTAssertEqual(d.to, 0)
        XCTAssertEqual([d.shift(0), d.shift(1), d.shift(2)], [120, -31, 0])
        XCTAssertEqual(d.landing, -60)
    }

    func testUpPastTheOthers() throws {
        var d = try XCTUnwrap(ProgrammeDrag(at: 200, heights: heights))
        d.move(-59)
        XCTAssertEqual(d.to, 2)
        d.move(-61)
        XCTAssertEqual([d.to, d.place(0), d.place(1), d.place(2)], [1, 0, 2, 1])
        XCTAssertEqual([d.shift(0), d.shift(1), d.shift(2)], [0, 60, -61])
        XCTAssertEqual(d.landing, -120)
        d.move(-151)
        XCTAssertEqual(d.to, 0)
        XCTAssertEqual(d.landing, -180)
    }

    /// It never leaves the list: a little way past its ends, and no further.
    func testItStaysWithTheOthers() throws {
        var d = try XCTUnwrap(ProgrammeDrag(at: 30, heights: heights))
        d.move(-400)
        XCTAssertEqual(d.shift(0), -ProgrammeDrag.slack)
        XCTAssertEqual(d.to, 0)
        d.move(900)
        XCTAssertEqual(d.shift(0), 180 + ProgrammeDrag.slack)
        XCTAssertEqual(d.to, 2)
        XCTAssertEqual(d.landing, 180)
    }
}
