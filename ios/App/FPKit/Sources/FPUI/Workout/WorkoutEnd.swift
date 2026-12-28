#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The summary of a workout that has been filed (build 68), in the full workout's own place: a page of the Log's blocks under
/// its title, with Done and Share at the bottom. Every word and figure is the page's.
struct WorkoutEnd: View {
    let end: WorkoutModel.End
    let press: (ProgressTap) -> Void
    /// The bottom button, whose presses the desk counts by themselves.
    let done: () -> Void
    /// How far what stands at the bottom reaches up from the screen's edge.
    var reached: (CGFloat) -> Void = { _ in }
    /// The whole column, not in a scroll view (a test's pictures and elements).
    var unscrolled = false

    @State private var kept = ProgressKept()
    @State private var gone = false
    @State private var dock: CGFloat = 0
    @Environment(\.roomTheme) private var t

    var body: some View {
        Group {
            if unscrolled {
                VStack(spacing: 0) { column; bottom }
            } else {
                ScrollView { column }
                    .modifier(TabScroll(first: true, ground: t.color(.bg), gone: $gone, threshold: t.px(44), bar: 0))
                    .safeAreaInset(edge: .bottom, spacing: 0) { bottom }
            }
        }
        .background(t.color(.bg).ignoresSafeArea())
        .environment(\.logMain, true)
    }

    private var column: some View {
        var actions = ProgressActions()
        actions.press = press
        return VStack(alignment: .leading, spacing: 0) {
            LogTitle(text: end.page.title)
            if let line = end.page.line {
                Text(verbatim: line.text)
                    .settingsText(16, line: 21, weight: 400, em: t.rowTracking, t)
                    .foregroundStyle(t.color(.muted))
                    .padding(.horizontal, t.px(20)).padding(.top, t.px(-11)).padding(.bottom, t.px(14))
            }
            ProgressBlocksView(blocks: end.page.blocks, kept: $kept, today: nil, lead: 12, actions: actions)
        }
        .padding(.bottom, t.px(29))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var bottom: some View {
        if let b = end.page.float {
            LogFloat(button: b, ground: t.color(.bg), beside: end.share.map { s in
                AnyView(WorkoutShareButton(title: s.title) { press(s.tap) })
            }, act: done)
            .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.bottom } action: { reached(max(0, $0 - LogFloat.fade(t))) }
        }
    }
}

/// Share, in a circle as high as the button beside it.
struct WorkoutShareButton: View {
    let title: String
    let act: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        Button(action: act) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: t.px(20), weight: .semibold))
                .foregroundStyle(t.color(.text))
                .frame(width: t.px(58), height: t.px(58))
                .background(Circle().fill(ProgressPaint.soft(t)))
                .overlay { Circle().strokeBorder(t.color(.border), lineWidth: 0.75) }
                .shadow(color: .black.opacity(0.13), radius: 10, y: 6)
                .contentShape(Circle())
        }
        .buttonStyle(PressDim(opacity: 0.8))
        .accessibilityLabel(Text(verbatim: title))
    }
}
#endif
