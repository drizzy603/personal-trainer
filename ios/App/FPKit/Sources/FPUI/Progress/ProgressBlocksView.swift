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

    var body: some View {
        let logs = blocks.filter { $0.kind == "log" }.count
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(zip(Self.names(blocks), blocks.indices)), id: \.0) { name, i in
                view(blocks[i], many: logs > 1).background(alignment: .top) { TabAnchor(id: Self.anchor(name), over: lead) }
                    .padding(.top, t.px(Self.gap(blocks[i], after: i > 0 ? blocks[i - 1] : nil)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The blocks' names in this list, to keep each one's place through a new model and to scroll to one: the first of an
    /// id is "id#1".
    static func names(_ blocks: [ProgressBlock]) -> [String] { ProgressWords.keys(blocks.map(\.id)) }

    /// What a scroll to the block of this name goes to.
    static func anchor(_ name: String) -> String { "at:" + name }

    @ViewBuilder private func view(_ block: ProgressBlock, many: Bool) -> some View {
        switch block {
        case .month(let b): ProgressMonthCard(block: b, kept: $kept, today: today, actions: actions)
        case .tiles(let b): ProgressTilesView(block: b)
        case .rows(let b): ProgressRowsCard(block: b, kept: $kept, actions: actions)
        case .bars(let b): ProgressBarsCard(block: b, kept: $kept)
        case .curve(let b): ProgressCurveView(block: b, kept: $kept, height: chart)
        case .big(let b): ProgressBigView(block: b)
        case .log(let b): ProgressLogView(block: b, many: many, kept: $kept, actions: actions)
        case .stepper(let b): ProgressStepperView(block: b, actions: actions)
        case .note(let b): ProgressFoot(text: b.text, centred: b.centred)
        case .empty(let b): ProgressEmptyView(block: b, actions: actions)
        case .exercises, .facts, .line, .ask, .coach, .notice, .buttons: EmptyView()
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
        case _ where headed: return 26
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
