#if os(iOS)
import SwiftUI
import FPCore

// The blocks of one figure or a few words.

/// One or two figures side by side, the week's days as dots under the first.
struct ProgressTilesView: View {
    let block: ProgressTiles
    @Environment(\.roomTheme) private var t

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ProgressColumns(shares: block.tiles.map { _ in 1 }, gap: t.px(12), level: true) { each(true) }
            VStack(spacing: t.px(12)) { each(false) }
        }
        .padding(.horizontal, t.px(16))
    }

    private func each(_ level: Bool) -> some View {
        let font = t.uiFont(.body, 28, 660)
        return ForEach(Array(block.tiles.enumerated()), id: \.offset) { _, tile in
            self.tile(tile, level: level).layoutValue(key: ProgressColumns.Need.self, value: max(ProgressWords.width(tile.big, font), t.px(82)) + 2 * t.px(16))
        }
    }

    /// `level`: as high as the one beside it.
    private func tile(_ tile: ProgressTiles.Tile, level: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.px(26), style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: tile.big).settingsText(28, line: 34, weight: 660, em: -0.03, t).foregroundStyle(t.color(.text))
            Text(verbatim: tile.words).settingsText(14, line: 19, weight: 400, em: -0.006, t).foregroundStyle(t.color(.muted))
            if let dots = tile.dots { self.dots(dots).padding(.top, t.px(11)) }
            if let note = tile.note {
                Text(verbatim: note).settingsText(13.5, line: 18, weight: 400, em: -0.012, t).foregroundStyle(t.color(.muted)).padding(.top, t.px(9))
            }
        }
        .padding(EdgeInsets(top: t.px(15), leading: t.px(16), bottom: t.px(16), trailing: t.px(16)))
        .frame(maxWidth: .infinity, minHeight: t.px(112), maxHeight: level ? .infinity : nil, alignment: .topLeading)
        .background(shape.fill(t.color(.card)))
        .overlay(shape.stroke(t.color(.border), lineWidth: 0.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ["\(tile.big) \(tile.words)", tile.note].compactMap { $0 }.joined(separator: ", ")))
    }

    private func dots(_ dots: [ProgressTiles.Dot]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(dots.enumerated()), id: \.offset) { i, dot in
                if i > 0 { Spacer(minLength: 2) }
                Group {
                    switch dot {
                    case .none: Circle().fill(ProgressPaint(t).quiet)
                    case .planned: Circle().strokeBorder(t.color(.muted), lineWidth: 1.5)
                    case .done(let kind): Circle().fill(ProgressPaint.kind(kind, t))
                    }
                }
                .frame(width: t.px(10), height: t.px(10))
            }
        }
        .frame(maxWidth: t.px(118))
    }
}

/// The giant number without a chart.
struct ProgressBigView: View {
    let block: ProgressBig
    @Environment(\.roomTheme) private var t
    @Environment(\.logMain) private var main

    var body: some View {
        let paper = t.flavor == .paper
        // on a main screen of the Log it is the largest thing there is
        let size: CGFloat = main ? (paper ? 96 : 82) : paper ? 56 : 44, line: CGFloat = main ? (paper ? 100 : 92) : paper ? 62 : 50
        let font = FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : main ? 800 : 700, size: t.px(size))
        let number = Text(verbatim: block.num).font(Font(font)).tracking(paper ? 0 : t.px(main ? -4.2 : -1.76)).cssLineHeight(t.px(line), font: font)
            .foregroundStyle(t.color(.text)).lineLimit(1)
        let unit = Text(verbatim: block.unit).settingsText(main ? 22 : 20, line: main ? 28 : 26, weight: main ? 500 : 400, em: -0.01, t).foregroundStyle(t.color(.muted))
        VStack(alignment: .leading, spacing: 0) {
            Group {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: t.px(main ? (paper ? 9 : 12) : 7)) { number.fixedSize(); unit.lineLimit(1).fixedSize() }
                    VStack(alignment: .leading, spacing: 0) { number.minimumScaleFactor(0.4); unit }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, block.tick ? t.px(42) : 0)
                .overlay(alignment: .trailing) { if block.tick { LogTick(size: 30) } }
                if let words = block.words {
                    Text(verbatim: words).settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite)).padding(.top, t.px(4))
                }
                ForEach(Array(block.lines.enumerated()), id: \.offset) { i, line in
                    Text(verbatim: main ? LogSentence.glued(line) : line).accessibilityLabel(Text(verbatim: line)).settingsText(i == 0 ? 18 : 16, line: i == 0 ? 24 : 22, weight: 400, em: t.rowTracking, t)
                        .foregroundStyle(t.color(i == 0 ? .text : .muted)).padding(.top, t.px(i == 0 ? 5 : 1))
                }
            }
            .accessibilityElement(children: .combine)
            if let part = block.part { ProgressPart(part: part).padding(.top, t.px(14)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: t.px(4), leading: t.px(20), bottom: t.px(main ? 0 : 18), trailing: t.px(20)))
    }
}

