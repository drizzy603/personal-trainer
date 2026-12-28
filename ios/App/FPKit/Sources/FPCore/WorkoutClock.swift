import Foundation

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

    /// What stands there at the end.
    public static let over = "Go"

    /// "1:48", and "Go" at the end.
    public var text: String { seconds == 0 ? Self.over : "\(seconds / 60):\(seconds % 60 < 10 ? "0" : "")\(seconds % 60)" }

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
