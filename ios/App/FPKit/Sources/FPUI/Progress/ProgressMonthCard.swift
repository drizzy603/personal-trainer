#if os(iOS)
import SwiftUI
import FPCore

/// The month: what each day held, by colour. A day with a log opens it; the arrows and a swipe go to another month; two
/// days can be picked to compare.
struct ProgressMonthCard: View {
    let block: ProgressMonths
    @Binding var kept: ProgressKept
    let today: ProgressDay?
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    private var at: Int { kept.month(in: block) }
    private var month: ProgressMonths.Month { block.months[at] }

    var body: some View {
        let m = month
        ProgressCard {
            VStack(alignment: .leading, spacing: 0) {
                head(m)
                if kept.picking { picking } else { count(m) }
                VStack(spacing: 0) {
                    weekdays
                    days(m).id(m.id).transition(.opacity)
                }
                .contentShape(Rectangle())
                .modifier(ProgressSideways(go: go))
                legend.padding(.top, t.px(14))
                facts(m)
                if !kept.picking { buttons(m) }
            }
            .padding(EdgeInsets(top: t.px(12), leading: 16, bottom: t.px(16), trailing: 16))
        }
    }

    private func go(_ step: Int) {
        var k = kept
        guard let id = k.page(block, by: step) else { return }
        withAnimation(.easeOut(duration: 0.15)) { kept = k }
        actions.page(id)
    }

    // MARK: Over the days

    private func head(_ m: ProgressMonths.Month) -> some View {
        func word(_ s: String, _ weight: Int, _ ink: ColorToken) -> some View {
            Text(verbatim: s).settingsText(22, line: 28, weight: weight, em: -0.02, t).foregroundStyle(t.color(ink))
        }
        return HStack(spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: t.px(5)) { word(m.name, 600, .text); word(m.year, t.rowWeight, .muted) }.fixedSize()
                VStack(alignment: .leading, spacing: 0) { word(m.name, 600, .text); word(m.year, t.rowWeight, .muted) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(m.name) \(m.year)"))
            .accessibilityAddTraits(.isHeader)
            ProgressRoundButton(symbol: "chevron.left", spoken: "Previous month", enabled: at > 0) { go(-1) }
            ProgressRoundButton(symbol: "chevron.right", spoken: "Next month", enabled: at < block.months.count - 1) { go(1) }
                .padding(.trailing, -4)
        }
        .frame(minHeight: max(44, t.px(44)))
    }

