#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// All of the full workout: the one under way, and the summary once it is filed. It draws the store's model in the model's
/// room; nothing stands here that the page has not said, but the clock, the minutes and the words for the plates.
struct WorkoutScreen: View {
    @ObservedObject var store: WorkoutStore
    /// How far what stands at the bottom reaches up from the screen's edge.
    var reached: (CGFloat) -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var system

    var body: some View {
        if let m = store.model {
            let t = RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
            Group {
                if let end = m.end {
                    WorkoutEnd(end: end, press: { store.press(.tap($0)) }, done: { store.press(.button) }, reached: reached)
                } else {
                    WorkoutPlain(store: store, model: m, reached: reached)
                }
            }
            .environment(\.roomTheme, t)
            .dynamicTypeSize(ChatType.range(dynTypeOn: m.dynTypeOn))
        }
    }
}

/// The workout under way without a look: everything there is to press, one under the other. The owner's pick takes its place.
struct WorkoutPlain: View {
    @ObservedObject var store: WorkoutStore
    let model: WorkoutModel
    let reached: (CGFloat) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: t.px(12)) {
            HStack {
                ProgressRoundButton(symbol: "chevron.down", spoken: "Make the workout small") { store.smaller() }
                Text(verbatim: model.count.text)
                Spacer()
            }
            if let lift = store.desk.lift { LogTitle(text: lift.name) }
            if let r = model.rest { WorkoutTime(ends: r.ends) { Text(verbatim: $0.text).font(.largeTitle) } }
            if let at = model.at {
                Text(verbatim: at.title)
                HStack {
                    ProgressRoundButton(symbol: "minus", spoken: "Less") { store.step(.load, -1) }
                    Text(verbatim: store.desk.text(.load) + " " + at.load.unit)
                    ProgressRoundButton(symbol: "plus", spoken: "More") { store.step(.load, 1) }
                }
            }
            Spacer()
            LogButton(title: model.button.title, strong: true, height: 58, size: 20) { store.press(.button) }
                .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.bottom } action: { reached($0) }
        }
        .padding(t.px(16))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(t.color(.bg).ignoresSafeArea())
    }
}
#endif
