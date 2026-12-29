#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The picture of an exercise's weeks (build 69), one step a week, with what there is to say over it and the lighter weeks
/// named under it. A finger along it reads each week. Where everything stands is `ClimbPlot`'s; every word is the page's.
struct ProgrammeClimb: View {
    let lift: ProgrammeLift
    /// Which of the programme's weeks are lighter ones, and the week it is, from 1.
    let light: [Bool]
    let now: Int
    /// The picture's, without the words over and under it.
    var height: CGFloat = 160
    /// What it stands on, by which its weights are set off from its lines; nil: the room's own ground.
    var ground: Color?
    /// A touch this near to the screen's left edge is the way back's.
    var edge: CGFloat = 0
    /// The lighter weeks are named.
    var names = true
    /// The week a finger is on.
    @State var finger: Int?
    /// The week VoiceOver has gone to.
    @State private var read: Int?
    @Environment(\.roomTheme) private var t

    init(lift: ProgrammeLift, light: [Bool], now: Int, height: CGFloat = 160, ground: Color? = nil, edge: CGFloat = 0, names: Bool = true, finger: Int? = nil) {
        self.lift = lift
        self.light = light
        self.now = now
        self.height = height
        self.ground = ground
        self.edge = edge
        self.names = names
        _finger = State(initialValue: finger)
    }

    /// What stands over the picture.
    enum Words: Equatable {
        /// Where it stands and where it goes, or the one thing there is to say.
        case ends([String])
        /// What each of the two lines is.
        case lines
        /// The week under a finger.
        case week(String)
    }

    func words(_ finger: Int?) -> Words {
        if let finger { return .week(said(finger)) }
        // where one takes another's place nothing stood there, and there is but one line
        if let next = lift.next, next != lift.was, lift.was.contains(where: { $0 != nil }) { return .lines }
        return .ends(lift.ends)
    }

    private func said(_ week: Int) -> String { lift.reads.indices.contains(week - 1) ? lift.reads[week - 1] : "" }

    /// The picture grows with the words, as everything does: it is laid out at the size it is drawn for, then drawn larger.
    private func plot(_ wide: CGFloat, _ finger: Int?) -> ClimbPlot? {
        ClimbPlot(was: lift.was, next: lift.next, light: light, now: now, at: lift.week, finger: finger, width: wide / t.scale, height: height)
    }

