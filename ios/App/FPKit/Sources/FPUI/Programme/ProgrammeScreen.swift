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

    @Environment(\.dynamicTypeSize) private var system
    @State private var gone = false

    private var theme: RoomTheme {
        guard let m = look() else { return .defaults(room, paper: paper) }
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
    }

    var body: some View {
        let t = theme
        ScrollView { Color.clear.frame(height: 1) }
            .modifier(TabScroll(first: false, ground: t.color(.bg), gone: $gone, threshold: 3, bar: 0))
            .background(t.color(.bg).ignoresSafeArea())
            .environment(\.roomTheme, t)
            .dynamicTypeSize(ChatType.range(dynTypeOn: look()?.dynTypeOn ?? true))
    }
}
#endif
