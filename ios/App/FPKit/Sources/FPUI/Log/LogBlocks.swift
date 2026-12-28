#if os(iOS)
import SwiftUI
import FPCore

// The small blocks that joined with the native Log.

/// Two to four figures in a row, each over its word; two and two, or one under the other, where they do not fit.
struct LogFactsView: View {
    let facts: [ProgressFact]
    var size: CGFloat = 24
    var line: CGFloat = 29
    var weight = 680
    var gap: CGFloat = 10
    @Environment(\.roomTheme) private var t

    var body: some View {
        // columns as wide as what stands in them asks for: "11,420 lb" is wider than "1"
        let needs = facts.map(need)
        ViewThatFits(in: .horizontal) {
            ProgressColumns(shares: needs.map { max($0, t.px(44)) }, gap: t.px(gap)) { each(facts, needs) }
            if facts.count > 2 {
                VStack(alignment: .leading, spacing: t.px(12)) {
                    ForEach(Array(stride(from: 0, to: facts.count, by: 2)), id: \.self) { i in
                        ProgressColumns(shares: [1, 1], gap: t.px(gap)) {
                            each(Array(facts[i..<min(i + 2, facts.count)]), Array(needs[i..<min(i + 2, facts.count)]))
                            if i + 1 == facts.count { Color.clear.frame(width: 0, height: 0) }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: t.px(12)) { each(facts, needs) }
        }
    }

    private func need(_ f: ProgressFact) -> CGFloat {
        max(LogFit.line(f.value, size, weight, -0.03, t), LogFit.line(f.words, 14, 400, -0.009, t))
    }

    private func each(_ facts: [ProgressFact], _ needs: [CGFloat]) -> some View {
        ForEach(Array(facts.enumerated()), id: \.offset) { i, f in
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: f.value).settingsText(size, line: line, weight: weight, em: -0.03, t).foregroundStyle(t.color(.text))
                Text(verbatim: f.words).settingsText(14, line: 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(f.value) \(f.words)"))
            .layoutValue(key: ProgressColumns.Need.self, value: needs[i])
        }
    }
}

/// What a finished workout came to: its figures side by side, the last one alone and the largest, with its words against the
/// last time.
struct LogBigFactsView: View {
    let block: ProgressFacts
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: t.px(8)) {
            if block.facts.count > 1 {
                HStack(alignment: .top, spacing: t.px(34)) {
                    ForEach(Array(block.facts.dropLast().enumerated()), id: \.offset) { _, f in figure(f, (66, 74), (56, 66)) }
                }
            }
            if let last = block.facts.last { figure(last, (84, 100), (72, 84), note: block.note) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func figure(_ f: ProgressFact, _ paper: LogFigure.Size, _ lime: LogFigure.Size, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LogFigure(text: f.value, paper: paper, lime: lime).foregroundStyle(t.color(.text))
            Text(verbatim: f.words).settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite)).lineLimit(1).minimumScaleFactor(0.6)
            if let note { Text(verbatim: note).settingsText(16, line: 22, weight: block.up ? 600 : 400, em: t.rowTracking, t).foregroundStyle(t.color(block.up ? .earnedInk : .muted)) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(f.value) \(f.words)" + (note.map { ", " + $0 } ?? "")))
    }
}

/// What a workout beat, on the earned colour.
struct LogRecordsView: View {
    let block: ProgressRecords
    @Environment(\.roomTheme) private var t

    var body: some View {
        let p = ProgressPaint(t)
        VStack(alignment: .leading, spacing: t.px(12)) {
            ForEach(Array(block.records.enumerated()), id: \.offset) { _, r in
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: r.title).settingsText(17, line: 22, weight: 620, em: -0.012, t)
                    LogFigure(text: r.text, paper: (40, 50), lime: (34, 44))
                    if let note = r.note { LogSentence(note).settingsText(16, line: 21, weight: 500, em: -0.012, t) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(p.tagInk)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: t.px(13), leading: t.px(20), bottom: t.px(14), trailing: t.px(20)))
        .background(RoundedRectangle(cornerRadius: t.px(26), style: .continuous).fill(p.tag))
        .padding(.horizontal, t.px(16))
    }
}

/// One line of words: done with a tick, or with a small thing to press at its end.
struct LogLineView: View {
    let block: ProgressLine
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        if block.tick {
            HStack(alignment: .top, spacing: t.px(10)) {
                LogTick(size: 26)
                Text(verbatim: block.text).settingsText(19, line: 26, weight: 600, em: -0.018, t).foregroundStyle(t.color(.text))
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, t.px(20))
            if let action = block.action { word(action).padding(.horizontal, t.px(20)) }
        } else if let action = block.action {
            // its press area reaches over the row's own height
            ViewThatFits(in: .horizontal) {
                HStack(spacing: t.px(8)) { text.fixedSize(); Spacer(minLength: 0); word(action) }
                VStack(alignment: .leading, spacing: 0) { text; word(action) }
            }
            .padding(.horizontal, t.px(20))
            .frame(minHeight: t.px(36))
        } else {
            text.frame(maxWidth: .infinity, minHeight: t.px(36), alignment: .leading).padding(.horizontal, t.px(20))
        }
    }

    private var text: some View { Text(verbatim: block.text).settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite)) }

