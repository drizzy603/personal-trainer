#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// One screen of the native Settings: the list, or a page over it. A plain scroll view of cards: `List`'s inset-grouped
/// style draws no edge around a card, and its cells are made as they come into view, which would take a field out from
/// under the owner's typing; the whole of Settings is some fifty rows.
struct SettingsScreen: View {
    @ObservedObject var store: SettingsStore
    /// nil: the list.
    let page: String?
    /// The first frame's room, until the page's first model.
    let room: Room
    let paper: Bool
    /// The list only: its large title has scrolled away under the bar, or is back.
    var titleGone: (Bool) -> Void = { _ in }
    /// The bar's height, which the list's own title stands in (a page's words start under it).
    var bar: CGFloat = 0
    /// The whole column, not in a scroll view: a scroll view gives a test no accessibility elements, and a picture only
    /// its first screenful.
    var unscrolled = false

    @Environment(\.dynamicTypeSize) private var system
    @AccessibilityFocusState private var spoken: String?
    @State private var gone = false

    private var theme: RoomTheme {
        guard let m = store.model else { return .defaults(room, paper: paper) }
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
    }

    private var sections: [SettingsModel.Section] {
        page.map { store.page($0)?.sections ?? [] } ?? store.model?.sections ?? []
    }

    var body: some View {
        let t = theme
        ScrollViewReader { scroller in
            Group {
                if unscrolled {
                    column
                } else {
                    ScrollView { column }
                        .modifier(SettingsScroll(list: page == nil, ground: t.color(.bg), gone: $gone,
                                                 threshold: page == nil ? t.px(44) : 3, bar: page == nil ? bar : 0,
                                                 rested: { store.rested(page, at: $0) }, movedByHand: { store.movedByHand(page) }))
                        .scrollDismissesKeyboard(.interactively)
                }
            }
            .background(t.color(.bg).ignoresSafeArea())
            .onChange(of: store.place) { _, p in place(p, scroller) }
            .onAppear { place(store.place, scroller) }
        }
        .onChange(of: gone) { _, g in titleGone(g) }
        .onChange(of: store.focus) { _, f in
            guard let f else { return }
            if f.id == SettingsStore.title {
                if page == nil { spoken = Self.top }
            } else if holds(f.id) {
                spoken = f.id
            }
        }
        .environment(\.roomTheme, t)
        .dynamicTypeSize(ChatType.range(dynTypeOn: store.model?.dynTypeOn ?? true))
    }

    /// The title and the cards, one under the other.
    private var column: some View {
        let t = theme
        return VStack(alignment: .leading, spacing: 0) {
            if page == nil, let title = store.model?.title {
                SettingsLargeTitle(text: title).accessibilityFocused($spoken, equals: Self.top).id(Self.top)
            } else {
                Color.clear.frame(height: page == nil ? 0 : t.px(14)).id(Self.top)
            }
            ForEach(SettingsBlock.blocks(of: sections)) { block in
                self.block(block).padding(.top, t.px(block.gap))
            }
        }
        .padding(.bottom, t.px(24))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let top = "top"

    private func holds(_ id: String) -> Bool { sections.contains { $0.rows.contains { $0.id == id } } }

    /// Goes where the store asked: a section by its head, a row by itself, both clear of the bar.
    private func place(_ p: SettingsStore.Place?, _ scroller: ScrollViewProxy) {
        guard let p, p.page == page else { return }
        let target: String
        if let at = p.at {
            if sections.contains(where: { $0.id == at }) { target = SettingsBlock.section(at) }
            else if holds(at) { target = SettingsBlock.row(at) }
            else { return store.placed(p) }
        } else {
            target = Self.top
        }
        let go = {
            if p.animated { withAnimation(.easeInOut(duration: 0.35)) { scroller.scrollTo(target, anchor: .top) } }
            else { scroller.scrollTo(target, anchor: .top) }
        }
        // a screen that has just come has no layout yet
        DispatchQueue.main.async {
            go()
            store.placed(p)
        }
    }

    @ViewBuilder private func block(_ b: SettingsBlock) -> some View {
        let t = theme
        switch b.content {
        case .head(let text):
            let font = t.uiFont(.body, 15, 600)
            Text(verbatim: text)
                .font(Font(font)).tracking(t.tracking(em: t.rowTracking, of: 15)).cssLineHeight(t.px(20), font: font)
                .foregroundStyle(t.color(.lite))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, t.px(32))
                .accessibilityAddTraits(.isHeader)
                .background(alignment: .top) { anchor(b.anchor) }
        case .card(let rows):
            SettingsCard {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                    SettingsRowView(row: row, store: store, page: page)
                        .settingsSeparator(i > 0, from: row.icon == nil ? 16 : 60)
                        .accessibilityFocused($spoken, equals: row.id)
                        .background(alignment: .top) { anchor(SettingsBlock.row(row.id)) }
                }
            }
            .background(alignment: .top) { anchor(b.anchor) }
        case .note(let row):
            SettingsNote(row: row, store: store)
                .background(alignment: .top) { anchor(SettingsBlock.row(row.id)) }
        }
    }

    /// Where a scroll to this block ends: above it, by the bar's height on the list (whose content starts beside the
    /// clock, not under the bar). `scrollTo` goes by the frame of the view that carries the id. An alignment guide or an
    /// offset on that very view does not move it (the block then stopped behind the bar): it stands in one that is moved.
    @ViewBuilder private func anchor(_ id: String?) -> some View {
        if let id {
            GeometryReader { _ in Color.clear.frame(width: 1, height: 1).id(id) }
                .frame(width: 1, height: 1)
                .offset(y: -((page == nil ? bar : 0) + 12))
                .accessibilityHidden(true)
        }
    }
}

