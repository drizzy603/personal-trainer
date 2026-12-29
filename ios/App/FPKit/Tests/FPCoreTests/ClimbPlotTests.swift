import Foundation
import XCTest
import FPCore

/// Where the picture of an exercise's weeks stands (build 69), against numbers worked out by hand on one 360 wide and 190
/// high: 30 a week, the ground at 166, the working weeks between 150 and 30, the lighter ones at 158.
final class ClimbPlotTests: XCTestCase {
    private typealias P = ClimbPlot

    private static let bench: [Double?] = [175, 180, 185, 125, 190, 195, 200, 140, 205, 210, 215, 150]
    private static let heavier: [Double?] = [175, 180, 195, 130, 200, 205, 210, 145, 215, 220, 225, 155]
    private static let light = (1...12).map { $0 % 4 == 0 }

    private func plot(_ was: [Double?] = bench, _ next: [Double?]? = nil, at: Int = 3, now: Int = 3, finger: Int? = nil, light: [Bool] = light, width: Double = 360, height: Double = 190) -> P? {
        P(was: was, next: next, light: light, now: now, at: at, finger: finger, width: width, height: height)
    }

    /// "1,150 30,150 | 121,105": the corners of each unbroken piece.
    private func said(_ runs: [[ProgressPlot.Spot]]?) -> String {
        (runs ?? []).map { r in r.map { "\(Int($0.x.rounded())),\(Int($0.y.rounded()))" }.joined(separator: " ") }.joined(separator: " | ")
    }
    private func said(_ boxes: [P.Box]?) -> String { (boxes ?? []).map { "\(Int($0.x.rounded())),\(Int($0.y.rounded())) \(Int($0.high.rounded()))" }.joined(separator: " | ") }
    private func said(_ words: [ProgressPlot.Word]?) -> String { (words ?? []).map { "\($0.text) \(Int($0.x.rounded())),\(Int($0.y.rounded()))" }.joined(separator: " | ") }

    /// The working weeks are flights of stairs, broken by the lighter ones, which lie low outside the scale.
    func testAsItStands() throws {
        let p = try XCTUnwrap(plot())
        XCTAssertEqual(said(p.lines(.plain)), "1,150 30,150 30,135 60,135 60,120 90,120 | 121,105 150,105 150,90 180,90 180,75 210,75 | 241,60 270,60 270,45 300,45 300,30 330,30")
        XCTAssertEqual(said(p.lines(.quiet)), "93,158 117,158 | 213,158 237,158 | 333,158 357,158")
        XCTAssertEqual(p.lines(.was).count + p.lines(.new).count + p.lines(.newQuiet).count + p.bands.count, 0, "nothing is typed")
        XCTAssertEqual(said(p.fills), "0,150 16 | 30,135 31 | 60,120 46 | 120,105 61 | 150,90 76 | 180,75 91 | 240,60 106 | 270,45 121 | 300,30 136")
        XCTAssertEqual([p.column.x, p.column.wide], [60, 30])
        XCTAssertEqual(p.dot, .init(x: 75, y: 120))
        XCTAssertEqual(said(p.weights), "185 75,107 | 215 315,21", "this week, and the highest")
        XCTAssertEqual(p.axis.map(\.text), (1...12).map(String.init))
        XCTAssertEqual([p.axis[2].x, p.axis[2].y, Double(p.now ?? 0)], [75, 183, 3])
    }

    /// The old flight stays where the new one leaves it, and the ground between the two is coloured. The scale holds both.
    func testWithAChangeTyped() throws {
        let p = try XCTUnwrap(plot(Self.bench, Self.heavier))   // 175 to 225 over 120: 2.4 a pound
        XCTAssertEqual(said(p.lines(.plain)), "1,150 30,150 30,138 60,138", "the weeks before it are as they were")
        XCTAssertEqual(said(p.lines(.was)), "60,138 60,126 90,126 | 121,114 150,114 150,102 180,102 180,90 210,90 | 241,78 270,78 270,66 300,66 300,54 330,54")
        XCTAssertEqual(said(p.lines(.new)), "60,138 60,102 90,102 | 121,90 150,90 150,78 180,78 180,66 210,66 | 241,54 270,54 270,42 300,42 300,30 330,30")
        XCTAssertEqual(said(p.lines(.newQuiet)), "93,158 117,158 | 213,158 237,158 | 333,158 357,158")
        XCTAssertEqual(p.lines(.quiet).count, 0, "one line for a lighter week: the new one lies on the old")
        XCTAssertEqual(said(p.bands), "60,102 24 | 120,90 24 | 150,78 24 | 180,66 24 | 240,54 24 | 270,42 24 | 300,30 24")
        XCTAssertEqual(said(p.weights), "195 75,89 | 225 315,21")
        XCTAssertEqual(p.dot, .init(x: 75, y: 102))
    }

    /// Only this week: every other one stays one line.
    func testAChangeOfOneWeek() throws {
        var next = Self.bench
        next[2] = 195
        let p = try XCTUnwrap(plot(Self.bench, next))
        XCTAssertEqual(said(p.lines(.new)), "60,135 60,90 90,90")
        XCTAssertEqual(said(p.lines(.was)), "60,135 60,120 90,120")
        XCTAssertEqual(p.lines(.plain).count, 3)
        XCTAssertEqual(p.lines(.quiet).count, 3)
    }

