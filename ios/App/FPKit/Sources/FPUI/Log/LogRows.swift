#if os(iOS)
import SwiftUI
import FPCore

/// A plain row with what joined with the native Log: a tick, a quiet word after its name, a second line under its value, a
/// small button, a red one that deletes; in a card, or on the ground with larger words (`bare`), larger still where the
/// screen is this one thing (`large`).
struct LogPlainRow: View {
    let row: ProgressRow.Plain
    var bare = false
    var large = false
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    /// Progress' own row has no place for these.
    static func wants(_ r: ProgressRow.Plain) -> Bool { r.tick || r.tag != nil || r.under != nil || r.button != nil || r.remove != nil }

    private var acts: Bool {
        if case .act = row.tap { return true }
        return false
    }
    private var edge: CGFloat { bare ? 20 : 16 }
    private var name: (size: CGFloat, line: CGFloat, weight: Int, em: CGFloat) {
        large ? (25, 31, 700, -0.03) : bare ? (18, 23, 600, -0.018) : (17, 22, t.rowWeight, t.rowTracking)
    }
    private var high: CGFloat {
        if large { return row.sub == nil && row.under == nil ? 60 : 84 }
        return bare ? (row.sub == nil && row.under == nil ? 60 : 74) : (row.sub == nil && row.under == nil ? 54 : 66)
    }

    var body: some View {
        Group {
            if let b = row.button {
                // the button under the words where the two would not stand side by side
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) { pressed; pill(b).padding(.trailing, t.px(edge)) }
                        .frame(idealWidth: wordy + t.px(2 * edge + 36) + LogFit.line(b.text, 16, 600, 0, t), maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 0) { pressed; pill(b).padding(.leading, t.px(edge)).padding(.bottom, t.px(12)) }
                }
            } else {
                HStack(spacing: 0) {
                    pressed
                    if let act = row.remove { trash(act).padding(.trailing, t.px(edge - 13)) }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var wordy: CGFloat {
        max(LogFit.word(row.title, name.size, name.weight, name.em, t), row.sub.map { LogFit.word($0, 14.5, 400, -0.01, t) } ?? 0, t.px(110))
    }

    private var pressed: some View {
        ProgressPressed(tap: row.tap, words: [row.title, row.tag, row.tick ? "done" : nil, row.value, row.under, row.sub], press: actions.press) { look }
    }

    private var look: some View {
        HStack(spacing: t.px(12)) {
            if let icon = row.icon { SettingsTile(icon: icon) }
            SettingsRowLayout(gap: t.px(14), line: t.px(1)) {
                LogWords(parts: title, size: name.size, line: name.line, em: name.em)
                    .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
                if let sub = row.sub {
                    Text(verbatim: sub).settingsText(bare ? 14.5 : 13.5, line: bare ? 19 : 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted))
                        .layoutValue(key: SettingsRowLayout.PartKey.self, value: .sub)
                }
                if row.value != nil || row.under != nil { value.layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if row.tick { LogTick() }
            if row.tap != nil, !acts, row.button == nil { SettingsChevron() }
        }
        .padding(.horizontal, t.px(edge)).padding(.vertical, t.px(8))
        .frame(maxWidth: .infinity, minHeight: t.px(high))
        .contentShape(Rectangle())
    }

    private var title: [LogWords.Part] {
        var parts = [LogWords.Part(text: row.title, ink: acts ? .accent : .text, weight: name.weight)]
        if let tag = row.tag { parts += [.init(text: "  ", size: 14), .init(text: tag, size: 14, whole: true)] }
        return parts
    }

    private var value: some View {
        VStack(alignment: .trailing, spacing: 0) {
            if let v = row.value {
                Text(verbatim: v).settingsText(bare ? 20 : 17, line: bare ? 25 : 22, weight: bare ? 680 : 600, em: bare ? -0.02 : t.rowTracking, t).foregroundStyle(t.color(.text))
            }
            if let under = row.under {
                Text(verbatim: under).settingsText(bare ? 14.5 : 13.5, line: bare ? 19 : 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted))
            }
        }
    }

    private func pill(_ b: ProgressPill) -> some View {
        Button { actions.press(b.tap) } label: {
            Text(verbatim: b.text).settingsText(16, line: 21, weight: 600, em: 0, t).foregroundStyle(t.color(.accent)).lineLimit(1).fixedSize()
                .padding(.horizontal, t.px(18))
                .frame(minHeight: max(44, t.px(44)))
                .background(RoundedRectangle(cornerRadius: t.px(22), style: .circular).fill(ProgressPaint(t).button))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .accessibilityLabel(Text(verbatim: "\(b.text), \(row.title)"))
    }

    private func trash(_ act: String) -> some View {
        Button { actions.press(.act(act, value: nil)) } label: {
            Image(systemName: "trash").font(.system(size: t.px(16), weight: .medium)).foregroundStyle(ProgressPaint(t).red)
                .frame(width: max(44, t.px(44)), height: max(44, t.px(44)))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .accessibilityLabel(Text(verbatim: "Delete \(row.title)"))
    }
}

/// Figures on the ground, a line between two.
struct LogTilesView: View {
    let block: ProgressTiles
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ProgressColumns(shares: block.tiles.map { _ in 1 }, gap: 0, level: true) { each(true) }
            VStack(spacing: 0) { each(false) }
        }
    }

    private func each(_ side: Bool) -> some View {
        ForEach(Array(block.tiles.enumerated()), id: \.offset) { i, tile in
            ProgressPressed(tap: tile.tap, words: ["\(tile.big) \(tile.words)", tile.note], press: actions.press) { look(tile, side) }
                .overlay(alignment: .topLeading) {
                    if i > 0 {
                        if side { t.color(.border).frame(width: 0.7).padding(.vertical, t.px(16)).allowsHitTesting(false) } else { LogHairline().padding(.horizontal, t.px(20)) }
                    }
                }
                .layoutValue(key: ProgressColumns.Need.self, value: max(LogFit.line(tile.big, 30, 660, -0.03, t), LogFit.word(tile.words, 15, 400, -0.008, t)) + 2 * t.px(20))
        }
    }

    private func look(_ tile: ProgressTiles.Tile, _ level: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: tile.big).settingsText(30, line: 36, weight: 660, em: -0.03, t).foregroundStyle(t.color(.text))
            Text(verbatim: tile.words).settingsText(15, line: 19, weight: 400, em: -0.008, t).foregroundStyle(t.color(.muted))
            if let note = tile.note { Text(verbatim: note).settingsText(14, line: 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.lite)).padding(.top, t.px(5)) }
        }
        .padding(EdgeInsets(top: t.px(15), leading: t.px(20), bottom: t.px(17), trailing: t.px(20)))
        .frame(maxWidth: .infinity, maxHeight: level ? .infinity : nil, alignment: .topLeading)
        .contentShape(Rectangle())
    }
}
#endif