/// The list's own title, over its first card and scrolling with it. Drawn as a row of the list, not by the bar: the
/// bar's large title stands a bar's height (45 points) lower than the approved look, under an empty row.
struct SettingsLargeTitle: View {
    let text: String
    @Environment(\.roomTheme) private var t

    var body: some View {
        let paper = t.flavor == .paper
        let font = FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 800, size: t.px(paper ? 44 : 37))
        Text(verbatim: paper ? text.uppercased() : text)
            .font(Font(font))
            .tracking(paper ? 0 : t.px(-1.6))
            .foregroundStyle(t.color(.text))
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: t.px(46))
            // Anton's own line is half again as tall as its letters
            .padding(.vertical, min(0, (t.px(46) - font.lineHeight) / 2))
            .padding(EdgeInsets(top: t.px(18), leading: t.px(20), bottom: t.px(16), trailing: t.px(20)))
            .accessibilityLabel(Text(verbatim: text))
            .accessibilityAddTraits(.isHeader)
    }
}

/// A card: 16 from the edges, its rows clipped to its corners, a hairline around it.
struct SettingsCard<Rows: View>: View {
    @ViewBuilder let rows: Rows
    @Environment(\.roomTheme) private var t

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: t.px(26), style: .continuous)
        VStack(spacing: 0) { rows }
            .background(t.color(.card))
            .clipShape(shape)
            .overlay(shape.stroke(t.color(.border), lineWidth: 0.5).allowsHitTesting(false))
            .padding(.horizontal, t.px(16))
    }
}

/// What stands one under the other on a screen: a head, a card (a run of rows that are not notes), a note. A section
/// starts a new card, and so does the row after a note.
struct SettingsBlock: Identifiable, Equatable {
    enum Content: Equatable {
        case head(String)
        case card([SettingsModel.Row])
        case note(SettingsModel.Row)
    }

    let id: String
    let content: Content
    /// The space over it.
    let gap: CGFloat
    /// The section it opens, to scroll to.
    let anchor: String?

    static func section(_ id: String) -> String { "s:" + id }
    static func row(_ id: String) -> String { "r:" + id }

    static func blocks(of sections: [SettingsModel.Section]) -> [SettingsBlock] {
        var out: [SettingsBlock] = []
        func add(_ id: String, _ content: Content, anchor: String?) {
            out.append(SettingsBlock(id: id, content: content, gap: gap(content, after: out.last?.content, leadsIn: out.count == 1), anchor: anchor))
        }
        for s in sections {
            var anchor: String? = section(s.id)
            if let head = s.head {
                add("h:" + s.id, .head(head), anchor: anchor)
                anchor = nil
            }
            // a card is known by its place in its section, so a row that joins it makes no new one
            var card: [SettingsModel.Row] = [], cards = 0
            func close() {
                guard !card.isEmpty else { return }
                add("c\(cards):" + s.id, .card(card), anchor: anchor)
                cards += 1
                anchor = nil
                card = []
            }
            for r in s.rows {
                if r.kind == .note {
                    close()
                    add("n:" + r.id, .note(r), anchor: anchor)
                    anchor = nil
                } else {
                    card.append(r)
                }
            }
            close()
        }
        return out
    }

    /// `leadsIn`: only one block stands above, the screen's first.
    private static func gap(_ c: Content, after: Content?, leadsIn: Bool) -> CGFloat {
        guard let after else { return 0 }
        switch (c, after) {
        case (.head, .note): return leadsIn ? 22 : 26
        case (.head, _): return 26
        case (.card, .head): return 9
        case (.card, _): return 22
        case (.note(let r), _) where r.centred: return 30
        case (.note, .note): return 8
        case (.note, _): return 9
        }
    }
}

/// A screen's scroll view: whether its first words have gone under the bar, and what its content passes under. The
/// system's own soft edge is off at the top: under a bar with no ground of its own it draws a pale band with a hard end,
/// in no colour of the room. The room's ground stands there instead, solid behind the clock and the title and gone 16
/// points under the bar, once something has scrolled under it; until then the list's large title slides away sharp under
/// the clock. At the bottom the content fades towards the ground under the glass tab bar.
private struct SettingsScroll: ViewModifier {
    let list: Bool
    let ground: Color
    @Binding var gone: Bool
    let threshold: CGFloat
    /// What of the bar the safe area leaves out (the list's).
    let bar: CGFloat
    let rested: (CGFloat) -> Void
    let movedByHand: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > threshold } action: { _, now in
                    gone = now
                }
                .onScrollPhaseChange { _, now, context in
                    if now == .idle { rested(context.geometry.contentOffset.y) }
                    if now == .tracking || now == .interacting { movedByHand() }
                }
                .scrollEdgeEffectHidden(true, for: .top)
                .overlay {
                    GeometryReader { geo in
                        let height = geo.safeAreaInsets.top + bar + 16
                        let solid = max(0, (height - 32) / height), edge = max(0, (height - 16) / height)
                        ZStack(alignment: .top) {
                            if list { ground.frame(height: geo.safeAreaInsets.top) }
                            LinearGradient(stops: [.init(color: ground, location: solid), .init(color: ground.opacity(0.84), location: edge),
                                                   .init(color: ground.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                                .frame(height: height)
                                .opacity(gone ? 1 : 0)
                                .animation(.easeInOut(duration: 0.2), value: gone)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .ignoresSafeArea()
                        LinearGradient(colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom)
                            .frame(height: 96)
                            .opacity(0.75)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            .ignoresSafeArea()
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
        } else {
            content
        }
    }
}
#endif
