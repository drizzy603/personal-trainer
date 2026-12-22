#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The page's toasts and questions over the native Settings (build 65): a pill above the tab bar and a card in the
// middle of the screen, in the room. Over the Coach they stay CoachOverlays' (the toast under its header, the question
// as the page's own sheet). ShellOverlay hosts both kinds in its window and says which.

/// Colours the pill and the card draw that the page's tokens do not have.
struct OverlayPaint: Equatable {
    /// The question's card, its quiet button, and what dims the screen behind it.
    let card: RGBA, quiet: RGBA, dim: RGBA
    /// The pill and its words.
    let pill: RGBA, pillInk: RGBA

    init(_ flavor: RoomFlavor) {
        func c(_ css: String) -> RGBA { RGBA(css: css) ?? RGBA(red: 0, green: 0, blue: 0, alpha: 1) }
        switch flavor {
        case .paper:
            card = c("#fbfaf6"); quiet = c("rgba(15,15,15,.075)"); dim = c("rgba(15,15,15,.28)")
            pill = c("#161614"); pillInk = c("#ffffff")
        case .studio:
            card = c("#242427"); quiet = c("rgba(255,255,255,.11)"); dim = c("rgba(0,0,0,.5)")
            pill = c("#2c2c30"); pillInk = c("#f4f4f1")
        }
    }
}

/// A toast over the native Settings: a pill as wide as its words, at most the screen less 24 at each side.
struct SettingsToastView: View {
    let toast: ToastRequest
    let onUndo: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var shown = false

    /// The least the pill leaves free at each side.
    static let side: CGFloat = 24
    /// The pill's distance from the bar, or from the home indicator with no bar.
    static let gap: CGFloat = 16

    /// The pill's ground and its words': a failure's is the room's red, with the words the page writes on it.
    static func colors(_ toast: ToastRequest, _ t: RoomTheme) -> (fill: RGBA, ink: RGBA) {
        if toast.style == .err, toast.undo == nil { return (t.rgba(.red), t.rgba(.onAccent)) }
        let p = OverlayPaint(t.flavor)
        return (p.pill, p.pillInk)
    }

    /// The pill's size for this toast on a screen `width` wide.
    static func size(_ toast: ToastRequest, theme: RoomTheme, width: CGFloat) -> CGSize {
        let h = UIHostingController(rootView: SettingsToastView(toast: toast, onUndo: {}).environment(\.roomTheme, theme))
        h.safeAreaRegions = []
        let room = max(1, width - 2 * side)
        let s = h.sizeThatFits(in: CGSize(width: room, height: 2000))
        return CGSize(width: min(room, ceil(s.width)), height: ceil(s.height))
    }

