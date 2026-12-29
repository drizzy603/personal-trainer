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

    private var theme: RoomTheme {
        guard let m = look() else { return .defaults(room, paper: paper) }
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
    }

    var body: some View {
        let t = theme
        Group {
            if unscrolled { column } else {
                ScrollView { column }.modifier(TabScroll(first: false, ground: t.color(.bg), gone: $gone, threshold: 3, bar: 0))
            }
        }
        .background(t.color(.bg).ignoresSafeArea())
        .environment(\.roomTheme, t)
        .dynamicTypeSize(ChatType.range(dynTypeOn: look()?.dynTypeOn ?? true))
    }

    private var column: some View {
        let t = theme
        return VStack(spacing: 0) {
            if let log = store.desk.log {
                ProgrammeLogView(log: log) { store.press($0) }.padding(.top, t.px(14))
            } else if store.desk.missing {
                missing(t)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, t.px(24))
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
#endif
