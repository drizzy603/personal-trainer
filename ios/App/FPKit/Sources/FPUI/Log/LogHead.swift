#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What stands over a page of the native Log: the title and its line, the places, the week.

/// The title, the date and the week, and the way back to today. As high as the highest of its place's pages, so that
/// nothing under it moves when a day is turned; the room a shorter one leaves is over it, and its last line stands where
/// every day's does.
struct LogHead: View {
    let place: LogModel.Place
    let page: ProgressPage
    let press: (ProgressTap) -> Void
    /// Back to today.
    let back: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ForEach(Array(place.pages.enumerated()), id: \.offset) { _, other in
                if other.key != page.key { words(other).hidden() }
            }
            words(page)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func words(_ page: ProgressPage) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                beside(page, page.back)
                // on a narrow phone, or in large text, its one word that says where to
                if page.back != nil {
                    beside(page, "Today")
                    // a little smaller rather than a line more, which every other day of the week would stand under too
                    beside(page, "Today", least: 0.8)
                }
                VStack(alignment: .leading, spacing: 0) {
                    LogTitle(text: page.title)
                    today(page, page.back).padding(.horizontal, t.px(20)).padding(.bottom, t.px(16))
                }
            }
            if let line = page.line { self.line(line).padding(.top, t.px(-11)).padding(.bottom, t.px(14)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `least`: the share of its size the title may go down to.
    private func beside(_ page: ProgressPage, _ word: String?, least: CGFloat = 1) -> some View {
        let paper = t.flavor == .paper, font = FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 800, size: t.px(paper ? 44 : 37))
        let wide = ProgressWords.width(paper ? page.title.uppercased() : page.title, font, tracking: paper ? 0 : t.px(-1.6))
        return HStack(alignment: .top, spacing: 0) {
            // its own edge is not needed beside the way back
            Group {
                if least < 1 {
                    SettingsLargeTitle(text: page.title).lineLimit(1).minimumScaleFactor(least * 0.95).frame(idealWidth: wide * least + t.px(40), maxWidth: wide + t.px(40), alignment: .leading)
                } else {
                    SettingsLargeTitle(text: page.title).fixedSize()
                }
            }
            .padding(.trailing, word == nil ? 0 : t.px(-12))
            if word != nil {
                Spacer(minLength: 0)
                today(page, word).padding(.trailing, t.px(16)).padding(.top, t.px(20))
            }
        }
    }

    @ViewBuilder private func today(_ page: ProgressPage, _ word: String?) -> some View {
        if let word { ProgressPillButton(text: word, act: back).accessibilityLabel(Text(verbatim: page.back ?? word)) }
    }

    /// The date and the week side by side; the short date where the long one leaves the week no room; else one under the other.
    private func line(_ line: ProgressPage.Line) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { date(line.text + (line.more == nil ? "" : ", "), line.text).fixedSize(); week(line) }
            if line.more != nil { HStack(spacing: 0) { date(line.short + ", ", line.text).fixedSize(); week(line) } }
            VStack(alignment: .leading, spacing: 0) { date(line.text, line.text).padding(.trailing, line.more == nil ? 0 : t.px(16)); week(line) }
        }
        // the week's button goes 16 on
        .padding(.leading, t.px(20)).padding(.trailing, t.px(line.more == nil ? 20 : 4))
    }

    private func date(_ text: String, _ said: String) -> some View {
        Text(verbatim: text).settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
            .accessibilityLabel(Text(verbatim: said))
    }

    /// Its press area is 44 high, half of it over and under the line.
    @ViewBuilder private func week(_ line: ProgressPage.Line) -> some View {
        if let more = line.more {
            Button { press(more.tap) } label: {
                HStack(spacing: t.px(4)) {
                    Text(verbatim: more.text).settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                    Image(systemName: "chevron.right").font(.system(size: t.px(10.5), weight: .semibold)).foregroundStyle(t.color(.muted))
                }
                .frame(minHeight: max(44, t.px(44)))
                .padding(.trailing, t.px(16))
                .contentShape(Rectangle())
            }
            .buttonStyle(PressDim(opacity: 0.6))
            .accessibilityLabel(Text(verbatim: more.text))
            .padding(.vertical, (t.px(21) - max(44, t.px(44))) / 2)
        }
    }
}

/// A title of more lines than one: they stand as close as the page's own headline (.94 of its size), which no line of
/// text here allows, both faces' lines being taller than that. So it is laid out word by word.
struct LogTitle: View {
    let text: String
    @Environment(\.roomTheme) private var t

