#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What the blocks of the native Progress (build 66) share: what they tell, the few colours the page's tokens have no
// word for, their buttons, and columns that stand side by side only while everything in them fits. The rows, tiles,
// cards and heads are Settings' own. Sizes are points at the large text size and go through the room's `px`.

/// What a view tells whoever holds it. Nothing here waits for an answer: the next model says what came of it.
struct ProgressActions {
    /// A row, a button or a pill was pressed.
    var press: (ProgressTap) -> Void = { _ in }
    /// A goal's field was left with another text in it (the row's `act`; '' takes the goal away).
    var goal: (_ act: String, _ text: String) -> Void = { _, _ in }
    /// A log's new day was chosen.
    var move: (_ act: String, _ day: ProgressDay) -> Void = { _, _ in }
    /// A log's deletion was confirmed.
    var remove: (_ act: String) -> Void = { _ in }
    /// Two days were picked, the earlier first.
    var compare: (_ a: ProgressDay, _ b: ProgressDay) -> Void = { _, _ in }
    /// Another month is on screen.
    var page: (_ month: String) -> Void = { _ in }
    /// A short word for a toast: nothing is logged on the day pressed.
    var say: (String) -> Void = { _ in }
}

private struct ProgressRaisedKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// The blocks stand on the card that lies over the main screen: Lime's cards and buttons are a step lighter there.
    var progressRaised: Bool {
        get { self[ProgressRaisedKey.self] }
        set { self[ProgressRaisedKey.self] = newValue }
    }
}

/// Colours the page's tokens do not have.
struct ProgressPaint {
    /// A day with no log, a field, what is still open of a bar.
    let rest: Color
    /// A bar that is not the one being read; a day of the week with nothing.
    let quiet: Color
    let button: Color
    /// The digits on a day's colour.
    let onKind: Color
    /// The earned pill and tile, and their ink.
    let tag: Color, tagInk: Color
    /// The line round a mark's dot over a bar.
    let edge: Color
    let card: Color, line: Color
    /// A deletion's words on the room's own ground: the token is a shade too light there to read.
    let red: Color

    init(_ t: RoomTheme, raised: Bool = false) {
        func c(_ css: String) -> Color { Color(rgba: RGBA(css: css)!) }
        tag = t.color(.earned)
        if t.flavor == .paper {
            rest = c("rgba(15,15,15,.05)"); quiet = c("rgba(15,15,15,.17)"); button = c("rgba(15,15,15,.075)")
            onKind = c("#ffffff"); tagInk = c("#16200a"); edge = c("#4f7000")
            card = t.color(.card); line = t.color(.border); red = c("#d01f1f")
        } else {
            rest = c("rgba(255,255,255,.055)"); quiet = c("rgba(255,255,255,.2)"); button = c(raised ? "rgba(255,255,255,.14)" : "rgba(255,255,255,.11)")
            onKind = c("#0b0b0c"); tagInk = c("#0b0b0c"); edge = t.color(.accent)
            card = raised ? c("#232327") : t.color(.card); line = raised ? c("rgba(255,255,255,.10)") : t.color(.border)
            red = t.color(.red)
        }
    }

    static func kind(_ k: ProgressKinds, _ t: RoomTheme) -> Color { t.color(k == .workout ? .blkLift : k == .run ? .blkRun : .blkSport) }
}

/// Settings' card; a step lighter where it stands on another card in Lime.
struct ProgressCard<Rows: View>: View {
    @ViewBuilder let rows: Rows
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised

    var body: some View {
        if raised, t.flavor == .studio {
            let p = ProgressPaint(t, raised: true)
            VStack(spacing: 0) { rows }
                .background(p.card)
                .clipShape(RoundedRectangle(cornerRadius: t.px(26), style: .continuous))
                .padding(.horizontal, t.px(16))
        } else {
            SettingsCard { rows }
        }
    }
}

/// A block's name over its card, and a quiet word at its right (under it when both do not fit).
struct ProgressHead: View {
    let text: String
    var sub: String?
    var edge: CGFloat = 32
    var under: CGFloat = 9
    @Environment(\.roomTheme) private var t

