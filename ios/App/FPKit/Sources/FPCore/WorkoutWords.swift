import Foundation

/// A set in the page's own words, put together from the numbers under the finger: the page hears of them a moment later, and
/// what stands on the glass has moved already. Everything else on the glass is read, never put together.
public enum WorkoutWords {
    public typealias Numbers = WorkoutModel.Numbers

    /// "195 lb × 4", "+10 lb × 8", "8 reps", "25 lb × 45 s", "135 lb to the limit".
    public static func line(_ n: Numbers, load: String, count: String) -> String {
        guard let l = weight(n.load, load) else { return alone(n.count, count) }
        if let many = Self.many(count) { return l + " × " + short(n.count, many) }
        guard let goal = n.count.goal else { return l }
        return l + (goal == limit ? " " : " × ") + goal
    }

    /// The two lines of a set's field: the load, and under it how many; one where there is nothing to load.
    public static func lines(_ n: Numbers, load: String, count: String) -> [String] {
        guard let l = weight(n.load, load) else { return [alone(n.count, count)].filter { !$0.isEmpty } }
        return [l, words(n.count, count)].filter { !$0.isEmpty }
    }

    /// "195 lb, 4 reps", "45 seconds".
    public static func spoken(_ n: Numbers, load: String, count: String) -> String {
        let how = many(count).map { [$0, n.count.unit($0)].filter { !$0.isEmpty }.joined(separator: " ") } ?? alone(n.count, "")
        guard let l = weight(n.load, load) else { return how }
        return many(count) == nil && n.count.goal == limit ? l + " " + limit : [l, how].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// "Set 1 of 2, 8 to 10 reps": the plan stands in the title where it is no one number.
    public static func title(_ at: WorkoutModel.At) -> String {
        guard let goal = at.count.goal else { return at.title }
        return at.title + ", " + goal + (counts(goal) ? at.count.word.map { " " + $0 } ?? "" : "")
    }

    /// Which of the two stands first in the line: it is what − and + beside the line move.
    public static func first(load: String) -> WorkoutFields.Field { (WorkoutFields.number(load) ?? 0) > 0 ? .load : .count }

    private static let limit = "to the limit"

    private static func weight(_ l: WorkoutModel.Load, _ text: String) -> String? {
        guard let v = WorkoutFields.number(text), v > 0 else { return nil }
        return (l.plus ? "+" : "") + WorkoutNumber.text(v) + " " + l.unit
    }

    private static func many(_ text: String) -> String? { WorkoutFields.number(text).flatMap { $0 > 0 ? WorkoutNumber.text($0) : nil } }

    /// A hold's count beside a load, and in a field: "45 s".
    private static func short(_ c: WorkoutModel.Reps, _ many: String) -> String { c.word == "seconds" ? many + " s" : many }

    /// "4 reps", "45 s", "40"; what was planned where nothing stands there.
    private static func words(_ c: WorkoutModel.Reps, _ text: String) -> String {
        guard let many = many(text) else { return c.goal.map { counts($0) ? $0 + (c.word.map { " " + $0 } ?? "") : $0 } ?? "" }
        return c.word == "seconds" ? many + " s" : [many, c.unit(many)].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The same with no load before it.
    private static func alone(_ c: WorkoutModel.Reps, _ text: String) -> String {
        let w = words(c, text)
        return w.prefix(1).uppercased() + w.dropFirst()
    }

    /// "8 to 10", "8 or more": a count, and its word goes after it.
    private static func counts(_ goal: String) -> Bool { goal.split(separator: " ").allSatisfy { $0.allSatisfy(\.isNumber) || ["to", "or", "more"].contains($0) } }
}