    var body: some View {
        if let none = lift.none {
            Text(verbatim: none).multilineTextAlignment(.center).settingsText(15.5, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                .frame(maxWidth: .infinity, minHeight: t.px(60))
        } else if lift.climbs {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    over
                    GeometryReader { g in
                        Canvas { ctx, _ in
                            guard let p = plot(g.size.width, finger) else { return }
                            ctx.scaleBy(x: t.scale, y: t.scale)
                            draw(p, &ctx)
                        }
                        .overlay {
                            ProgressFinger(edge: edge) { x in
                                let on = x.flatMap { plot(g.size.width, nil)?.week(at: Double($0 / t.scale)) }
                                if finger != on { finger = on }
                            }
                        }
                    }
                    .frame(height: t.px(height))
                }
                .sensoryFeedback(.selection, trigger: finger) { a, b in a != nil && b != nil }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: (["Week by week"] + lift.ends).joined(separator: ", ")))
                .accessibilityValue(Text(verbatim: said(read ?? lift.week)))
                .accessibilityAdjustableAction { way in
                    let i = read ?? lift.week
                    switch way {
                    case .increment: read = min(max(1, lift.reads.count), i + 1)
                    case .decrement: read = max(1, i - 1)
                    @unknown default: break
                    }
                }
                if names, let foot = lift.foot {
                    Text(verbatim: foot).multilineTextAlignment(.center).settingsText(13, line: 18, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, t.px(2))
                }
            }
            .onChange(of: lift.key) { finger = nil; read = nil }
        }
    }

    // MARK: Over it

    private var over: some View {
        ZStack {
            switch words(finger) {
            case .ends(let ends):
                let look = { (s: String) in Text(verbatim: s).settingsText(15, line: 20, weight: 400, em: -0.01, t).foregroundStyle(t.color(.lite)).lineLimit(1) }
                HStack(spacing: t.px(10)) {
                    if let first = ends.first { look(first).layoutPriority(1) }
                    Spacer(minLength: 0)
                    if ends.count > 1, let last = ends.last { look(last).layoutPriority(1) }
                }
                .minimumScaleFactor(0.75)
            case .lines:
                HStack(spacing: t.px(10)) {
                    key("Before", quiet, 3)
                    Spacer(minLength: 0)
                    key("With your change", t.color(.accent), 4)
                }
            case .week(let said):
                Text(verbatim: said).settingsText(16, line: 20, weight: 640, em: -0.01, t).foregroundStyle(t.color(.text)).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(.horizontal, t.px(6))
        .frame(maxWidth: .infinity)
        .frame(height: t.px(24))
    }

    private func key(_ name: String, _ ink: Color, _ thick: CGFloat) -> some View {
        HStack(spacing: t.px(6)) {
            Capsule().fill(ink).frame(width: t.px(16), height: t.px(thick))
            Text(verbatim: name).settingsText(15, line: 20, weight: 400, em: -0.01, t).foregroundStyle(t.color(.lite)).lineLimit(1).minimumScaleFactor(0.75)
        }
    }

    // MARK: The picture

    /// The lighter weeks, and the line a change has left.
    private var quiet: Color { Color(rgba: RGBA(css: t.flavor == .paper ? "#8a877d" : "#8e8e93")!) }

    private func face(_ size: CGFloat, _ weight: Int) -> UIFont { FPFonts.uiFont(family: t.family(.body), weight: weight, size: size, tabular: true) }

    private func draw(_ p: ClimbPlot, _ ctx: inout GraphicsContext) {
        let text = t.color(.text), accent = t.color(.accent), under = ground ?? t.color(.bg)
        // boxes that touch are one shape: filled each by itself they would show the seams between them
        func boxes(_ all: [ClimbPlot.Box]) -> Path { Path { q in for b in all { q.addRect(CGRect(x: b.x, y: b.y, width: b.wide, height: b.high)) } } }
        ctx.fill(Path(roundedRect: CGRect(x: p.column.x, y: p.column.y, width: p.column.wide, height: p.column.high), cornerRadius: 8), with: .color(text.opacity(0.055)))
        ctx.fill(boxes(p.fills), with: .color(text.opacity(0.05)))
        ctx.fill(boxes(p.bands), with: .color(accent.opacity(0.13)))
        for (ink, color, wide) in [(.was, quiet, 2.5), (.quiet, quiet, 3), (.plain, text, 3), (.newQuiet, accent.opacity(0.55), 4), (.new, accent, 4)] as [(ClimbPlot.Ink, Color, CGFloat)] {
            for run in p.lines(ink) {
                ctx.stroke(Path { q in q.addLines(run.map { CGPoint($0) }) }, with: .color(color), style: StrokeStyle(lineWidth: wide, lineCap: .round, lineJoin: .round))
            }
        }
        if let dot = p.dot { ctx.dot(CGPoint(dot), 7, accent, under, 3) }
        for w in p.weights {
            ctx.drawLayer { l in
                // over a line they stay readable by a rim of the ground
                for _ in 0..<3 { l.addFilter(.shadow(color: under, radius: 1.2)) }
                l.draw(w, face(16, 720), text)
            }
        }
        for w in p.axis {
            let here = w.text == p.now.map(String.init)
            ctx.draw(w, face(12.5, here ? 740 : 500), here ? text : t.color(.muted))
            if here { ctx.fill(.circle(CGPoint(x: w.x, y: p.height - 1.5), 2), with: .color(accent)) }
        }
    }
}
#endif