    var body: some View {
        let paper = t.flavor == .paper, size = t.px(paper ? 44 : 37), kern = paper ? 0 : t.px(-1.6)
        let font = FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 800, size: size)
        FlowLayout(spacing: ProgressWords.width(" ", font, tracking: kern), lineSpacing: size * 0.94 - font.lineHeight) {
            ForEach(Array((paper ? text.uppercased() : text).split(separator: " ").enumerated()), id: \.offset) { _, word in
                Text(verbatim: String(word)).font(Font(font)).tracking(kern).lineLimit(1).minimumScaleFactor(0.5)
            }
        }
        .foregroundStyle(t.color(.text))
        // one line stands where the settings' title does
        .padding(.vertical, (t.px(46) - font.lineHeight) / 2)
        .padding(EdgeInsets(top: t.px(18), leading: t.px(20), bottom: t.px(16), trailing: t.px(20)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - The places

struct LogPlaces: View {
    let places: [LogModel.Place]
    let chosen: String
    let choose: (String) -> Void

    var body: some View { LogSegments(items: places.map { .init(id: $0.id, name: $0.name, spoken: $0.spoken) }, chosen: chosen, label: "Places", choose: choose) }
}

/// A few things side by side in one control, one of them chosen (the places; the days of a programme). Each is as wide as the
/// others while every name fits; else as wide as its name asks; in two lines where they would not stand in one.
struct LogSegments: View {
    struct Item: Equatable {
        let id: String
        let name: String
        let spoken: String
        /// A dot under its name: the one it is today.
        var dot = false
    }

    let items: [Item]
    let chosen: String
    /// What VoiceOver calls all of it.
    let label: String
    let choose: (String) -> Void
    @Environment(\.roomTheme) private var t
    @Namespace private var thumb

    var body: some View {
        let seg = ProgressPaint.seg(t)
        LogPlacesLayout(high: max(44, t.px(44))) {
            ForEach(items, id: \.id) { p in
                let on = p.id == chosen
                Button { choose(p.id) } label: {
                    Group {
                        if p.name == "+" {
                            Image(systemName: "plus").font(.system(size: t.px(17), weight: .medium))
                        } else {
                            Text(verbatim: p.name).settingsText(15.5, line: 21, weight: on ? 600 : 500, em: t.rowTracking, t).lineLimit(1).fixedSize()
                        }
                    }
                    .foregroundStyle(t.color(on ? .text : .muted))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .bottom) { if p.dot { Circle().fill(t.color(.accent)).frame(width: t.px(5), height: t.px(5)).padding(.bottom, t.px(5)) } }
                    .background {
                        if on {
                            RoundedRectangle(cornerRadius: t.px(19), style: .circular).fill(seg.thumb)
                                .shadow(color: .black.opacity(0.14), radius: 2.5, y: 1)
                                .matchedGeometryEffect(id: "thumb", in: thumb)
                                .padding(3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressDim(opacity: on ? 1 : 0.6))
                .accessibilityLabel(Text(verbatim: p.spoken))
                .accessibilityAddTraits(on ? .isSelected : [])
                .layoutValue(key: LogPlacesLayout.Need.self, value: p.name == "+" ? t.px(40) : LogFit.line(p.name, 15.5, 600, t.rowTracking, t) + t.px(20))
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: chosen)
        .background(RoundedRectangle(cornerRadius: t.px(22), style: .circular).fill(seg.ground))
        .padding(.horizontal, t.px(16))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .accessibilityLabel(Text(verbatim: label))
    }
}

struct LogPlacesLayout: Layout {
    struct Need: LayoutValueKey { static let defaultValue: CGFloat = 0 }
    let high: CGFloat

    /// The widths of each line.
    static func lines(_ needs: [CGFloat], _ width: CGFloat) -> [[CGFloat]] {
        let n = needs.count, inner = width
        guard n > 0 else { return [] }
        if (needs.max() ?? 0) * CGFloat(n) <= inner { return [needs.map { _ in inner / CGFloat(n) }] }
        let sum = needs.reduce(0, +)
        if sum <= inner || n < 3 { return [needs.map { $0 * min(1, inner / sum) + max(0, inner - sum) / CGFloat(n) }] }
        let half = (n + 1) / 2
        return lines(Array(needs[..<half]), width) + lines(Array(needs[half...]), width)
    }

    private func width(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGFloat {
        proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? subviews.map { $0[Need.self] }.reduce(0, +)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = width(proposal, subviews)
        return CGSize(width: w, height: high * CGFloat(Self.lines(subviews.map { $0[Need.self] }, w).count))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var i = 0, y = bounds.minY
        for line in Self.lines(subviews.map({ $0[Need.self] }), bounds.width) {
            var x = bounds.minX
            for w in line {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: w, height: high))
                x += w
                i += 1
            }
            y += high
        }
    }
}

// MARK: - The week

/// Monday to Sunday: today filled, the day on the glass ringed, a day with something logged ticked.
struct LogStrip: View {
    let days: [LogModel.Day]
    /// The day on the glass.
    let shown: String
    let choose: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        LogSides(narrow: t.px(4), wide: t.px(9)) {
            ProgressColumns(shares: days.map { _ in 1 }, gap: 0) {
                ForEach(Array(days.enumerated()), id: \.element.id) { i, day in
                    Button { choose(day.id) } label: { LogDayLook(day: day, shown: day.id == shown) }
                        .buttonStyle(PressDim(opacity: 0.55))
                        .settingsSpoken(day.spoken, selected: day.id == shown, enabled: true) { choose(day.id) }
                        .layoutValue(key: ProgressColumns.Need.self, value: 0)
                        // its tick over the next day's disc, a ticked one's too
                        .zIndex(day.done ? Double(days.count - i) : 0)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: "This week"))
    }
}

/// The room at the week's sides: less on a phone of 345 points and under, where seven days are a finger wide only so.
struct LogSides: Layout {
    let narrow: CGFloat
    let wide: CGFloat

    func side(_ width: CGFloat) -> CGFloat { width <= 345 ? narrow : wide }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let v = subviews.first else { return .zero }
        guard let width = proposal.width, width.isFinite else {
            let own = v.sizeThatFits(proposal)
            return CGSize(width: own.width + 2 * wide, height: own.height)
        }
        return CGSize(width: width, height: v.sizeThatFits(ProposedViewSize(width: max(0, width - 2 * side(width)), height: proposal.height)).height)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let s = side(b.width)
        subviews.first?.place(at: CGPoint(x: b.minX + s, y: b.minY), proposal: ProposedViewSize(width: max(0, b.width - 2 * s), height: b.height))
    }
}

struct LogDayLook: View {
    let day: LogModel.Day
    let shown: Bool
    @Environment(\.roomTheme) private var t

    /// Nothing is asked of it.
    private var idle: Bool { (day.rest || day.out) && !day.done }

    var body: some View {
        VStack(spacing: 0) {
            small(day.dow, day.today ? 700 : 500, day.today ? .text : .muted)
            GeometryReader { g in number(Self.fit(g.size.width, t)).frame(width: g.size.width, height: g.size.height) }
                .frame(height: min(t.px(36), 40))
                .padding(.top, t.px(2)).padding(.bottom, t.px(4))
            small(day.word, shown || day.today ? 700 : idle ? 500 : 600, shown || day.today || !idle ? .text : .muted)
                .strikethrough(day.out, color: t.color(.muted))
        }
        .padding(.bottom, t.px(4))
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// The seven words stand beside each other: one too long for its column is drawn smaller, never cut.
    private func small(_ text: String, _ weight: Int, _ ink: ColorToken) -> some View {
        Text(verbatim: text).settingsText(12, line: 16, weight: weight, em: -0.01, t).foregroundStyle(t.color(ink)).lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 2)
    }

    /// The share of its size a day's number, its disc and its tick have in a column this wide: all of it while the tick,
    /// which stands out to the right, ends before the next day's number begins. In large text on a narrow phone the
    /// number grows no further than that.
    static func fit(_ column: CGFloat, _ t: RoomTheme) -> CGFloat {
        let reach = min(t.px(36), 40) / 2 + t.px(10), number = LogFit.line("88", 18, 700, -0.03, t) / 2
        // the tick's rim of 2, and a little air
        return min(1, max(0.5, (column - 3.5) / (reach + number)))
    }

    /// `z`: the share of its size it has (`fit`).
    private func number(_ z: CGFloat) -> some View {
        let paper = t.flavor == .paper, p = ProgressPaint(t), disc = min(t.px(36), 40) * z
        return Text(verbatim: day.num)
            .settingsText(18 * z, line: 20 * z, weight: day.today ? 700 : idle ? 500 : 600, em: -0.03, t)
            .foregroundStyle(day.today ? t.color(paper ? .onAccent : .bg) : t.color(idle && !shown ? .muted : .text))
            .lineLimit(1).minimumScaleFactor(0.7)
            // seven of them stand beside each other in large text too
            .frame(width: disc, height: disc)
            .background { if day.today { Circle().fill(t.color(paper ? .accent : .text)) } }
            .overlay { if shown, !day.today { Circle().strokeBorder(t.color(.text), lineWidth: 2) } }
            .overlay(alignment: .bottomTrailing) {
                if day.done {
                    Circle().fill(p.tag).overlay { Image(systemName: "checkmark").font(.system(size: t.px(7.5) * z, weight: .heavy)).foregroundStyle(p.tagInk) }
                        .frame(width: t.px(15) * z, height: t.px(15) * z)
                        .background(Circle().fill(t.color(.bg)).padding(-2))
                        .offset(x: t.px(10) * z, y: t.px(-3) * z)
                }
            }
    }
}
#endif
