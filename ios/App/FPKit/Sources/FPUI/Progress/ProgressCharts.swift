#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The two charts. Where everything stands is `ProgressPlot`'s; here it is only drawn, in a canvas: a chart is one picture
// to the eye and one element to VoiceOver.

/// The widths of the words a chart is drawn with.
private struct ProgressChartType {
    let word: UIFont, axis: UIFont, figure: UIFont

    init(_ t: RoomTheme) {
        word = t.uiFont(.body, 13.5, 400)
        axis = t.uiFont(.body, 13, 400)
        figure = t.uiFont(.body, 13, 560, tabular: true)
    }

    func measure(_ s: String, _ style: ProgressPlot.Style) -> Double { Double(ProgressWords.width(s, style == .word ? word : axis)) }
}

private extension GraphicsContext {
    /// A word by its baseline.
    func draw(_ w: ProgressPlot.Word, _ font: UIFont, _ ink: Color, opacity: Double = 1) {
        let text = resolve(Text(verbatim: w.text).font(Font(font)).foregroundStyle(ink.opacity(opacity)))
        let size = text.measure(in: CGSize(width: 10000, height: 1000))
        let x = w.anchor == .start ? w.x : w.anchor == .middle ? w.x - size.width / 2 : w.x - size.width
        draw(text, at: CGPoint(x: x, y: w.y - text.firstBaseline(in: size)), anchor: .topLeading)
    }

    func line(_ a: CGPoint, _ b: CGPoint, _ ink: Color, _ width: CGFloat, dash: [CGFloat] = []) {
        stroke(Path { p in p.move(to: a); p.addLine(to: b) }, with: .color(ink), style: StrokeStyle(lineWidth: width, dash: dash))
    }

    func dot(_ c: CGPoint, _ r: CGFloat, _ fill: Color, _ ring: Color, _ width: CGFloat) {
        self.fill(.circle(c, r), with: .color(fill))
        stroke(.circle(c, r), with: .color(ring), lineWidth: width)
    }
}

/// Words that change under a finger, in the room their longest takes: nothing under them moves.
struct ProgressSteady: View {
    let text: String
    let all: [String]
    let size: CGFloat
    let line: CGFloat
    let ink: ColorToken
    var em: CGFloat = -0.008
    @Environment(\.roomTheme) private var t
    @State private var once = ProgressOnce<Of, String?>()

    private struct Of: Equatable { let all: [String], size: CGFloat, theme: RoomTheme }

    var body: some View {
        let longest = once(Of(all: all, size: size, theme: t)) {
            let font = t.uiFont(.body, size, 400)
            return all.map { ($0, ProgressWords.width($0, font)) }.max { $0.1 < $1.1 }?.0
        } ?? text
        ZStack(alignment: .topLeading) {
            Text(verbatim: longest.isEmpty ? " " : longest).settingsText(size, line: line, weight: 400, em: em, t).hidden().accessibilityHidden(true)
            Text(verbatim: text.isEmpty ? " " : text).settingsText(size, line: line, weight: 400, em: em, t).foregroundStyle(t.color(ink))
        }
    }
}

// MARK: - The curve

/// A page's giant number and the curve it stands on; a finger on the curve reads a day.
struct ProgressCurveView: View {
    let block: ProgressCurve
    @Binding var kept: ProgressKept
    /// The chart's height without the names under it.
    var height: CGFloat = 220
    /// The point a finger is on.
    @State var held: Int?
    /// The point VoiceOver has gone to.
    @State private var read: Int?
    @Environment(\.roomTheme) private var t
    @State private var shown = ProgressOnce<Shown, (points: [ProgressCurve.Point], words: [String])>()
    @State private var widest = ProgressOnce<Shown, [CGFloat]>()
    @State private var plotted = ProgressOnce<Laid, ProgressPlot>()

    /// What the points, their words and the number's room come from, and where on the glass the plot stands.
    private struct Shown: Equatable { let block: ProgressCurve, range: String?, theme: RoomTheme? }
    private struct Laid: Equatable { let of: Shown, width: CGFloat, height: CGFloat }

