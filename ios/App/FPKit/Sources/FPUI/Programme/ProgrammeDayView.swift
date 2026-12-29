#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// A day of the programme in the week on the glass (build 69): its name and when it comes, the other days beside it, its
/// exercises as the Log draws them with where each is heading, and under them what was changed, the last workout and what
/// comes after these weeks.
struct ProgrammeDayView: View {
    let plan: ProgrammePlan
    let week: ProgrammePlan.Week
    let day: ProgrammePlan.Day
    /// What is on of an empty day's suggestions.
    let ticked: [String]
    let press: (ProgrammeDesk.Press) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.accessibilityReduceMotion) private var still

    /// It is the week of today.
    private var here: Bool { week.n == plan.now }

    /// What an empty day could start with; nil: it has exercises, or its week is over, or there is nothing to say of it.
    private var start: ProgrammePlan.Start? { day.rows.isEmpty && !week.gone ? plan.empty[day.id] : nil }

    /// What the day offers over the tab bar.
    enum Float: Equatable { case none, add, build(on: Int) }
    static func float(_ plan: ProgrammePlan, _ week: ProgrammePlan.Week, _ day: ProgrammePlan.Day, ticked: Int) -> Float {
        week.gone ? .none : day.rows.isEmpty && plan.empty[day.id] != nil ? .build(on: ticked) : .add
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head.modifier(ProgrammeTurned(by: day.id))
            // it stays as the page under it turns, so that its thumb goes from one day to the other
            if week.days.count > 1 {
                LogSegments(items: week.days.map { d in
                    let today = here && d.id == plan.today
                    return .init(id: d.id, name: d.name, spoken: d.name + (today ? ", today" : ""), dot: today)
                }, chosen: day.id, label: "Days") { press(.day($0)) }
            }
            page.modifier(ProgrammeTurned(by: day.id))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach([here ? plan.note : nil, week.note].compactMap { $0 }, id: \.self) { quiet($0).padding(.top, t.px(14)) }
            if let start {
                ProgrammeStartView(start: start, day: day.id, name: day.name, on: ticked, week: week.n, press: press).padding(.top, t.px(20))
            } else if day.rows.isEmpty {
                quiet("Nothing on \(day.name) in week \(week.n).").padding(.top, t.px(20)).padding(.bottom, t.px(12))
            } else {
                rows.padding(.top, t.px(6))
            }
            under
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The head

    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    SettingsLargeTitle(text: day.name).lineLimit(1).fixedSize().padding(.trailing, t.px(-8))
                    if here, day.id == plan.today { today.fixedSize() }
                }
                VStack(alignment: .leading, spacing: 0) {
                    LogTitle(text: day.name)
                    if here, day.id == plan.today { today.padding(.horizontal, t.px(20)).padding(.top, t.px(-10)).padding(.bottom, t.px(12)) }
                }
            }
            .padding(.top, t.px(-10))
            Text(verbatim: day.when).settingsText(16.5, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, t.px(20)).padding(.top, t.px(-13)).padding(.bottom, t.px(12))
        }
    }

    private var today: some View { Text(verbatim: "Today").settingsText(16, line: 21, weight: 640, em: t.rowTracking, t).foregroundStyle(t.color(.accent)) }

    private func quiet(_ words: String) -> some View {
        Text(verbatim: words).settingsText(15.5, line: 21, weight: 400, em: -0.01, t).foregroundStyle(t.color(.lite))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, t.px(20))
    }

    // MARK: Its exercises

    /// From one week to another the numbers of the same exercises roll.
    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(zip(ProgressWords.keys(day.rows.map(\.exercise.id)), day.rows.indices)), id: \.0) { _, i in
                let r = day.rows[i], leads = !r.exercise.joined && i + 1 < day.rows.count && day.rows[i + 1].exercise.joined
                row(r, leads: leads)
                    // the two halves of a superset are one thing: no line between them
                    .overlay(alignment: .top) { if i > 0, !r.exercise.joined { LogHairline().padding(.horizontal, t.px(20)) } }
            }
        }
        .animation(still ? nil : .easeOut(duration: LogScreen.turn), value: week.n)
    }

    private func row(_ r: ProgrammePlan.Row, leads: Bool) -> some View {
        let look = LogExerciseRow(row: r.exercise, leads: leads, main: true, yours: r.yours), open = { press(.lift(ProgrammePlan.key(week.n, r))) }
        return Button(action: open) {
            HStack(spacing: 0) {
                look.padding(.trailing, t.px(-8))
                SettingsChevron().padding(.trailing, t.px(20))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .settingsSpoken(look.spoken, enabled: true, act: open)
    }

    // MARK: Under them

    @ViewBuilder private var under: some View {
        ForEach(Array(day.foot.enumerated()), id: \.offset) { _, f in
            if let say = f.say {
                HStack(spacing: t.px(10)) {
                    Text(verbatim: say).settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    word(f, .accent, 580).fixedSize()
                }
                .padding(.horizontal, t.px(20)).padding(.vertical, t.px(5))
                .overlay(alignment: .top) { LogHairline().padding(.horizontal, t.px(20)) }
            } else {
                word(f, .muted, 500).padding(.horizontal, t.px(20)).padding(.vertical, t.px(3))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { LogHairline().padding(.horizontal, t.px(20)) }
            }
        }
        if let last = day.last { link(last) }
        if let round = plan.round { link(round) }
    }

    private func word(_ f: ProgrammePlan.Foot, _ ink: ColorToken, _ weight: Int) -> some View {
        Button { press(.tap(f.tap)) } label: {
            Text(verbatim: f.word).multilineTextAlignment(.leading).settingsText(16, line: 21, weight: weight, em: t.rowTracking, t).foregroundStyle(t.color(ink))
                .frame(minHeight: max(44, t.px(44))).contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
    }

    private func link(_ l: ProgrammePlan.Link) -> some View {
        Button { press(.tap(l.tap)) } label: {
            HStack(spacing: t.px(12)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: l.title).settingsText(17, line: 22, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                    if let sub = l.sub { Text(verbatim: sub).settingsText(14.5, line: 19, weight: 400, em: -0.01, t).foregroundStyle(t.color(.muted)) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                SettingsChevron()
            }
            .padding(.horizontal, t.px(20)).padding(.vertical, t.px(9))
            .frame(minHeight: t.px(60))
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .overlay(alignment: .top) { LogHairline().padding(.horizontal, t.px(20)) }
        .accessibilityElement(children: .combine)
    }
}

/// Another day comes in the place of the one before.
private struct ProgrammeTurned: ViewModifier {
    let by: String

    func body(content: Content) -> some View {
        content.id(by).transition(.asymmetric(insertion: .opacity, removal: .identity)).animation(.easeOut(duration: LogScreen.turn), value: by)
    }
}

/// "Add an exercise", over the tab bar, and the ground it stands on.
struct ProgrammeAdd: View {
    let ground: Color
    let act: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        Button(action: act) {
            HStack(spacing: t.px(8)) {
                Image(systemName: "plus").font(.system(size: t.px(16), weight: .bold))
                Text(verbatim: "Add an exercise").settingsText(17, line: 22, weight: 640, em: t.rowTracking, t).lineLimit(1)
            }
            .foregroundStyle(t.color(.accent))
            .padding(.leading, t.px(20)).padding(.trailing, t.px(24))
            .frame(height: t.px(48))
            .background(Capsule().fill(ProgressPaint.soft(t)))
            .overlay(Capsule().strokeBorder(t.color(.border), lineWidth: 0.75))
            .shadow(color: .black.opacity(0.13), radius: 10, y: 6)
            .contentShape(Capsule())
        }
        .buttonStyle(PressDim(opacity: 0.8))
        .frame(maxWidth: .infinity)
        .modifier(LogFloatGround(ground: ground))
    }
}
#endif