    var body: some View {
        SettingsRowLayout(gap: t.px(12), line: t.px(1)) {
            Text(verbatim: text)
                .settingsText(15, line: 20, weight: 600, em: t.rowTracking, t)
                .foregroundStyle(t.color(.lite))
                .accessibilityAddTraits(.isHeader)
                .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
            if let sub {
                Text(verbatim: sub)
                    .settingsText(13.5, line: 18, weight: 400, em: -0.009, t)
                    .foregroundStyle(t.color(.muted))
                    .layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
            }
        }
        .padding(.horizontal, t.px(edge))
        .padding(.bottom, t.px(under))
    }
}

/// The small text under a card.
struct ProgressFoot: View {
    let text: String
    var centred = false
    @Environment(\.roomTheme) private var t
    @Environment(\.logMain) private var main

    var body: some View {
        Text(verbatim: text)
            // before `settingsText`, whose own is the leading edge
            .multilineTextAlignment(centred ? .center : .leading)
            .settingsText(13, line: 18, weight: 400, em: -0.003, t)
            .foregroundStyle(t.color(.muted))
            .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
            .padding(.horizontal, t.px(main ? 20 : 32))
    }
}

// MARK: - Buttons

/// A quiet button, as wide as it is let.
struct ProgressQuietButton: View {
    let title: String
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised

    var body: some View {
        Button(action: act) {
            Text(verbatim: title)
                .multilineTextAlignment(.center)
                .settingsText(15, line: 20, weight: 560, em: t.rowTracking, t)
                .foregroundStyle(t.color(.text))
                .padding(.horizontal, t.px(12))
                .frame(maxWidth: .infinity, minHeight: max(44, t.px(44)))
                .background(Capsule().fill(ProgressPaint(t, raised: raised).button))
                .contentShape(Capsule())
        }
        .buttonStyle(PressDim(opacity: 0.6))
    }
}

/// A word in a pill, 36 high, its press area 44.
struct ProgressPillButton: View {
    let text: String
    var chevron = false
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised

    var body: some View {
        Button(action: act) {
            HStack(spacing: t.px(7)) {
                Text(verbatim: text)
                    .settingsText(15, line: 20, weight: 560, em: t.rowTracking, t)
                    .foregroundStyle(t.color(.text))
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: t.px(11), weight: .semibold))
                        .foregroundStyle(t.color(.muted))
                        .accessibilityHidden(true)
                }
            }
            .padding(.leading, t.px(chevron ? 15 : 16)).padding(.trailing, t.px(chevron ? 13 : 16))
            .padding(.vertical, t.px(8))
            .background(RoundedRectangle(cornerRadius: t.px(18), style: .circular).fill(ProgressPaint(t, raised: raised).button))
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .padding(.vertical, -4)
    }
}

/// A round button: a 36 point circle that takes a press 44 points wide.
struct ProgressRoundButton: View {
    let symbol: String
    let spoken: String
    var circle: CGFloat = 36
    var glyph: CGFloat = 15
    var enabled = true
    let act: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        Button(action: act) { ProgressRoundLook(symbol: symbol, circle: circle, glyph: glyph) }
            .buttonStyle(PressDim(opacity: 0.6))
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.35)
            .accessibilityLabel(Text(verbatim: spoken))
    }
}

struct ProgressRoundLook: View {
    let symbol: String
    var circle: CGFloat = 36
    var glyph: CGFloat = 15
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: t.px(glyph), weight: .semibold))
            .foregroundStyle(t.color(.text))
            .frame(width: t.px(circle), height: t.px(circle))
            .background(Circle().fill(ProgressPaint(t, raised: raised).button))
            .frame(width: max(44, t.px(circle)), height: max(44, t.px(circle)))
            .contentShape(Circle())
    }
}

// MARK: - Columns

/// Views side by side in columns of set shares. Its own (ideal) width is the least at which every column holds what it
/// needs, so `ViewThatFits` puts them one under the other below that.
struct ProgressColumns: Layout {
    /// What a column needs; none: its view's own width.
    struct Need: LayoutValueKey { static let defaultValue: CGFloat? = nil }

    var shares: [CGFloat]
    var gap: CGFloat
    /// All as high as the highest.
    var level = false

    private var total: CGFloat { shares.reduce(0, +) }
    /// The width of a share: the gaps inside a wider column belong to it.
    private func share(_ width: CGFloat) -> CGFloat { (width + gap) / total }

    private func needed(_ subviews: Subviews) -> CGFloat {
        zip(subviews, shares).map { v, s in ((v[Need.self] ?? v.sizeThatFits(.unspecified).width).rounded(.up) + gap) / s * total - gap }.max() ?? 0
    }

