import Foundation
import XCTest
import FPCore

/// Where a curve's points, marks and words stand, against numbers worked out by hand on a chart 402 wide and 220 high.
/// A word counts 7 a letter here (7.2 under the axis), as in the drawing the rules come from.
final class ProgressPlotTests: XCTestCase {
    private typealias P = ProgressPlot

    private func curve(_ pts: [(String, Double)], records: Set<Int> = [], least: Double = 0, flip: Bool = false, tip: String? = nil, goal: Double? = nil) throws -> ProgressCurve {
        var f: [String: JSONValue] = [
            "kind": "curve", "id": "c", "num": "1", "least": .number(least), "flip": .bool(flip), "mark": "Record",
            "pts": .array(pts.enumerated().map { i, p in
                .array([.string(p.0), .number(p.1), .string("\(Int(p.1))"), .string("day \(i)")] + (records.contains(i) ? [1] : []))
            }),
        ]
        if let tip { f["tip"] = .string(tip) }
        if let goal { f["goal"] = ["v": .number(goal), "text": .string("Goal \(Int(goal)) lb")] }
        guard case .curve(let c)? = try ProgressModel(json: ["v": 1, "blocks": [.object(f)]]).blocks.first else { throw XCTSkip("no curve") }
        return c
    }

    private func page(_ name: String) throws -> ProgressCurve {
        guard case .curve(let c)? = try ProgressPage(answer: FixtureFiles.json("progress/typed/\(name).json")).blocks.first else { throw XCTSkip("no curve") }
        return c
    }

    private func plot(_ c: ProgressCurve, _ range: String? = nil, width: Double = 402, height: Double = 220) -> P {
        P(c, range: range, width: width, height: height)
    }

    private func near(_ a: Double?, _ b: Double, _ why: String = "", file: StaticString = #filePath, line: UInt = #line) {
        guard let a else { return XCTFail("nothing there; \(why)", file: file, line: line) }
        XCTAssertEqual(a, b, accuracy: 0.05, why, file: file, line: line)
    }

    // MARK: The lift page, by hand

    /// Four weeks: 214, 210, 212, 214, 216 a week apart. The span 6 is widened to the least 13 (206.5 to 219.5), the key
    /// asks for 34 above, 10 is left below: 176 for 13 lb. The goal, 9 above the best, is more than half of 13 away.
    func testFourWeeksOfTheLift() throws {
        let p = plot(try page("page-lift"), "4w")
        XCTAssertEqual(p.points.map(\.text), ["214", "210", "212", "214", "216"])
        for (i, x) in [12, 94.5, 177, 259.5, 342].enumerated() { near(p.spots[i].x, x) }
        near(p.spots[1].y, 162.62, "210")
        near(p.spots[3].y, 108.46, "214")
        near(p.spots[4].y, 81.38, "216")
        XCTAssertEqual(p.marks, [3])
        XCTAssertFalse(p.lastIsMark)
        XCTAssertNil(p.goalY)
        XCTAssertEqual(p.goalWords, P.Word(text: "Goal 225 lb, above this chart", x: 386, y: 15, anchor: .end))
        XCTAssertEqual(p.key, P.Word(text: "Record", x: 49, y: 15, anchor: .start))
        near(p.highest?.y, 85.88, "beside the last dot")
        XCTAssertEqual([p.highest?.text, p.lowest?.text], ["216", "210"])
        // five points: every second day under the axis, from the last back; the first starts at the page's edge
        XCTAssertEqual(p.axis.map(\.text), ["Nov 16", "Nov 30", "Dec 14"])
        XCTAssertEqual(p.axis.map(\.anchor), [.start, .middle, .middle])
        near(p.axis[0].x, 16)
        near(p.axis[1].x, 177)
        near(p.axis[2].x, 342)
        near(p.axis[0].y, 240)
    }