    private func word(_ b: ProgressButton) -> some View {
        Button { actions.press(b.tap) } label: {
            Text(verbatim: b.title).settingsText(16, line: 21, weight: 560, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                .padding(.horizontal, t.px(12))
                .frame(minHeight: max(44, t.px(44)))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .padding(.horizontal, t.px(-12)).padding(.vertical, t.px(-4))
    }
}

/// A sentence on the ground.
struct LogNote: View {
    let text: String
    @Environment(\.roomTheme) private var t

    var body: some View {
        LogSentence(text).settingsText(16, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, t.px(20))
    }
}

/// A sentence set large, and what can be answered.
struct LogAskView: View {
    let block: ProgressAsk
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LogSentence(block.text).settingsText(24, line: 30, weight: 660, em: -0.025, t).foregroundStyle(t.color(.text))
                .accessibilityAddTraits(.isHeader)
            if let note = block.note {
                LogSentence(note).settingsText(17, line: 23, weight: 400, em: -0.016, t).foregroundStyle(t.color(.lite)).padding(.top, t.px(6))
            }
            if block.first != nil || block.quiet != nil {
                LogPair(first: block.first, quiet: block.quiet, press: actions.press).padding(.top, t.px(14))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, t.px(20))
    }
}

/// What the Coach says today, and the way to ask.
struct LogCoachView: View {
    let block: ProgressCoach
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: t.px(8)) {
                Text(verbatim: block.head).settingsText(15, line: 20, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let hide = block.hide, block.text != nil {
                    Button { actions.press(hide) } label: {
                        Image(systemName: "xmark").font(.system(size: t.px(13), weight: .semibold)).foregroundStyle(t.color(.muted))
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PressDim(opacity: 0.6))
                    .accessibilityLabel(Text(verbatim: "Hide until tomorrow"))
                    .padding(.vertical, -12).padding(.trailing, -14)
                }
            }
            if let text = block.text {
                LogSentence(text).settingsText(19, line: 26, weight: 400, em: -0.016, t).foregroundStyle(t.color(.text)).padding(.top, t.px(3))
            } else if block.busy {
                HStack(spacing: t.px(10)) {
                    ProgressView().controlSize(.small).tint(t.color(.muted))
                    Text(verbatim: "Writing a note for today").settingsText(16, line: 26, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                }
                .accessibilityElement(children: .combine)
                .padding(.top, t.px(3))
            }
            if let ask = block.ask { field(ask).padding(.top, t.px(13)).padding(.horizontal, t.px(-4)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, t.px(20))
    }

    /// It looks like the chat's field and opens the chat.
    private func field(_ ask: ProgressPill) -> some View {
        Button { actions.press(ask.tap) } label: {
            HStack(spacing: t.px(10)) {
                Text(verbatim: ask.text).settingsText(16, line: 21, weight: 400, em: t.rowTracking, t)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up").font(.system(size: t.px(16), weight: .semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(ProgressPaint.hint(t))
            .padding(.horizontal, t.px(20))
            .frame(maxWidth: .infinity, minHeight: t.px(48))
            .background(RoundedRectangle(cornerRadius: t.px(24), style: .circular).fill(ProgressPaint(t).rest))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .accessibilityLabel(Text(verbatim: ask.text))
    }
}

/// What the app has to say: one on the ground between two lines, or on its own page a card each.
struct LogNoticesView: View {
    let block: ProgressNotices
    let actions: ProgressActions
    @Environment(\.logMain) private var main
    @Environment(\.roomTheme) private var t

    var body: some View {
        if main {
            VStack(spacing: 0) {
                LogHairline()
                each(20)
                LogHairline()
            }
        } else {
            VStack(spacing: t.px(12)) {
                ForEach(Array(zip(ProgressWords.keys(block.notices.map(\.id)), block.notices)), id: \.0) { _, n in ProgressCard { notice(n, 16) } }
                if let more = block.more { ProgressCard { self.more(more, 16) } }
            }
        }
    }

    @ViewBuilder private func each(_ edge: CGFloat) -> some View {
        ForEach(Array(zip(ProgressWords.keys(block.notices.map(\.id)), block.notices.indices)), id: \.0) { _, i in
            if i > 0 { LogHairline() }
            notice(block.notices[i], edge)
        }
        if let more = block.more {
            LogHairline()
            self.more(more, edge)
        }
    }

    private func notice(_ n: ProgressNotices.Notice, _ edge: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: t.px(3)) {
                LogSentence(n.title).settingsText(18, line: 24, weight: 600, em: -0.018, t).foregroundStyle(t.color(.text)).accessibilityAddTraits(.isHeader)
                if let text = n.text { LogSentence(text).settingsText(15, line: 21, weight: 400, em: -0.008, t).foregroundStyle(t.color(.muted)) }
            }
            .accessibilityElement(children: .combine)
            if !n.facts.isEmpty { LogFactsView(facts: n.facts, size: 22, line: 28, weight: 660).padding(.top, t.px(12)) }
            if n.first != nil || n.quiet != nil {
                LogPair(first: n.first, quiet: n.quiet, soft: true, height: 46, size: 16, gap: 8, press: actions.press).padding(.top, t.px(14))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: t.px(17), leading: t.px(edge), bottom: t.px(18), trailing: t.px(edge)))
    }

    private func more(_ p: ProgressPill, _ edge: CGFloat) -> some View {
        Button { actions.press(p.tap) } label: {
            HStack(spacing: t.px(8)) {
                Text(verbatim: p.text).settingsText(17, line: 22, weight: 560, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                Spacer(minLength: 0)
                SettingsChevron()
            }
            .padding(.horizontal, t.px(edge))
            .frame(maxWidth: .infinity, minHeight: t.px(54))
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .accessibilityLabel(Text(verbatim: p.text))
    }
}

/// Quiet buttons, one under the other.
struct LogButtonsView: View {
    let block: ProgressButtonList
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(spacing: t.px(10)) {
            ForEach(Array(block.buttons.enumerated()), id: \.offset) { _, b in LogButton(title: b.title, strong: false) { actions.press(b.tap) } }
        }
        .padding(.horizontal, t.px(20))
    }
}
#endif
