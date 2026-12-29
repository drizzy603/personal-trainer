#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What the full workout is put together from (build 68): the row at the top, the way through the exercises, an exercise's
// name with its menu, its sets as fields, the big button. Sizes are points at the large text size and go through the room's
// `px`; what a finger needs (44) does not shrink with them.

// MARK: - Paints

extension RoomTheme {
    /// The same room in the water that stands for what is left of a rest: the words once more, in colours that read on it.
    var water: RoomTheme {
        func c(_ css: String) -> RGBA { RGBA(css: css)! }
        let over: [ColorToken: RGBA] = flavor == .paper
            ? [.bg: rgba(.accent), .text: c("#ffffff"), .muted: c("#dfe6ff"), .lite: c("#ffffff"), .accent: c("#ffffff"), .onAccent: rgba(.accent), .border: c("rgba(255,255,255,.28)")]
            : [.bg: c("#263502"), .text: c("#f3f8e2"), .muted: c("#ced9a4"), .lite: c("#e9f1cc"), .border: c("rgba(216,255,99,.24)")]
        return RoomTheme(tokens: tokens.painted(over), paper: paper, textSize: textSize)
    }
}

/// The colours of the workout's own parts that are none of the room's tokens, dry on its ground or in the water.
struct WorkoutPaint: Equatable {
    let wet: Bool
    /// A quiet button.
    let button: Color
    /// What is still open of the way, what is done of it, and the line round that.
    let track: Color, fill: Color, edge: Color
    /// The field of a set that is done, and of one that is a record.
    let field: Color, record: Color

    init(_ t: RoomTheme, wet: Bool = false) {
        func c(_ css: String) -> Color { Color(rgba: RGBA(css: css)!) }
        let paper = t.flavor == .paper
        self.wet = wet
        fill = t.color(.earned)
        if wet {
            button = c(paper ? "rgba(255,255,255,.17)" : "rgba(216,255,99,.16)")
            track = c(paper ? "rgba(255,255,255,.3)" : "rgba(216,255,99,.24)")
            field = c(paper ? "rgba(255,255,255,.15)" : "rgba(216,255,99,.13)")
            record = field
            edge = .clear
        } else {
            button = c(paper ? "rgba(15,15,15,.075)" : "rgba(255,255,255,.11)")
            track = c(paper ? "rgba(15,15,15,.16)" : "rgba(255,255,255,.18)")
            field = c(paper ? "rgba(15,15,15,.05)" : "rgba(255,255,255,.07)")
            record = c(paper ? "rgba(183,240,0,.26)" : "rgba(216,255,99,.12)")
            edge = paper ? c("rgba(79,112,0,.55)") : .clear
        }
    }
}

extension RoomTheme {
    /// Larger words are as large as the owner has them, unless the glass (`height` without the strip of the iPhone's clock)
    /// is too low for everything a resting workout holds: then they are what fits, never smaller than they are drawn for
    /// everybody. It goes by the glass alone, so that no word changes its size from one set to the next.
    func fitting(_ height: CGFloat) -> RoomTheme {
        let size = [TextSize.xxLarge, .xLarge].first { $0 <= textSize && height / ChatType.scale(for: $0) >= 560 } ?? min(textSize, .large)
        return size == textSize ? self : RoomTheme(tokens: tokens, paper: paper, textSize: size)
    }
}

/// How much room the screen has, for the text size it is drawn at.
struct WorkoutRoom: Equatable {
    /// In points.
    var width: CGFloat = 402
    /// The air goes, and the numbers get smaller.
    var low = false
    var slim = false, narrow = false
    /// There is no strip for the home bar under it.
    var bare = false

    init() {}

    /// size: without what the clock takes at the top, with the strip of the home bar.
    init(_ size: CGSize, strip: CGFloat, scale: CGFloat) {
        width = size.width
        low = size.height / scale < 720
        slim = size.width / scale < 380
        narrow = size.width / scale < 350
        bare = strip == 0
    }
}

private struct WorkoutPaintKey: EnvironmentKey { static let defaultValue: WorkoutPaint? = nil }
private struct WorkoutRoomKey: EnvironmentKey { static let defaultValue = WorkoutRoom() }
private struct WorkoutPressedKey: EnvironmentKey { static let defaultValue: Binding<String?> = .constant(nil) }
private struct WorkoutSlidKey: EnvironmentKey { static let defaultValue: Binding<CGFloat> = .constant(0) }

