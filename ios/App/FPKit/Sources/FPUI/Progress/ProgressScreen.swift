#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The stack of a tab drawn from blocks: the main screen at its root and a screen for each page open over it
/// (`TabStackController` says how the store's `path` and the stack follow each other).
@MainActor
final class ProgressNavigationController: TabStackController {
    init(store: ProgressStore, room: Room, paper: Bool) {
        let firstTokens = Tokens.defaults(for: room, paper: paper)
        super.init(pages: store, room: room, paper: paper) { page in
            if let page, let own = store.programme.stores[page] {
                return TabScreenController(page: page, content: ProgrammeScreen(store: own, look: { store.model }, room: room, paper: paper)) {
                    (store.programme.title(page), store.model?.tokens ?? firstTokens)
                }
            }
            let words = { (page.map { store.opened($0)?.title } ?? store.title, store.model?.tokens ?? firstTokens) }
            if page == nil, store.tab.at != nil {
                return TabScreenController(page: nil, content: LogMain(store: store, room: room, paper: paper), words: words)
            }
            return TabScreenController(page: page, content: ProgressScreen(store: store, page: page, room: room, paper: paper), words: words)
        }
        store.stage = self
        barLetsThrough = true
        modelChanged()
        if !store.path.isEmpty { pathChanged(animated: false) }
    }
}

/// One screen of the stack: the main one, or a page over it, its blocks in a plain scroll view.
struct ProgressScreen: TabScreenContent {
    @ObservedObject var store: ProgressStore
    /// nil: the main screen.
    let page: String?
    /// The first frame's room, until the page's first model.
    let room: Room
    let paper: Bool
    var titleGone: (Bool) -> Void = { _ in }
    var bar: CGFloat = 0
    /// The whole column, not in a scroll view (a test's pictures and elements).
    var unscrolled = false

    @Environment(\.dynamicTypeSize) private var system
    @State private var gone = false

    private var theme: RoomTheme {
        guard let m = store.model else { return .defaults(room, paper: paper) }
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
    }

    private var blocks: [ProgressBlock] {
        page.map { store.opened($0)?.page?.blocks ?? [] } ?? store.model?.blocks ?? []
    }

    /// How far a block stops under the screen's top edge: the main screen starts beside the clock, not under the bar.
    private var lead: CGFloat { (page == nil ? bar : 0) + 12 }

    var body: some View {
        let t = theme
        ScrollViewReader { scroller in
            Group {
                if unscrolled {
                    column
                } else {
                    ScrollView { column }
                        .modifier(TabScroll(first: page == nil, ground: t.color(.bg), gone: $gone, threshold: page == nil ? t.px(44) : 3,
                                            bar: page == nil ? bar : 0))
                        .modifier(LogPageFloat(store: store, page: page, ground: t.color(.bg)))
                        .scrollDismissesKeyboard(.interactively)
                }
            }
            .background(t.color(.bg).ignoresSafeArea())
            .onChange(of: store.place) { _, p in place(p, scroller) }
            .onAppear { place(store.place, scroller) }
        }
        .onChange(of: gone) { _, g in titleGone(g) }
        .environment(\.roomTheme, t)
        .dynamicTypeSize(ChatType.range(dynTypeOn: store.model?.dynTypeOn ?? true))
    }

    private var column: some View {
        let t = theme, actions = store.actions(on: page)
        return VStack(alignment: .leading, spacing: 0) {
            if page == nil, let m = store.model {
                ProgressTitle(text: m.title, pill: m.pill, actions: actions).id(Self.top)
            } else {
                Color.clear.frame(height: page == nil ? 0 : t.px(14)).id(Self.top)
            }
            ProgressBlocksView(blocks: blocks, kept: Binding { store.kept(on: page) } set: { store.keep($0, on: page) },
                               today: store.model?.today, lead: lead, actions: actions)
        }
        .padding(.bottom, t.px(24))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let top = "top"

    /// Goes where the store asked.
    private func place(_ p: ProgressStore.Place?, _ scroller: ScrollViewProxy) {
        guard let p, p.page == page else { return }
        var target = Self.top
        if let at = p.at {
            guard let i = blocks.firstIndex(where: { $0.id == at }) else { return store.placed(p) }
            target = ProgressBlocksView.anchor(ProgressBlocksView.names(blocks)[i])
        }
        let anchor: UnitPoint? = p.near ? nil : .top
        let go = {
            if p.animated { withAnimation(.easeInOut(duration: 0.35)) { scroller.scrollTo(target, anchor: anchor) } }
            else { scroller.scrollTo(target, anchor: anchor) }
        }
        // a screen that has just come has no layout yet
        DispatchQueue.main.async {
            go()
            store.placed(p)
        }
    }
}
#endif
