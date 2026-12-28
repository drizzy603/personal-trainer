#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What the workout's two sizes and its sheet share (build 68).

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

    func entries(from start: Date, mode: Mode) -> AnyIterator<Date> {
        var at: Date? = start
        return AnyIterator {
            guard let now = at else { return nil }
            let c = WorkoutClock(ends: ends, now: now)
            at = c.seconds > 0 ? max(c.next, now.addingTimeInterval(0.05)) : nil
            return now
        }
    }
}
#endif
