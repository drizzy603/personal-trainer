import Foundation

/// Where everything stands in the picture of an exercise's weeks (build 69). The working weeks are a flight of stairs, one step
/// a week, the lighter ones quiet treads low under it: they stand outside the scale, so the climb has the whole room. With a
/// change typed the flight as it is stays where the new one leaves it.
public struct ClimbPlot: Equatable, Sendable {
    public typealias Spot = ProgressPlot.Spot

    public enum Ink: CaseIterable, Sendable {
        /// As it is, and stays; its lighter weeks.
        case plain, quiet
        /// As it was, where a change leaves it.
        case was
        /// With what is typed; its lighter weeks.
        case new, newQuiet
    }

    /// From its top down to something; `wide` a week.
    public struct Box: Equatable, Sendable {
        public let x: Double, y: Double, wide: Double, high: Double
    }

    public let width: Double, height: Double
    /// How wide a week is.
    public let step: Double
    /// Behind the week that is read, from top to bottom.
    public let column: Box
    /// Under each working week, down to the ground.
    public let fills: [Box]
    /// Between what was and what is typed.
    public let bands: [Box]
    /// The week that is read, where it is loaded.
    public let dot: Spot?
    /// Three at most: the week under the finger, this week, the highest; one too near another gives way.
    public let weights: [ProgressPlot.Word]
    /// The weeks' numbers, from 1: every one there is room for.
    public let axis: [ProgressPlot.Word]
    /// The week it is, from 1; nil: none of these.
    public let now: Int?
    private let runs: [Ink: [[Spot]]]

    /// The corners of each unbroken piece.
    public func lines(_ ink: Ink) -> [[Spot]] { runs[ink] ?? [] }

    /// The week a finger is on, from 1.
    public func week(at x: Double) -> Int { min(Int((width / step).rounded()), max(1, Int((x / step).rounded(.down)) + 1)) }

    /// The room between two weights: one nearer to another is not written.
    private static let apart = 46.0
    /// And between two weeks' numbers.
    private static let numbers = 22.0

    /// was, next: the heaviest set of each week in the unit on screen, nil where nothing is loaded; no `next` while nothing is
    /// typed. now, at, finger: weeks from 1. nil: nothing is loaded in any week, or there is no room.
    public init?(was: [Double?], next: [Double?]?, light: [Bool], now: Int, at: Int, finger: Int?, width: Double, height: Double) {
        let wk = next ?? was, n = wk.count
        guard n > 0, width > 0, wk.contains(where: { $0 != nil }) else { return nil }
        func low(_ i: Int) -> Bool { light.indices.contains(i) && light[i] }
        func load(_ a: [Double?], _ i: Int) -> Double? { a.indices.contains(i) ? a[i] : nil }
        let small = height < 100, step = width / Double(n)
        let top = small ? 25.0 : 30, base = height - 24, floor = base - (small ? 11 : 16), room = floor - top
        // the scale is the working weeks'; with none loaded, that of all there are
        let both = [wk, was], working = both.flatMap { a in a.indices.compactMap { low($0) ? nil : a[$0] } }
        let all = working.isEmpty ? both.flatMap { $0.compactMap { $0 } } : working
        guard let least = all.min(), let most = all.max() else { return nil }
        let span = max(most - least, most * 0.06, 1), bottom = most == least ? most - span / 2 : most - span
        func y(_ i: Int, _ v: Double) -> Double { low(i) ? base - (small ? 4 : 8) : top + room * (1 - (v - bottom) / span) }
        func x(_ i: Int) -> Double { Double(i) * step }

        let changed = { (i: Int) in load(was, i) != load(wk, i) }, typed = (0..<n).contains(where: changed)
        /// The flights of the weeks that are kept, and their quiet treads. rises: the first step of a piece comes up from the
        /// week before it, as it was.
        func flights(_ a: [Double?], rises: Bool, keep: (Int) -> Bool) -> (up: [[Spot]], quiet: [[Spot]]) {
            var up: [[Spot]] = [], quiet: [[Spot]] = [], open = false
            for i in 0..<n {
                guard let v = load(a, i), keep(i) else { open = false; continue }
                let h = y(i, v)
                if low(i) {
                    quiet.append([Spot(x: x(i) + 3, y: h), Spot(x: x(i) + step - 3, y: h)])
                    open = false
                    continue
                }
                if open {
                    if let last = up[up.count - 1].last, last.y != h { up[up.count - 1].append(Spot(x: x(i), y: h)) }
                } else if rises, i > 0, !low(i - 1), let before = load(was, i - 1) {
                    up.append([Spot(x: x(i), y: y(i - 1, before)), Spot(x: x(i), y: h)])
                } else {
                    up.append([Spot(x: x(i) + 1, y: h)])
                }
                up[up.count - 1].append(Spot(x: x(i) + step, y: h))
                open = true
            }
            return (up, quiet)
        }
        let same = flights(typed ? was : wk, rises: false) { !typed || !changed($0) }
        var runs: [Ink: [[Spot]]] = [.plain: same.up, .quiet: same.quiet]
        if typed {
            let new = flights(wk, rises: true, keep: changed)
            (runs[.was], runs[.new], runs[.newQuiet]) = (flights(was, rises: true, keep: changed).up, new.up, new.quiet)
        }
        self.runs = runs.filter { !$0.value.isEmpty }
        fills = (0..<n).compactMap { i in
            guard !low(i), let v = load(wk, i) else { return nil }
            return Box(x: x(i), y: y(i, v), wide: step, high: base - y(i, v))
        }
        bands = (0..<n).compactMap { i in
            guard !low(i), let a = load(was, i), let b = load(wk, i), a != b else { return nil }
            return Box(x: x(i), y: min(y(i, a), y(i, b)), wide: step, high: abs(y(i, a) - y(i, b)))
        }

        let read = min(n, max(1, finger ?? at)) - 1
        column = Box(x: x(read), y: 4, wide: step, high: height - 4)
        dot = load(wk, read).map { Spot(x: x(read) + step / 2, y: y(read, $0)) }
        let peak = wk.indices.filter { !low($0) && wk[$0] != nil }.max { (wk[$0]!, -$0) < (wk[$1]!, -$1) }
        var written: [Int] = [], weights: [ProgressPlot.Word] = []
        for i in [finger.map { _ in read }, load(wk, now - 1) == nil ? read : now - 1, peak, read].compactMap({ $0 }) {
            guard let v = load(wk, i), !written.contains(where: { Double(abs($0 - i)) * step < Self.apart }) else { continue }
            // a number is written once: where the weight stays, the first says it for all
            let text = WorkoutNumber.text(v)
            guard !weights.contains(where: { $0.text == text }) else { continue }
            written.append(i)
            let half = Double(text.count) * 4.6 + 2
            weights.append(.init(text: text, x: max(half, min(width - half, x(i) + step / 2)), y: y(i, v) - (i == read ? 13 : 9), anchor: .middle))
        }
        self.weights = weights
        let every = max(1, Int((Self.numbers / step).rounded(.up)))
        axis = (0..<n).filter { $0 == now - 1 || $0 % every == 0 && !((0..<n).contains(now - 1) && abs($0 - now + 1) < every) }
            .map { .init(text: String($0 + 1), x: x($0) + step / 2, y: height - 7, anchor: .middle) }
        self.now = (1...n).contains(now) ? now : nil
        (self.width, self.height, self.step) = (width, height, step)
    }
}
