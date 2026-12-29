#if os(iOS)
import SwiftUI
import FPCore

/// A day's lifts, each with its load large: on the Log's own ground, or in a card on a page over it.
struct LogExercisesView: View {
    let block: ProgressExercises
    @Binding var kept: ProgressKept
    let actions: ProgressActions
    @Environment(\.logMain) private var main
    @Environment(\.roomTheme) private var t

    var body: some View {
        if main { VStack(spacing: 0) { rows } } else { ProgressCard { rows } }
    }

    private var edge: CGFloat { main ? 20 : 16 }

    private var rows: some View {
        ForEach(Array(zip(ProgressWords.keys(block.rows.map(\.id)), block.rows.indices)), id: \.0) { _, i in
            row(i)
                // the two halves of a superset are one thing: no line between them
                .overlay(alignment: .top) {
                    if i > 0, !block.rows[i].joined { LogHairline().padding(.horizontal, t.px(edge)) }
                }
        }
    }

    @ViewBuilder private func row(_ i: Int) -> some View {
        let r = block.rows[i], look = LogExerciseRow(row: r, leads: block.leads(i), main: main)
        if r.folds {
            let name = ProgressKept.fold(block, i), open = kept.open.contains(name)
            let fold = { withAnimation(.easeInOut(duration: 0.2)) { kept.open.formSymmetricDifference([name]) } }
            VStack(alignment: .leading, spacing: 0) {
                Button(action: fold) { look }
                    .buttonStyle(SettingsRowPress(lit: false))
                    .settingsSpoken(look.spoken, value: open ? "Open" : "Closed", enabled: true, act: fold)
                if open { LogFold(row: r, actions: actions).padding(.horizontal, t.px(edge)).transition(.opacity) }
            }
            .clipped()
        } else {
            ProgressPressed(tap: r.tap, words: [look.spoken], press: actions.press) { look }
        }
    }
}

/// The line between two rows on the ground.
struct LogHairline: View {
    @Environment(\.roomTheme) private var t
    var body: some View { t.color(.border).frame(height: 0.7).allowsHitTesting(false).accessibilityHidden(true) }
}

struct LogExerciseRow: View {
    let row: ProgressExercises.Row
    /// The first half of a superset.
    let leads: Bool
    let main: Bool
    /// "Changed by you": whose it is, where a page tells (the programme's).
    var yours: String?
    @Environment(\.roomTheme) private var t

    /// All of it in one sentence.
    var spoken: String {
        var said: [String] = []
        if leads { said.append("Superset") }
        said.append(row.title)
        if row.state == .next { said.append("next") }
        said += [row.tag, row.mark].compactMap { $0 }
        switch row.figure {
        case .number(let n, let unit)?: said.append(unit.isEmpty ? n : "\(n) \(unit)")
        case .word(let w)?: said.append(w)
        case nil: break
        }
        said += [row.sets, row.sub, row.up, yours.map(ProgressWords.small)].compactMap { $0 }
        return said.joined(separator: ", ")
    }

    /// While the workout is under way: this one is done. (On a day that is over they all are, and none says so.)
    private var ticked: Bool { row.state == .done && !row.folds }

