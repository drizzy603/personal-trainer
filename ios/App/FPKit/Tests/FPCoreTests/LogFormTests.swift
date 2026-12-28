import Foundation
import XCTest
import FPCore

/// The Log's forms: their description read from the hand-typed files, and how times and numbers are typed.
final class LogFormTests: XCTestCase {
    private func form(_ name: String) throws -> LogForm { try LogForm(json: FixtureFiles.json("log/typed/form-\(name).json")) }

    private func one(_ f: JSONValue...) throws -> (LogForm, [String]) {
        let g = try LogForm(json: ["key": "k", "fields": .array(f + [["id": "last", "kind": "text", "label": "L", "value": ""]])])
        return (g, g.skipped)
    }

    // MARK: The files

    func testEveryTypedFormIsReadWhole() throws {
        let files = FixtureFiles.files(in: "log/typed").filter { $0.lastPathComponent.hasPrefix("form-") }
        XCTAssertEqual(files.count, 5)
        var seen: Set<String> = []
        for url in files {
            let json = try JSONText.parse(utf8: Data(contentsOf: url)), f = try LogForm(json: json)
            XCTAssertEqual(f.skipped, [], url.lastPathComponent)
            XCTAssertEqual(Self.out(f).jsonText, json.jsonText, url.lastPathComponent)
            seen.formUnion(f.fields.map(\.kind.name))
        }
        XCTAssertEqual(seen.sorted(), LogForm.fields)
        XCTAssertEqual(LogForm.fields, ["choice", "date", "describe", "faces", "link", "moves", "number", "stepper", "text", "time"])
    }

    func testAnUnknownKindIsLeftOutAndNamed() throws {
        let (f, skipped) = try one(["id": "a", "kind": "dial", "label": "A"], ["kind": "text"], ["id": "b", "kind": "faces", "names": ["One"]],
                                   ["id": "c", "kind": "choice", "options": []], ["id": "d", "kind": "date", "value": "x", "max": "2026-12-21"],
                                   ["id": "e", "kind": "stepper", "step": "0"], ["id": "f", "kind": "link", "tap": ["fly": 1]], 3,
                                   ["id": "last", "kind": "text", "value": 7], ["id": "g", "kind": "stepper", "step": 0.5, "least": 9, "most": 2])
        XCTAssertEqual(f.fields.map(\.id), ["last"])
        XCTAssertEqual(skipped, ["form: fields[0] unknown kind dial", "form: fields[1] no id", "form: fields[2] 1 names for five faces", "form: fields[3] no options",
                                 "form: fields[4] no day", "form: fields[5] no step", "form: fields[6] unknown tap", "form: fields[7] not an object",
                                 "form: fields[8] value is no text", "form: fields[9] no room to step", "form: fields[10] a field twice"])
        for bad: JSONValue in [nil, ["key": "k"], ["key": "k", "fields": []], ["fields": [["id": "a", "kind": "text"]]]] {
            XCTAssertThrowsError(try LogForm(json: bad), bad.jsonText)
        }
        XCTAssertEqual(try LogForm(answer: ["ok": true, "form": ["key": "k", "fields": [["id": "a", "kind": "text"]]]]).save, "Save")
    }

    // MARK: Typing

    func testATimeIsTypedFromTheRight() {
        for (typed, shown, seconds) in [("", "", nil), ("2", "2", 120), ("28", "28", 1680), ("283", "2:83", 203), ("2:830", "28:30", 1710), ("2830", "28:30", 1710),
                                        ("28:300", "2:83:00", 2 * 3600 + 83 * 60), ("10500", "1:05:00", 3900), ("1:05:00", "1:05:00", 3900), ("1:05:009", "10:50:09", 39009),
                                        ("1234567", "12:34:56", 45296), ("0045", "45", 2700), ("0", "", nil), ("abc", "", nil), ("5 min", "5", 300), ("0:45", "45", 45)] as [(String, String, Int?)] {
            XCTAssertEqual(LogTyping.time(typed: typed), shown, "typed \(typed)")
            XCTAssertEqual(LogTyping.seconds(typed), seconds, "in \(typed)")
        }
        // a digit at a time, as a hand does it, and one taken back
        var text = ""
        for (d, want) in zip("12830", ["1", "12", "1:28", "12:83", "1:28:30"]) {
            text = LogTyping.time(typed: text + String(d))
            XCTAssertEqual(text, want)
        }
        XCTAssertEqual(LogTyping.time(typed: String(text.dropLast())), "12:83")
        XCTAssertEqual([0, 59, 60, 1710, 3600, 3661].map(LogTyping.clock), ["0:00", "0:59", "1:00", "28:30", "1:00:00", "1:01:01"])
        for s in stride(from: 60, through: 90000, by: 7) { XCTAssertEqual(LogTyping.seconds(LogTyping.clock(s)), s) }
    }