extension EnvironmentValues {
    /// Set on the full workout; nil elsewhere (the sheets take the room's own quiet button).
    var workoutPaint: WorkoutPaint? {
        get { self[WorkoutPaintKey.self] }
        set { self[WorkoutPaintKey.self] = newValue }
    }
    var workoutRoom: WorkoutRoom {
        get { self[WorkoutRoomKey.self] }
        set { self[WorkoutRoomKey.self] = newValue }
    }
    /// What is under the finger, by its name: a resting screen is drawn twice, and a press shows on both.
    var workoutPressed: Binding<String?> {
        get { self[WorkoutPressedKey.self] }
        set { self[WorkoutPressedKey.self] = newValue }
    }
    /// How far the row of sets stands to the side, where they are more than fit.
    var workoutSlid: Binding<CGFloat> {
        get { self[WorkoutSlidKey.self] }
        set { self[WorkoutSlidKey.self] = newValue }
    }
}

/// The pressed state of what stands on a screen that is drawn twice.
struct WorkoutDim: ButtonStyle {
    let id: String
    var opacity: Double = 0.6
    @Environment(\.workoutPressed) private var pressed

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed || pressed.wrappedValue == id ? opacity : 1)
            .onChange(of: configuration.isPressed) { _, on in
                if on { pressed.wrappedValue = id } else if pressed.wrappedValue == id { pressed.wrappedValue = nil }
            }
    }
}

// MARK: - One under the other

/// One under the other, as high as the place: the one that names a least height takes what the others leave, and never less
/// than that. Together they can be higher than the place, and then it scrolls.
struct WorkoutColumn: Layout {
    struct Least: LayoutValueKey { static let defaultValue: CGFloat? = nil }
    /// nil: as high as they need at least.
    var place: CGFloat?

    private func heights(_ width: CGFloat?, _ subviews: Subviews) -> (each: [CGFloat], sum: CGFloat) {
        let each = subviews.map { $0[Least.self] ?? $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return (each, each.reduce(0, +))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let high = place ?? proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? 0
        return CGSize(width: width, height: max(high, heights(width, subviews).sum))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let all = heights(bounds.width, subviews), over = max(0, bounds.height - all.sum)
        let takes = subviews.count { $0[Least.self] != nil }
        var y = bounds.minY
        for (v, least) in zip(subviews, all.each) {
            let high = v[Least.self] == nil ? least : least + over / CGFloat(takes)
            v.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: high))
            y += high
        }
    }
}

// MARK: - The menu behind "…"

/// Three dots that open the iPhone's own menu with the page's rows. In the water only the dots are drawn.
struct WorkoutMenu: View {
    let rows: [WorkoutModel.Row]
    /// "Bench Press, more"
    let spoken: String
    /// On a round ground, as the row at the top has it.
    var round = false
    /// Its press area lies this much higher than its dots, where something else to press stands right under them.
    var raised: CGFloat = 0
    let press: (ProgressTap) -> Void
    @State private var down = false
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint

    var body: some View {
        let p = paint ?? WorkoutPaint(t)
        Image(systemName: "ellipsis")
            .font(.system(size: round ? 17 : 19, weight: .bold))
            .foregroundStyle(t.color(round ? .text : .muted))
            .frame(width: 36, height: 36)
            .background { if round { Circle().fill(p.button) } }
            .opacity(down ? 0.5 : 1)
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            .overlay {
                if !p.wet { WorkoutMenuButton(rows: rows, spoken: spoken, style: t.interfaceStyle, down: $down, press: press).offset(y: -raised) }
            }
    }
}

private struct WorkoutMenuButton: UIViewRepresentable {
    let rows: [WorkoutModel.Row]
    let spoken: String
    let style: UIUserInterfaceStyle
    @Binding var down: Bool
    let press: (ProgressTap) -> Void

    final class Coordinator { var drawn: [WorkoutModel.Row]?, press: (ProgressTap) -> Void = { _ in } }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIButton {
        let b = Button()
        b.showsMenuAsPrimaryAction = true
        b.isAccessibilityElement = true
        b.accessibilityTraits = .button
        return b
    }

