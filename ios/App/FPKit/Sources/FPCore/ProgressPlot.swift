import Foundation

// Where everything on the Progress charts stands: points on a scale, the line through them, the marks, the goal and the
// words, all as numbers, so that a chart is drawn from what a test can hold. No views here.
//
// Two rules above the others: a point stands at its day and at its value, and no word stands on the curve, a dot or
// another word while there is a place where it does not.

/// The curve of one range of a `ProgressCurve`, laid out on a chart `width` wide and `height` high (the names under it
/// stand below that).
public struct ProgressPlot: Equatable, Sendable {
    public struct Spot: Equatable, Sendable {
        public let x: Double
        public let y: Double
        public init(x: Double, y: Double) { self.x = x; self.y = y }
    }

    /// A piece of the line: from where the last one ended, by two handles, to a point.
    public struct Segment: Equatable, Sendable {
        public let c1: Spot
        public let c2: Spot
        public let to: Spot
    }

    /// The line's way from the chart's edge to its first point.
    public struct Lead: Equatable, Sendable {
        public let start: Spot
        public let c1: Spot
        public let c2: Spot
        public let to: Spot
    }

    public enum Anchor: Equatable, Sendable { case start, middle, end }

    /// A word on the chart: `x` its start, middle or end, `y` its baseline.
    public struct Word: Equatable, Sendable {
        public let text: String
        public let x: Double
        public let y: Double
        public let anchor: Anchor
        public init(text: String, x: Double, y: Double, anchor: Anchor) { self.text = text; self.x = x; self.y = y; self.anchor = anchor }
    }

    /// What a word is set in: the words on the chart, or the names under it.
    public enum Style: Equatable, Sendable { case word, axis }

    /// The room a word takes.
    public struct Box: Equatable, Sendable {
        public let left: Double, top: Double, right: Double, bottom: Double
        public func meets(_ o: Box) -> Bool { left < o.right && o.left < right && top < o.bottom && o.top < bottom }
    }

    /// The range's points, by day.
    public let points: [ProgressCurve.Point]
    /// Where each stands.
    public let spots: [Spot]
    /// The first point and the last: the chart's sides.
    public let x0: Double, x1: Double
    public let width: Double, height: Double
    public let lead: Lead
    /// The line from the first point on.
    public let line: [Segment]
    /// The records that get a mark (the last point's is its own dot: `lastIsMark`).
    public let marks: [Int]
    public let lastIsMark: Bool
    public let markRadius: Double
    /// The goal's line; nil: no goal, or one too far off to be on the scale.
    public let goalY: Double?
    public let goalWords: Word?
    /// The goal's words give way to a finger near them.
    public let goalFades: Bool
    /// They found no place where nothing else is: they stand on the curve.
    public let goalOnCurve: Bool
    /// What a mark is, beside a small drawing of one (which begins at `keyLeft`).
    public let key: Word?
    public let tip: Word?
    /// The highest and the lowest figure on the chart, at the right.
    public let highest: Word?
    public let lowest: Word?
    /// Days or months under the chart, left to right.
    public let axis: [Word]
    /// Where the line under a finger begins.
    public let holdTop: Double

    private let widths: [String: Double]
    private let axisWidths: [String: Double]
    private let scale: Double

    /// The room beside the words: the page's gutter for the ones at the left, and at the right.
    static let left = 20.0, right = 16.0
    /// The key's drawing: from its own left edge to its word.
    static let swatch = 29.0

    /// The key's drawing begins here.
    public var keyLeft: Double? { key.map { $0.x - Self.swatch } }

