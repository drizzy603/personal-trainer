#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What the workout's two sizes share (build 68).

/// Whatever reads the clock of a rest, drawn anew as its digits change and not in between.
struct WorkoutTime<Content: View>: View {
    let ends: Date
    @ViewBuilder let content: (WorkoutClock) -> Content

    var body: some View {
        TimelineView(WorkoutTicks(ends: ends)) { c in content(WorkoutClock(ends: ends, now: c.date)) }
    }
}

/// The moments the digits of a rest's clock change, until it stands at its end.
struct WorkoutTicks: TimelineSchedule {
    let ends: Date

    func entries(from start: Date, mode: Mode) -> WorkoutMoments {
        WorkoutMoments(from: start) { now in
            let c = WorkoutClock(ends: ends, now: now)
            return c.seconds > 0 ? max(c.next, now.addingTimeInterval(0.05)) : nil
        }
    }
}

/// One moment after the other, until none comes after; and then one more, an hour on: SwiftUI never draws the last of a
/// timeline's moments, so the one that matters must not be it (iOS 27.0).
struct WorkoutMoments: Sequence, IteratorProtocol {
    private var at: Date?, over = false
    private let after: (Date) -> Date?

    init(from start: Date, after: @escaping (Date) -> Date?) { (at, self.after) = (start, after) }

    mutating func next() -> Date? {
        guard let now = at else { return nil }
        if over { at = nil } else if let then = after(now) { at = then } else { (at, over) = (now.addingTimeInterval(3600), true) }
        return now
    }
}
#endif