    /// Six months: 26 weeks from June 22, 198 to 216. The goal is 9 above, half of 18: its line belongs to the scale
    /// (198 to 225), and nothing else stands above it, so 26 are enough: 184 for 27 lb.
    func testSixMonthsWithTheGoalsLine() throws {
        let p = plot(try page("page-lift"), "6m")
        XCTAssertEqual(p.points.count, 26)
        XCTAssertEqual(p.points.first?.day.iso, "2026-06-22")
        near(p.spots[25].y, 87.33, "216")
        near(p.spots[3].y, 210, "198 on July 13")
        // 175 days on 330 points: September 21 is 91 days in
        near(p.spots[13].x, 12 + 91 * 330 / 175.0)
        XCTAssertEqual(p.goalY, 26.5)
        XCTAssertEqual(p.goalWords, P.Word(text: "Goal 225 lb", x: 386, y: 18.5, anchor: .end), "above its line, at the right")
        near(p.key?.y, 18.5, "the key moves up beside it")
        near(p.holdTop, 32.5, "a finger's line begins under it")
        XCTAssertFalse(p.goalFades)
        XCTAssertEqual(p.marks.map { p.points[$0].day.iso }, ["2026-09-21", "2026-10-19", "2026-12-07"])
        XCTAssertEqual(p.axis.map(\.text), ["Jul", "Aug", "Sep", "Oct", "Nov", "Dec"])
        near(p.axis[0].x, 12 + 9 * 330 / 175.0, "July 1, nine days in, not the first point after it")
    }

    func testNoRangeIsTheWholeCurve() throws {
        let c = try page("page-lift")
        XCTAssertEqual(plot(c).points.count, 28)
        XCTAssertEqual(plot(c, "gone").points.count, 28)
        XCTAssertEqual(plot(c, "all").points.count, 28)
    }

    // MARK: The scale

    /// Pace: faster is higher. 341 stands at the top (34, for the tip), 364 at the bottom.
    func testFlip() throws {
        let p = plot(try page("page-pace"), "3m")
        XCTAssertEqual(p.points.count, 11)
        near(p.spots.last?.y, 34, "341 s, the fastest")
        near(p.spots[1].y, 210, "364 s, the slowest")
        near(p.spots[3].y, 34 + 16.0 / 23 * 176, "357 s")
        XCTAssertEqual([p.highest?.text, p.lowest?.text], ["5:41", "6:04"])
        XCTAssertEqual(p.tip, P.Word(text: "Faster is higher", x: 20, y: 15, anchor: .start))
        // 84 days from September 21; October 19 is 28 in, and the three weeks before it are not three equal steps
        near(p.spots[3].x, 12 + 28 * 330 / 84.0)
        near(p.spots[2].x, 12 + 14 * 330 / 84.0)
    }

    /// A goal for the pace is above when it is smaller.
    func testAFlippedGoal() throws {
        let days = ["2026-11-02", "2026-11-09", "2026-11-16", "2026-11-23"]
        let v = [360.0, 355, 350, 345]
        let near345 = plot(try curve(Array(zip(days, v)), least: 15, flip: true, goal: 340))
        near(near345.goalY, 26.5, "340 is the top of the scale")
        XCTAssertGreaterThan(near345.spots[3].y, 26.5)
        let far = plot(try curve(Array(zip(days, v)), least: 15, flip: true, goal: 300))
        XCTAssertNil(far.goalY)
        XCTAssertEqual(far.goalWords?.text, "Goal 300 lb, above this chart")
        XCTAssertEqual(plot(try curve(Array(zip(days, v)), least: 15, flip: true, goal: 400)).goalWords?.text, "Goal 400 lb, below this chart")
    }

    /// A change of 2 must look like 2: the span is never less than `least`, and a flat curve runs through the middle.
    func testLeastAndFlat() throws {
        let days = ["2026-11-02", "2026-11-09", "2026-11-16"]
        let small = plot(try curve([(days[0], 100), (days[1], 101), (days[2], 102)], least: 13))
        near(small.spots[0].y - small.spots[2].y, 2.0 / 13 * 184)
        for least in [13.0, 0] {
            let flat = plot(try curve(days.map { ($0, 100) }, least: least))
            for s in flat.spots { near(s.y, 118, "between 26 and 210") }
            XCTAssertNil(flat.lowest, "one figure for one height")
        }
        let zero = plot(try curve(days.map { ($0, 0) }))
        near(zero.spots[1].y, 118)
    }