    /// - Parameters:
    ///   - range: one of the curve's ranges; nil, or one it does not have: all of it.
    ///   - scale: the text's size, 1 at the standard one.
    ///   - measure: a word's width.
    public init(_ curve: ProgressCurve, range: String?, width: Double, height: Double, scale: Double = 1,
                measure: (String, Style) -> Double = { text, style in Double(text.count) * (style == .axis ? 7.2 : 7) }) {
        let from = curve.ranges.first { $0.id == range }?.from
        let pts = from.map { from in curve.pts.filter { $0.day >= from } } ?? curve.pts
        let n = pts.count, z = n - 1, W = width, H = height, R = W - Self.right
        var known: [String: Double] = [:], knownAxis: [String: Double] = [:]
        func wide(_ s: String) -> Double { if let w = known[s] { return w }; let w = measure(s, .word); known[s] = w; return w }
        func wideAxis(_ s: String) -> Double { if let w = knownAxis[s] { return w }; let w = measure(s, .axis); knownAxis[s] = w; return w }
        func box(_ w: Word) -> Box { Self.box(w, wide: wide(w.text), scale: scale) }

        // up is up: a flipped scale (pace) turns the values, and everything below reads the turned ones
        func up(_ v: Double) -> Double { curve.flip ? -v : v }
        let v = pts.map { up($0.v) }
        let hi = v.max() ?? 0, lo = v.min() ?? 0
        let goal = curve.goal.map { up($0.v) }
        let span = max(hi - lo, curve.least)
        let fits = goal.map { max($0 - hi, lo - $0, 0) <= span / 2 } ?? false   // a goal far off would press the curve flat: then it is said in words only

        // marks: not in a crowd, where they would touch and point at nothing
        let few = n <= 60
        let keyed = curve.mark != nil && ((few && pts.indices.contains { $0 > 0 && pts[$0].record }) || (z > 0 && pts[z].record))
        lastIsMark = z > 0 && pts[z].record
        markRadius = n > 30 ? 4 : 4.8

        // the words at the top: the tip, the key, and a goal above the chart, which go on two lines when one is too narrow
        let firstLine = 15 * scale, lineHeight = 18 * scale
        var tip = curve.tip.map { Word(text: $0, x: Self.left, y: firstLine, anchor: .start) }
        let keyX = Self.left + (tip.map { wide($0.text) + 16 } ?? 0) + Self.swatch
        var key = keyed ? Word(text: curve.mark!, x: keyX, y: firstLine, anchor: .start) : nil
        let topRight = max(tip.map { box($0).right } ?? 0, key.map { box($0).right } ?? 0)
        var farWords: Word?
        var second = false
        if let goal, !fits, let g = curve.goal {
            if goal > hi {
                let w = Word(text: g.text + ", above this chart", x: R, y: firstLine, anchor: .end)
                farWords = w
                second = topRight > 0 && box(w).left < topRight + 8
            } else {
                farWords = Word(text: g.text + ", below this chart", x: Self.left, y: H - 9 * scale, anchor: .start)
            }
        }
        if second {
            tip = tip.map { Word(text: $0.text, x: $0.x, y: $0.y + lineHeight, anchor: .start) }
            key = key.map { Word(text: $0.text, x: $0.x, y: $0.y + lineHeight, anchor: .start) }
        }

        // the scale
        var a = lo, b = hi
        let above = goal.map { $0 > hi } ?? false
        var top = tip != nil || key != nil || above ? 34 * scale + (second ? lineHeight : 0) : 26.0
        var bottom = H - 10
        if fits, let goal {
            a = min(a, goal)
            b = max(b, goal)
            if goal <= lo { bottom = H - 9 - 17 * scale }
        }
        let grow = (curve.least - (b - a)) / 2
        if grow > 0 { a -= grow; b += grow } else if fits, above { top = 9 + 17 * scale }   // a change of 2 lb must look like 2 lb, not like a mountain
        func y(_ v: Double) -> Double { b > a ? bottom - (v - a) / (b - a) * (bottom - top) : (top + bottom) / 2 }

        // the sides: the first point near the edge, the last with room for a figure beside it
        let widest = pts.map(\.text).max { wide($0) < wide($1) } ?? ""
        x0 = 12
        x1 = W - max(Self.right + (pts.contains { $0.text.count > 4 } ? 52 : 44) * scale, Self.right + wide(widest) + 12)
        let x0 = x0, x1 = x1
        let first = pts.first?.day.number ?? 0, days = (pts.last?.day.number ?? 0) - first
        func x(_ day: Int) -> Double { days > 0 ? x0 + (x1 - x0) * Double(day - first) / Double(days) : x1 }
        if let farWords, !above {   // room for the goal's words under the curve
            let edge = box(farWords).right + 8
            if pts.indices.contains(where: { x(pts[$0].day.number) < edge && y(v[$0]) > H - 12 - 20 * scale }) { bottom = H - 8 - 20 * scale }
        }
        let spots = pts.indices.map { Spot(x: x(pts[$0].day.number), y: y(v[$0])) }
        self.spots = spots
        points = pts
        self.width = W
        self.height = H
        self.scale = scale
        line = Self.line(through: spots)
        lead = Self.lead(to: spots, height: H)

        // a mark half under the last dot looks like a fault: the finger still tells it
        let last = spots.last ?? Spot(x: x1, y: 0)
        let marks = few ? pts.indices.filter { i in i > 0 && i < z && pts[i].record && hypot(last.x - spots[i].x, last.y - spots[i].y) >= 12 } : []
        self.marks = marks

        // the goal's line and its words, where no curve, dot or other word is
        var goalY: Double?, goalWords = farWords, fades = farWords != nil && !above, crowded = false
        var hold = tip != nil || key != nil || goal != nil ? 24 * scale + (second ? lineHeight : 0) : 6.0
        var highY = y(hi) + 4.5 * scale
        if fits, let goal, let g = curve.goal {
            let line = y(goal).rounded() + 0.5, peak = spots.map(\.y).min() ?? 0
            goalY = line
            let over = line - 8, under = line + 4 + 13 * scale
            let aboveAll = line < peak
            var ways: [(Double, Anchor)] = [(over, .start), (under, .start), (over, .end), (under, .end)]
            if aboveAll {
                let y = over < 26 * scale ? over : firstLine
                key = key.map { Word(text: $0.text, x: $0.x, y: y, anchor: .start) }
                tip = tip.map { Word(text: $0.text, x: $0.x, y: y, anchor: .start) }
                hold = line + 6
                highY = max(highY, under)
                ways = [(over, .end), (over, .start), (under, .start)]
            } else if goal <= lo {
                ways = [(under, .start)]
            }
            let words = ways.map { Word(text: g.text, x: $0.1 == .end ? R : Self.left, y: $0.0, anchor: $0.1) }
            let free = words.first { w in
                let b = box(w)
                return b.top >= 0 && w.y <= H - 4 && !Self.touches(b, spots, dots: marks + [z]) && ![key, tip].compactMap({ $0 }).contains { Self.widened(box($0), left: Self.swatch).meets(b) }
            }
            let chosen = free ?? words[0]
            goalWords = chosen
            crowded = free == nil
            fades = !(aboveAll && chosen.y < line)
        }
        self.goalY = goalY
        self.goalWords = goalWords
        goalFades = fades
        goalOnCurve = crowded
        holdTop = hold
        self.key = key
        self.tip = tip

        // the figures at the right, unless the goal's line or words stand there
        let goalBox = goalWords.map(box)
        func clear(_ w: Word) -> Bool {
            let b = box(w)
            if let g = goalY, g > b.top - 2, g < b.bottom + 1 { return false }
            return !(goalBox?.meets(b) ?? false)
        }
        let highText = pts.indices.first { v[$0] == hi }.map { pts[$0].text } ?? "", lowText = pts.indices.first { v[$0] == lo }.map { pts[$0].text } ?? ""
        let high = Word(text: highText, x: R, y: highY, anchor: .end), low = Word(text: lowText, x: R, y: y(lo) + 4.5 * scale, anchor: .end)
        highest = clear(high) ? high : nil
        lowest = hi > lo && abs(low.y - high.y) > 18 * scale && clear(low) ? low : nil

        axis = Self.axis(pts, spots: spots, at: x, last: R, y: H + 4 + 16 * scale, scale: scale, wide: wideAxis)
        widths = known
        axisWidths = knownAxis
    }

