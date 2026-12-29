#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// A block of the page on the glass to scroll to, or its top (`at` nil). `n`: its number, each followed once.
struct LogSpot: Equatable {
    var at: String?
    var animated = false
    var n: Int
}

/// The main screen of the native Log: the head, the places and the week over the page they choose, and that page's button
/// over the tab bar. It draws a model and what the glass knows of it (`LogKept`) and changes no more of the second than a
/// fold, a chart's range and how far a page is scrolled: where a press goes, whoever holds it decides.
struct LogScreen: View {
    let model: LogModel
    @Binding var kept: LogKept
    /// What is pressed, but a day and a place.
    let actions: ProgressActions
    /// A day was pressed, in the strip, on the page or by "Back to today".
    let day: (String) -> Void
    let place: (String) -> Void
    var spot: LogSpot?
    /// How far its button stands up over the tab bar; 0: there is none.
    var floated: (CGFloat) -> Void = { _ in }
    var titleGone: (Bool) -> Void = { _ in }
    var bar: CGFloat = 0
    /// The whole column, not in a scroll view (a test's pictures and elements).
    var unscrolled = false

    @Environment(\.dynamicTypeSize) private var system
    @State private var gone = false
    @State private var go = LogScroll.Go(n: 0, y: 0, animated: false)
    /// Where the page on the glass stands now, for whoever scrolls it by a press.
    @State private var now = LogScroll.Now()

    private var theme: RoomTheme { RoomTheme(tokens: model.tokens, paper: model.paper, textSize: ChatType.clamp(system, dynTypeOn: model.dynTypeOn).size) }

    var body: some View {
        let t = theme, name = kept.name(in: model), page = kept.page(in: model)
        ScrollViewReader { scroller in
            Group {
                if unscrolled {
                    VStack(spacing: 0) { column; float(page) }
                } else {
                    ScrollView { column }
                        .modifier(LogScroll(go: go, now: now) { kept.scroll[kept.name(in: model)] = $0 > 1 ? $0 : nil })
                        .modifier(TabScroll(first: true, ground: t.color(.bg), gone: $gone, threshold: t.px(44), bar: bar))
                        // in front of the fade under the tab bar, and the list ends clear of it
                        .safeAreaInset(edge: .bottom, spacing: 0) { float(page) }
                        .scrollDismissesKeyboard(.interactively)
                }
            }
            .background(t.color(.bg).ignoresSafeArea())
            .onChange(of: spot) { _, s in place(s, scroller) }
            .onAppear {
                if let y = kept.scroll[name] { scroll(to: y) }
                place(spot, scroller)
            }
        }
        .onChange(of: name) { was, name in
            // a day turned at its place goes up as the page changes; another place stands where it was left
            let y = kept.scroll[name] ?? 0, animated = was.split(separator: "/").first == name.split(separator: "/").first
            // told in the update that brings the page, a place is not always gone to (a new model's page, one whose button
            // over the bar comes or goes): told a turn later, with the page laid out, it is
            DispatchQueue.main.async { scroll(to: y, animated: animated) }
        }
        .onChange(of: gone) { _, g in titleGone(g) }
        .environment(\.roomTheme, t)
        .environment(\.logMain, true)
        .dynamicTypeSize(ChatType.range(dynTypeOn: model.dynTypeOn))
    }

    /// Never longer than the page's own fade.
    static let turn = 0.22

    private var column: some View {
        let t = theme, place = kept.place(in: model), page = kept.page(in: model), name = kept.name(in: model)
        return VStack(alignment: .leading, spacing: 0) {
            LogHead(place: place, page: page, press: press) { turn(place.first) }.id(Self.top)
            if model.places.count > 1 { LogPlaces(places: model.places, chosen: place.id) { self.place($0) } }
            if let strip = place.strip { LogStrip(days: strip, shown: page.key) { turn($0) }.padding(.top, t.px(14)) }
            ProgressBlocksView(blocks: page.blocks, kept: Binding { kept.pages[name] ?? ProgressKept() } set: { kept.pages[name] = $0 },
                               today: model.today, lead: bar + 12, actions: pressing)
                .padding(.top, t.px(place.strip == nil ? 4 : 0))
                .id(name)
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
                .animation(.easeOut(duration: Self.turn), value: name)
        }
        .padding(.bottom, t.px(29))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let top = "top"

    // MARK: What is pressed

    private var pressing: ProgressActions {
        var a = actions
        a.press = press
        return a
    }

    private func press(_ tap: ProgressTap) {
        switch tap {
        case .day(let d): turn(d)
        case .place(let p): place(p)
        default: actions.press(tap)
        }
    }

    /// The day on the glass pressed again goes to its top.
    private func turn(_ d: String) {
        if d == kept.page(in: model).key { scroll(to: 0, animated: true) }
        day(d)
    }

    // MARK: Where it stands

    private func scroll(to y: Double, animated: Bool = false) {
        go = LogScroll.Go(n: go.n + 1, y: y, animated: animated && now.y > 1)
    }

    private func place(_ s: LogSpot?, _ scroller: ScrollViewProxy) {
        guard let s else { return }
        // a screen that has just come, or turned, has no layout yet
        DispatchQueue.main.async {
            guard let at = s.at else { return scroll(to: 0, animated: s.animated) }
            let blocks = kept.page(in: model).blocks
            guard let i = blocks.firstIndex(where: { $0.id == at }) else { return }
            let target = ProgressBlocksView.anchor(ProgressBlocksView.names(blocks)[i])
            if s.animated, LogScroll.moves { withAnimation(.easeInOut(duration: 0.35)) { scroller.scrollTo(target, anchor: .top) } } else { scroller.scrollTo(target, anchor: .top) }
        }
    }

    // MARK: The button over the bar

    private func float(_ page: ProgressPage) -> some View {
        LogFloatBar(button: page.float, ground: theme.color(.bg), floated: floated, press: press)
    }
}

/// The button's place at the bottom of a page, whether or not it has one.
struct LogFloatBar: View {
    let button: ProgressButton?
    let ground: Color
    let floated: (CGFloat) -> Void
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(spacing: 0) {
            if let b = button { LogFloat(button: b, ground: ground) { press(b.tap) } }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { floated(max(0, $0 - LogFloat.fade(t))) }
    }
}

/// The page's button, 12 points over the tab bar, and the ground it stands on: what scrolls ends in it, so that no words
/// show between the button and the bar.
struct LogFloat: View {
    let button: ProgressButton
    let ground: Color
    /// A round one at its side (a summary's Share).
    var beside: AnyView?
    let act: () -> Void
    @Environment(\.roomTheme) private var t

