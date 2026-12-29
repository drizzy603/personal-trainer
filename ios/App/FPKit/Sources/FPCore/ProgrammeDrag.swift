import Foundation

// An exercise of a day that a finger holds and takes to another place (build 69). A superset is one place (`_progPlaces` in the
// page), so its two go together and nothing lands between them. Which exercises it goes past in the later weeks is the page's.

extension ProgrammePlan.Day {
    /// The places of the day in order, each with its rows: one, or the two of a superset.
    public var places: [Range<Int>] {
        var out: [Range<Int>] = []
        for i in rows.indices {
            if rows[i].exercise.joined, let last = out.last { out[out.count - 1] = last.lowerBound..<i + 1 } else { out.append(i..<i + 1) }
        }
        return out
    }

    /// The day with one of its places taken to another; as it is where there is no such place.
    public func moved(_ from: Int, to: Int) -> Self {
        var all = places
        guard from != to, all.indices.contains(from), all.indices.contains(to) else { return self }
        all.insert(all.remove(at: from), at: to)
        var day = self
        day.rows = all.flatMap { rows[$0] }
        return day
    }
}

/// The finger's way: which place it has, how far that one has gone, and where the others stand meanwhile. The others are
/// passed where they stood before, so that the way back is the way there.
public struct ProgrammeDrag: Equatable, Sendable {
    /// How far past the list's ends it follows.
    public static let slack = 12.0

    public let from: Int
    /// The place it would have if it were let go now.
    public private(set) var to: Int
    private let heights: [Double]
    private var by = 0.0

    /// nil: there is nothing under the finger, or nowhere to go.
    public init?(at y: Double, heights: [Double]) {
        guard heights.count > 1, y >= 0 else { return nil }
        var foot = 0.0
        guard let i = heights.firstIndex(where: { foot += $0; return y < foot }) else { return nil }
        (from, to, self.heights) = (i, i, heights)
    }

    private func top(_ i: Int) -> Double { heights[..<i].reduce(0, +) }

    /// The finger has gone this far from where it took hold.
    public mutating func move(_ way: Double) {
        let top = top(from), foot = top + heights[from]
        by = min(max(way, -top - Self.slack), heights.reduce(0, +) - foot + Self.slack)
        // past one below it with its lower edge over that one's middle, past one above it with its upper edge
        to = heights.indices.reduce(from) { n, i in
            let middle = self.top(i) + heights[i] / 2
            return n + (i > from && foot + by > middle ? 1 : i < from && top + by < middle ? -1 : 0)
        }
    }

    /// The place one of them has now, the held one among them.
    public func place(_ i: Int) -> Int { i == from ? to : i > from && i <= to ? i - 1 : i < from && i >= to ? i + 1 : i }

    /// How far one of them stands from where it stood.
    public func shift(_ i: Int) -> Double { i == from ? by : Double(place(i) - i) * heights[from] }

    /// How far the held one stands from where it stood once it is let go here.
    public var landing: Double { to > from ? heights[(from + 1)...to].reduce(0, +) : -heights[to..<from].reduce(0, +) }

    /// It is let go: it goes there.
    public mutating func land() { by = landing }
}