    func updateUIView(_ b: UIButton, context: Context) {
        let c = context.coordinator
        c.press = press
        b.accessibilityLabel = spoken
        b.overrideUserInterfaceStyle = style
        (b as? Button)?.lit = { on in DispatchQueue.main.async { if down != on { down = on } } }
        guard c.drawn != rows else { return }   // a menu that is open is not made anew under the finger
        c.drawn = rows
        b.isEnabled = !rows.isEmpty
        b.menu = UIMenu(children: rows.map { r in
            UIAction(title: r.title, attributes: r.red ? .destructive : []) { _ in c.press(r.tap) }
        })
    }

    private final class Button: UIButton {
        var lit: (Bool) -> Void = { _ in }
        override var isHighlighted: Bool { didSet { if isHighlighted != oldValue { lit(isHighlighted) } } }
    }
}

// MARK: - The top

/// The arrow that makes it small, how long it goes on and how far it is, and what can be done with the workout.
struct WorkoutTop: View {
    let model: WorkoutModel
    let smaller: () -> Void
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        HStack(spacing: 0) {
            Button(action: smaller) {
                Image(systemName: "chevron.down").font(.system(size: 20, weight: .semibold)).foregroundStyle(t.color(.text))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(WorkoutDim(id: "smaller"))
            .accessibilityLabel(Text(verbatim: "Make the workout small"))
            TimelineView(.periodic(from: model.started, by: 60)) { c in
                VStack(spacing: 0) {
                    Text(verbatim: WorkoutClock.since(model.started, now: c.date)).settingsText(16, line: 20, weight: 640, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                    Text(verbatim: model.count.text).settingsText(14, line: 18, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
            WorkoutMenu(rows: model.menu, spoken: "Workout options", round: true, press: press)
        }
        .padding(.horizontal, 14)
        .frame(height: max(44, t.px(44)))
    }
}

// MARK: - The way

/// As wide as it is, and a little higher.
private struct WorkoutReach: Shape {
    let by: CGFloat
    func path(in r: CGRect) -> Path { Path(r.insetBy(dx: 0, dy: -by)) }
}

/// Every exercise as a stroke as long as its sets are many, filled as far as it is done; under it what comes after this one.
/// All of it opens the list.
struct WorkoutWay: View {
    let model: WorkoutModel
    /// The exercise on the glass.
    let on: String?
    /// "Next: Overhead Press"; nil: "All exercises".
    let line: String?
    let open: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint
    @Environment(\.workoutRoom) private var room

    static let gap: CGFloat = 9

    /// How wide each stroke is on this much room.
    static func widths(_ sets: [Int], in width: CGFloat) -> [CGFloat] {
        let all = CGFloat(sets.reduce(0) { $0 + max(1, $1) }), room = max(0, width - gap * CGFloat(max(0, sets.count - 1)))
        return sets.map { room * CGFloat(max(1, $0)) / max(1, all) }
    }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: t.px(room.low ? 5 : 6)) {
                HStack(spacing: Self.gap) {
                    ForEach(Array(zip(model.lifts, Self.widths(model.lifts.map(\.sets.count), in: room.width - 2 * t.px(20)))), id: \.0.key) { l, w in stroke(l, w) }
                }
                HStack(spacing: t.px(6)) {
                    Text(verbatim: line ?? "All exercises").settingsText(14.5, line: room.low ? 18 : 20, weight: 400, em: t.rowTracking, t).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: t.px(10), weight: .bold))
                }
                .foregroundStyle(t.color(.muted))
            }
            .padding(.horizontal, t.px(20)).padding(.top, t.px(room.low ? 6 : 9))
            .frame(maxWidth: .infinity, minHeight: max(room.low ? 40 : 44, t.px(room.low ? 40 : 44)), alignment: .topLeading)
            .contentShape(WorkoutReach(by: room.low ? 2 : 0))
        }
        .buttonStyle(WorkoutDim(id: "way"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [model.title + ", " + model.count.text + ".", line.map { $0 + "." }, "All exercises"].compactMap { $0 }.joined(separator: " ")))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
    }

    private func stroke(_ l: WorkoutModel.Lift, _ wide: CGFloat) -> some View {
        let p = paint ?? WorkoutPaint(t), part = l.sets.isEmpty ? 0 : CGFloat(l.done) / CGFloat(l.sets.count)
        return Capsule().fill(p.track)
            .overlay(alignment: .leading) {
                if part > 0 { Capsule().fill(p.fill).overlay { Capsule().strokeBorder(p.edge, lineWidth: 1) }.frame(width: max(8, wide * part)) }
            }
            .frame(width: max(4, wide), height: 8)
            .opacity(l.state == .out ? 0.45 : 1)
            .overlay { if l.key == on { Capsule().inset(by: -3).stroke(t.color(.accent), lineWidth: 2) } }
    }
}