    /// The point a finger at this place holds: the nearest day; of two on one day the later.
    public func nearest(_ x: Double) -> Int {
        var best = 0
        for i in spots.indices where abs(spots[i].x - x) <= abs(spots[best].x - x) { best = i }
        return best
    }

    /// The room a word of this chart takes.
    public func box(_ w: Word, _ style: Style = .word) -> Box {
        Self.box(w, wide: (style == .axis ? axisWidths : widths)[w.text] ?? 0, scale: scale)
    }

    private static func box(_ w: Word, wide: Double, scale: Double) -> Box {
        let left: Double
        switch w.anchor {
        case .start: left = w.x
        case .middle: left = w.x - wide / 2
        case .end: left = w.x - wide
        }
        return Box(left: left, top: w.y - 11 * scale, right: left + wide, bottom: w.y + 3 * scale)
    }

    private static func widened(_ b: Box, left: Double) -> Box { Box(left: b.left - left, top: b.top, right: b.right + 10, bottom: b.bottom) }

    /// Whether the curve or a dot comes near this room.
    private static func touches(_ b: Box, _ spots: [Spot], dots: [Int]) -> Bool {
        for (p, q) in zip(spots, spots.dropFirst()) where q.x > b.left - 4 && p.x < b.right + 4 {
            // the piece of the line above or below the room, from end to end
            func at(_ x: Double) -> Double { q.x > p.x ? p.y + (q.y - p.y) * (min(q.x, max(p.x, x)) - p.x) / (q.x - p.x) : p.y }
            let one = at(b.left - 4), other = q.x > p.x ? at(b.right + 4) : q.y
            if max(one, other) > b.top - 5, min(one, other) < b.bottom + 5 { return true }
        }
        return dots.contains { i in
            spots.indices.contains(i) && spots[i].x > b.left - 12 && spots[i].x < b.right + 12 && spots[i].y > b.top - 11 && spots[i].y < b.bottom + 11
        }
    }