    func testGoalBelowInsideAndFarAbove() throws {
        let days = ["2026-11-02", "2026-11-09", "2026-11-16", "2026-11-23"]
        // 5 below, more than half of the span 3: words at the bottom, and the curve leaves them their room
        let below = plot(try curve(Array(zip(days, [183.0, 182, 181, 180])), least: 3, goal: 175))
        XCTAssertNil(below.goalY)
        XCTAssertEqual(below.goalWords, P.Word(text: "Goal 175 lb, below this chart", x: 20, y: 211, anchor: .start))
        XCTAssertTrue(below.goalFades)
        near(below.spots[3].y, 210, "the lowest point stands past the words")
        let falling = plot(try curve(Array(zip(days, [180.0, 181, 182, 183])), least: 3, goal: 175))
        near(falling.spots[0].y, 192, "the lowest point stands over the words: 28 stay free")
        // one below: on the scale, its words under the line
        let just = plot(try curve(Array(zip(days, [183.0, 182, 181, 180])), least: 3, goal: 179))
        near(just.goalY, 194.5, "220 less 26, on a half point")
        near(just.goalWords?.y, 211.5)
        // inside: the line crosses the curve and the scale does not change
        let inside = plot(try curve(Array(zip(days, [180.0, 181, 182, 183])), least: 3, goal: 182))
        near(inside.goalY, 87.5, "210 - 2/3 of 184 = 87.33, on a half point")
        near(inside.spots[0].y, 210)
        near(inside.goalWords?.y, 79.5, "above the line at the left, where no curve is")
        XCTAssertEqual(inside.goalWords?.anchor, .start)
        // far above
        XCTAssertNil(plot(try curve(Array(zip(days, [180.0, 181, 182, 183])), least: 3, goal: 900)).goalY)
    }

    // MARK: The points

    /// A curve that goes back and forth over its goal leaves its words no free place: then they are said to stand on it.
    func testTheGoalsWordsOnTheCurve() throws {
        let days = (1...28).map { String(format: "2026-11-%02d", $0) }
        let across = plot(try curve(days.enumerated().map { ($0.element, $0.offset % 2 == 0 ? 170 : 180) }, goal: 175))
        XCTAssertNotNil(across.goalWords)
        XCTAssertTrue(across.goalOnCurve)
        let up = plot(try curve(days.enumerated().map { ($0.element, 170 + Double($0.offset)) }, goal: 185))
        XCTAssertFalse(up.goalOnCurve)
        XCTAssertFalse(plot(try curve(days.map { ($0, 170) })).goalOnCurve, "no goal")
        XCTAssertFalse(plot(try curve(days.map { ($0, 170) }, goal: 400)).goalOnCurve, "one far off has a place of its own")
    }

    func testTwoPointsAndTwoOnOneDay() throws {
        let two = plot(try curve([("2026-12-01", 5), ("2026-12-20", 9)]))
        XCTAssertEqual(two.spots.map(\.x), [12, 342])
        XCTAssertEqual(two.line.count, 1)
        near(two.line[0].c1.y, two.spots[0].y + (two.spots[1].y - two.spots[0].y) / 3, "a straight line")
        let same = plot(try curve([("2026-12-01", 5), ("2026-12-10", 7), ("2026-12-10", 9), ("2026-12-20", 8)]))
        XCTAssertEqual(same.spots[1].x, same.spots[2].x)
        XCTAssertTrue(same.line.flatMap { [$0.c1.y, $0.c2.y, $0.to.y] }.allSatisfy(\.isFinite))
        let one = plot(try curve([("2026-12-01", 5), ("2026-12-01", 9)]))
        XCTAssertEqual(one.spots.map(\.x), [342, 342])
        XCTAssertTrue((one.line.flatMap { [$0.c1.x, $0.c1.y] } + [one.lead.start.x, one.lead.start.y]).allSatisfy(\.isFinite))
    }

    /// Records are marked but for the first point, the last (its own dot says it), one under the last dot, and a crowd.
    func testMarks() throws {
        let start = ProgressDay("2026-01-05")!.number
        func many(_ n: Int, _ step: Int, _ records: Set<Int>) throws -> P {
            plot(try curve((0..<n).map { (ProgressDay(number: start + $0 * step).iso, 100 + Double($0)) }, records: records))
        }
        let ten = try many(10, 7, [0, 4, 9])
        XCTAssertEqual(ten.marks, [4])
        XCTAssertTrue(ten.lastIsMark)
        XCTAssertEqual(ten.markRadius, 4.8)
        let first = try many(10, 7, [0])
        XCTAssertNil(first.key, "the first is the one to beat, no record")
        near(first.spots[9].y, 26)
        // 60 points: 330/59 = 5.6 wide a step; the two before the last are under its dot
        let sixty = try many(60, 1, [30, 57, 58])
        XCTAssertEqual(sixty.marks, [30, 57], "57 is 11.2 across and 6 up from the last: 12.7")
        XCTAssertEqual(sixty.markRadius, 4)
        let crowd = try many(61, 1, [30])
        XCTAssertEqual(crowd.marks, [])
        XCTAssertNil(crowd.key, "no mark, nothing to explain")
    }

