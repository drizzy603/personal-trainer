#if os(iOS)
import SwiftUI
import FPCore

/// A screen of the native Progress: its blocks from top to bottom, with the room between them. The main screen, every
/// page behind it and the day's card are this one list; it scrolls in whatever holds it. The room is the environment's
/// (`roomTheme`), and on the day's card `progressRaised` is set.
struct ProgressBlocksView: View {
    let blocks: [ProgressBlock]
    @Binding var kept: ProgressKept
    var today: ProgressDay?
    /// A curve's height without the names under it.
    var chart: CGFloat = 220
    /// How far above a block a scroll to it ends (`anchor`).
    var lead: CGFloat = 12
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t
    @Environment(\.logMain) private var main

    var body: some View {
        let logs = blocks.filter { $0.kind == "log" }.count
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(zip(Self.names(blocks), blocks.indices)), id: \.0) { name, i in
                view(blocks[i], after: i > 0 ? blocks[i - 1] : nil, many: logs > 1).background(alignment: .top) { TabAnchor(id: Self.anchor(name), over: lead) }
                    .padding(.top, room(blocks[i], after: i > 0 ? blocks[i - 1] : nil))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func room(_ b: ProgressBlock, after: ProgressBlock?) -> CGFloat { t.px(main ? Self.logGap(b, after: after) : Self.gap(b, after: after)) }

    /// The blocks' names in this list, to keep each one's place through a new model and to scroll to one: the first of an
    /// id is "id#1".
    static func names(_ blocks: [ProgressBlock]) -> [String] { ProgressWords.keys(blocks.map(\.id)) }

    /// What a scroll to the block of this name goes to.
    static func anchor(_ name: String) -> String { "at:" + name }

    @ViewBuilder private func view(_ block: ProgressBlock, after: ProgressBlock?, many: Bool) -> some View {
        switch block {
        case .month(let b): ProgressMonthCard(block: b, kept: $kept, today: today, actions: actions)
        case .tiles(let b): if b.bare { LogTilesView(block: b, actions: actions) } else { ProgressTilesView(block: b) }
        case .rows(let b): ProgressRowsCard(block: b, follows: Self.listed(after), kept: $kept, actions: actions)
        case .bars(let b): ProgressBarsCard(block: b, kept: $kept)
        case .curve(let b): ProgressCurveView(block: b, kept: $kept, height: chart)
        case .big(let b): ProgressBigView(block: b)
        case .log(let b): ProgressLogView(block: b, many: many, kept: $kept, actions: actions)
        case .stepper(let b): ProgressStepperView(block: b, actions: actions)
        case .note(let b): if main { LogNote(text: b.text) } else { ProgressFoot(text: b.text, centred: b.centred) }
        case .empty(let b): ProgressEmptyView(block: b, actions: actions)
        case .exercises(let b): LogExercisesView(block: b, kept: $kept, actions: actions)
        case .facts(let b): if b.big { LogBigFactsView(block: b).padding(.horizontal, t.px(20)) } else { LogFactsView(facts: b.facts).padding(.horizontal, t.px(20)) }
        case .records(let b): LogRecordsView(block: b)
        case .line(let b): LogLineView(block: b, actions: actions)
        case .ask(let b): LogAskView(block: b, actions: actions)
        case .coach(let b): LogCoachView(block: b, actions: actions)
        case .notice(let b): LogNoticesView(block: b, actions: actions)
        case .buttons(let b): LogButtonsView(block: b, actions: actions)
        }
    }

    /// The room over a block.
    static func gap(_ b: ProgressBlock, after: ProgressBlock?) -> CGFloat {
        var headed: Bool {
            switch b {
            case .rows(let r): return r.head != nil
            case .bars(let r): return r.head != nil
            default: return false
            }
        }
        guard let after else { return headed ? 4 : 0 }
        switch (b, after) {
        case (.tiles, _): return 12
        case (.log, .log): return 18
        case (.note(let n), _) where n.centred: return 30
        case (.note, .note): return 8
        // the giant number ends in its own room
        case (.note, .big): return 0
        case (.note, _): return 9
        case (_, .big): return headed ? 26 : 0
        case (_, .curve): return 26
        // a line of words belongs to what stands over it
        case (.line(let l), _) where !l.tick: return 9
        case _ where headed: return 26
        default: return 22
        }
    }

    /// A list, or the line that ends one: rows under it are its next ones.
    static func listed(_ b: ProgressBlock?) -> Bool {
        switch b {
        case .exercises, .rows, .line: return true
        default: return false
        }
    }

    /// The same on a main screen of the Log, where most of it stands on the ground.
    static func logGap(_ b: ProgressBlock, after: ProgressBlock?) -> CGFloat {
        switch b {
        case .exercises:
            switch after {
            case nil: return 6
            case .facts: return 12
            case .line(let l) where !l.tick: return 0
            default: return 14
            }
        case .line(let l): return l.tick ? 18 : 5
        case .facts(let f): return f.big ? 14 : 18
        case .buttons: return 18
        case .ask, .records: return 20
        case .coach: return 24
        case .big: return 16
        case .rows(let r) where r.bare && r.head == nil: return after == nil || listed(after) ? 0 : 14
        case .rows(let r) where r.bare: return 26
        case .tiles(let x) where x.bare: return 8
        case .note: return 6
        default: return 22
        }
    }
}

/// The main screen's title and, at its right, the week (under it when both do not fit).
struct ProgressTitle: View {
    let text: String
    let pill: ProgressPill?
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 0) {
                SettingsLargeTitle(text: text).fixedSize()
                if pill != nil {
                    Spacer(minLength: 0)
                    week.padding(.trailing, t.px(16)).padding(.bottom, t.px(18))
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                SettingsLargeTitle(text: text)
                week.padding(.horizontal, t.px(20)).padding(.bottom, t.px(16))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var week: some View {
        if let pill { ProgressPillButton(text: pill.text, chevron: true) { actions.press(pill.tap) } }
    }
}
#endif