    init(block: ProgressCurve, kept: Binding<ProgressKept>, height: CGFloat = 220, held: Int? = nil) {
        self.block = block
        _kept = kept
        self.height = height
        _held = State(initialValue: held)
    }

    private var range: ProgressCurve.Range? { let id = kept.range(of: block); return block.ranges.first { $0.id == id } }
    var body: some View {
        // the range's points, as the plot has them, and every word a finger can bring up
        let (points, words) = shown(Shown(block: block, range: range?.id, theme: nil)) {
            let points = range.map { r in block.pts.filter { $0.day >= r.from } } ?? block.pts
            return (points, [block.words] + points.map(\.words))
        }
        let on = held.flatMap { points.indices.contains($0) ? points[$0] : nil }
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                number(on?.text ?? block.num)
                ProgressSteady(text: on?.words ?? block.words, all: words, size: 17, line: 22, ink: .text, em: t.rowTracking)
                    .padding(.top, t.px(7))
                if block.ranges.contains(where: { $0.words != nil }) {
                    ProgressSteady(text: on == nil ? range?.words ?? "" : "", all: block.ranges.compactMap(\.words), size: 15, line: 20, ink: .muted)
                        .padding(.top, t.px(2))
                }
            }
            .padding(.horizontal, t.px(20))
            // the words as they are at rest: a finger's own are the chart's value
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: ["\(block.num) \(block.unit)", block.words, range?.words].compactMap { $0 }.joined(separator: ", ")))
            chart(points).padding(.top, t.px(8))
            if block.ranges.count > 1 {
                ProgressSegments(choices: block.ranges.map { .init(id: $0.id, title: $0.title) }, chosen: range?.id, label: "Range") { id in
                    held = nil
                    read = nil
                    kept.ranges[block.id] = id
                }
                .padding(EdgeInsets(top: t.px(10), leading: t.px(16), bottom: 0, trailing: t.px(16)))
            }
        }
        .onChange(of: block.pts) { held = nil; read = nil }
    }

    // MARK: The number

    /// Its own size at every text size: it is large already. Smaller, or its unit under it, only where the widest figure
    /// of this curve would not fit, so it does not change under a finger.
    private func number(_ text: String) -> some View {
        let paper = t.flavor == .paper
        func font(_ k: CGFloat) -> UIFont { FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 830, size: (paper ? 92 : 80) * k) }
        func tracking(_ k: CGFloat) -> CGFloat { (paper ? -0.46 : -4.2) * k }
        let word = ProgressWords.width(block.unit, t.uiFont(.body, 22, 500)), sizes: [CGFloat] = [1, 0.85, 0.75, 0.5]
        let widths = widest(Shown(block: block, range: nil, theme: t)) {
            sizes.map { k in
                let f = font(k)
                return ([block.num] + block.pts.map(\.text)).map { ProgressWords.width($0, f, tracking: tracking(k)) }.max() ?? 0
            }
        }
        func figure(_ size: Int, under: Bool) -> some View {
            let k = sizes[size], f = font(k), line = (paper ? 92 : 82) * k, widest = widths[size]
            let digits = Text(verbatim: text).font(Font(f)).tracking(tracking(k)).cssLineHeight(line, font: f).foregroundStyle(t.color(.text)).lineLimit(1).fixedSize()
            let quiet = Text(verbatim: block.unit).settingsText(22, line: 28, weight: 500, em: -0.02, t).foregroundStyle(t.color(.muted))
            return Group {
                if under {
                    VStack(alignment: .leading, spacing: 0) { digits; quiet }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { digits; quiet.lineLimit(1).fixedSize() }.frame(height: line)
                }
            }
            .frame(idealWidth: under ? widest : widest + 11 + word, maxWidth: .infinity, alignment: .leading)
        }
        return ViewThatFits(in: .horizontal) {
            figure(0, under: false)
            figure(1, under: false)
            figure(0, under: true)
            figure(2, under: true)
            figure(3, under: true)
        }
    }

    // MARK: The chart

    private func chart(_ points: [ProgressCurve.Point]) -> some View {
        let type = ProgressChartType(t)
        return GeometryReader { g in
            let plot = plotted(Laid(of: Shown(block: block, range: range?.id, theme: t), width: g.size.width, height: height)) {
                ProgressPlot(block, range: range?.id, width: Double(g.size.width), height: Double(height), scale: Double(t.scale), measure: type.measure)
            }
            Canvas { ctx, _ in draw(plot, type, &ctx) }
                .overlay { ProgressFinger(edge: 24) { x in held = x.map { plot.nearest(Double($0)) } } }
        }
        .frame(height: height + 11 + 16 * t.scale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Chart"))
        .accessibilityValue(Text(verbatim: spoken(points, read ?? points.count - 1)))
        .accessibilityAdjustableAction { way in
            let i = read ?? points.count - 1
            switch way {
            case .increment: read = min(points.count - 1, i + 1)
            case .decrement: read = max(0, i - 1)
            @unknown default: break
            }
        }
    }

    /// "207 lb, Monday, October 5".
    private func spoken(_ points: [ProgressCurve.Point], _ i: Int) -> String {
        guard points.indices.contains(i) else { return "" }
        let p = points[i]
        return ["\(p.text) \(ProgressWords.unit(block.unit))", p.words, p.record ? ProgressWords.small(block.mark ?? "record") : nil].compactMap { $0 }.joined(separator: ", ")
    }

    private func draw(_ plot: ProgressPlot, _ type: ProgressChartType, _ ctx: inout GraphicsContext) {
        guard plot.spots.count > 1 else { return }
        let paint = ProgressPaint(t), paper = t.flavor == .paper
        let accent = t.color(.accent), ground = t.color(.bg), muted = t.color(.muted), text = t.color(.text), earned = t.color(.earned)
        let W = plot.width, H = plot.height, last = plot.spots.count - 1, end = CGPoint(plot.spots[last])
        let on = held.map { min(max(0, $0), last) }

        // the curve, from the screen's edge
        let line = Path { p in
            p.move(to: CGPoint(plot.lead.start))
            p.addCurve(to: CGPoint(plot.lead.to), control1: CGPoint(plot.lead.c1), control2: CGPoint(plot.lead.c2))
            p.add(plot.line)
        }
        var under = line
        under.addLine(to: CGPoint(x: end.x, y: H))
        under.addLine(to: CGPoint(x: 0, y: H))
        under.closeSubpath()
        let top = line.boundingRect.minY
        ctx.drawLayer { layer in
            // it fades towards the last point, where it would end in a wall
            layer.clipToLayer { mask in
                mask.fill(Path(CGRect(x: 0, y: 0, width: W, height: H)),
                          with: .linearGradient(Gradient(colors: [.white, .clear]), startPoint: CGPoint(x: end.x - 48, y: 0), endPoint: CGPoint(x: end.x, y: 0)))
            }
            layer.fill(under, with: .linearGradient(Gradient(colors: [accent.opacity(0.13), accent.opacity(0)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: H)))
        }
        ctx.line(CGPoint(x: 0, y: H), CGPoint(x: W, y: H), paint.line, 1)

        // the goal
        if let y = plot.goalY { ctx.line(CGPoint(x: 0, y: y), CGPoint(x: W, y: y), muted, 1.5, dash: [6, 5]) }
        func goal(_ w: ProgressPlot.Word) {
            let box = plot.box(w), near = on.map { plot.spots[$0].x > box.left - 10 && plot.spots[$0].x < box.right + 10 } ?? false
            guard !(plot.goalFades && near) else { return }
            if plot.goalOnCurve {
                ctx.fill(Path(roundedRect: CGRect(x: box.left - 5, y: box.top - 3, width: box.right - box.left + 10, height: box.bottom - box.top + 6), cornerRadius: 5), with: .color(ground))
            }
            ctx.draw(w, type.word, muted)
        }
        if let w = plot.goalWords, !plot.goalOnCurve { goal(w) }
        if let w = plot.tip { ctx.draw(w, type.word, muted) }
        func mark(_ c: CGPoint, _ r: CGFloat) {
            // in Lime the line itself is lime: a record is a ring there
            if paper { ctx.dot(c, r, earned, ground, 2) } else { ctx.dot(c, 4, ground, accent, 3) }
        }
        if let w = plot.key, let x = plot.keyLeft {
            let y = w.y - 4.5 * Double(t.scale)
            ctx.stroke(Path { p in p.move(to: CGPoint(x: x + 1.5, y: y)); p.addLine(to: CGPoint(x: x + 20.5, y: y)) },
                       with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            mark(CGPoint(x: x + 11, y: y), plot.markRadius)
            ctx.draw(w, type.word, muted)
        }
        ctx.stroke(line, with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        for i in plot.marks { mark(CGPoint(plot.spots[i]), plot.markRadius) }
        // with no free place they are read over the curve, on the screen's own ground
        if let w = plot.goalWords, plot.goalOnCurve { goal(w) }

        // the last point; small and faint while a finger reads another
        if on == nil {
            if paper {
                ctx.dot(end, 7.25, plot.lastIsMark ? earned : accent, ground, 2.5)
            } else {
                ctx.dot(end, 7.25, text, ground, 2.5)
                if plot.lastIsMark { ctx.stroke(.circle(end, 9.25), with: .color(accent), lineWidth: 2.75) }
            }
        } else if on != last {
            ctx.drawLayer { l in
                l.opacity = 0.4
                l.dot(end, 3.6, paper ? (plot.lastIsMark ? earned : accent) : text, ground, 1.25)
            }
        }
        if let w = plot.highest { ctx.draw(w, type.figure, t.color(.lite)) }
        if let w = plot.lowest { ctx.draw(w, type.figure, t.color(.lite)) }
        for w in plot.axis { ctx.draw(w, type.axis, muted) }

        // the finger
        if let on {
            let c = CGPoint(plot.spots[on]), record = plot.points[on].record
            ctx.line(CGPoint(x: c.x, y: plot.holdTop), CGPoint(x: c.x, y: H), text.opacity(0.4), 1.5)
            if paper {
                ctx.dot(c, 8, record ? earned : accent, ground, 3.5)
            } else if record {
                ctx.dot(c, 7.5, text, accent, 3)
            } else {
                ctx.dot(c, 8, text, ground, 3.5)
            }
        }
    }
}

// MARK: - The bars

/// Weeks as bars on a card, the kind on a switch; the last one is read until a finger lies on another.
struct ProgressBarsCard: View {
    let block: ProgressBars
    @Binding var kept: ProgressKept
    @State var held: Int?
    @State private var read: Int?
    @Environment(\.roomTheme) private var t

    init(block: ProgressBars, kept: Binding<ProgressKept>, held: Int? = nil) {
        self.block = block
        _kept = kept
        _held = State(initialValue: held)
    }

    var body: some View {
        let tab = kept.tab(of: block), bars = tab.bars
        let on = held.map { min(max(0, $0), bars.count - 1) } ?? bars.count - 1, bar = bars[on]
        VStack(alignment: .leading, spacing: 0) {
            if let head = block.head { ProgressHead(text: head) }
            ProgressCard {
                VStack(alignment: .leading, spacing: 0) {
                    if block.tabs.count > 1 {
                        ProgressSegments(choices: block.tabs.map { .init(id: $0.id, title: $0.title) }, chosen: tab.id, label: block.head ?? "Weeks") { id in
                            held = nil
                            read = nil
                            kept.tabs[block.id] = id
                        }
                        .padding(EdgeInsets(top: 0, leading: t.px(14), bottom: t.px(12), trailing: t.px(14)))
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        figure(bar, tab)
                        ProgressSteady(text: bar.words, all: bars.map(\.words), size: 15, line: 20, ink: .muted)
                    }
                    .padding(.horizontal, t.px(16))
                    // the chart says the same, week by week
                    .accessibilityHidden(true)
                    chart(tab, on).padding(.top, t.px(8))
                }
                .padding(.vertical, t.px(14))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let foot = tab.foot { ProgressFoot(text: foot).padding(.top, t.px(9)) }
        }
        .onChange(of: bars) { held = nil; read = nil }
    }

    private func figure(_ bar: ProgressBars.Bar, _ tab: ProgressBars.Tab) -> some View {
        let number = Text(verbatim: bar.text).settingsText(34, line: 40, weight: 680, em: -0.035, t).foregroundStyle(t.color(.text)).lineLimit(1).fixedSize()
        let unit = Text(verbatim: tab.unit).settingsText(17, line: 22, weight: 500, em: -0.01, t).foregroundStyle(t.color(.muted))
        let widest = tab.bars.map { ProgressWords.width($0.text, t.uiFont(.body, 34, 680)) }.max() ?? 0
        let least = widest + t.px(6) + ProgressWords.width(tab.unit, t.uiFont(.body, 17, 500))
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: t.px(6)) { number; unit.lineLimit(1).fixedSize() }
                .frame(idealWidth: least, maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) { number; unit }
        }
    }

    private func chart(_ tab: ProgressBars.Tab, _ on: Int) -> some View {
        let bars = tab.bars, type = ProgressChartType(t), H: CGFloat = 124
        return GeometryReader { g in
            let plot = ProgressBarPlot(bars.map(\.v), width: Double(g.size.width), height: Double(H))
            Canvas { ctx, _ in draw(plot, tab, on, type, &ctx) }
                .overlay { ProgressFinger { x in held = x.map { plot.index(at: Double($0)) } } }
        }
        .frame(height: H + 11 + 16 * t.scale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [block.head, block.tabs.count > 1 ? tab.title : nil].compactMap { $0 }.joined(separator: ", ")))
        .accessibilityValue(Text(verbatim: spoken(tab, min(read ?? bars.count - 1, bars.count - 1))))
        .accessibilityAdjustableAction { way in
            let i = read ?? bars.count - 1
            switch way {
            case .increment: read = min(bars.count - 1, i + 1)
            case .decrement: read = max(0, i - 1)
            @unknown default: break
            }
        }
    }

    private func spoken(_ tab: ProgressBars.Tab, _ i: Int) -> String {
        let b = tab.bars[i]
        return ["\(b.text) \(tab.unit)", b.words, b.mark ? "with a record" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    private func draw(_ plot: ProgressBarPlot, _ tab: ProgressBars.Tab, _ on: Int, _ type: ProgressChartType, _ ctx: inout GraphicsContext) {
        let paint = ProgressPaint(t), paper = t.flavor == .paper, w = plot.barWidth, H = plot.height, r = min(4, w / 2)
        for (i, b) in plot.bars.enumerated() {
            if b.top < H {
                let rect = CGRect(x: b.x - w / 2, y: b.top, width: w, height: H - b.top)
                let shape = UnevenRoundedRectangle(topLeadingRadius: min(r, rect.height), topTrailingRadius: min(r, rect.height), style: .circular)
                ctx.fill(shape.path(in: rect), with: .color(i == on ? t.color(.accent) : paint.quiet))
            }
            if tab.bars[i].mark {
                let c = CGPoint(x: b.x, y: b.top - 10)
                if paper { ctx.dot(c, 3.25, t.color(.earned), paint.edge, 1.5) } else { ctx.dot(c, 3.25, paint.card, t.color(.accent), 2) }
            }
        }
        ctx.line(CGPoint(x: plot.x0, y: H + 0.5), CGPoint(x: plot.x1, y: H + 0.5), paint.line, 1)
        // a week of nothing has no bar to colour: its place on the line says which one is read
        if let b = plot.bars.indices.contains(on) ? plot.bars[on] : nil, b.top >= H {
            ctx.line(CGPoint(x: b.x - w / 2, y: H - 0.5), CGPoint(x: b.x + w / 2, y: H - 0.5), t.color(.accent), 3)
        }
        if let ends = tab.ends {
            let y = Double(H) + 4 + 16 * Double(t.scale)
            ctx.draw(.init(text: ends.first, x: plot.edges.left, y: y, anchor: .start), type.axis, t.color(.muted))
            if plot.bars.count > 1 { ctx.draw(.init(text: ends.last, x: plot.edges.right, y: y, anchor: .end), type.axis, t.color(.muted)) }
        }
    }
}
#endif
