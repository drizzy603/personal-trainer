#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The Log's first screen in its stack: `LogScreen` on the store's model and on what the glass knows of it.
struct LogMain: TabScreenContent {
    @ObservedObject var store: ProgressStore
    /// The first frame's room, until the page's first model.
    let room: Room
    let paper: Bool
    var titleGone: (Bool) -> Void = { _ in }
    var bar: CGFloat = 0

    /// Where the store asks it to scroll.
    private var place: ProgressStore.Place? { store.place.flatMap { $0.page == nil ? $0 : nil } }

    var body: some View {
        if let m = store.model as? LogModel {
            LogScreen(model: m, kept: Binding { store.glass } set: { store.keep($0) }, actions: store.actions(on: nil),
                      day: { store.head(.day($0)) }, place: { store.head(.place($0)) },
                      spot: place.map { LogSpot(at: $0.at, animated: $0.animated, n: $0.seq) },
                      floated: { store.floated($0, on: nil) }, titleGone: titleGone, bar: bar)
                .onChange(of: place, initial: true) { _, p in
                    // after the screen has: it comes up again under every page that goes
                    if let p { DispatchQueue.main.async { store.placed(p) } }
                }
        } else {
            RoomTheme.defaults(room, paper: paper).color(.bg).ignoresSafeArea()
        }
    }
}

/// A page's button over the tab bar, on the pages behind the Log.
struct LogPageFloat: ViewModifier {
    @ObservedObject var store: ProgressStore
    let page: String?
    let ground: Color

    func body(content: Content) -> some View {
        if store.tab.at != nil, let page {
            content.safeAreaInset(edge: .bottom, spacing: 0) {
                LogFloatBar(button: store.opened(page)?.page?.float, ground: ground, floated: { store.floated($0, on: page) }) { store.press($0, on: page) }
            }
        } else {
            content
        }
    }
}
#endif
