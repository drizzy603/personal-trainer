import Foundation

/// What only the glass knows of a Progress screen, kept by whoever holds its views (a screen each) and handed to them as a
/// binding: the month on screen, a switch's side, a chart's range, the lines folded open, the days being picked, the text
/// typed into a goal, the question that is open. A new model goes through `settle` and changes nothing else of it.
public struct ProgressKept: Equatable, Sendable {
    /// The month the owner paged to, by its block; none: the newest, and the next one when it begins.
    public var months: [String: String] = [:]
    /// The side of a switch, by its block.
    public var tabs: [String: String] = [:]
    /// The range of a chart, by its block.
    public var ranges: [String: String] = [:]
    /// The lines folded open (`fold`).
    public var open: Set<String> = []
    /// The days picked for Compare, in the order they were pressed; nil: nothing is being picked.
    public var picks: [ProgressDay]?
    /// What was typed into a goal and is on its way to the page, by its row.
    public var typed: [String: String] = [:]
    /// The question of a log that is open: where to move it, or whether to delete it.
    public var ask: Ask?

    public enum Ask: Equatable, Sendable {
        case move(ProgressLog.Move)
        case remove(ProgressLog.Remove)

        var act: String {
            switch self {
            case .move(let m): return m.act
            case .remove(let r): return r.act
            }
        }
    }

    /// Two days to compare, the earlier first.
    public struct Pair: Equatable, Sendable {
        public let a: ProgressDay
        public let b: ProgressDay
        public init(a: ProgressDay, b: ProgressDay) { self.a = a; self.b = b }
    }

    public init() {}

    // MARK: The month

    /// The place of the month on screen.
    public func month(in b: ProgressMonths) -> Int {
        months[b.id].flatMap { id in b.months.firstIndex { $0.id == id } } ?? b.months.count - 1
    }

    /// Goes to another month; nil when there is none. Back at the newest it follows the calendar again.
    @discardableResult
    public mutating func page(_ b: ProgressMonths, by step: Int) -> String? {
        let i = month(in: b) + step
        guard b.months.indices.contains(i) else { return nil }
        let id = b.months[i].id
        months[b.id] = i == b.months.count - 1 ? nil : id
        return id
    }

    /// The month of this day comes on screen, wherever there is one.
    public mutating func show(_ day: ProgressDay, in blocks: [ProgressBlock]) {
        for case .month(let b) in blocks {
            guard let i = b.months.firstIndex(where: { $0.first.year == day.year && $0.first.month == day.month }) else { continue }
            months[b.id] = i == b.months.count - 1 ? nil : b.months[i].id
        }
    }

    // MARK: Compare

    public var picking: Bool { picks != nil }

    /// What can be compared: workouts and runs.
    private static let comparable: ProgressKinds = [.workout, .run]

    private static func kinds(_ day: ProgressDay, in b: ProgressMonths) -> ProgressKinds {
        guard let m = b.months.first(where: { $0.first.year == day.year && $0.first.month == day.month }) else { return [] }
        return m.days[day.day - 1].intersection(comparable)
    }

    /// Whether a press picks this day (or takes it back): it shares a workout or a run with the first pick.
    public func canPick(_ day: ProgressDay, in b: ProgressMonths) -> Bool {
        guard let picks else { return false }
        let mine = Self.kinds(day, in: b)
        guard let first = picks.first else { return !mine.isEmpty }
        return picks.contains(day) || !mine.isDisjoint(with: Self.kinds(first, in: b))
    }

    /// Picks a day, takes a picked one back, or puts it in the second one's place. Answers the pair once there are two; the
    /// picks stay until whoever holds this clears them (Cancel, or the end of the comparison).
    public mutating func pick(_ day: ProgressDay, in b: ProgressMonths) -> Pair? {
        guard var picks, canPick(day, in: b) else { return nil }
        if let i = picks.firstIndex(of: day) {
            picks.remove(at: i)
            self.picks = picks
            return nil
        }
        picks = Array(picks.prefix(1)) + [day]
        self.picks = picks
        return picks.count == 2 ? Pair(a: min(picks[0], picks[1]), b: max(picks[0], picks[1])) : nil
    }

    // MARK: A switch, a range, a fold

    public func tab(of b: ProgressBars) -> ProgressBars.Tab { b.tabs.first { $0.id == tabs[b.id] } ?? b.tabs[0] }

    public func range(of c: ProgressCurve) -> String? { c.ranges.first { $0.id == ranges[c.id] }?.id ?? c.range }

    /// A line's name among the folds: its log, its title, and which of that title it is.
    public static func fold(_ log: ProgressLog, _ i: Int) -> String {
        let title = log.lines[i].title
        return "\(log.id)/\(title)/\(log.lines[..<i].filter { $0.title == title }.count)"
    }

    /// The same of an exercise, by its id.
    public static func fold(_ list: ProgressExercises, _ i: Int) -> String {
        let id = list.rows[i].id
        return "\(list.id)/\(id)/\(list.rows[..<i].filter { $0.id == id }.count)"
    }

    // MARK: A new model

    /// The screen's blocks came anew: what is saved now stands in them, so nothing typed waits any more; a pick, a paged
    /// month or a question whose log or month is gone goes with it.
    public mutating func settle(_ blocks: [ProgressBlock]) {
        typed = [:]
        var acts: Set<String> = []
        for b in blocks {
            switch b {
            case .month(let m):
                if let id = months[m.id], !m.months.contains(where: { $0.id == id }) { months[m.id] = nil }
                picks = m.compare == nil ? nil : picks?.filter { !Self.kinds($0, in: m).isEmpty }
            case .log(let l):
                acts.formUnion([l.move?.act, l.remove?.act].compactMap { $0 })
            default: break
            }
        }
        if let ask, !acts.contains(ask.act) { self.ask = nil }
    }
}
