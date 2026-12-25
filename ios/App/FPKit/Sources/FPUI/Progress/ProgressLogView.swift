#if os(iOS)
import SwiftUI
import FPCore

/// A log of the day's card: what was done, line by line, and what can be done with it.
struct ProgressLogView: View {
    let block: ProgressLog
    /// The day holds more than one log: each keeps its deeds behind its own "…".
    var many = false
    @Binding var kept: ProgressKept
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            if !block.lines.isEmpty {
                ProgressCard {
                    ForEach(Array(block.lines.enumerated()), id: \.offset) { i, line in
                        ProgressLineView(line: line, open: kept.open.contains(ProgressKept.fold(block, i))) {
                            withAnimation(.easeInOut(duration: 0.2)) { kept.open.formSymmetricDifference([ProgressKept.fold(block, i)]) }
                        }
                        .settingsSeparator(i > 0, from: 16)
                    }
                }
            }
            if !block.facts.isEmpty { facts.padding(.top, block.lines.isEmpty ? 0 : t.px(12)) }
            if let note = block.note { ProgressFoot(text: note).padding(.top, block.lines.isEmpty && block.facts.isEmpty ? 0 : t.px(9)) }
            if !many { deeds }
        }
    }

    private var head: some View {
        HStack(spacing: t.px(12)) {
            RoundedRectangle(cornerRadius: t.px(9), style: .continuous).fill(ProgressPaint.kind(block.mark, t)).frame(width: t.px(30), height: t.px(30))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: block.title).settingsText(19, line: 24, weight: 600, em: -0.02, t).foregroundStyle(t.color(.text))
                if let sub = block.sub { Text(verbatim: sub).settingsText(14, line: 19, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted)) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if many, block.share != nil || block.edit != nil || block.move != nil || block.remove != nil { menu.padding(.trailing, -8) }
        }
        .padding(EdgeInsets(top: t.px(4), leading: t.px(20), bottom: t.px(12), trailing: t.px(20)))
    }

    private var facts: some View {
        let pairs = stride(from: 0, to: block.facts.count, by: 2).map { Array(block.facts[$0..<min($0 + 2, block.facts.count)]) }
        return ProgressCard {
            ViewThatFits(in: .horizontal) {
                VStack(alignment: .leading, spacing: t.px(14)) {
                    ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                        ProgressColumns(shares: [1, 1], gap: t.px(12)) {
                            ProgressFactView(fact: pair[0])
                            if pair.count > 1 { ProgressFactView(fact: pair[1]) } else { Color.clear.frame(width: 0, height: 0) }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: t.px(12)) {
                    ForEach(Array(block.facts.enumerated()), id: \.offset) { _, f in ProgressFactView(fact: f) }
                }
            }
            .padding(EdgeInsets(top: t.px(15), leading: t.px(16), bottom: t.px(16), trailing: t.px(16)))
        }
    }

    // MARK: What can be done with it

    private struct Deed { let title: String; let symbol: String; let act: () -> Void }

    private var quiet: [Deed] {
        [block.share.map { tap in Deed(title: "Share", symbol: "square.and.arrow.up") { actions.press(tap) } },
         block.edit.map { tap in Deed(title: "Edit", symbol: "pencil") { actions.press(tap) } },
         block.move.map { move in Deed(title: "Move", symbol: "calendar") { kept.ask = .move(move) } }].compactMap { $0 }
    }

    @ViewBuilder private var deeds: some View {
        let quiet = self.quiet
        if !quiet.isEmpty {
            ProgressButtons(titles: quiet.map(\.title)) { quiet[$0].act() }.padding(.horizontal, t.px(16)).padding(.top, t.px(12))
        }
        if let remove = block.remove {
            Button { kept.ask = .remove(remove) } label: {
                Text(verbatim: remove.title)
                    .multilineTextAlignment(.center)
                    .settingsText(15, line: 20, weight: 560, em: t.rowTracking, t)
                    .foregroundStyle(ProgressPaint(t).red)
                    .padding(.horizontal, t.px(24))
                    .frame(minHeight: max(44, t.px(44)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressDim(opacity: 0.6))
            .frame(maxWidth: .infinity)
            .padding(.top, t.px(6))
        }
    }

    private var menu: some View {
        Menu {
            ForEach(Array(quiet.enumerated()), id: \.offset) { _, d in
                Button(action: d.act) { Label(d.title, systemImage: d.symbol) }
            }
            if let remove = block.remove {
                Divider()
                Button(role: .destructive) { kept.ask = .remove(remove) } label: { Label(remove.title, systemImage: "trash") }
            }
        } label: {
            ProgressRoundLook(symbol: "ellipsis", glyph: 15)
        }
        .accessibilityLabel(Text(verbatim: "More for \(block.title)"))
    }
}

/// A lift of a workout; with its sets behind it, it folds open.
struct ProgressLineView: View {
    let line: ProgressLog.Line
    let open: Bool
    let fold: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        let said = [line.title, line.tag, line.value, line.sub].compactMap { $0 }.joined(separator: ", ")
        if line.folds {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: fold) { look }
                    .buttonStyle(SettingsRowPress(lit: false))
                    .settingsSpoken(said, value: open ? "Open" : "Closed", enabled: true, act: fold)
                if open { sets.transition(.opacity) }
            }
        } else {
            look.accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: said))
        }
    }

    private var look: some View {
        let p = ProgressPaint(t)
        return SettingsRowFrame(two: line.sub != nil) {
            HStack(spacing: t.px(8)) {
                SettingsRowLayout(gap: t.px(12), line: t.px(1)) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: t.px(8)) { title.fixedSize(); tag(p) }
                        VStack(alignment: .leading, spacing: t.px(3)) { title; tag(p) }
                    }
                    .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
                    if let sub = line.sub {
                        Text(verbatim: sub).settingsText(13.5, line: 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted))
                            .layoutValue(key: SettingsRowLayout.PartKey.self, value: .sub)
                    }
                    if let value = line.value {
                        Text(verbatim: value).settingsText(17, line: 22, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                            .layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
                    }
                }
                if line.folds {
                    Image(systemName: "chevron.down").font(.system(size: t.px(12), weight: .semibold)).foregroundStyle(t.chevron)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
            }
        }
    }

    private var title: some View {
        Text(verbatim: line.title).settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t).foregroundStyle(t.color(.text))
    }

    @ViewBuilder private func tag(_ p: ProgressPaint) -> some View {
        if let tag = line.tag {
            Text(verbatim: tag).settingsText(12.5, line: 20, weight: 640, em: 0, t).foregroundStyle(p.tagInk)
                .lineLimit(1).fixedSize()
                .padding(.horizontal, t.px(8))
                .background(Capsule().fill(p.tag))
        }
    }

    private var sets: some View {
        VStack(alignment: .leading, spacing: t.px(4)) {
            ForEach(Array(line.sets.enumerated()), id: \.offset) { i, set in
                HStack(alignment: .firstTextBaseline, spacing: t.px(12)) {
                    Text(verbatim: String(i + 1)).settingsText(15, line: 20, weight: 400, em: 0, t).foregroundStyle(t.color(.muted)).frame(minWidth: t.px(14), alignment: .leading)
                    Text(verbatim: set).settingsText(15, line: 20, weight: 400, em: -0.008, t).foregroundStyle(t.color(.lite))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "Set \(i + 1), \(set)"))
            }
            if let note = line.note {
                Text(verbatim: note).settingsText(15, line: 20, weight: 400, em: -0.008, t).foregroundStyle(t.color(.muted)).padding(.top, line.sets.isEmpty ? 0 : t.px(4))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 0, leading: t.px(16), bottom: t.px(14), trailing: t.px(16)))
    }
}

