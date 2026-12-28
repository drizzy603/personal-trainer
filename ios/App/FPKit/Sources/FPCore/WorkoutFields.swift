import Foundation

/// The two fields of a set, its load and how many: what somebody put there in place of the page's numbers, and what the page
/// said against it. The set to be done next has a pair of them, and a set that is put right has its own.
public struct WorkoutFields: Equatable, Sendable {
    public enum Field: String, CaseIterable, Sendable { case load, count }

    private struct Entry: Equatable, Sendable {
        var text: String
        /// Typed for numbers that are not the page's any more, in a field that still has the keys.
        var late = false
    }

    private var entries: [Field: Entry] = [:]
    private var refused: [Field: String] = [:]
    /// The field that has the keys.
    public private(set) var typing: Field?

    public init() {}

    /// What stands in a field: what somebody put there, else the page's number.
    public func text(_ f: Field, _ page: WorkoutModel.Numbers?) -> String { entries[f]?.text ?? Self.own(f, page) }

    /// What goes with the set: only what was touched. An untouched number is filed as it is stored, not as it is shown.
    public func sent(_ f: Field) -> String? {
        guard let e = entries[f], !e.late, !Self.blank(e.text) else { return nil }
        return e.text
    }

    /// − or +. false: it is at its end, and nothing was said.
    @discardableResult
    public mutating func step(_ f: Field, _ way: Int, _ page: WorkoutModel.Numbers?) -> Bool {
        guard let page else { return false }
        let (step, least, most) = f == .load ? (page.load.step, page.load.least, page.load.most) : (page.count.step, page.count.least, Self.most)
        let to: Double
        if let v = sent(f).flatMap(Self.number) ?? Self.number(Self.own(f, page)) {
            guard way > 0 ? v < most : v > least else { return false }
            to = way > 0 ? min(most, v + step) : max(least, v - step)
        } else {
            guard way > 0 else { return false }
            to = max(least, step)
        }
        entries[f] = Entry(text: WorkoutNumber.text(to))
        refused[f] = nil
        return true
    }

    /// The most a count can be.
    static let most = 9999.0

    /// The keys came up in a field.
    public mutating func begin(_ f: Field) { typing = f }

    public mutating func type(_ text: String, into f: Field) {
        guard entries[f]?.text != text || entries[f]?.late == true else { return }
        entries[f] = Entry(text: text)
        refused[f] = nil
    }

    /// The field was left. Emptied, the page's number stands there again; what is no number stays, and the page says what
    /// is wrong with it.
    public mutating func leave(_ f: Field) {
        if typing == f { typing = nil }
        guard let e = entries[f] else { return }
        if e.late || Self.blank(e.text) { entries[f] = nil } else if let v = Self.number(e.text) { entries[f]?.text = WorkoutNumber.text(v) }
    }

    /// The page has put other numbers there: nothing stands over them but what is being typed, until its field is left.
    mutating func renew() {
        entries = entries.filter { $0.key == typing }.mapValues { Entry(text: $0.text, late: true) }
        refused = [:]
    }

    /// The fields are gone from the glass.
    mutating func drop() { self = WorkoutFields() }

    public mutating func refuse(_ f: Field, _ words: String) { refused[f] = words }
    public func refusal(_ f: Field) -> String? { refused[f] }

    private static func own(_ f: Field, _ page: WorkoutModel.Numbers?) -> String { (f == .load ? page?.load.text : page?.count.text) ?? "" }
    private static func blank(_ t: String) -> Bool { t.allSatisfy(\.isWhitespace) }

    /// A number as it is typed: at most two decimals behind a point or a comma.
    static func number(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let parts = t.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), parts[0].count <= 5, parts.count == 1 || parts[1].count <= 2, parts.contains(where: { !$0.isEmpty }),
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
        return Double(t.hasPrefix(".") ? "0" + t : t.hasSuffix(".") ? String(t.dropLast()) : t)
    }
}