// MARK: - The exercise

/// Its name large, on one line for as long as it can be read there, and its menu beside it.
struct WorkoutName: View {
    let lift: WorkoutModel.Lift
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    /// Smaller than this it stands on two lines, and there no smaller than that.
    static let least: CGFloat = 26, last: CGFloat = 18

    /// The size at which it stands, and on how many lines: words as wide as this at a size of 1, and the space between two.
    static func fit(_ words: [CGFloat], space: CGFloat, size: CGFloat, in place: CGFloat) -> (size: CGFloat, lines: Int) {
        let all = words.reduce(0, +) + space * CGFloat(max(0, words.count - 1))
        guard all * size > place else { return (size, 1) }
        if place / all >= least { return (place / all, 1) }
        var s = size
        while s > last {
            var lines = 1, x: CGFloat = 0
            for w in words {
                if x > 0, (x + space + w) * s > place { lines += 1; x = w } else { x += (x > 0 ? space : 0) + w }
            }
            if lines <= 2, words.allSatisfy({ $0 * s <= place }) { break }
            s -= 1
        }
        return (s, 2)
    }

    var body: some View {
        let paper = t.flavor == .paper, size: CGFloat = paper ? room.low ? 42 : 46 : room.low ? 33 : 36, line: CGFloat = paper ? room.low ? 46 : 52 : room.low ? 44 : 46
        let name = paper ? lift.name.uppercased() : lift.name, words = name.split(separator: " ").map(String.init), em: CGFloat = paper ? 0 : -1.5 / 36
        let one = t.figure(100, 830), place = room.width - t.px(20) - 45 - 10
        func width(_ s: String) -> CGFloat { ProgressWords.width(s, one, tracking: t.px(100) * em) / 100 }
        let fit = Self.fit(words.map(width), space: width(" "), size: size, in: place), font = t.figure(fit.size, 830), kern = t.px(fit.size) * em
        return HStack(spacing: 1) {
            Group {
                if fit.lines == 1 {
                    Text(verbatim: name).font(Font(font)).tracking(kern).lineLimit(1).fixedSize()
                } else {
                    FlowLayout(spacing: ProgressWords.width(" ", font, tracking: kern), lineSpacing: t.px(fit.size) * 1.04 - font.lineHeight) {
                        ForEach(Array(words.enumerated()), id: \.offset) { _, w in Text(verbatim: w).font(Font(font)).tracking(kern).lineLimit(1).minimumScaleFactor(0.5) }
                    }
                    .padding(.vertical, (t.px(fit.size) * 1.1 - font.lineHeight) / 2)
                    .frame(width: place, alignment: .leading)
                }
            }
            .foregroundStyle(t.color(.text))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: lift.name))
            .accessibilityAddTraits(.isHeader)
            WorkoutMenu(rows: lift.menu ?? [], spoken: lift.name + ", more", press: press)
            Spacer(minLength: 0)
        }
        .frame(height: fit.lines == 1 ? t.px(line) : nil)
        .padding(.leading, t.px(20)).padding(.trailing, 10).padding(.top, room.low ? 0 : t.px(8))
    }
}

/// Which set it is, and what was done last time: side by side where there is room, else one under the other.
struct WorkoutMeta: View {
    let title: String
    let last: String?
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    var body: some View {
        let set = Text(verbatim: title).settingsText(room.low ? 18 : 20, line: room.low ? 24 : 26, weight: 660, em: t.rowTracking, t).foregroundStyle(t.color(.text))
            .accessibilityAddTraits(.updatesFrequently)
        let then = Text(verbatim: last ?? "").settingsText(16, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: t.px(14)) {
                set.fixedSize()
                Spacer(minLength: 0)
                if last != nil { then.fixedSize() }
            }
            VStack(alignment: .leading, spacing: 0) { set; if last != nil { then } }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, t.px(20)).padding(.top, t.px(room.low ? 0 : 3))
    }
}