// MARK: - The questions

/// The open question of a log over everything whoever holds the views draws: whether to delete it (Settings' own
/// question), or the day to move it to.
struct ProgressAskView: View {
    @Binding var kept: ProgressKept
    /// The most the screen's edges take, top or bottom.
    var edge: CGFloat = 0
    let actions: ProgressActions

    var body: some View {
        switch kept.ask {
        case .remove(let r):
            SettingsQuestionView(confirm: ConfirmRequest(id: r.act, title: r.ask, body: r.text, confirm: r.yes, cancel: "Cancel", tone: "danger"), edge: edge) { yes in
                Self.answer($kept) { if yes { actions.remove(r.act) } }
            }
            .id(r.act)
        case .move(let m):
            ProgressMoveView(move: m, edge: edge) { day in
                Self.answer($kept) { if let day { actions.move(m.act, day) } }
            }
            .id(m.act)
        case nil: EmptyView()
        }
    }

    /// An answer to the open question: it goes, and what was asked for is done. The second of two quick taps finds no
    /// question any more (false: nothing was done).
    @discardableResult
    static func answer(_ kept: Binding<ProgressKept>, _ act: () -> Void) -> Bool {
        guard kept.wrappedValue.ask != nil else { return false }
        kept.wrappedValue.ask = nil
        act()
        return true
    }
}

/// The iPhone's own calendar on a card, up to the last day a log can be moved to.
struct ProgressMoveView: View {
    let move: ProgressLog.Move
    let edge: CGFloat
    /// nil: stays where it is.
    let answer: (ProgressDay?) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var date: Date
    @State private var shown = false

    init(move: ProgressLog.Move, edge: CGFloat, answer: @escaping (ProgressDay?) -> Void) {
        self.move = move
        self.edge = edge
        self.answer = answer
        // a log dated ahead begins on the last day it may go to: the calendar offers every day up to the one it stands on
        _date = State(initialValue: Self.date(min(move.day, move.max)))
    }