    private func count(_ m: ProgressMonths.Month) -> some View {
        let paper = t.flavor == .paper
        let font = FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 830, size: t.px(paper ? 56 : 52))
        return HStack(alignment: .firstTextBaseline, spacing: t.px(9)) {
            Text(verbatim: m.big).font(Font(font)).tracking(paper ? 0 : t.px(-2.6)).cssLineHeight(t.px(62), font: font)
                .foregroundStyle(t.color(.text)).lineLimit(1).fixedSize()
            Text(verbatim: m.words).settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
        }
        .frame(minHeight: t.px(62))
        .accessibilityElement(children: .combine)
    }

    private var picking: some View {
        SettingsRowLayout(gap: t.px(12), line: t.px(4)) {
            Text(verbatim: (kept.picks?.count == 1 ? block.compare?.second : block.compare?.first) ?? "")
                .settingsText(22, line: 28, weight: 600, em: -0.02, t)
                .foregroundStyle(t.color(.text))
                .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
            ProgressPillButton(text: block.compare?.cancel ?? "Cancel") { kept.picks = nil }
                .layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
        }
        .frame(minHeight: t.px(62))
    }

    // MARK: The days

    private var weekdays: some View {
        HStack(spacing: 6) {
            ForEach(Array("MTWTFSS".enumerated()), id: \.offset) { _, c in
                Text(verbatim: String(c)).settingsText(12, line: 16, weight: 500, em: 0, t).foregroundStyle(t.color(.muted)).frame(maxWidth: .infinity)
            }
        }
        .padding(.top, t.px(8)).padding(.bottom, t.px(6))
        .accessibilityHidden(true)
    }

    private func days(_ m: ProgressMonths.Month) -> some View {
        let lead = m.first.weekday
        return VStack(spacing: 6) {
            ForEach(0..<(lead + m.days.count + 6) / 7, id: \.self) { week in
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { col in
                        let i = week * 7 + col - lead
                        if m.days.indices.contains(i) { day(m.day(i), m.days[i]) } else { Color.clear.frame(height: t.px(46)) }
                    }
                }
            }
        }
    }

    @ViewBuilder private func day(_ day: ProgressDay, _ kinds: ProgressKinds) -> some View {
        let isToday = day == today
        let ahead = kinds.isEmpty && (today.map { day > $0 } ?? false)
        let can = kept.picking ? kept.canPick(day, in: block) : !ahead
        let picked = kept.picks?.contains(day) ?? false
        let look = ProgressDayLook(day: day.day, kinds: kinds, ahead: ahead, today: isToday, picked: picked)
        if ahead {
            look.accessibilityHidden(true)
        } else {
            Button { press(day, kinds) } label: { look }
                .buttonStyle(ProgressDayPress())
                .disabled(!can)
                // one that shares no kind with the first pick
                .opacity(kept.picking && !can && !kinds.isEmpty ? 0.3 : 1)
                .accessibilityLabel(Text(verbatim: spoken(day, kinds)))
                .accessibilityAddTraits(picked ? .isSelected : [])
        }
    }

    func spoken(_ day: ProgressDay, _ kinds: ProgressKinds) -> String {
        let words = kinds.each.map { k in ProgressWords.small(block.legend.first { $0.kind == k }?.words ?? (k == .workout ? "workout" : k == .run ? "run" : "activity")) }
        return [day.words(today: today), day == today ? "today" : nil, words.isEmpty ? "nothing logged" : ProgressWords.list(words)].compactMap { $0 }.joined(separator: ", ")
    }

    private func press(_ day: ProgressDay, _ kinds: ProgressKinds) {
        if kept.picking {
            var k = kept
            let pair = k.pick(day, in: block)
            kept = k
            if let pair { actions.compare(pair.a, pair.b) }
        } else if kinds.isEmpty {
            actions.say("\(block.empty) \(day.words(today: today))")
        } else {
            actions.press(.page("day:" + day.iso))
        }
    }

    // MARK: Under the days

    private var legend: some View {
        let each = ForEach(Array(block.legend.enumerated()), id: \.offset) { _, l in
            HStack(spacing: t.px(7)) {
                RoundedRectangle(cornerRadius: t.px(4), style: .continuous).fill(ProgressPaint.kind(l.kind, t)).frame(width: t.px(11), height: t.px(11))
                Text(verbatim: l.words).settingsText(13, line: 18, weight: 400, em: -0.003, t).foregroundStyle(t.color(.lite))
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: t.px(18)) { each }.fixedSize()
            HStack(spacing: t.px(12)) { each }.fixedSize()
            VStack(alignment: .leading, spacing: t.px(4)) { each }
        }
        // every day says its kinds itself
        .accessibilityHidden(true)
    }

    @ViewBuilder private func facts(_ m: ProgressMonths.Month) -> some View {
        if m.facts.contains(where: { $0 != nil }) {
            VStack(alignment: .leading, spacing: 0) {
                ProgressPaint(t).line.frame(height: 0.6)
                ViewThatFits(in: .horizontal) {
                    columns(m, 22)
                    columns(m, 19)
                    VStack(alignment: .leading, spacing: t.px(8)) {
                        ForEach(Array(m.facts.compactMap { $0 }.enumerated()), id: \.offset) { _, f in ProgressFactView(fact: f, quietUnit: true) }
                    }
                }
                .padding(.top, t.px(14))
            }
            .padding(.top, t.px(14))
        }
    }

    /// Three places, one of which can be empty: a figure stays where it was in the month before.
    private func columns(_ m: ProgressMonths.Month, _ size: CGFloat) -> some View {
        ProgressColumns(shares: m.facts.count == 3 ? [3, 2, 2] : m.facts.map { _ in 1 }, gap: 6) {
            ForEach(Array(m.facts.enumerated()), id: \.offset) { _, f in
                if let f { ProgressFactView(fact: f, quietUnit: true, size: size) } else { Color.clear.frame(width: 0, height: 0) }
            }
        }
    }

    @ViewBuilder private func buttons(_ m: ProgressMonths.Month) -> some View {
        if block.compare != nil || m.share != nil {
            ProgressButtons(titles: [block.compare?.title, m.share == nil ? nil : block.shareTitle].compactMap { $0 }) { i in
                if i == 0, block.compare != nil { kept.picks = [] } else if let share = m.share { actions.press(share) }
            }
            .padding(.top, t.px(16))
        }
    }
}