    /// One that is typed back to what it was is as it stands.
    func testAChangeThatChangesNoWeight() throws {
        XCTAssertEqual(plot(Self.bench, Self.bench), plot())
    }

    /// One weight all the way stands in the middle, not on the ground.
    func testOneWeightAllTheWay() throws {
        let p = try XCTUnwrap(plot(Self.light.map { $0 ? 70 : 95 }))
        XCTAssertEqual(said(p.lines(.plain)), "1,90 30,90 60,90 90,90 | 121,90 150,90 180,90 210,90 | 241,90 270,90 300,90 330,90")
        XCTAssertEqual(said(p.weights), "95 75,77 | 95 15,81", "and the first week is its highest")
    }

    /// A small step does not look like a cliff: the scale spans 6 % of the weight at least.
    func testASmallStepIsSmall() throws {
        let p = try XCTUnwrap(plot([200, 201, 202], at: 1, now: 1, light: [false, false, false], width: 90))
        XCTAssertEqual(try XCTUnwrap(p.dot).y, 30 + 120 * 2 / 12.12, accuracy: 0.01)
    }

    /// A week the exercise is not in breaks its flight; a new one is drawn alone.
    func testWeeksWithoutIt() throws {
        var was: [Double?] = Self.bench
        was[4] = nil
        XCTAssertEqual(said(try XCTUnwrap(plot(was)).lines(.plain)), "1,150 30,150 30,135 60,135 60,120 90,120 | 151,90 180,90 180,75 210,75 | 241,60 270,60 270,45 300,45 300,30 330,30")
        let none: [Double?] = Array(repeating: nil, count: 12), from3: [Double?] = [nil, nil] + Self.bench[2...]
        let p = try XCTUnwrap(plot(none, from3))
        XCTAssertEqual(p.lines(.was).count + p.lines(.plain).count + p.bands.count, 0)
        XCTAssertEqual(said(p.lines(.new)), "61,150 90,150 | 121,130 150,130 150,110 180,110 180,90 210,90 | 241,70 270,70 270,50 300,50 300,30 330,30")
    }

    /// Nothing is loaded in any week: there is nothing to draw.
    func testNothingLoaded() {
        XCTAssertNil(plot(Array(repeating: nil, count: 12)))
        XCTAssertNil(plot([]))
        XCTAssertNil(plot(width: 0))
    }

    /// The week under the finger is read before all, and a weight too near another gives way.
    func testUnderAFinger() throws {
        let p = try XCTUnwrap(plot(finger: 7))
        XCTAssertEqual(p.dot, .init(x: 195, y: 75))
        XCTAssertEqual(p.column.x, 180)
        XCTAssertEqual(said(p.weights), "200 195,62 | 185 75,111 | 215 315,21")
        XCTAssertEqual(said(try XCTUnwrap(plot(finger: 4)).weights), "125 105,145 | 215 315,21", "this week is a week away: 30 of 46")
        XCTAssertEqual(try XCTUnwrap(plot(finger: 40)).column.x, 330, "past the last")
    }

    /// The first and the last weight stay on the picture.
    func testAWeightAtTheEdge() throws {
        let p = try XCTUnwrap(plot([102.5] + Self.bench.dropFirst(), at: 1, now: 1))
        XCTAssertEqual(try XCTUnwrap(p.weights.first).text, "102.5")
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(p.weights.first).x, 25, "five signs, half of them 23 wide")
        XCTAssertLessThanOrEqual(try XCTUnwrap(plot(at: 12, now: 12)?.weights.first).x, 345)
    }

    /// More weeks than there is room for their numbers: every other one, and this week's in any case.
    func testALongProgramme() throws {
        let long: [Double?] = (0..<26).map { 100 + Double($0) }, none = Array(repeating: false, count: 26)
        XCTAssertEqual(try XCTUnwrap(plot(long, at: 1, now: 1, light: none)).axis.map(\.text), stride(from: 1, to: 26, by: 2).map(String.init), "13.8 a week")
        XCTAssertEqual(try XCTUnwrap(plot(long, at: 4, now: 4, light: none)).axis.map(\.text).prefix(4), ["1", "4", "7", "9"])
        XCTAssertEqual(try XCTUnwrap(plot(long, at: 4, now: 4, light: none)).week(at: 359), 26)
        XCTAssertEqual(try XCTUnwrap(plot(long, at: 1, now: 1, light: none, width: 120)).axis.map(\.text), ["1", "6", "11", "16", "21", "26"], "4.6 a week")
    }

    /// Which week a finger is on.
    func testAFingersWeek() throws {
        let p = try XCTUnwrap(plot())
        XCTAssertEqual([-20, 0, 29, 31, 359, 500].map(p.week(at:)), [1, 1, 1, 2, 12, 12])
    }

    /// A low picture keeps more of itself for the flights.
    func testALowOne() throws {
        let p = try XCTUnwrap(plot(height: 90))   // the ground at 66, the flights from 55 to 25, the lighter ones at 62
        XCTAssertEqual(said(p.lines(.quiet)), "93,62 117,62 | 213,62 237,62 | 333,62 357,62")
        XCTAssertEqual(try XCTUnwrap(p.dot).y, 47.5)
    }
}