    func testTheNearestPointToAFinger() throws {
        let p = plot(try curve([("2026-12-01", 5), ("2026-12-02", 6), ("2026-12-11", 7), ("2026-12-11", 8), ("2026-12-31", 9)]))
        // 30 days on 330: at 12, 23, 122, 122, 342
        XCTAssertEqual(p.nearest(-50), 0)
        XCTAssertEqual(p.nearest(12), 0)
        XCTAssertEqual(p.nearest(17), 0)
        XCTAssertEqual(p.nearest(18), 1)
        XCTAssertEqual(p.nearest(72), 1)
        XCTAssertEqual(p.nearest(73), 3, "the later of two on one day")
        XCTAssertEqual(p.nearest(231), 3)
        XCTAssertEqual(p.nearest(233), 4)
        XCTAssertEqual(p.nearest(999), 4)
    }

    // MARK: The line

    /// The page's rule (`_smoothPath`): a third of the way at evenly spaced points, level at the highest and the lowest.
    func testTheLineAtEvenSteps() {
        let s = [(0.0, 50.0), (30, 20), (60, 40), (90, 0), (120, 10)].map { P.Spot(x: $0.0, y: $0.1) }
        let line = P.line(through: s)
        XCTAssertEqual(line.count, 4)
        near(line[0].c1.x, 5, "the first has no neighbour before it: (30 - 0) / 6")
        near(line[0].c1.y, 50 + (20 - 50) / 6.0)
        near(line[0].c2.x, 20)
        near(line[0].c2.y, 20 - (40 - 50) / 6.0)
        near(line[1].c1.y, 20 + (40 - 50) / 6.0)
        near(line[2].c2.y, 0, "the highest on the screen is level")
        near(line[3].c1.y, 0)
        near(line[3].c2.y, 10 - (10 - 0) / 6.0)
    }

    /// It never leaves the range of its points and never runs backwards, whatever the days between them.
    func testTheLineStaysInItsRange() {
        var seed: UInt64 = 66
        func random() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
        for _ in 0..<400 {
            var x = 0.0
            let s = (0..<(2 + Int(random() * 12))).map { _ -> P.Spot in x += random() < 0.3 ? random() : random() * 90; return P.Spot(x: x, y: random() * 200) }
            let lo = s.map(\.y).min()! - 1e-9, hi = s.map(\.y).max()! + 1e-9
            var from = s[0]
            for seg in P.line(through: s) {
                var last = from.x - 1e-9
                for i in 0...20 {
                    let t = Double(i) / 20, u = 1 - t
                    func at(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d }
                    let px = at(from.x, seg.c1.x, seg.c2.x, seg.to.x), py = at(from.y, seg.c1.y, seg.c2.y, seg.to.y)
                    XCTAssertGreaterThanOrEqual(px, last - 1e-6, "backwards")
                    XCTAssertTrue(py >= lo && py <= hi, "\(py) out of \(lo)...\(hi)")
                    last = px
                }
                from = seg.to
            }
            XCTAssertEqual(from, s.last)
        }
    }

    /// Before the first point the line runs on to the edge the way it leaves the point, by 14 at most and never past the
    /// highest or the lowest.
    func testTheWayToTheEdge() throws {
        let days = ["2026-11-02", "2026-11-09", "2026-11-16", "2026-11-23"]
        let mid = plot(try curve(Array(zip(days, [104.0, 100, 106, 110])), least: 0))
        // 330 on three steps: 110 each; 104 to 100 is 73.6 down in 110, so 8.03 up in the 12 before it
        near(mid.spots[0].y - mid.lead.start.y, 8.03)
        XCTAssertEqual(mid.lead.start.x, 0)
        XCTAssertEqual(mid.lead.to, mid.spots[0])
        let low = plot(try curve(Array(zip(days, [100.0, 104, 106, 110])), least: 0))
        near(low.lead.start.y, low.spots[0].y, "the lowest: level")
    }

    // MARK: Words