/// "Warm up first: 45 lb × 10, 80 lb × 5": no step breaks in itself.
struct WorkoutWarm: View {
    let steps: [String]
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    var body: some View {
        LogWords(parts: [.init(text: "Warm up first: ", ink: .text, weight: 640), .init(text: steps.map { $0.replacingOccurrences(of: " ", with: "\u{00a0}") }.joined(separator: ", "), ink: .lite)],
                 size: room.low ? 15 : 15.5, line: room.low ? 19 : 21, em: -0.008)
            .accessibilityLabel(Text(verbatim: "Warm up first: " + steps.map { $0.replacingOccurrences(of: " × ", with: " times ") }.joined(separator: ", ")))
            .padding(.horizontal, t.px(20)).padding(.top, t.px(room.low ? 4 : 8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "Last time this felt easy." and "Try 200 lb".
struct WorkoutHintLine: View {
    let hint: WorkoutModel.Hint
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        HStack(spacing: t.px(6)) {
            Text(verbatim: hint.text).settingsText(15.5, line: 21, weight: 400, em: -0.008, t).foregroundStyle(t.color(.lite)).lineLimit(1).minimumScaleFactor(0.8)
            Button { press(hint.button.tap) } label: {
                Text(verbatim: hint.button.title).settingsText(15.5, line: 21, weight: 640, em: -0.008, t).foregroundStyle(t.color(.accent)).lineLimit(1).fixedSize()
                    .padding(.horizontal, t.px(8)).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(WorkoutDim(id: "hint"))
        }
        .padding(.leading, t.px(20)).padding(.trailing, t.px(12))
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}

// MARK: - Its sets

/// The sets side by side, each its load over how many. One that is done has its tick and opens its sheet; the next one shows
/// the numbers under the finger.
struct WorkoutSets: View {
    let lift: WorkoutModel.Lift
    var next: Next?
    /// Just done: its tick comes with a bound.
    var fresh: Int?
    let open: (Int) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint
    @Environment(\.workoutRoom) private var room
    @Environment(\.workoutSlid) private var slid

    /// The next set with the numbers that stand there now.
    struct Next {
        /// Its place, from 0.
        let set: Int
        let lines: [String]
        let spoken: String

        init(_ at: WorkoutModel.At, _ desk: WorkoutDesk) {
            let load = desk.text(.load), count = desk.text(.count)
            set = at.set
            lines = WorkoutWords.lines(at.numbers, load: load, count: count)
            spoken = "Set \(at.set + 1), " + WorkoutWords.spoken(at.numbers, load: load, count: count) + ", next"
        }
    }

    private var gap: CGFloat { room.narrow ? 5 : 7 }
    private var side: CGFloat { t.px(room.narrow ? 12 : 16) }
    private static let least: CGFloat = 58, tick: CGFloat = 16

    /// How wide a field is, and whether they are more than there is room for.
    private var field: (wide: CGFloat, over: Bool) {
        let n = CGFloat(max(1, lift.sets.count)), wide = (room.width - 2 * side - gap * (n - 1)) / n, least = t.px(Self.least)
        return wide >= least ? (wide, false) : (least, true)
    }

    func lines(_ i: Int) -> [String] { next?.set == i ? next?.lines ?? [] : lift.sets[i].lines }

    /// The tick stands before the load, and over it where a field has no room for both.
    private func tall(_ wide: CGFloat) -> Bool {
        lift.sets.indices.contains { i in
            lift.sets[i].state == .done && ProgressWords.width(lines(i).first ?? "", t.uiFont(.body, 16, 660)) + t.px(Self.tick + 5) + 8 > wide
        }
    }

    var body: some View {
        let f = field, tall = tall(f.wide), high = t.px(tall ? room.low ? 58 : 60 : room.low ? 46 : 50)
        let row = HStack(spacing: gap) {
            ForEach(lift.sets.indices, id: \.self) { i in one(i, tall, high).frame(width: f.wide, height: high) }
        }
        .padding(.horizontal, side)
        Group {
            if f.over, paint?.wet == true {
                // the finger moves the dry one under it: this one goes along
                row.offset(x: -slid.wrappedValue).frame(width: room.width, height: high, alignment: .leading).clipped()
            } else if f.over {
                ScrollViewReader { r in
                    ScrollView(.horizontal, showsIndicators: false) { row }
                        .modifier(WorkoutSlider(to: slid))
                        .onAppear {
                            slid.wrappedValue = 0
                            if let next { r.scrollTo(next.set, anchor: .center) }
                        }
                }
                .frame(height: high)
            } else {
                row
            }
        }
        .padding(.top, t.px(room.low ? 6 : 7))
        .frame(width: room.width)
    }

    @ViewBuilder private func one(_ i: Int, _ tall: Bool, _ high: CGFloat) -> some View {
        let s = lift.sets[i], p = paint ?? WorkoutPaint(t), shape = RoundedRectangle(cornerRadius: t.px(16), style: .continuous)
        if s.state == .done {
            Button { open(i) } label: {
                words(i, tall).frame(maxWidth: .infinity, maxHeight: .infinity).background(shape.fill(s.mark == nil ? p.field : p.record)).contentShape(shape)
            }
            .buttonStyle(WorkoutDim(id: "set\(i)"))
            .accessibilityLabel(Text(verbatim: s.spoken))
            .accessibilityHint(Text(verbatim: "Puts it right"))
        } else {
            words(i, tall).frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { if next?.set == i { shape.strokeBorder(t.color(.accent), lineWidth: 2.5) } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: next?.set == i ? next?.spoken ?? "" : s.spoken))
        }
    }

    private func words(_ i: Int, _ tall: Bool) -> some View {
        let s = lift.sets[i], all = lines(i), done = s.state == .done, now = next?.set == i
        let top = Text(verbatim: all.first ?? "").settingsText(room.narrow ? 15 : 16, line: 19, weight: done || now ? 660 : 500, em: -0.02, t).foregroundStyle(t.color(done || now ? .text : .muted))
        return VStack(spacing: t.px(tall ? 1 : 0)) {
            if done, tall { LogTick(size: Self.tick).modifier(WorkoutBound(on: fresh == i)) }
            HStack(spacing: t.px(5)) {
                if done, !tall { LogTick(size: Self.tick).modifier(WorkoutBound(on: fresh == i)) }
                top
            }
            if all.count > 1 {
                Text(verbatim: all[1]).settingsText(14, line: tall ? 16 : 17, weight: now ? 560 : done ? 400 : 500, em: -0.02, t).foregroundStyle(t.color(now ? .text : done ? .lite : .muted))
            }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 3)
    }
}

/// Says how far a finger, or `scrollTo`, has moved it.
private struct WorkoutSlider: ViewModifier {
    let to: Binding<CGFloat>

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, x in to.wrappedValue = x }
        } else {
            content
        }
    }
}

/// Comes up with a small bound, once, where something has just been done.
struct WorkoutBound: ViewModifier {
    let on: Bool
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content.scaleEffect(on && !up && !still ? 0.2 : 1).opacity(on && !up && !still ? 0 : 1)
            .onAppear { withAnimation(on && !still ? .spring(duration: 0.3, bounce: 0.45) : nil) { up = true } }
    }
}

// MARK: - The big button

/// The one button at the bottom, always in the same place. It is dim while it takes no press because it has just become
/// another one.
struct WorkoutGo: View {
    let title: String
    var strong = true
    var dim = false
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint
    @Environment(\.workoutRoom) private var room

    var body: some View {
        Button(action: act) {
            Text(verbatim: title).settingsText(room.narrow ? 18 : 20, line: 25, weight: strong ? 680 : 620, em: -0.015, t)
                .foregroundStyle(t.color(strong ? .onAccent : .text)).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, t.px(18))
                .frame(maxWidth: .infinity, minHeight: t.px(60))
                .background(Capsule().fill(strong ? t.color(.accent) : (paint ?? WorkoutPaint(t)).button))
                .contentShape(Capsule())
        }
        .buttonStyle(WorkoutDim(id: "go", opacity: 0.85))
        .opacity(dim ? 0.45 : 1)
        .padding(.horizontal, t.px(16))
    }
}
#endif