/// A finger that goes to the side (`ProgressMonthPan`) turns the page: a month, an exercise, a day. The native tabs run on
/// iOS 26 and later; below 18 the package's pages have their buttons alone.
struct ProgressSideways: ViewModifier {
    /// There is a page that way: +1 the next one, -1 the one before. Where there is none the drag is somebody else's.
    var there: (Int) -> Bool = { _ in true }
    /// A drag that begins this near the screen's left edge is the way back's.
    var edge: CGFloat = 0
    let go: (Int) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) { content.gesture(ProgressMonthPan(there: there, edge: edge, go: go)) } else { content }
    }
}

/// A finger that goes to the side over the days: to the other month. UIKit's pan, which can say no before it begins: a
/// drag that goes up or down is the list's, over the days as over the rows. (SwiftUI's own drag took the finger after a
/// few points, whichever way they went, and the list then stood still.) Once it has begun the day under it is no press.
@available(iOS 18.0, *)
struct ProgressMonthPan: UIGestureRecognizerRepresentable {
    var there: (Int) -> Bool = { _ in true }
    var edge: CGFloat = 0
    let go: (Int) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> ProgressMonthSwipe { ProgressMonthSwipe(there: there, edge: edge) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let g = UIPanGestureRecognizer()
        g.maximumNumberOfTouches = 1
        g.delegate = context.coordinator
        return g
    }

    func updateUIGestureRecognizer(_ g: UIPanGestureRecognizer, context: Context) { context.coordinator.there = there }

    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) {
        if g.state == .ended, let step = ProgressMonthSwipe.step(g.translation(in: g.view)), there(step) { go(step) }
    }
}

/// Which drags are the month's, and where they go.
final class ProgressMonthSwipe: NSObject, UIGestureRecognizerDelegate {
    var there: (Int) -> Bool
    private let edge: CGFloat

    init(there: @escaping (Int) -> Bool = { _ in true }, edge: CGFloat = 0) {
        self.there = there
        self.edge = edge
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool { edge == 0 || touch.location(in: nil).x >= edge }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let v = (g as? UIPanGestureRecognizer)?.velocity(in: g.view) else { return false }
        return abs(v.x) > 1.5 * abs(v.y) && there(v.x < 0 ? 1 : -1)
    }

    /// On a page of a stack iOS 26 takes a drag to the right anywhere as the way back: only where there is no page before.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        guard #available(iOS 26.0, *) else { return false }
        var up: UIResponder? = g.view
        while let u = up { if let stack = u as? UINavigationController { return other === stack.interactiveContentPopGestureRecognizer }; up = u.next }
        return false
    }

    /// A row under the finger that goes to the side itself has the first word.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        guard let list = other.view as? UIScrollView, other === list.panGestureRecognizer else { return false }
        return list.contentSize.width > list.bounds.width
    }

    /// The months to go, for a finger that has moved this far: nil after a nudge, and for one that turned up or down.
    static func step(_ d: CGPoint) -> Int? { abs(d.x) > 44 && abs(d.x) > abs(d.y) ? (d.x < 0 ? 1 : -1) : nil }
}

/// Quiet buttons side by side, or one under the other when a word would not stand on one line.
struct ProgressButtons: View {
    let titles: [String]
    let act: (Int) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        let font = t.uiFont(.body, 15, 560)
        let each = ForEach(Array(titles.enumerated()), id: \.offset) { i, title in
            ProgressQuietButton(title: title) { act(i) }
                .layoutValue(key: ProgressColumns.Need.self, value: ProgressWords.width(title, font) + 2 * t.px(12))
        }
        ViewThatFits(in: .horizontal) {
            ProgressColumns(shares: titles.map { _ in 1 }, gap: 8) { each }
            VStack(spacing: 8) { each }
        }
    }
}

/// A day as it is drawn.
struct ProgressDayLook: View {
    let day: Int
    let kinds: ProgressKinds
    let ahead: Bool
    let today: Bool
    let picked: Bool
    @Environment(\.roomTheme) private var t

    var body: some View {
        let high = t.px(46)
        // seven columns on a narrow phone with large text are thinner than the drawn corners and number
        GeometryReader { g in look(g.size.width, high) }
            .frame(height: high)
            // the gap round a day is the day's: the targets meet. Seven of 44 points stand side by side from 366 on; at 320
            // a day takes a touch 37 wide and 52 high
            .contentShape(Rectangle().inset(by: -3))
    }

    /// How far a day's ring reaches in: today's, and the one of a day picked to compare with the gap inside it.
    static func ring(today: Bool, picked: Bool) -> CGFloat { picked ? 5 : today ? 2 : 0 }