/// A figure with a step down and a step up.
struct ProgressStepperView: View {
    let block: ProgressStepper
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ProgressCard {
                // the words over the buttons where they would not stand between them on one line
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: t.px(10)) {
                        side(block.down, "minus", "Less")
                        figure.fixedSize().frame(idealWidth: widest, maxWidth: .infinity)
                        side(block.up, "plus", "More")
                    }
                    VStack(spacing: t.px(8)) {
                        figure.frame(maxWidth: .infinity)
                        HStack(spacing: t.px(10)) { side(block.down, "minus", "Less"); Spacer(minLength: 0); side(block.up, "plus", "More") }
                    }
                }
                .padding(t.px(16))
            }
            if let foot = block.foot { ProgressFoot(text: foot).padding(.top, t.px(9)) }
        }
    }

    /// With any number of two digits: the buttons do not move from under the finger between week 9 and week 10.
    private var widest: CGFloat {
        let big = block.big.replacingOccurrences(of: "[0-9]+", with: "00", options: .regularExpression)
        return max(ProgressWords.width(big, t.uiFont(.body, 34, 680), tracking: t.tracking(em: -0.035, of: 34)), ProgressWords.width(block.words, t.uiFont(.body, 15, 400)))
    }

    private var figure: some View {
        VStack(spacing: 0) {
            Text(verbatim: block.big).multilineTextAlignment(.center).settingsText(34, line: 40, weight: 680, em: -0.035, t).foregroundStyle(t.color(.text))
            Text(verbatim: block.words).multilineTextAlignment(.center).settingsText(15, line: 20, weight: 400, em: -0.008, t).foregroundStyle(t.color(.muted))
        }
        .accessibilityElement(children: .combine)
    }

    private func side(_ side: ProgressStepper.Side?, _ symbol: String, _ word: String) -> some View {
        ProgressRoundButton(symbol: symbol, spoken: side?.spoken ?? word, circle: 52, glyph: 18, enabled: side != nil) {
            if let side { actions.press(side.tap) }
        }
    }
}

/// What stands where nothing is logged yet.
struct ProgressEmptyView: View {
    let block: ProgressEmpty
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        ProgressCard {
            VStack(spacing: 0) {
                Text(verbatim: block.title).multilineTextAlignment(.center).settingsText(22, line: 28, weight: 600, em: -0.02, t).foregroundStyle(t.color(.text))
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: block.text).multilineTextAlignment(.center).settingsText(15, line: 20, weight: 400, em: -0.008, t).foregroundStyle(t.color(.muted)).padding(.top, t.px(6))
                if let button = block.button {
                    Button { actions.press(button.tap) } label: {
                        Text(verbatim: button.text)
                            .settingsText(17, line: 22, weight: 600, em: t.rowTracking, t)
                            .foregroundStyle(t.color(.onAccent))
                            .padding(.horizontal, t.px(16))
                            .frame(maxWidth: .infinity, minHeight: t.px(48))
                            .background(Capsule().fill(t.color(.accent)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressDim(opacity: 0.6))
                    .padding(.top, t.px(20))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets(top: t.px(28), leading: t.px(16), bottom: t.px(16), trailing: t.px(16)))
        }
    }
}
#endif
