import Foundation
import XCTest
import FPCore

/// The plates under the weight: the page's own answer (`_plateMath`, in `Fixtures/workout/plates.json`) for every load a
/// barbell shows, and the words typed by hand.
final class PlateLineTests: XCTestCase {
    private let lb = PlateLine(bar: 45, sizes: [45, 35, 25, 10, 5, 2.5]), kg = PlateLine(bar: 20, sizes: [25, 20, 15, 10, 5, 2.5, 1.25])

    /// "45 + 25 + 5 / side", "Empty bar", "1.25 +0.6 / side" where some is left over, nothing below the bar or where no
    /// plate fits.
    func testThePlatesAreThePagesForEveryLoad() throws {
        let file = try JSONText.parse(utf8: FixtureFiles.data("workout/plates.json"))
        for (unit, line, count) in [("lb", lb, 281), ("kg", kg, 257)] {
            let had = try XCTUnwrap(file[unit])
            XCTAssertEqual(had["bar"]?.double, line.bar)
            XCTAssertEqual(had["sizes"]?.array?.compactMap(\.double), line.sizes)
            let loads = try XCTUnwrap(had["loads"]?.object)
            XCTAssertGreaterThan(loads.count, count - 10, unit)
            for (text, page) in loads {
                let load = try XCTUnwrap(Double(text)), side = line.side(load)
                var said = page.string ?? "?", left = 0.0
                if let r = said.range(of: #" \+[0-9.]+ / side"#, options: .regularExpression) {
                    left = Double(said[r].dropFirst(2).dropLast(7)) ?? -1
                    said.replaceSubrange(r, with: " / side")
                }
                let plates = said.hasSuffix(" / side") ? said.dropLast(7).components(separatedBy: " + ").compactMap(Double.init) : []
                if load < line.bar { XCTAssertNil(side, "\(text) \(unit)"); XCTAssertEqual(said, "") ; continue }
                XCTAssertEqual(side?.plates, plates, "\(text) \(unit): \(page)")
                if said == "Empty bar" || said.hasSuffix(" / side") { XCTAssertEqual(((side?.left ?? -1) * 10).rounded() / 10, left, accuracy: 0.051, "\(text) \(unit): \(page)") }
                if said.isEmpty { XCTAssertGreaterThan(side?.left ?? 0, 0, "\(text) \(unit): no plate fits") }
            }
        }
    }

    func testTheWords() {
        for (load, words) in [(195.0, "45, 25 and 5 on each side"), (135, "45 on each side"), (225, "45 and 45 on each side"), (50, "2.5 on each side"), (45, "Empty bar"), (40, "Lighter than the empty bar"),
                              (0, "Lighter than the empty bar"), (47.5, "Closest with plates: 45 lb"), (197.5, "Closest with plates: 195 lb"), (196, "Closest with plates: 195 lb"), (199, "Closest with plates: 200 lb"), (49, "Closest with plates: 50 lb")] {
            XCTAssertEqual(lb.words(load, unit: "lb"), words, "\(load) lb")
        }
        for (load, words) in [(100.0, "25 and 15 on each side"), (102.5, "25, 15 and 1.25 on each side"), (20, "Empty bar"), (22.5, "1.25 on each side"), (23.75, "Closest with plates: 22.5 kg"),
                              (61, "Closest with plates: 60 kg"), (102, "Closest with plates: 102.5 kg"), (99, "Closest with plates: 100 kg"), (22, "Closest with plates: 22.5 kg"), (11.25, "Lighter than the empty bar")] {
            XCTAssertEqual(kg.words(load, unit: "kg"), words, "\(load) kg")
        }
    }

    /// No load that can be made is closer than the one that is named, and of two as close it is the lighter one.
    func testNoneIsCloser() throws {
        for (line, unit) in [(lb, "lb"), (kg, "kg")] {
            let step = 2 * (line.sizes.last ?? 0)
            for quarter in Int(line.bar * 4)...1600 {
                let load = Double(quarter) / 4, words = line.words(load, unit: unit)
                guard words.hasPrefix("Closest") else { XCTAssertEqual((load - line.bar).truncatingRemainder(dividingBy: step), 0, "\(load)"); continue }
                let named = try XCTUnwrap(Double(words.dropFirst("Closest with plates: ".count).dropLast(3))), under = line.bar + ((load - line.bar) / step).rounded(.down) * step
                XCTAssertEqual(line.side(named)?.left, 0, "\(named) can be made")
                XCTAssertEqual(named, load - under <= under + step - load ? under : under + step, "\(load) \(unit)")
            }
        }
    }

    func testANumberAsItStands() {
        for (v, text) in [(0.0, "0"), (195, "195"), (2.5, "2.5"), (11.25, "11.25"), (0.05, "0.05"), (99.999, "100"), (10.1 + 0.2, "10.3"), (1000, "1000")] { XCTAssertEqual(WorkoutNumber.text(v), text) }
    }

    func testWhatIsNoSetOfPlates() throws {
        for json in [[:], ["bar": 45], ["bar": 0, "sizes": [45]], ["bar": 45, "sizes": []], ["bar": 45, "sizes": [45, "x"]], ["bar": 45, "sizes": [45, 0]]] as [JSONValue] {
            let m = try WorkoutModel(json: WorkoutModelTests.least(["at": ["lift": "Plank", "set": 0, "load": ["text": "20", "unit": "lb", "plates": json], "count": [:]]]))
            XCTAssertNil(m.at?.load.plates, json.jsonText)
            XCTAssertEqual(m.skipped, ["at: unknown plates"], json.jsonText)
        }
    }
}