    /// The ground's fade above the button.
    static func fade(_ t: RoomTheme) -> CGFloat { t.px(19) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: t.px(29), style: .circular)
        HStack(spacing: t.px(10)) {
            Button(action: act) {
                words
                    .padding(.horizontal, t.px(18)).padding(.vertical, t.px(8))
                    .frame(maxWidth: .infinity, minHeight: t.px(58))
                    .background(shape.fill(button.quiet ? ProgressPaint.soft(t) : t.color(.accent)))
                    .overlay { if button.quiet { shape.strokeBorder(t.color(.border), lineWidth: 0.75) } }
                    .shadow(color: .black.opacity(0.13), radius: 10, y: 6)
                    .contentShape(shape)
            }
            .buttonStyle(PressDim(opacity: 0.8))
            .accessibilityLabel(Text(verbatim: button.title + (button.note ?? "")))
            if let beside { beside }
        }
        .modifier(LogFloatGround(ground: ground))
    }

    private var words: some View {
        let ink: ColorToken = button.quiet ? .text : .onAccent
        var parts = [LogWords.Part(text: button.title, ink: ink, weight: button.quiet ? 600 : 700)]
        if let note = button.note { parts.append(.init(text: note, ink: ink, weight: 500)) }
        return LogWords(parts: parts, size: 20, line: 26, em: -0.02, centred: true)
    }
}

/// What floats stands 12 points over the tab bar, on a ground in which the page's words end.
struct LogFloatGround: ViewModifier {
    let ground: Color
    @Environment(\.roomTheme) private var t

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, t.px(16)).padding(.top, LogFloat.fade(t)).padding(.bottom, 12)
            .background {
                VStack(spacing: 0) {
                    LinearGradient(stops: [.init(color: ground.opacity(0), location: 0), .init(color: ground.opacity(0.86), location: 0.7), .init(color: ground, location: 1)],
                                   startPoint: .top, endPoint: .bottom).frame(height: t.px(22))
                    ground
                }
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }
}

/// The scroll view stands where it is told to, and says where it came to rest. The tab stack is iOS 26's alone, so nothing
/// is owed to a system before 18.
struct LogScroll: ViewModifier {
    struct Go: Equatable { var n: Int; var y: Double; var animated: Bool }
    final class Now { var y: Double = 0 }

    /// Whether a scroll is seen on its way: not with Reduce Motion, and not in a test's window, where none arrives.
    @MainActor static var moves: Bool { UIView.areAnimationsEnabled && !UIAccessibility.isReduceMotionEnabled }

    let go: Go
    let now: Now
    let rested: (Double) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) { content.modifier(Position(go: go, now: now, rested: rested)) } else { content }
    }

    @available(iOS 18.0, *)
    private struct Position: ViewModifier {
        let go: Go
        let now: Now
        let rested: (Double) -> Void
        @State private var position = ScrollPosition()

        func body(content: Content) -> some View {
            content
                .scrollPosition($position)
                .onScrollGeometryChange(for: Double.self) { Self.y($0) } action: { _, y in now.y = y }
                .onScrollPhaseChange { _, phase, context in if phase == .idle { rested(Self.y(context.geometry)) } }
                .onChange(of: go, initial: go.n > 0) { _, go in
                    // told the place it was told last it does not move, though the page was moved since: the top has two names
                    let to = { if go.y > 0 || position.edge == .top { position.scrollTo(y: go.y) } else { position.scrollTo(edge: .top) } }
                    if go.animated, LogScroll.moves { withAnimation(.easeOut(duration: LogScreen.turn), to) } else { to() }
                }
        }

        private static func y(_ g: ScrollGeometry) -> Double { Double(g.contentOffset.y + g.contentInsets.top) }
    }
}
#endif
