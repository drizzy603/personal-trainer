#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// One page of the programme on a tab's stack (build 69), in the room of the tab it stands on.
struct ProgrammeScreen: TabScreenContent {
    @ObservedObject var store: ProgrammeStore
    /// The newest model of its tab: the room and the text size.
    let look: () -> (any NativeTabModel)?
    /// The first frame's room, until the tab's first model.
    let room: Room
    let paper: Bool
    var titleGone: (Bool) -> Void = { _ in }
    var bar: CGFloat = 0
    /// The whole column, not in a scroll view (a test's pictures and elements).
    var unscrolled = false

    @Environment(\.dynamicTypeSize) private var system
    @State private var gone = false
    @State private var go = LogScroll.Go(n: 0, y: 0, animated: false)
    @State private var now = LogScroll.Now()

    private var theme: RoomTheme {
        guard let m = look() else { return .defaults(room, paper: paper) }
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
    }

    var body: some View {
        let t = theme
        Group {
            if unscrolled { VStack(spacing: 0) { weeks; column; float } } else {
                ScrollView { column }
                    .modifier(LogScroll(go: go, now: now) { _ in })
                    .modifier(TabScroll(first: false, ground: t.color(.bg), gone: $gone, threshold: 3, bar: 0))
                    .safeAreaInset(edge: .top, spacing: 0) { weeks }
                    .safeAreaInset(edge: .bottom, spacing: 0) { float }
            }
        }
        .background(t.color(.bg).ignoresSafeArea())
        // another day is read from its top on; another week stays where it stands, one row beside the other's
        .onChange(of: store.desk.shownDay?.id) { was, _ in if was != nil { go = .init(n: go.n + 1, y: 0, animated: false) } }
        .environment(\.roomTheme, t)
        .dynamicTypeSize(ChatType.range(dynTypeOn: look()?.dynTypeOn ?? true))
    }

    private var column: some View {
        let t = theme
        return VStack(spacing: 0) {
            if let p = store.desk.plan, let w = p.week(store.desk.week), let d = store.desk.shownDay {
                ProgrammeDayView(plan: p, week: w, day: d, ticked: store.desk.ticked(d.id), movable: store.desk.movable) { store.press($0) }
                    // to the right of the first day lies the way back; to the left of the last one nothing, and a row is not pressed either
                    .background(ProgressSideways(may: { $0 > 0 || beside($0) != nil }, edge: ProgrammeWeeks.edge) { way in beside(way).map { store.press(.day($0)) } })
            } else if let p = store.desk.plan, let none = p.none {
                VStack(spacing: t.px(22)) {
                    Text(verbatim: none).settingsText(17, line: 23, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, t.px(20))
                    if let round = p.round { ProgrammeLinkRow(link: round) { store.press($0) } }
                }
                .padding(.top, t.px(20))
            } else if let log = store.desk.log {
                ProgrammeLogView(log: log) { store.press($0) }.padding(.top, t.px(14))
            } else if store.desk.missing {
                missing(t)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, t.px(24))
    }

    /// The day beside the one on the glass.
    private func beside(_ way: Int) -> String? {
        let days = store.desk.plan?.week(store.desk.week)?.days ?? [], i = days.firstIndex { $0.id == store.desk.shownDay?.id }
        return i.flatMap { days.indices.contains($0 + way) ? days[$0 + way].id : nil }
    }

    /// The weeks over it, on the ground: what scrolls goes under them.
    @ViewBuilder private var weeks: some View {
        if let p = store.desk.plan, p.weeks.count > 1, let d = store.desk.shownDay {
            ProgrammeWeeks(plan: p, day: d.id, week: store.desk.week) { store.press(.week($0)) }.environment(\.roomTheme, theme).background(theme.color(.bg))
        }
    }

    /// The day's button over the tab bar, whether or not it has one.
    private var float: some View {
        let t = theme, ground = t.color(.bg)
        return VStack(spacing: 0) {
            if let p = store.desk.plan, let w = p.week(store.desk.week), let d = store.desk.shownDay {
                switch ProgrammeDayView.float(p, w, d, ticked: store.desk.ticked(d.id).count) {
                case .none: EmptyView()
                case .add: ProgrammeAdd(ground: ground) { store.press(.tap(.page("add:\(w.n)/\(d.id)"))) }
                case .build(let on): LogFormSave(title: ProgrammeStartView.title(on, d.name), saving: false, off: on == 0) { store.press(.build(day: d.id)) }.modifier(LogFloatGround(ground: ground))
                }
            }
        }
        .environment(\.roomTheme, t)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { store.floated(max(0, $0 - LogFloat.fade(t))) }
    }

    /// The first read came to nothing: that is said where the page would stand.
    private func missing(_ t: RoomTheme) -> some View {
        let what: String = { if case .log = store.desk.place { return "This workout could not be read." } else { return "Your programme could not be read." } }()
        return VStack(spacing: t.px(14)) {
            Text(verbatim: what).multilineTextAlignment(.center).settingsText(17, line: 23, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                .fixedSize(horizontal: false, vertical: true)
            LogButton(title: "Try again", link: true, height: 50, size: 17) { store.again() }
        }
        .padding(.horizontal, t.px(20)).padding(.top, t.px(120))
    }
}

extension TabScreenController where Content == ProgrammeScreen {
    /// A page of the programme on a tab's stack.
    convenience init(_ store: ProgrammeStore, look: @escaping () -> (any NativeTabModel)?, room: Room, paper: Bool) {
        let first = Tokens.defaults(for: room, paper: paper)
        self.init(page: store.key, content: ProgrammeScreen(store: store, look: look, room: room, paper: paper), name: { if case .plan = store.desk.place { return "Your programme" } else { return nil } }(),
                  under: { store.head?.under }, act: { if let p = store.desk.plan { store.press(.week(p.now)) } }) { (store.head?.title, look()?.tokens ?? first) }
    }
}
#endif
