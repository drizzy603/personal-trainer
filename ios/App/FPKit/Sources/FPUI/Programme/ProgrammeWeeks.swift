#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The weeks of the programme as bars (build 69), over the page they turn: each as high as the day on the glass is heavy in it,
/// the week on the glass in the accent, a dot under the week it is. A finger runs along them, and each week it comes over is
/// there at once.
struct ProgrammeWeeks: View {
    let plan: ProgrammePlan
    /// The day on the glass, by its id.
    let day: String
    /// The week on the glass, from 1.
    let week: Int
    let choose: (Int) -> Void
    @Environment(\.roomTheme) private var t

    /// Its height, and what is left free at each side, at the standard text size.
    static let high: CGFloat = 70, side: CGFloat = 17
    /// A touch this near to the screen's left edge is the way back's.
    static let edge: CGFloat = 24

    /// The week under a finger, from 1, and past the ends the last one there.
    static func week(at x: CGFloat, of weeks: Int, width: CGFloat) -> Int { max(1, min(weeks, Int((x / (width / CGFloat(max(1, weeks)))).rounded(.down)) + 1)) }

    /// The weeks whose numbers stand under their bars: each while there is room for it, else every second, third …; the one on
    /// the glass and the one it is always, and none so near to them that the two would touch.
    static func numbered(_ weeks: Int, step: CGFloat, least: CGFloat, always: [Int]) -> [Int] {
        let every = step > 0 ? max(1, Int((least / step).rounded(.up))) : weeks
        return (1...max(1, weeks)).filter { n in always.contains(n) || (n - 1) % every == 0 && !always.contains { abs($0 - n) < every } }
    }

    var body: some View {
        GeometryReader { g in
            Canvas { ctx, size in draw(&ctx, size) }
                .overlay {
                    ProgressFinger(edge: Self.edge) { x in
                        guard let x else { return }
                        let to = Self.week(at: x - t.px(Self.side), of: plan.weeks.count, width: g.size.width - 2 * t.px(Self.side))
                        if to != week { choose(to) }
                    }
                }
        }
        .frame(height: t.px(Self.high))
        .sensoryFeedback(.selection, trigger: week)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Week"))
        .accessibilityValue(Text(verbatim: spoken))
        .accessibilityAdjustableAction { way in
            let to = way == .increment ? week + 1 : week - 1
            if plan.week(to) != nil { choose(to) }
        }
    }

    /// "Week 4 of 12, a lighter week".
    var spoken: String {
        let w = plan.week(week)
        return [plan.name(week), week == plan.now ? ProgressWords.small(plan.here) : w?.gone == true ? "over" : nil, w?.say.map(ProgressWords.small)].compactMap { $0 }.joined(separator: ", ")
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let n = plan.weeks.count, step = (size.width - 2 * t.px(Self.side)) / CGFloat(max(1, n)), foot = size.height - t.px(22)
        let ink = t.color(.text), accent = t.color(.accent)
        for (i, high) in plan.bars(day, light: 12, least: 22, most: 44).enumerated() {
            let w = plan.weeks[i], bar = CGRect(x: t.px(Self.side) + CGFloat(i) * step + min(3, step * 0.14), y: foot - t.px(high), width: step - 2 * min(3, step * 0.14), height: t.px(high))
            ctx.fill(Path(roundedRect: bar, cornerRadius: min(t.px(5), bar.width / 2)), with: .color(w.n == week ? accent : ink.opacity(w.light ? 0.14 : 0.25)))
        }
        for k in Self.numbered(n, step: step, least: t.px(19), always: [week, plan.now]) {
            let x = t.px(Self.side) + (CGFloat(k) - 0.5) * step, strong = k == week || k == plan.now
            ctx.draw(ProgressPlot.Word(text: String(k), x: x, y: size.height - t.px(7.5), anchor: .middle), FPFonts.uiFont(family: t.family(.body), weight: strong ? 720 : 500, size: t.px(13), tabular: true), strong ? ink : t.color(.muted))
        }
        ctx.fill(.circle(CGPoint(x: t.px(Self.side) + (CGFloat(plan.now) - 0.5) * step, y: size.height - t.px(3)), t.px(2)), with: .color(accent))
    }
}
#endif