    private static let size: CGFloat = 17, weight = 600, em: CGFloat = -0.018

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: t.px(12)) {
                words.frame(maxWidth: .infinity, alignment: .leading)
                figure(.trailing)
            }
            .frame(idealWidth: needed, maxWidth: .infinity)
            // the figure under the name where the two would not stand side by side with every word whole
            VStack(alignment: .leading, spacing: t.px(4)) {
                words
                figure(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, t.px(main ? 20 : 16))
        .padding(.vertical, t.px(main ? 8 : 11))
        .frame(maxWidth: .infinity, minHeight: t.px(main ? 74 : 78))
        .contentShape(Rectangle())
    }

    // MARK: The words

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            if leads { Text(verbatim: "Superset").settingsText(13.5, line: 18, weight: 560, em: -0.009, t).foregroundStyle(t.color(.muted)) }
            if let mark = row.mark {
                // under the name where the two do not stand on one line: a mark breaks no name in two
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: t.px(8)) { title; LogMark(text: mark) }
                    VStack(alignment: .leading, spacing: t.px(3)) { title; LogMark(text: mark) }
                }
            } else {
                title
            }
            if !under.isEmpty { LogWords(parts: under, size: 14.5, line: 19).padding(.top, t.px(2)) }
        }
    }

    private var title: some View {
        HStack(spacing: t.px(8)) {
            LogWords(parts: name, size: Self.size, line: 22, em: Self.em)
            if ticked { LogTick() }
        }
    }

    private var name: [LogWords.Part] {
        var parts = [LogWords.Part(text: row.title, ink: .text, weight: Self.weight)]
        if let tag = row.tag { parts += [.init(text: "  ", size: 14), .init(text: tag, size: 14, whole: true)] }
        return parts
    }

    private var under: [LogWords.Part] {
        var parts: [LogWords.Part] = []
        if row.state == .next { parts.append(.init(text: row.sub == nil && row.up == nil ? "Next" : "Next. ", ink: .text, weight: 600)) }
        if let sub = row.sub { parts.append(.init(text: sub)) }
        if let up = row.up {
            if row.sub != nil { parts.append(.init(text: ", ")) }
            parts.append(.init(text: up, ink: row.gain ? .earnedInk : .muted, weight: row.gain ? 560 : 400, whole: true))
        }
        if let yours {
            if !parts.isEmpty { parts.append(.init(text: ", ")) }
            parts.append(.init(text: parts.isEmpty ? yours : ProgressWords.small(yours), ink: .lite, weight: 600, whole: true))
        }
        return parts
    }

    // MARK: The figure

    /// The number's face: Anton or the heavy Inter of the giant figures on the Log's ground, the text's own in a card.
    private var number: (font: UIFont, line: CGFloat, kern: CGFloat) {
        if !main { return (t.uiFont(.body, 26, 700), 30, t.tracking(em: -0.035, of: 26)) }
        return t.flavor == .paper ? (FPFonts.uiFont(family: t.family(.display), weight: 400, size: t.px(34)), 36, 0)
            : (FPFonts.uiFont(family: t.family(.display), weight: 800, size: t.px(32)), 36, t.px(-1.6))
    }

    private func figure(_ side: HorizontalAlignment) -> some View {
        let n = number
        return VStack(alignment: side, spacing: 0) {
            switch row.figure {
            case .number(let num, let unit)?:
                HStack(alignment: .firstTextBaseline, spacing: t.px(4)) {
                    Text(verbatim: num).font(Font(n.font)).tracking(n.kern).cssLineHeight(t.px(n.line), font: n.font).foregroundStyle(t.color(.text)).contentTransition(.numericText())
                    if !unit.isEmpty { Text(verbatim: unit).settingsText(15, line: 19, weight: 400, em: 0, t).foregroundStyle(t.color(.muted)) }
                }
            case .word(let word)?:
                Text(verbatim: word).settingsText(17, line: 24, weight: 600, em: -0.018, t).foregroundStyle(t.color(.text))
            case nil: EmptyView()
            }
            if let sets = row.sets { Text(verbatim: sets).settingsText(14.5, line: 19, weight: 400, em: -0.01, t).foregroundStyle(t.color(.lite)) }
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// The least width at which every word of the row stands whole beside its figure.
    private var needed: CGFloat {
        var side: CGFloat = row.sets.map { LogFit.line($0, 14.5, 400, -0.01, t) } ?? 0
        switch row.figure {
        case .number(let num, let unit)?:
            side = max(side, ProgressWords.width(num, number.font, tracking: number.kern) + (unit.isEmpty ? 0 : t.px(4) + LogFit.line(unit, 15, 400, 0, t)))
        case .word(let w)?: side = max(side, LogFit.line(w, 17, 600, -0.018, t))
        case nil: break
        }
        let beside: CGFloat = ticked ? t.px(28) : 0
        let mark = row.mark.map { t.px(2 * LogMark.pad) + LogFit.line($0, 13, 600, 0, t) } ?? 0
        let title = LogFit.word(row.title, Self.size, Self.weight, Self.em, t) + beside
        let tag = row.tag.map { LogFit.line($0, 14, 400, Self.em, t) + beside } ?? 0
        let sub = [row.sub.map { LogFit.word($0, 14.5, 400, -0.01, t) }, row.up.map { LogFit.line($0, 14.5, 560, -0.01, t) }].compactMap { $0 }.max() ?? 0
        return max(title, tag, sub, mark) + t.px(12) + side + 2
    }
}

/// What a lift of a day that is over holds: its sets, its note, and the way to all of it.
private struct LogFold: View {
    let row: ProgressExercises.Row
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: t.px(4)) {
                ForEach(Array(row.lines.enumerated()), id: \.offset) { i, line in
                    HStack(alignment: .firstTextBaseline, spacing: t.px(10)) {
                        Text(verbatim: "\(i + 1)").settingsText(14.5, line: 21, weight: 400, em: 0, t).foregroundStyle(t.color(.muted)).frame(minWidth: t.px(16), alignment: .leading)
                        Text(verbatim: line).settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: "Set \(i + 1), \(line)"))
                }
            }
            if let note = row.note { Text(verbatim: note).settingsText(14.5, line: 19, weight: 400, em: -0.01, t).foregroundStyle(t.color(.muted)).padding(.top, t.px(8)) }
            if let more = row.more {
                Button { actions.press(more.tap) } label: {
                    HStack(spacing: t.px(8)) {
                        Text(verbatim: more.text).settingsText(16, line: 21, weight: 560, em: t.rowTracking, t).foregroundStyle(t.color(.accent))
                        Spacer(minLength: 0)
                        SettingsChevron()
                    }
                    .frame(minHeight: max(44, t.px(44)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressDim(opacity: 0.6))
                .accessibilityLabel(Text(verbatim: more.text))
                .padding(.top, t.px(2))
            }
        }
        .padding(.bottom, t.px(row.more == nil ? 16 : 6))
    }
}
#endif
