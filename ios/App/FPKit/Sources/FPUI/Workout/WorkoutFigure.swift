#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// A set's two numbers as they are put right by hand (build 68): on the full workout for the next set, on a sheet for one that
// is done. What stands in them is the desk's (`WorkoutFields`); here is how it looks, and which presses are told.

/// What stands in the two fields. They share one size, so both have a say in it.
struct WorkoutFigures: Equatable {
    struct One: Equatable {
        /// "195"; empty while it is typed away.
        let text: String
        /// "lb", "reps"; "" for none.
        let unit: String
        /// What stands in place of a 0: "Body weight".
        var word: String?
    }

    let load: One
    let count: One

    init(load: One, count: One) {
        self.load = load
        self.count = count
    }

    init(_ n: WorkoutModel.Numbers, load: String, count: String) {
        self.load = One(text: load, unit: n.load.unit, word: n.load.stands(for: load))
        self.count = One(text: count, unit: n.count.unit(count))
    }

    /// The figure stands in the middle of its place and its unit hangs beside it, until it would be smaller than this: then
    /// the two of them share the place.
    static let least = 0.78
    /// The air at either end of the place.
    static let air: CGFloat = 12

    /// How large a figure can be, from 1 down, with this much room: `figure` wide at its full size, `tail` for its unit.
    static func scale(_ figure: CGFloat, _ tail: CGFloat, in place: CGFloat) -> CGFloat {
        let half = place / 2 - air
        guard figure > 0 else { return 1 }
        return min(1, max((half - tail) * 2 / figure, min(least, (half * 2 - tail) / figure)))
    }

    /// How large a unit is drawn, from 1 down: one that would take more than half of the place is smaller, or "seconds" in
    /// large text on the narrowest phone left its number no room at all.
    static func unit(_ wide: CGFloat, in place: CGFloat) -> CGFloat { wide > 0 ? min(1, (place / 2 - air) / wide) : 1 }

    /// How far the two of them move to the left so that the unit stays in its place.
    static func shift(_ figure: CGFloat, _ tail: CGFloat, in place: CGFloat) -> CGFloat { max(0, figure / 2 + tail - (place / 2 - air)) }
}

/// One of the two: − and + at its sides, and between them the figure, which a press gives the keys.
struct WorkoutFigure: View {
    let field: WorkoutDesk.Field
    let figures: WorkoutFigures
    /// The figure where there is room, and how high its row is.
    let size: CGFloat
    let height: CGFloat
    /// "Weight, lb", "Reps"
    let label: String
    /// "5 lb": what − and + move it by.
    let step: String
    let wrong: Bool
    let keys: LogFormKeys
    let go: (Int) -> Void
    @Environment(\.roomTheme) private var t

    /// One of these numbers: what it is called and what its steps are, in their words.
    init(_ field: WorkoutDesk.Field, _ n: WorkoutModel.Numbers, _ figures: WorkoutFigures, size: CGFloat, height: CGFloat = 92, wrong: Bool = false, keys: LogFormKeys, go: @escaping (Int) -> Void) {
        self.field = field
        self.figures = figures
        self.size = size
        self.height = height
        label = field == .load ? "Weight, \(n.load.unit)" : n.count.named
        step = Self.step(field, n)
        self.wrong = wrong
        self.keys = keys
        self.go = go
    }