    // MARK: The line

    /// The page's rule for a line through points (`_smoothPath`): each point's handles lie along the way from the one before
    /// it to the one after, a sixth of it long, level at the highest and at the lowest, and never beyond either; so the
    /// line shows no height that is no point's. A handle longer than half the way to its neighbour is shortened: days
    /// stand unevenly here, and a long gap beside a short one would send the line backwards.
    public static func line(through p: [Spot]) -> [Segment] {
        guard p.count > 1 else { return [] }
        if p.count == 2 {
            let (a, b) = (p[0], p[1])
            return [Segment(c1: Spot(x: a.x + (b.x - a.x) / 3, y: a.y + (b.y - a.y) / 3), c2: Spot(x: b.x - (b.x - a.x) / 3, y: b.y - (b.y - a.y) / 3), to: b)]
        }
        let n = p.count - 1, lo = p.map(\.y).min()!, hi = p.map(\.y).max()!
        func lean(_ i: Int) -> Spot {
            let a = p[max(0, i - 1)], b = p[min(n, i + 1)]
            return Spot(x: (b.x - a.x) / 6, y: i > 0 && i < n && (p[i].y == lo || p[i].y == hi) ? 0 : (b.y - a.y) / 6)
        }
        func clamp(_ y: Double) -> Double { max(lo, min(hi, y)) }
        return (0..<n).map { i in
            let a = p[i], b = p[i + 1], half = (b.x - a.x) / 2
            func handle(_ h: Spot) -> Spot { h.x > half ? Spot(x: half, y: h.y * half / h.x) : h }
            let out = handle(lean(i)), into = handle(lean(i + 1))
            return Segment(c1: Spot(x: a.x + out.x, y: clamp(a.y + out.y)), c2: Spot(x: b.x - into.x, y: clamp(b.y - into.y)), to: b)
        }
    }

    /// From the chart's edge to the first point: the way the line leaves the point, eased to 14 at most, never past the
    /// highest or the lowest point.
    private static func lead(to p: [Spot], height H: Double) -> Lead {
        guard let a = p.first else { let o = Spot(x: 0, y: 0); return Lead(start: o, c1: o, c2: o, to: o) }
        let b = p.count > 1 ? p[1] : a
        let slope = b.x > a.x ? (b.y - a.y) / (b.x - a.x) : 0
        let lo = max(p.map(\.y).min()!, a.y - 14), hi = min(p.map(\.y).max()!, a.y + 14)
        let free = a.y - slope * a.x, y = max(lo, min(hi, free))
        let back = min(a.x / 3, 4 / max(1, abs(slope)))
        return Lead(start: Spot(x: 0, y: y), c1: Spot(x: a.x / 3, y: y), c2: Spot(x: a.x - back, y: max(lo, min(hi, a.y - back * slope))), to: a)
    }

    // MARK: Under the chart

