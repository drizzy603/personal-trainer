#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// A workout that is filed, every set of it to be put right (build 69): what it was, then each exercise with its sets side by
/// side and one more behind the last. A set opens its sheet (`ProgrammeSetView`).
struct ProgrammeLogView: View {
    let log: ProgrammeLog
    let press: (ProgrammeDesk.Press) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        let most = (log.lifts.map(\.sets.count).max() ?? 0) + 1
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: t.px(8)) {
                Text(verbatim: log.sub).settingsText(17, line: 23, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                if let say = log.say { Text(verbatim: say).settingsText(15, line: 21, weight: 400, em: -0.01, t).foregroundStyle(t.color(.muted)) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, t.px(20)).padding(.bottom, t.px(10))
            ForEach(log.lifts, id: \.i) { l in
                VStack(alignment: .leading, spacing: t.px(5)) {
                    HStack(spacing: t.px(8)) {
                        Text(verbatim: l.name).settingsText(18, line: 23, weight: 680, em: -0.02, t).foregroundStyle(t.color(.text))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        WorkoutMenu(rows: l.menu, spoken: l.name + ", more") { press(.tap($0)) }.padding(.trailing, -8)
                    }
                    ProgrammeFields(want: most, least: t.px(62), gap: 7, height: t.px(50)) {
                        ForEach(l.sets, id: \.n) { s in field(l, s) }
                        more(l)
                    }
                }
                .padding(EdgeInsets(top: t.px(8), leading: t.px(20), bottom: t.px(16), trailing: t.px(20)))
                .overlay(alignment: .top) { LogHairline().padding(.horizontal, t.px(20)) }
            }
            if let add = log.add {
                LogButton(title: "Add an exercise", link: true, height: 50, size: 17) { press(.tap(add)) }.padding(.horizontal, t.px(20)).padding(.top, t.px(6))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: t.px(16), style: .continuous) }

    private func field(_ l: ProgrammeLog.Lift, _ s: ProgrammeLog.Set) -> some View {
        Button { press(.set(lift: l.i, set: s.n - 1)) } label: {
            VStack(spacing: 0) {
                Text(verbatim: s.lines.first ?? s.text).settingsText(16, line: 19, weight: 660, em: -0.02, t).foregroundStyle(t.color(.text))
                if s.lines.count > 1 { Text(verbatim: s.lines[1]).settingsText(14, line: 17, weight: 400, em: -0.02, t).foregroundStyle(t.color(.lite)) }
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(ProgressPaint(t).button))
            .contentShape(shape)
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .accessibilityLabel(Text(verbatim: s.spoken))
        .accessibilityHint(Text(verbatim: "Puts it right"))
    }

    /// One that was forgotten.
    private func more(_ l: ProgrammeLog.Lift) -> some View {
        Button { press(.set(lift: l.i, set: l.sets.count)) } label: {
            VStack(spacing: 0) {
                Image(systemName: "plus").font(.system(size: t.px(15), weight: .bold)).foregroundStyle(t.color(.accent)).frame(height: t.px(19))
                Text(verbatim: "Add").settingsText(14, line: 17, weight: 540, em: -0.02, t).foregroundStyle(t.color(.accent)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(shape.strokeBorder(t.color(.border), lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .accessibilityLabel(Text(verbatim: "Add a set of " + l.name))
    }
}

/// Fields of one width: as many beside each other as are wanted and have their least, four at least, the others under them.
struct ProgrammeFields: Layout {
    let want: Int
    let least: CGFloat, gap: CGFloat, height: CGFloat

    private func across(_ width: CGFloat) -> Int { max(1, min(max(4, want), Int((width + gap) / (least + gap)))) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? CGFloat(max(4, want)) * (least + gap) - gap
        let lines = CGFloat((subviews.count + across(width) - 1) / across(width))
        return CGSize(width: width, height: max(0, lines * (height + gap) - gap))
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let n = across(b.width), wide = (b.width - CGFloat(n - 1) * gap) / CGFloat(n)
        for (i, v) in subviews.enumerated() {
            v.place(at: CGPoint(x: b.minX + CGFloat(i % n) * (wide + gap), y: b.minY + CGFloat(i / n) * (height + gap)), proposal: ProposedViewSize(width: wide, height: height))
        }
    }
}

/// A set of it on a sheet: the workout's own, with nothing told to the page before Save.
struct ProgrammeSetView: View {
    let room: WorkoutNumbersView.Room
    let set: ProgrammeDesk.Set
    let saving: Bool
    let actions: WorkoutSheetActions

    var body: some View {
        if let numbers = set.numbers {
            WorkoutNumbersView(room: room, effort: set.ask, shown: .init(
                title: "Set \((set.at?.set ?? 0) + 1)", name: set.name, numbers: numbers, load: set.text(.load), count: set.text(.count), wrong: wrong,
                fix: .init(effort: set.ask == nil ? nil : set.effort ?? "", asking: saving, failed: false, goes: !set.isNew, can: set.can)), actions: actions)
        }
    }

    private var wrong: [WorkoutDesk.Field: String] {
        guard let bad = set.bad, let f = WorkoutDesk.Field(rawValue: bad.field) else { return [:] }
        return [f: bad.text]
    }
}

/// A day with nothing on it yet: what it could start with, each on or off, and the ways to something else.
struct ProgrammeStartView: View {
    let start: ProgrammePlan.Start
    /// Its slot, and what the owner calls it.
    let day: String, name: String
    /// Those that are on.
    let on: [String]
    /// The week on the glass.
    let week: Int
    let press: (ProgrammeDesk.Press) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: start.say).multilineTextAlignment(.leading).settingsText(22, line: 28, weight: 680, em: -0.02, t).foregroundStyle(t.color(.text))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, t.px(20))
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: t.px(10)) { hint.fixedSize(); Spacer(minLength: 0); others }
                VStack(alignment: .leading, spacing: 0) { hint; others }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, t.px(20))
            ForEach(Array(start.rows.enumerated()), id: \.element.id) { i, r in
                row(r).overlay(alignment: .top) { if i > 0 { LogHairline().padding(.horizontal, t.px(20)) } }
            }
            VStack(spacing: t.px(10)) {
                LogFormSave(title: on.count == 1 ? "Put it on \(name)" : on.isEmpty ? "Put them on \(name)" : "Put these \(on.count) on \(name)", saving: false, off: on.isEmpty) { press(.build(day: day)) }
                if let coach = start.coach { LogButton(title: coach.title, height: 50, size: 17) { press(.tap(coach.tap)) } }
            }
            .padding(.horizontal, t.px(16)).padding(.top, t.px(14))
        }
        .frame(maxWidth: .infinity)
    }

    private var hint: some View {
        Text(verbatim: "Tick what you want on it.").settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
    }

    private var others: some View {
        Button { press(.tap(.page("add:\(week)/\(day)"))) } label: {
            Text(verbatim: "Choose others").settingsText(16, line: 21, weight: 580, em: t.rowTracking, t).foregroundStyle(t.color(.accent)).fixedSize()
                .frame(minHeight: max(44, t.px(44))).contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
    }

    private func row(_ r: ProgressExercises.Row) -> some View {
        let lit = on.contains(r.title), look = LogExerciseRow(row: r, leads: false, main: true), act = { press(.tick(day: day, name: r.title)) }
        return Button(action: act) {
            HStack(spacing: 0) {
                Image(systemName: lit ? "checkmark.circle.fill" : "circle").font(.system(size: t.px(26), weight: .regular))
                    .foregroundStyle(lit ? t.color(.accent) : t.color(.muted))
                    .frame(width: t.px(28)).padding(.leading, t.px(18)).padding(.trailing, t.px(-8))
                look
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .settingsSpoken(look.spoken, selected: lit, enabled: true, act: act)
    }
}
#endif
