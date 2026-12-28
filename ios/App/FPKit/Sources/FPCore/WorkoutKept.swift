import Foundation

/// What only the glass knows of an open workout: the numbers under the finger until they are sent, the exercise looked at
/// while another is next, the question opened again, and which of the page's wishes were followed. Kept by whoever holds
/// the views. Nothing of it goes to a disk, and another workout forgets all of it.
public struct WorkoutKept: Equatable, Sendable {
    public enum Field: String, CaseIterable, Sendable { case load, count }

    /// What the page wants of the glass, each once: to stand at a size, to say something.
    public struct Wish: Equatable, Sendable {
        public var size: WorkoutModel.Size?
        public var say: String?
    }

    /// Which set the numbers are of.
    private struct Place: Equatable, Sendable {
        let lift: String
        let set: Int
        /// The page has put others there when this is another.
        let n: Int
        init(_ at: WorkoutModel.At) { lift = at.lift; set = at.set; n = at.n }
        func follows(_ was: Place?) -> Bool { was?.lift == lift && was?.set == set }
    }

    private struct Entry: Equatable, Sendable {
        var text: String
        /// Typed for a set that is not the next one any more, in a field that still has the keys.
        var late = false
    }

    private struct Question: Equatable, Sendable {
        let lift: String
        let set: Int
    }

    private var id: Int?
    private var boot = ""
    private var shown = 0, said = 0
    private var place: Place?
    private var entries: [Field: Entry] = [:]
    private var refused: [Field: String] = [:]
    private var unfolded: Question?
    /// The field that has the keys.
    public private(set) var typing: Field?
    /// The exercise on the glass while another one is next; nil: the next one.
    public private(set) var looked: String?

    public init() {}

    // MARK: A model came

    public mutating func settle(_ m: WorkoutModel) -> Wish {
        if m.id != id { self = WorkoutKept(); id = m.id; boot = m.boot }
        if m.boot != boot { boot = m.boot; shown = 0; said = 0; place = nil }   // its counters begin anew, and its draft holds what was sent
        let now = m.at.map(Place.init)
        if now != place {
            if let now { if !now.follows(place) { looked = nil } } else { typing = nil; if place != nil { looked = nil } }
            entries = entries.filter { $0.key == typing }.mapValues { Entry(text: $0.text, late: true) }
            refused = [:]
            place = now
        }
        if let key = looked, key == m.at?.lift || !m.lifts.contains(where: { $0.key == key }) { looked = nil }
        if let q = unfolded, m.ask?.lift != q.lift || m.ask?.set != q.set { unfolded = nil }
        var wish = Wish()
        if let s = m.show, s.n > shown { shown = s.n; wish.size = s.size }
        if let s = m.say, s.n > said { said = s.n; wish.say = s.text }
        return wish
    }

    // MARK: The numbers

    /// What stands in a field: what somebody put there, else the page's number.
    public func text(_ f: Field, in m: WorkoutModel) -> String { entries[f]?.text ?? page(f, m) }

    /// What goes with the set: only what was touched. An untouched number is filed as it is stored, not as it is shown.
    public func sent(_ f: Field) -> String? {
        guard let e = entries[f], !e.late, !Self.blank(e.text) else { return nil }
        return e.text
    }

    /// − or +. false: it is at its end, and nothing was said.
    @discardableResult
    public mutating func step(_ f: Field, _ way: Int, in m: WorkoutModel) -> Bool {
        guard let at = m.at else { return false }
        let (step, least, most) = f == .load ? (at.load.step, at.load.least, at.load.most) : (at.count.step, at.count.least, Self.most)
        let to: Double
        if let v = sent(f).flatMap(Self.number) ?? Self.number(page(f, m)) {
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

    private func page(_ f: Field, _ m: WorkoutModel) -> String { (f == .load ? m.at?.load.text : m.at?.count.text) ?? "" }

    private static func blank(_ t: String) -> Bool { t.allSatisfy(\.isWhitespace) }

    /// A number as it is typed: at most two decimals behind a point or a comma.
    static func number(_ text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let parts = t.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), parts[0].count <= 5, parts.count == 1 || parts[1].count <= 2, parts.contains(where: { !$0.isEmpty }),
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
        return Double(t.hasPrefix(".") ? "0" + t : t.hasSuffix(".") ? String(t.dropLast()) : t)
    }

    // MARK: What the page refused

    public mutating func refuse(_ f: Field, _ words: String) { refused[f] = words }
    public func refusal(_ f: Field) -> String? { refused[f] }

    // MARK: The exercise on the glass

    /// Looks at an exercise; nil: back to the one that is next. false: it is on the glass, or there is none of that name.
    @discardableResult
    public mutating func look(_ key: String?, in m: WorkoutModel) -> Bool {
        if let key, !m.lifts.contains(where: { $0.key == key }) { return false }
        let to = key == m.at?.lift ? nil : key
        guard to != looked else { return false }
        looked = to
        return true
    }

    public func lift(in m: WorkoutModel) -> WorkoutModel.Lift? { looked.flatMap { key in m.lifts.first { $0.key == key } } ?? m.lift }

    // MARK: The question about the last set

    /// Its answers are on the glass: nobody has answered yet, or somebody opened it again.
    public func asks(_ m: WorkoutModel) -> Bool {
        guard let a = m.ask else { return false }
        return a.said == nil || unfolded == Question(lift: a.lift, set: a.set)
    }

    public mutating func unfold(in m: WorkoutModel) { unfolded = m.ask.map { Question(lift: $0.lift, set: $0.set) } }
    public mutating func answered() { unfolded = nil }
}

/// The clock of a rest, as it stands at a moment.
public struct WorkoutClock: Equatable, Sendable {
    /// Whole seconds, the one under way counted: 0 when the rest is over.
    public let seconds: Int
    /// The moment the digits change.
    public let next: Date

    public init(ends: Date, now: Date) {
        // a timer that fires a hair early has reached its second
        seconds = max(0, Int((ends.timeIntervalSince(now) - 0.001).rounded(.up)))
        next = ends.addingTimeInterval(Double(1 - seconds))
    }

    /// "1:48", and "Go" at the end.
    public var text: String { seconds == 0 ? "Go" : "\(seconds / 60):\(seconds % 60 < 10 ? "0" : "")\(seconds % 60)" }

    /// "1 minute 48 seconds left".
    public var spoken: String {
        guard seconds > 0 else { return "Your rest is over" }
        let m = seconds / 60, s = seconds % 60
        return [m > 0 ? Self.many(m, "minute") : "", s > 0 ? Self.many(s, "second") : ""].filter { !$0.isEmpty }.joined(separator: " ") + " left"
    }

    /// How much of the rest is left, from 1 to 0.
    public static func part(ends: Date, total: Double, now: Date) -> Double { total > 0 ? min(1, max(0, ends.timeIntervalSince(now) / total)) : 0 }

    /// "18 minutes" since the workout began.
    public static func since(_ start: Date, now: Date) -> String {
        let m = Int(now.timeIntervalSince(start) / 60)
        return m < 1 ? "Just started" : many(m, "minute")
    }

    private static func many(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
}