    /// A day's noon where the iPhone is, and back.
    static func date(_ day: ProgressDay, zone: TimeZone = .current) -> Date {
        calendar(zone).date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)) ?? Date()
    }

    static func day(_ date: Date, zone: TimeZone = .current) -> ProgressDay {
        let c = calendar(zone).dateComponents([.year, .month, .day], from: date)
        return ProgressDay(String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)) ?? ProgressDay(number: 0)
    }

    private static func calendar(_ zone: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        // as the month card's weeks
        c.firstWeekday = 2
        return c
    }

    var body: some View {
        let p = OverlayPaint(t.flavor), chosen = Self.day(date)
        GeometryReader { g in
            let wide = min(t.px(360), g.size.width - 32)
            ZStack {
                Color(rgba: p.dim).accessibilityHidden(true)
                card(p, narrow: g.size.width < 360, days: wide - 32, chosen)
                    .frame(width: wide)
                    .frame(maxHeight: max(0, g.size.height - 2 * (edge + 16)))
                    .scaleEffect(shown || still ? 1 : 1.12)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.25)) { shown = true } }
    }

    private func card(_ p: OverlayPaint, narrow: Bool, days: CGFloat, _ chosen: ProgressDay) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.px(34), style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: "Move to another day").settingsText(17, line: 22, weight: 600, em: -0.012, t).foregroundStyle(t.color(.text))
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 10).padding(.bottom, t.px(4))
            ViewThatFits(in: .vertical) {
                if !narrow { picker(.inline, max(0, days)) }
                // the wheel is as wide as it is: on a narrower card it stands smaller
                let k = min(1, max(0, days) / ProgressDayPicker.wheel.width)
                picker(.wheels, ProgressDayPicker.wheel.width)
                    .scaleEffect(k)
                    .frame(width: days, height: ProgressDayPicker.wheel.height * k)
            }
            HStack(spacing: 8) {
                button("Cancel", 500, t.color(.text), Color(rgba: p.quiet)) { answer(nil) }
                button("Move", 600, t.color(.onAccent), t.color(.accent)) { answer(chosen) }
                    .disabled(chosen == move.day)
                    .opacity(chosen == move.day ? 0.4 : 1)
            }
            .padding(.top, t.px(12))
        }
        .padding(.top, t.px(22)).padding([.horizontal, .bottom], 16)
        .background(shape.fill(Color(rgba: p.card)).shadow(color: .black.opacity(0.2), radius: 30, y: 20))
        .overlay(shape.strokeBorder(t.color(.border), lineWidth: 0.5))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { answer(nil) }
    }

    private func picker(_ style: UIDatePickerStyle, _ width: CGFloat) -> some View {
        ProgressDayPicker(date: $date, last: Self.date(move.max), calendar: Self.calendar(.current), style: style, width: width)
    }

    private func button(_ word: String, _ weight: Int, _ ink: Color, _ fill: Color, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(verbatim: word).settingsText(17, line: 22, weight: weight, em: -0.012, t).foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: t.px(48))
                .background(Capsule().fill(fill)).contentShape(Capsule())
        }
        .buttonStyle(PressDim())
    }
}

/// UIKit's date picker, `width` wide and as high as it asks to be. SwiftUI's own gives the calendar more: its weeks then stand
/// further apart until the first tap on a day, which brings them back to their own height, and the day under the finger is
/// another one.
struct ProgressDayPicker: UIViewRepresentable {
    @Binding var date: Date
    let last: Date
    let calendar: Calendar
    let style: UIDatePickerStyle
    let width: CGFloat
    @Environment(\.roomTheme) private var t

    /// The wheel's own size.
    static let wheel = CGSize(width: 320, height: 216)

    func makeUIView(context: Context) -> UIDatePicker {
        let p = UIDatePicker()
        p.datePickerMode = .date
        p.preferredDatePickerStyle = style
        p.calendar = calendar
        p.timeZone = calendar.timeZone
        p.locale = Locale(identifier: "en_US")
        p.maximumDate = last
        p.date = date
        p.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        return p
    }

    func updateUIView(_ p: UIDatePicker, context: Context) {
        context.coordinator.parent = self
        if p.overrideUserInterfaceStyle != t.interfaceStyle { p.overrideUserInterfaceStyle = t.interfaceStyle }
        p.tintColor = t.uiColor(.accent)
        if p.date != date { p.date = date }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView p: UIDatePicker, context: Context) -> CGSize? {
        guard style == .inline else { return Self.wheel }
        return CGSize(width: width, height: p.systemLayoutSizeFitting(CGSize(width: width, height: 0), withHorizontalFittingPriority: .required,
                                                                     verticalFittingPriority: .fittingSizeLevel).height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject {
        var parent: ProgressDayPicker
        init(parent: ProgressDayPicker) { self.parent = parent }
        @objc func changed(_ p: UIDatePicker) { parent.date = p.date }
    }
}
#endif