    /// Words never lie on one another: the key and the goal's words, on a narrow phone with large text.
    func testWordsKeepApart() throws {
        let c = try page("page-lift")
        for (w, scale) in [(402.0, 1.0), (320, 1), (320, 1.24), (375, 1.24), (440, 1.24)] {
            for range in ["4w", "3m", "6m", "all"] {
                let p = P(c, range: range, width: w, height: 220, scale: scale) { text, style in Double(text.count) * (style == .axis ? 7.2 : 7) * scale }
                let words = [p.key, p.tip, p.goalWords, p.highest, p.lowest].compactMap { $0 }
                let boxes = words.map { p.box($0) }
                for i in boxes.indices { for j in boxes.indices where j > i {
                    XCTAssertFalse(boxes[i].meets(boxes[j]), "\(words[i].text) on \(words[j].text) at \(w) x \(scale), \(range)")
                } }
                for (a, b) in zip(p.axis, p.axis.dropFirst()) { XCTAssertLessThan(p.box(a, .axis).right, p.box(b, .axis).left, "\(a.text), \(b.text)") }
                for b in boxes + p.axis.map({ p.box($0, .axis) }) { XCTAssertTrue(b.left >= 0 && b.right <= w && b.top >= 0, "cut at \(w)") }
                XCTAssertGreaterThan(p.spots[0].y, 0)
            }
        }
    }

    /// Fewer than two firsts of a month in many points: the first and the last day instead.
    func testTheAxisOfAShortCrowd() throws {
        let start = ProgressDay("2026-12-02")!.number
        let p = plot(try curve((0..<12).map { (ProgressDay(number: start + $0).iso, Double($0)) }))
        XCTAssertEqual(p.axis.map(\.text), ["Dec 2", "Dec 13"])
        // two years of weeks: as many names as there is room for, the last month always
        let long = plot(try curve((0..<104).map { (ProgressDay(number: start + $0 * 7).iso, Double($0)) }))
        XCTAssertLessThanOrEqual(long.axis.count, 9)
        XCTAssertEqual(long.axis.last?.text, "Nov")
    }

    // MARK: Bars and the small curve

    /// Eight weeks on 370: 14 at each side, 42.75 a week, bars 24 wide, 18 free above the highest of 124.
    func testBars() throws {
        let m = try ProgressModel.decode(utf8: FixtureFiles.data("progress/typed/main.json"))
        guard case .bars(let b) = m.blocks[3] else { return XCTFail("bars") }
        let p = ProgressBarPlot(b.tabs[0].bars.map(\.v), width: 370)
        XCTAssertEqual(p.barWidth, 24)
        near(p.bars[0].x, 14 + 42.75 / 2)
        near(p.bars[7].top, 18, "29,100, the most")
        near(p.bars[3].top, 124 - 106 * 13800 / 29100.0)
        XCTAssertEqual(p.index(at: 0), 0)
        XCTAssertEqual(p.index(at: 56), 0)
        XCTAssertEqual(p.index(at: 57), 1)
        XCTAssertEqual(p.index(at: 900), 7)
        XCTAssertEqual(p.edges.left, p.bars[0].x - 12)
        let odd = ProgressBarPlot([0, 0, 5, 0], width: 370)
        XCTAssertEqual(odd.bars.map(\.top), [124, 124, 18, 124])
        XCTAssertEqual(ProgressBarPlot([0, 0], width: 370).bars.map(\.top), [124, 124])
        XCTAssertEqual(ProgressBarPlot([3], width: 370).bars.map(\.x), [185])
        XCTAssertEqual(ProgressBarPlot([1, 100_000], width: 370).bars[0].top, 122, "a week with something in it can be seen")
    }

    func testTheSmallCurve() {
        let s = ProgressSpark.spots([207, 208, 210, 211, 212, 214, 210, 211, 214, 216], width: 60)
        near(s[0].x, 3)
        near(s[9].x, 54)
        // 9 lb on a scale of 6% of 216 (12.96): 1.98 free at each side
        near(s[9].y, 25 - 10.98 / 12.96 * 20)
        near(s[0].y, 25 - 1.98 / 12.96 * 20)
        XCTAssertEqual(ProgressSpark.spots([5, 5], width: 60).map(\.y), [15, 15])
        XCTAssertEqual(ProgressSpark.spots([0, 0, 0], width: 46).map(\.y), [15, 15, 15])
        near(ProgressSpark.spots([1, 2], width: 46)[1].x, 40)
    }
}
