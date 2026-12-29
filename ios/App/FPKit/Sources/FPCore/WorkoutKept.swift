import Foundation

/// What only the glass knows of an open workout: the numbers under the finger until they are sent, the exercise looked at
/// while another is next, the question opened again, and which of the page's wishes were followed. Kept by whoever holds
/// the views. Nothing of it goes to a disk, and another workout forgets all of it.
public struct WorkoutKept: Equatable, Sendable {
    /// What the page wants of the glass, each once: to stand at a size, to say something.
    public struct Wish: Equatable, Sendable {
        public var size: WorkoutModel.Size?
        public var say: String?
        /// The page has started again and may never have heard of the numbers that stand there.
        public var tell = false
    }

    /// Which set the numbers are of.
    private struct Place: Equatable, Sendable {
        let lift: String
        let set: Int
        let unit: String
        /// The page has put others there when this is another.
        let n: Int
        init(_ at: WorkoutModel.At) { lift = at.lift; set = at.set; unit = at.load.unit; n = at.n }
        func follows(_ was: Place?) -> Bool { was?.lift == lift && was?.set == set }
    }

    private struct Question: Equatable, Sendable {
        let lift: String
        let set: Int
    }

    private var id: Int?
    private var boot = ""
    private var shown = 0, said = 0
    private var place: Place?
    private var unfolded: Question?
    /// The next set's numbers.
    public var fields = WorkoutFields()
    /// The exercise on the glass while another one is next; nil: the next one.
    public private(set) var looked: String?

    public init() {}

    // MARK: A model came

    public mutating func settle(_ m: WorkoutModel) -> Wish {
        if m.id != id { self = WorkoutKept(); id = m.id; boot = m.boot }
        let now = m.at.map(Place.init), anew = m.boot != boot, same = now?.follows(place) == true && now?.unit == place?.unit
        var wish = Wish()
        if anew { boot = m.boot; shown = 0; said = 0 }   // its counters begin anew
        if anew, same {   // its draft holds what it was told: what somebody put there for this very set can be newer
            place = now
            wish.tell = true
        } else if now != place {
            if let now { if !now.follows(place) { looked = nil } } else { fields.drop(); if place != nil { looked = nil } }
            fields.renew(same: same)
            place = now
        }
        if let key = looked, key == m.at?.lift || !m.lifts.contains(where: { $0.key == key }) { looked = nil }
        if let q = unfolded, m.ask?.lift != q.lift || m.ask?.set != q.set { unfolded = nil }
        if let s = m.show, s.n > shown { shown = s.n; wish.size = s.size }
        if let s = m.say, s.n > said { said = s.n; wish.say = s.text }
        return wish
    }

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