    func testANumberWithACommaOrAPoint() {
        for (typed, want) in [("5", 5), ("5.2", 5.2), ("5,2", 5.2), ("5.", 5), (",5", 0.5), (" 7 ", 7), ("", nil), (".", nil), ("5.2.1", nil), ("5,2.1", nil), ("5 km", nil), ("-3", nil), ("1e3", nil)] as [(String, Double?)] {
            XCTAssertEqual(LogTyping.number(typed), want, typed)
        }
        XCTAssertEqual(LogTyping.number(typed: "5,2.1 km", .decimal), "5,21")
        XCTAssertEqual(LogTyping.number(typed: "15.2", .number), "152")
        XCTAssertEqual(LogTyping.number(typed: "1234567890", .number), "12345678")
    }

    /// An iPhone set to Arabic, Persian or Hindi has digits of its own on its keys, and a decimal point of its own.
    func testTheDigitsOfAnotherScript() {
        for (typed, want) in [("\u{0661}\u{0662}\u{0665}", "125"), ("\u{06F1}\u{06F0}\u{066B}\u{06F5}", "10.5"), ("\u{0967}\u{0968}", "12"), ("\u{FF11}\u{FF12}", "12"), ("\u{00BD}\u{00B2}\u{2163}\u{5341}", "")] {
            XCTAssertEqual(LogTyping.number(typed: typed, .decimal), want, typed)
        }
        XCTAssertEqual(LogTyping.number("\u{0661}\u{0662}\u{066B}\u{0665}"), 12.5)
        XCTAssertEqual(LogTyping.time(typed: "\u{0662}\u{0668}\u{0663}\u{0660}"), "28:30")
        XCTAssertEqual(LogTyping.seconds("\u{0662}\u{0668}:\u{0663}\u{0660}"), 1710)
    }

    func testTheNextStep() {
        func up(_ s: String) -> String { LogTyping.stepped(s, by: 1, step: 5, least: 1, most: 600) }
        func down(_ s: String) -> String { LogTyping.stepped(s, by: -1, step: 5, least: 1, most: 600) }
        XCTAssertEqual(["80", "47", "1", "598", "600", ""].map(up), ["85", "50", "5", "600", "600", "5"])
        XCTAssertEqual(["80", "47", "5", "1", "601"].map(down), ["75", "45", "1", "1", "600"])
        func lb(_ s: String, _ way: Int) -> String { LogTyping.stepped(s, by: way, step: 0.2, least: 50, most: 700) }
        XCTAssertEqual([lb("180.4", 1), lb("180.5", 1), lb("180,4", -1), lb("180.8", 1), lb("181", -1)], ["180.6", "180.6", "180.2", "181", "180.8"])
        // a tenth at a time, all the way, without a figure twice
        var v = "50"
        for n in 501...1500 {
            v = LogTyping.stepped(v, by: 1, step: 0.1, least: 20, most: 320)
            XCTAssertEqual(v, n % 10 == 0 ? "\(n / 10)" : "\(n / 10).\(n % 10)")
        }
        XCTAssertEqual(LogTyping.stepped("10.25", by: 1, step: 0.25, least: 0, most: 99), "10.5")
    }

    // MARK: The form written out again

    static func out(_ f: LogForm) -> JSONValue {
        typealias P = ProgressOut
        func fig(_ v: Double) -> JSONValue { .string(v == v.rounded() ? String(Int(v)) : String(v)) }
        return P.object([("key", P.s(f.key)), ("title", P.s(f.title)), ("save", P.s(f.save)), ("live", P.s(f.live)), ("fields", P.list(f.fields) { x in
            var o: ProgressOut.Fields = [("id", P.s(x.id)), ("kind", P.s(x.kind.name)), ("label", P.s(x.label)), ("value", x.value.json), ("more", P.yes(x.more))]
            switch x.kind {
            case .number(let unit, let keys, let big, let hint): o += [("unit", unit.isEmpty ? nil : P.s(unit)), ("keys", P.s(keys.rawValue)), ("big", P.yes(big)), ("hint", P.s(hint))]
            case .time(let hint, let big): o += [("hint", P.s(hint)), ("big", P.yes(big))]
            case .stepper(let unit, let step, let least, let most, let keys):
                o += [("unit", P.s(unit)), ("step", fig(step)), ("least", fig(least)), ("most", fig(most)), ("keys", P.s(keys.rawValue))]
            case .faces(let names): o.append(("names", P.list(names) { .string($0) }))
            case .choice(let options, let none, let chips):
                o += [("options", P.list(options) { [.string($0.value), .string($0.words)] }), ("none", P.yes(none)), ("chips", P.yes(chips))]
            case .date(let max, let words): o += [("max", P.s(max.iso)), ("words", P.s(words))]
            case .text(let hint, let long): o += [("hint", P.s(hint)), ("long", P.yes(long))]
            case .moves(let names, let unit): o += [("names", P.list(names) { .string($0) }), ("unit", P.s(unit))]
            case .describe(let hint, let button): o += [("hint", P.s(hint)), ("button", P.s(button))]
            case .link(let tap): o.append(("tap", P.tap(tap)))
            }
            return P.object(o)
        })])
    }
}
