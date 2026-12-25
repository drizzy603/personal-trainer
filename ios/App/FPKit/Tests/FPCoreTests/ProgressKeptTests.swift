import Foundation
import XCTest
import FPCore

/// What the glass keeps of a Progress screen while models come and go: the month, the picks, the folds, what was typed.
final class ProgressKeptTests: XCTestCase {
    private func main() throws -> [ProgressBlock] { try ProgressModel.decode(utf8: FixtureFiles.data("progress/typed/main.json")).blocks }
    private func months(_ blocks: [ProgressBlock]) throws -> ProgressMonths {
        guard case .month(let m)? = blocks.first else { throw XCTSkip("no month") }
        return m
    }
    /// The main screen a month later.
    private func january() throws -> [ProgressBlock] {
        var json = try XCTUnwrap(FixtureFiles.json("progress/typed/main.json").object)
        var blocks = try XCTUnwrap(json["blocks"]?.array), month = try XCTUnwrap(blocks[0].object)
        month["months"] = .array(try XCTUnwrap(month["months"]?.array) + [["id": "2027-01", "name": "January", "year": "2027",
            "days": .string("1" + String(repeating: "0", count: 30)), "big": "1", "words": "active day"]])
        blocks[0] = .object(month)
        json["blocks"] = .array(blocks)
        return try ProgressModel(json: .object(json)).blocks
    }
    private func day(_ iso: String) -> ProgressDay { ProgressDay(iso)! }

    func testTheMonthMovesOnUnlessItWasPaged() throws {
        let now = try main(), later = try january()
        var k = ProgressKept()
        XCTAssertEqual(k.month(in: try months(now)), 2)
        k.settle(later)
        XCTAssertEqual(k.month(in: try months(later)), 3, "a new month, never paged")
        k = ProgressKept()
        XCTAssertEqual(k.page(try months(now), by: -1), "2026-11")
        k.settle(later)
        XCTAssertEqual(k.month(in: try months(later)), 1, "it stays where the owner went")
        // back to the newest: it follows again
        XCTAssertEqual(k.page(try months(later), by: 1), "2026-12")
        XCTAssertEqual(k.page(try months(later), by: 1), "2027-01")
        XCTAssertNil(k.page(try months(later), by: 1), "no month after it")
        XCTAssertEqual(k, ProgressKept())
        XCTAssertEqual(k.page(try months(now), by: -1), "2026-11")
        XCTAssertEqual(k.page(try months(now), by: -1), "2026-10")
        XCTAssertNil(k.page(try months(now), by: -1), "none before the first")
    }

    /// The month of a day comes on screen (the day's card goes to its neighbour); the newest one is left to the calendar.
    func testTheMonthOfADayComesOnScreen() throws {
        var k = ProgressKept()
        k.show(day("2026-11-28"), in: try main())
        XCTAssertEqual(k.month(in: try months(try main())), 1)
        k.show(day("2020-01-01"), in: try main())
        XCTAssertEqual(k.month(in: try months(try main())), 1, "no such month: it stays")
        k.show(day("2026-12-01"), in: try main())
        XCTAssertEqual(k, ProgressKept())
    }

    /// Two days that share a workout or a run. December 12 has a run and an activity, December 6 an activity alone.
    func testPicking() throws {
        let m = try months(main())
        var k = ProgressKept()
        XCTAssertFalse(k.picking)
        XCTAssertNil(k.pick(day("2026-12-17"), in: m), "nothing is picked before Compare days")
        k.picks = []
        XCTAssertTrue(k.canPick(day("2026-12-17"), in: m))
        XCTAssertFalse(k.canPick(day("2026-12-06"), in: m), "an activity compares with nothing")
        XCTAssertFalse(k.canPick(day("2026-12-18"), in: m), "a day of rest")
        XCTAssertNil(k.pick(day("2026-12-06"), in: m))
        XCTAssertEqual(k.picks, [])
        XCTAssertNil(k.pick(day("2026-12-12"), in: m))
        XCTAssertEqual(k.picks, [day("2026-12-12")])
        XCTAssertFalse(k.canPick(day("2026-12-17"), in: m), "a workout beside a run")
        XCTAssertTrue(k.canPick(day("2026-12-15"), in: m))
        // the picked day again: taken back
        XCTAssertNil(k.pick(day("2026-12-12"), in: m))
        XCTAssertEqual(k.picks, [])
        // the later first: the pair is told in its order, and the picks stay
        XCTAssertNil(k.pick(day("2026-12-17"), in: m))
        XCTAssertEqual(k.pick(day("2026-11-18"), in: m), ProgressKept.Pair(a: day("2026-11-18"), b: day("2026-12-17")))
        XCTAssertEqual(k.picks?.count, 2)
        // a third in the second one's place
        XCTAssertEqual(k.pick(day("2026-12-16"), in: m), ProgressKept.Pair(a: day("2026-12-16"), b: day("2026-12-17")))
        XCTAssertEqual(k.picks, [day("2026-12-17"), day("2026-12-16")])
    }

    /// A new model keeps what still stands and drops what is gone.
    func testSettle() throws {
        let page = try ProgressPage(answer: FixtureFiles.json("progress/typed/page-day.json"))
        guard case .log(let log) = page.blocks[0] else { return XCTFail("a log") }
        var k = ProgressKept()
        k.open = [ProgressKept.fold(log, 0), ProgressKept.fold(log, 3)]
        k.ranges = ["curve": "4w"]
        k.typed = ["goal.bench": "230"]
        k.ask = .remove(try XCTUnwrap(log.remove))
        k.settle(page.blocks)
        XCTAssertEqual(k.open.count, 2)
        XCTAssertEqual(k.ranges, ["curve": "4w"])
        XCTAssertEqual(k.typed, [:], "the model says what is saved")
        XCTAssertNotNil(k.ask, "its question stands while the log does")
        k.settle([])
        XCTAssertNil(k.ask)
        // a picked day whose log went is no pick
        let m = try main()
        k.picks = [day("2026-12-17"), day("2026-12-18")]
        k.settle(m)
        XCTAssertEqual(k.picks, [day("2026-12-17")])
        // two lines of one name are two folds
        XCTAssertNotEqual(ProgressKept.fold(log, 0), ProgressKept.fold(log, 1))
    }

    func testTheChosenTabAndRange() throws {
        guard case .bars(let b) = try main()[3], case .curve(let c) = try ProgressPage(answer: FixtureFiles.json("progress/typed/page-lift.json")).blocks[0]
        else { return XCTFail("bars and a curve") }
        var k = ProgressKept()
        XCTAssertEqual(k.tab(of: b).id, "lifted")
        XCTAssertEqual(k.range(of: c), "6m")
        k.tabs["weeks"] = "run"
        k.ranges["curve"] = "all"
        XCTAssertEqual(k.tab(of: b).id, "run")
        XCTAssertEqual(k.range(of: c), "all")
        k.tabs["weeks"] = "gone"
        k.ranges["curve"] = "gone"
        XCTAssertEqual(k.tab(of: b).id, "lifted")
        XCTAssertEqual(k.range(of: c), "6m")
    }
}