    var body: some View {
        let c = Self.colors(toast, t)
        let shape = RoundedRectangle(cornerRadius: t.px(23), style: .circular)   // round ends: a continuous corner has none at half the height
        HStack(spacing: t.px(16)) {
            words(toast.text, 500, Color(rgba: c.ink)).multilineTextAlignment(toast.undo == nil ? .center : .leading)
            if toast.undo != nil {
                PressAreaButton(h: t.px(12), v: t.px(12), action: onUndo) {
                    words("Undo", 600, Color(rgba: c.ink)).lineLimit(1).fixedSize()
                }
            }
        }
        .padding(.vertical, t.px(12))
        .padding(.horizontal, t.px(20))
        .background(shape.fill(Color(rgba: c.fill)).shadow(color: .black.opacity(0.2), radius: 13, y: 8))
        .opacity(shown ? 1 : 0)
        .offset(y: shown || still ? 0 : 14)
        .onAppear { withAnimation(.easeOut(duration: 0.22)) { shown = true } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }

    private func words(_ s: String, _ weight: Int, _ ink: Color) -> some View {
        let font = t.uiFont(.body, 15, weight)
        return Text(verbatim: s).font(Font(font)).tracking(t.px(-0.12)).foregroundStyle(ink)
            .cssLineHeight(t.px(20), font: font)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A question over the native Settings: its card in the middle of the dimmed screen. Only its buttons answer (a tap
/// beside the card does nothing, as beside the system's own), and VoiceOver's escape says no.
struct SettingsQuestionView: View {
    let confirm: ConfirmRequest
    /// The most the screen's edges take, top or bottom: the card stays clear of it on both sides.
    let edge: CGFloat
    let answer: (Bool) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var shown = false

    static let side: CGFloat = 16
    private static let between: CGFloat = 8

    /// The card's width: 308 at the large size, wider with the text, never past 16 from the screen's sides.
    static func width(_ t: RoomTheme, screen: CGFloat) -> CGFloat { min(t.px(308), screen - 2 * side) }

    /// Both buttons on one line: each label on one line inside its half.
    static func sideBySide(_ c: ConfirmRequest, theme t: RoomTheme, screen: CGFloat) -> Bool {
        let half = (width(t, screen: screen) - 2 * side - between) / 2 - 2 * t.px(12)
        func wide(_ s: String, _ weight: Int) -> CGFloat {
            (s as NSString).size(withAttributes: [.font: t.uiFont(.body, 17, weight), .kern: t.px(-0.2)]).width
        }
        return max(wide(c.cancel, 500), wide(c.confirm, 600)) <= half
    }

    /// The action's button: `accent` on the accent; `neutral` as the quiet one; anything else, as in the page, is a
    /// deletion's: red words on a card with a hairline.
    enum Tone { case accent, quiet, danger }
    static func tone(_ c: ConfirmRequest) -> Tone {
        switch c.tone {
        case .accent: return .accent
        case .neutral: return .quiet
        case .danger, .other: return .danger
        }
    }

    var body: some View {
        let p = OverlayPaint(t.flavor)
        GeometryReader { g in
            ZStack {
                Color(rgba: p.dim).accessibilityHidden(true)
                card(p, screen: g.size.width)
                    .frame(width: Self.width(t, screen: g.size.width))
                    .frame(maxHeight: max(0, g.size.height - 2 * (edge + Self.side)))
                    .scaleEffect(shown || still ? 1 : 1.12)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.25)) { shown = true } }
    }

    private func card(_ p: OverlayPaint, screen: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.px(34), style: .continuous)
        return VStack(spacing: 0) {
            // words too long for the screen scroll above the buttons, which always stand
            ViewThatFits(in: .vertical) {
                words
                ScrollView { words }
            }
            buttons(p, screen: screen).padding(.top, t.px(20))
        }
        .padding(.top, t.px(22))
        .padding([.horizontal, .bottom], Self.side)
        .background(shape.fill(Color(rgba: p.card)).shadow(color: .black.opacity(0.2), radius: 30, y: 20))
        .overlay(shape.strokeBorder(t.color(.border), lineWidth: 0.5))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { answer(false) }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: t.px(7)) {
            text(confirm.title, 17, line: 22, 600, t.color(.text)).accessibilityAddTraits(.isHeader)
            if let body = confirm.body { text(body, 15, line: 20, 400, t.color(.lite)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, t.px(10))
    }

    @ViewBuilder
    private func buttons(_ p: OverlayPaint, screen: CGFloat) -> some View {
        if Self.sideBySide(confirm, theme: t, screen: screen) {
            HStack(spacing: Self.between) { no(p); yes(p) }
        } else {
            VStack(spacing: Self.between) { yes(p); no(p) }
        }
    }

    private func no(_ p: OverlayPaint) -> some View {
        button(confirm.cancel, 500, fill: Color(rgba: p.quiet), ink: t.color(.text), line: nil) { answer(false) }
    }

    private func yes(_ p: OverlayPaint) -> some View {
        switch Self.tone(confirm) {
        case .accent: return button(confirm.confirm, 600, fill: t.color(.accent), ink: t.color(.onAccent), line: nil) { answer(true) }
        case .quiet: return button(confirm.confirm, 600, fill: Color(rgba: p.quiet), ink: t.color(.text), line: nil) { answer(true) }
        case .danger: return button(confirm.confirm, 600, fill: t.color(.card), ink: t.color(.red), line: t.color(.border)) { answer(true) }
        }
    }

    private func button(_ label: String, _ weight: Int, fill: Color, ink: Color, line: Color?, tap: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: t.px(24), style: .circular)
        return Button(action: tap) {
            text(label, 17, line: 22, weight, ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, t.px(12))
                .padding(.vertical, t.px(4))
                .frame(maxWidth: .infinity, minHeight: t.px(48))
                .background(shape.fill(fill))
                .overlay { if let line { shape.strokeBorder(line, lineWidth: 1) } }
                .contentShape(shape)
        }
        .buttonStyle(PressDim())
    }

    private func text(_ s: String, _ size: CGFloat, line: CGFloat, _ weight: Int, _ ink: Color) -> some View {
        let font = t.uiFont(.body, size, weight)
        return Text(verbatim: s).font(Font(font)).tracking(t.px(-0.012 * size)).foregroundStyle(ink)
            .cssLineHeight(t.px(line), font: font)
            .fixedSize(horizontal: false, vertical: true)
    }
}
#endif