    /// "5 lb", "1 rep", "5 seconds".
    static func step(_ field: WorkoutDesk.Field, _ n: WorkoutModel.Numbers) -> String {
        let by = LogFormStepper.words(field == .load ? n.load.step : n.count.step)
        return [by, field == .load ? n.load.unit : n.count.unit(by)].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static let side: CGFloat = 60, gap: CGFloat = 7

    private var mine: WorkoutFigures.One { field == .load ? figures.load : figures.count }
    private var hangs: CGFloat { t.px(t.flavor == .paper ? 6 : 8) }
    private var small: UIFont { t.uiFont(.body, 24, 540) }

    private func kern(_ s: CGFloat) -> CGFloat { t.flavor == .paper ? 0 : t.tracking(em: -0.055, of: s) }
    private func width(_ text: String, _ s: CGFloat) -> CGFloat { ProgressWords.width(text.isEmpty ? "0" : text, t.figure(s, 830), tracking: kern(s)) }
    private func tail(_ one: WorkoutFigures.One) -> CGFloat { one.unit.isEmpty ? 0 : hangs + ProgressWords.width(one.unit, small) }

    /// Both figures have the size of the one with the least room, and both units that of the longer one; a word in a figure's
    /// place asks for none.
    private func scales(_ place: CGFloat) -> (figure: CGFloat, unit: CGFloat) {
        let both = [figures.load, figures.count].filter { $0.word == nil }
        let unit = both.map { WorkoutFigures.unit(tail($0), in: place) }.min() ?? 1
        return (both.map { WorkoutFigures.scale(width($0.text, size), tail($0) * unit, in: place) }.min() ?? 1, unit)
    }

    var body: some View {
        GeometryReader { g in
            HStack(spacing: Self.gap) {
                LogStepButton(up: false, spoken: step + " less") { go(-1) }
                place(max(1, g.size.width - 2 * (Self.side + Self.gap)))
                LogStepButton(up: true, spoken: step + " more") { go(1) }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .frame(height: t.px(height))
    }

    private func place(_ wide: CGFloat) -> some View {
        let id = field.rawValue, word = keys.editing == id ? nil : mine.word, scale = scales(wide)
        let s = size * scale.figure, w = width(mine.text, s), hung = word == nil ? tail(mine) * scale.unit : 0
        var look = LogFieldLook(t, t.figure(s, 830), kern: kern(s), align: .center)
        // the figure is there for VoiceOver and for the keys, and the word is what is seen
        if word != nil { look.ink = .clear }
        let left = WorkoutFigures.shift(w, hung, in: wide), unit = small.withSize(small.pointSize * scale.unit)
        return ZStack(alignment: Alignment(horizontal: .center, vertical: .lastTextBaseline)) {
            LogFigureField(text: mine.text, typing: field == .load ? .decimal : .number, label: label, hint: "0", id: id, says: word, look: look,
                           take: keys.take(id), began: { keys.began(id) }, typed: { keys.type($0, id) }, ended: { keys.ended(id) })
                .frame(width: min(wide, max(w + 6, t.px(44))), height: t.px(height))
                .alignmentGuide(.lastTextBaseline) { d in d.height / 2 + look.font.capHeight / 2 }
                .offset(x: -left)
            // by the figure itself: its field is wider than a single digit, for the finger
            if hung > 0 {
                Text(verbatim: mine.unit).font(Font(unit)).foregroundStyle(t.color(.muted)).lineLimit(1).fixedSize()
                    .offset(x: w / 2 + hung - ProgressWords.width(mine.unit, unit) / 2 - left)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .frame(width: wide, height: t.px(height))
        .overlay {
            if let word {
                Text(verbatim: word).settingsText(28, line: 34, weight: 640, em: -0.02, t).foregroundStyle(t.color(.text))
                    .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 6).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { keys.ask(id) }
        .modifier(LogFormRing(on: keys.editing == id, top: 24, bottom: 24, wrong: wrong))
    }
}

/// The line under the weight: the plates, or what the weight is; in red what is wrong with it. Its room stays where it can
/// have words, so that nothing under it moves as the weight does.
struct WorkoutUnder: View {
    let text: String?
    var wrong: String?
    var room = true
    @Environment(\.roomTheme) private var t

    var body: some View {
        if wrong != nil || text != nil || room {
            Text(verbatim: wrong ?? text ?? " ").multilineTextAlignment(.center)
                .settingsText(17, line: 24, weight: wrong == nil ? 400 : 640, em: t.rowTracking, t)
                .foregroundStyle(wrong == nil ? t.color(.lite) : ProgressPaint(t).red)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: t.px(26), alignment: .top)
                .padding(.horizontal, t.px(16))
                .accessibilityHidden(wrong == nil && text == nil)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }
}

/// "How many more could you have done?" and its answers, one of them lit.
struct WorkoutEffortRow: View {
    let effort: WorkoutModel.Effort
    /// The question, with the exercise's name before it where more than one is asked about.
    var text: String?
    let chosen: String?
    let choose: (String) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint
    @Environment(\.progressRaised) private var raised

    var body: some View {
        VStack(spacing: t.px(8)) {
            Text(verbatim: text ?? effort.text).multilineTextAlignment(.center)
                .settingsText(16, line: 22, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: t.px(7)) {
                ForEach(effort.options, id: \.value) { o in
                    let on = o.value == chosen
                    Button { choose(o.value) } label: {
                        Text(verbatim: o.title).settingsText(20, line: 25, weight: 660, em: -0.02, t).lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(t.color(on ? .onAccent : .text))
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Capsule().fill(on ? t.color(.accent) : paint?.button ?? ProgressPaint(t, raised: raised).button))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(WorkoutDim(id: "effort" + o.value))
                    .accessibilityLabel(Text(verbatim: o.spoken))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .frame(maxWidth: 380)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: text ?? effort.text))
    }
}
#endif