    /// Days for a few points, months at their first day for many; each in its place, none on another, the last kept first.
    private static func axis(_ pts: [ProgressCurve.Point], spots: [Spot], at x: (Int) -> Double, last: Double, y: Double, scale: Double,
                             wide: (String) -> Double) -> [Word] {
        guard let first = pts.first?.day, let end = pts.last?.day else { return [] }
        var names: [(x: Double, text: String, anchor: Anchor)] = []
        if pts.count > 8 {
            var (year, month) = (first.year, first.month)
            while true {
                let d = ProgressDay(year: year, month: month, day: 1)
                if d > end { break }
                if d >= first { names.append((x(d.number), d.monthShort, .start)) }
                (year, month) = month == 12 ? (year + 1, 1) : (year, month + 1)
            }
            if names.count > 1 {
                let room = (names[names.count - 1].x - names[0].x) / Double(names.count - 1)
                let step = max(1, Int((38 * scale / max(room, 0.1)).rounded(.up))), count = names.count
                names = names.enumerated().filter { (count - 1 - $0.offset) % step == 0 }.map(\.element)
            } else {
                names = []
            }
        }
        if names.isEmpty {
            let n = pts.count, step = n > 5 ? n - 1 : n == 5 ? 2 : 1
            names = pts.indices.filter { (n - 1 - $0) % step == 0 }.map { (spots[$0].x, pts[$0].day.short, $0 == 0 ? .start : .middle) }
        }
        let least = 16.0
        var out: [Word] = [], limit = Double.infinity
        for var name in names.reversed() {
            let w = wide(name.text)
            switch name.anchor {
            case .middle: name.x = max(least + w / 2, min(last - w / 2, name.x))
            case .start, .end:
                name.x = max(least, name.x)
                if name.x + w > last { name = (last, name.text, .end) }
            }
            let left = name.anchor == .start ? name.x : name.anchor == .end ? name.x - w : name.x - w / 2
            if left + w > limit - 8 || left < 0 { continue }
            limit = left
            out.append(Word(text: name.text, x: name.x, y: y, anchor: name.anchor))
        }
        return out.reversed()
    }
}

/// Bars side by side, on a card `width` wide.
public struct ProgressBarPlot: Equatable, Sendable {
    public struct Bar: Equatable, Sendable {
        /// Its middle.
        public let x: Double
        /// Its upper edge; `height` for a bar of nothing.
        public let top: Double
    }

    public let bars: [Bar]
    public let barWidth: Double
    public let height: Double
    /// The base line's ends.
    public let x0: Double, x1: Double
    private let slot: Double

    /// The first bar's left edge and the last one's right: where the words under them begin and end.
    public var edges: (left: Double, right: Double) { ((bars.first?.x ?? x0) - barWidth / 2, (bars.last?.x ?? x1) + barWidth / 2) }

    /// `head` is what stays free above the highest bar: a mark's room.
    public init(_ values: [Double], width: Double, height: Double = 124, side: Double = 14, head: Double = 18) {
        let slot = (width - 2 * side) / Double(max(1, values.count)), most = values.max() ?? 0
        self.slot = slot
        self.height = height
        x0 = side
        x1 = width - side
        barWidth = max(1, min(24, slot - 2, max(slot * 0.7, 3)))
        bars = values.enumerated().map { i, v in
            // a week with something in it can be seen, however little
            Bar(x: side + slot * (Double(i) + 0.5), top: v > 0 && most > 0 ? min(height - 2, height - (height - head) * v / most) : height)
        }
    }

    /// The bar a finger at this place holds.
    public func index(at x: Double) -> Int { max(0, min(bars.count - 1, Int(((x - x0) / slot).rounded(.down)))) }
}

/// The small curve in a lift's row.
public enum ProgressSpark {
    /// A rise of less than 6 % of the last figure is drawn as one of 6 %: a pound is no mountain.
    public static func spots(_ v: [Double], width: Double, height: Double = 30) -> [ProgressPlot.Spot] {
        guard v.count > 1, let a = v.min(), let b = v.max(), let last = v.last else { return [] }
        let pad = max(0, (0.06 * abs(last) - (b - a)) / 2), span = b - a + 2 * pad
        return v.enumerated().map { i, q in
            .init(x: 3 + Double(i) * (width - 9) / Double(v.count - 1), y: span > 0 ? height - 5 - (q - a + pad) / span * (height - 10) : height / 2)
        }
    }
}
