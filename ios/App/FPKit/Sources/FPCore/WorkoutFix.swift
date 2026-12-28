import Foundation

/// A set that is put right, on a sheet of its own: its two numbers and its effort as they stand there. Nothing is told to the
/// page before Save, and closed it is forgotten.
public struct WorkoutFix: Equatable, Sendable {
    public let lift: String
    /// From 0.
    public let set: Int
    public internal(set) var fields = WorkoutFields()
    /// The set's own numbers and how they move.
    public private(set) var numbers: WorkoutModel.Numbers
    /// What was asked last didn't go through; it is still there to be asked again.
    public internal(set) var failed = false
    /// As it read when the sheet came up.
    private let was: WorkoutModel.Set
    private var chosen: String?
    /// How many sets of the exercise are done: the page takes a correction only while that is still so.
    private var seen: Int

    /// nil: there is no such set, or it is not done.
    init?(lift: String, set: Int, in m: WorkoutModel) {
        guard let l = m.lifts.first(where: { $0.key == lift }), let numbers = l.numbers(of: set) else { return nil }
        self.lift = lift
        self.set = set
        self.numbers = numbers
        was = l.sets[set]
        seen = l.done
    }

    /// nil where nobody is asked: a hold, a carry.
    public var effort: String? { was.effort.map { chosen ?? $0 } }

    public func text(_ f: WorkoutFields.Field) -> String { fields.text(f, numbers) }
    mutating func step(_ f: WorkoutFields.Field, _ way: Int) { fields.step(f, way, numbers) }
    mutating func choose(_ value: String) { if was.effort != nil { chosen = value } }

    /// A model came. false: the set does not read as it did, or one was taken out, this one maybe, though the answer never
    /// came: another may stand in its place, and the sheet goes. Sets that were done after it are no matter.
    mutating func settle(_ m: WorkoutModel) -> Bool {
        guard let l = m.lifts.first(where: { $0.key == lift }), l.done >= seen, let n = l.numbers(of: set), l.sets[set].load == was.load, l.sets[set].count == was.count else { return false }
        numbers = n
        seen = l.done
        return true
    }

    /// Only what was touched; nil: nothing was.
    var saving: Intent? {
        let load = fields.sent(.load), count = fields.sent(.count), value = chosen == was.effort ? nil : chosen
        guard load != nil || count != nil || value != nil else { return nil }
        return .workoutSet(id: "fix", lift: lift, set: set, seen: seen, load: load, count: count, value: value, nonce: nil)
    }

    var removing: Intent { .workoutSet(id: "remove", lift: lift, set: set, seen: seen, load: nil, count: nil, value: nil, nonce: nil) }
}