    private func sizes(_ width: CGFloat, _ subviews: Subviews) -> [CGSize] {
        let one = share(width)
        return zip(subviews, shares).map { v, s in
            let w = max(0, one * s - gap)
            return CGSize(width: w, height: v.sizeThatFits(ProposedViewSize(width: w, height: nil)).height)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? needed(subviews)
        return CGSize(width: width, height: sizes(width, subviews).map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let one = share(bounds.width), all = sizes(bounds.width, subviews)
        var x = bounds.minX
        for ((v, s), size) in zip(zip(subviews, shares), all) {
            v.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: size.width, height: level ? bounds.height : size.height))
            x += one * s
        }
    }
}

// MARK: - Once

/// What was worked out last, kept until what it was worked out from is another: a view's body runs again at every move of a
/// finger over it.
final class ProgressOnce<From: Equatable, Made> {
    private var last: (from: From, made: Made)?

    func callAsFunction(_ from: From, _ make: () -> Made) -> Made {
        if let last, last.from == from { return last.made }
        let made = make()
        last = (from, made)
        return made
    }
}

// MARK: - Words

enum ProgressWords {
    static func width(_ s: String, _ font: UIFont, tracking: CGFloat = 0) -> CGFloat {
        (s as NSString).size(withAttributes: [.font: font, .kern: tracking]).width.rounded(.up)
    }

    /// "76,200 lb" as its number and its unit.
    static func split(_ value: String) -> (number: String, unit: String?) {
        guard let i = value.firstIndex(of: " ") else { return (value, nil) }
        return (String(value[..<i]), String(value[value.index(after: i)...]))
    }

    /// "workout, run and activity".
    static func list(_ words: [String]) -> String {
        words.count < 2 ? words.first ?? "" : words.dropLast().joined(separator: ", ") + " and " + words[words.count - 1]
    }

    /// Names of their own for a list's entries: the second of one name is not the first.
    static func keys(_ ids: [String]) -> [String] {
        var seen: [String: Int] = [:]
        return ids.map { id in
            seen[id, default: 0] += 1
            return "\(id)#\(seen[id]!)"
        }
    }

    static func small(_ s: String) -> String { s.dropFirst().first?.isUppercase == true ? s : s.prefix(1).lowercased() + s.dropFirst() }

    /// The unit as it is said beside a figure: "lb estimated" is "lb".
    static func unit(_ unit: String) -> String { unit.components(separatedBy: " estimated").first ?? unit }
}

/// A figure with its quiet unit behind it, one line. `size` of the number and of the unit.
struct ProgressFigure: View {
    let number: String
    let unit: String?
    let size: CGFloat
    let line: CGFloat
    let weight: Int
    let em: CGFloat
    let small: CGFloat
    var gap: CGFloat = 4
    @Environment(\.roomTheme) private var t

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: t.px(gap)) {
            Text(verbatim: number).settingsText(size, line: line, weight: weight, em: em, t).foregroundStyle(t.color(.text))
            if let unit, !unit.isEmpty {
                // in a line of its own size: in the number's it would push the words under it down
                Text(verbatim: unit).settingsText(small, line: small * 1.25, weight: 500, em: -0.01, t).foregroundStyle(t.color(.muted))
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// A figure over its word.
struct ProgressFactView: View {
    let fact: ProgressFact
    /// The unit quiet beside the number.
    var quietUnit = false
    var size: CGFloat = 22
    @Environment(\.roomTheme) private var t

    var body: some View {
        let parts = quietUnit ? ProgressWords.split(fact.value) : (fact.value, nil)
        VStack(alignment: .leading, spacing: 0) {
            ProgressFigure(number: parts.0, unit: parts.1, size: size, line: 28, weight: 600, em: -0.025, small: size < 22 ? 14 : 15)
            Text(verbatim: fact.words).settingsText(13.5, line: 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(fact.value) \(fact.words)"))
    }
}

/// How much of something is done.
struct ProgressPart: View {
    let part: Double
    @Environment(\.roomTheme) private var t

    var body: some View {
        Capsule().fill(ProgressPaint(t).rest)
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    Capsule().fill(t.color(.accent)).frame(width: part > 0 ? max(g.size.height, g.size.width * min(1, part)) : 0)
                }
            }
            .frame(height: t.px(8))
            .accessibilityHidden(true)
    }
}
#endif