    /// The number of a day with several kinds: in the corner over the first line, never under the day's ring, as large as
    /// there is room.
    static func corner(_ width: CGFloat, _ high: CGFloat, kinds: Int, ring: CGFloat, _ t: RoomTheme) -> (size: CGFloat, lead: CGFloat) {
        let size = t.px(t.flavor == .paper ? 14 : 13), line = ProgressSlice.lines(kinds).first ?? 1, least = max(3, ring)
        // two digits are 1.15 of their size wide and end 1.05 of it under their top
        func most(_ lead: CGFloat) -> CGFloat { (width * (line - 3 / high) - lead) / (1.15 + 1.05 * width / high) }
        return size <= most(t.px(6)) ? (size, t.px(6)) : (min(size, most(least)), least)
    }

    private func look(_ width: CGFloat, _ high: CGFloat) -> some View {
        let p = ProgressPaint(t), each = kinds.each, split = each.count > 1, lines = ProgressSlice.lines(each.count)
        let shape = RoundedRectangle(cornerRadius: min(t.px(13), width * 0.32), style: .continuous)
        let mark = Self.corner(width, high, kinds: each.count, ring: Self.ring(today: today, picked: picked), t)
        return ZStack(alignment: split ? .topLeading : .center) {
            if split {
                p.card
                ForEach(each.indices, id: \.self) { i in
                    ProgressSlice(from: i > 0 ? lines[i - 1] : 0, to: i < lines.count ? lines[i] : 2).fill(ProgressPaint.kind(each[i], t))
                }
            } else if let k = each.first {
                ProgressPaint.kind(k, t)
            } else if !ahead {
                p.rest
            }
            Text(verbatim: String(day))
                .font(Font(t.uiFont(.body, split ? mark.size / t.scale : 15, today ? 700 : each.isEmpty ? 500 : 600, tabular: true)))
                .tracking(t.tracking(em: split ? -0.03 : -0.01, of: 15))
                .foregroundStyle(each.isEmpty ? t.color(today || ahead ? .text : .muted) : p.onKind)
                .opacity(ahead ? 0.45 : 1)
                .lineLimit(1).fixedSize()
                .padding(split ? EdgeInsets(top: mark.lead * 2 / 3, leading: mark.lead, bottom: 0, trailing: 0) : EdgeInsets())
        }
        .frame(width: width, height: high)
        .clipShape(shape)
        .overlay {
            if picked {
                shape.inset(by: 1.5).stroke(t.color(.text), lineWidth: 3)
                shape.inset(by: 4).stroke(p.card, lineWidth: 2)
            } else if today {
                shape.inset(by: 1).stroke(t.color(.text), lineWidth: 2)
            }
        }
    }
}

/// One kind's part of a day with several: what lies between two lines that run as the diagonal from the lower left corner
/// to the upper right one, up to a hair of the card's colour along each. A line's place is 0 at the upper left corner, 1 on
/// the diagonal and 2 at the lower right corner.
struct ProgressSlice: Shape {
    let from: CGFloat
    let to: CGFloat

    /// The lines between the kinds of a day: each kind has the same share of it.
    static func lines(_ kinds: Int) -> [CGFloat] {
        let third = (2.0 / 3).squareRoot()
        return kinds == 2 ? [1] : kinds == 3 ? [third, 2 - third] : []
    }

    func path(in r: CGRect) -> Path {
        // each part ends 0.65 short of its lines
        let hair = 0.65 * hypot(r.width, r.height) / (r.width * r.height)
        let a = from > 0 ? from + hair : 0, b = to < 2 ? to - hair : 2
        /// Where a line meets the upper or the right edge, and where the left or the lower one.
        func upper(_ c: CGFloat) -> CGPoint { CGPoint(x: r.minX + min(c, 1) * r.width, y: r.minY + max(c - 1, 0) * r.height) }
        func lower(_ c: CGFloat) -> CGPoint { CGPoint(x: r.minX + max(c - 1, 0) * r.width, y: r.minY + min(c, 1) * r.height) }
        return Path { p in
            p.move(to: upper(a))
            if a < 1, b > 1 { p.addLine(to: CGPoint(x: r.maxX, y: r.minY)) }
            p.addLine(to: upper(b))
            p.addLine(to: lower(b))
            if a < 1, b > 1 { p.addLine(to: CGPoint(x: r.minX, y: r.maxY)) }
            p.addLine(to: lower(a))
            p.closeSubpath()
        }
    }
}

private struct ProgressDayPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.brightness(configuration.isPressed ? -0.12 : 0)
    }
}
#endif
