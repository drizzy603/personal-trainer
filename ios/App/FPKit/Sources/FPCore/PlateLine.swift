import Foundation

/// The plates on each side of a barbell, in words, for the weight under the finger: "45, 25 and 5 on each side". The page's
/// own reckoning (`_plateMath`: the biggest that fits first), done here because it follows every step and every key.
public struct PlateLine: Equatable, Sendable {
    /// The empty bar, in the unit on screen.
    public let bar: Double
    /// The plates there are, the biggest first.
    public let sizes: [Double]

    public init(bar: Double, sizes: [Double]) {
        self.bar = bar
        self.sizes = sizes
    }

    init?(json: JSONValue) {
        guard let bar = json["bar"]?.double, bar > 0 else { return nil }
        let sizes = (json["sizes"]?.array ?? []).compactMap(\.double).filter { $0 > 0 }
        guard !sizes.isEmpty, sizes.count == json["sizes"]?.array?.count else { return nil }
        self.init(bar: bar, sizes: sizes.sorted(by: >))
    }

    /// The plates on one side, and what none of them makes; nil below the bar.
    public func side(_ load: Double) -> (plates: [Double], left: Double)? {
        guard load >= bar else { return nil }
        // reckoned in thousandths: half of a typed quarter is whole there
        var left = Int(((load - bar) * 500).rounded()), plates: [Double] = []
        for size in sizes {
            let one = Int((size * 1000).rounded())
            guard one > 0 else { continue }
            while left >= one { plates.append(size); left -= one }
        }
        return (plates, Double(left) / 1000)
    }

    /// The line under the weight. One that cannot be made: "Closest with plates: 200 lb", the nearest that can, and of two
    /// as near the lighter one.
    public func words(_ load: Double, unit: String) -> String {
        guard let side = side(load) else { return "Lighter than the empty bar" }
        if side.left > 0 {
            let more = (sizes.last ?? 0) - side.left   // to the load with one more of the smallest plates on each side
            return "Closest with plates: \(WorkoutNumber.text(load + 2 * (more < side.left ? more : -side.left))) \(unit)"
        }
        guard let last = side.plates.last else { return "Empty bar" }
        let first = side.plates.dropLast().map(WorkoutNumber.text)
        return (first.isEmpty ? "" : first.joined(separator: ", ") + " and ") + WorkoutNumber.text(last) + " on each side"
    }
}

/// A weight or a count as it stands on the glass: at most two decimals, none for a whole one, a point between.
public enum WorkoutNumber {
    public static func text(_ v: Double) -> String {
        let n = Int((v * 100).rounded()), whole = n / 100, part = abs(n % 100)
        let sign = n < 0 && whole == 0 ? "-" : ""
        return part == 0 ? "\(sign)\(whole)" : part % 10 == 0 ? "\(sign)\(whole).\(part / 10)" : "\(sign)\(whole).\(part < 10 ? "0" : "")\(part)"
    }
}
