#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What the blocks that joined with the native Log (build 67) share. Sizes are points at the large text size and go through
// the room's `px`, as Progress' do.

private struct LogMainKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// The blocks stand on a main screen of the Log, a place or a day: on the ground, the day's figure giant. On any page
    /// over it, and on Progress, the same blocks take cards and Progress' sizes.
    var logMain: Bool {
        get { self[LogMainKey.self] }
        set { self[LogMainKey.self] = newValue }
    }
}

extension ProgressPaint {
    /// The ground of the places' control and its thumb.
    static func seg(_ t: RoomTheme) -> (ground: Color, thumb: Color) {
        t.flavor == .paper ? (hex("#efece4"), hex("#ffffff")) : (hex("#222226"), hex("#48484d"))
    }

    /// A form's own ground: Lime's lies a step over the room's.
    static func sheet(_ t: RoomTheme) -> Color { t.flavor == .paper ? t.color(.bg) : hex("#17171a") }

    /// The quiet button that floats: the bar's own glass colour, nearly solid.
    static func soft(_ t: RoomTheme) -> Color { hex(t.flavor == .paper ? "rgba(231,228,219,.93)" : "rgba(50,50,54,.93)") }

    /// A quiet word on `rest`'s ground: the token is a shade too light there to read.
    static func hint(_ t: RoomTheme) -> Color { t.flavor == .paper ? hex("#62625d") : t.color(.muted) }

    private static func hex(_ css: String) -> Color { Color(rgba: RGBA(css: css)!) }
}

/// Done: a tick on the earned colour.
struct LogTick: View {
    var size: CGFloat = 20
    @Environment(\.roomTheme) private var t

    var body: some View {
        let p = ProgressPaint(t)
        Circle().fill(p.tag)
            .overlay { Image(systemName: "checkmark").font(.system(size: t.px(size) * 0.5, weight: .bold)).foregroundStyle(p.tagInk) }
            .frame(width: t.px(size), height: t.px(size))
            .accessibilityHidden(true)
    }
}

/// "Record", on the earned colour.
struct LogMark: View {
    let text: String
    @Environment(\.roomTheme) private var t

    static let pad: CGFloat = 9

    var body: some View {
        let p = ProgressPaint(t)
        Text(verbatim: text)
            .settingsText(13, line: 21, weight: 600, em: 0, t)
            .foregroundStyle(p.tagInk)
            .lineLimit(1)
            .padding(.horizontal, t.px(Self.pad))
            .background(Capsule().fill(p.tag))
            .fixedSize()
    }
}

/// A figure in the room's display face: Anton in Heavyweight, the heavy Inter drawn in in Lime. Wider than its place it goes
/// smaller, never onto a second line.
struct LogFigure: View {
    typealias Size = (size: CGFloat, line: CGFloat)
    let text: String
    let paper: Size
    let lime: Size
    @Environment(\.roomTheme) private var t

    var body: some View {
        let on = t.flavor == .paper, s = on ? paper : lime
        let font = FPFonts.uiFont(family: t.family(.display), weight: on ? 400 : 800, size: t.px(s.size))
        Text(verbatim: text).font(Font(font)).tracking(on ? 0 : t.px(s.size * -0.051)).cssLineHeight(t.px(s.line), font: font)
            .lineLimit(1).minimumScaleFactor(0.35)
    }
}

/// A button of the Log's screens: the strong one in the action's colour, a quiet one in the room's.
struct LogButton: View {
    let title: String
    var strong = false
    /// The quiet one's words in the action's colour: the first of two quiet ones.
    var link = false
    var height: CGFloat = 46
    var size: CGFloat = 16
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised

    var body: some View {
        Button(action: act) {
            Text(verbatim: title)
                .multilineTextAlignment(.center)
                .settingsText(size, line: size + 5, weight: strong ? 600 : 560, em: t.rowTracking, t)
                .foregroundStyle(t.color(strong ? .onAccent : link ? .accent : .text))
                .padding(.horizontal, t.px(14)).padding(.vertical, t.px(6))
                .frame(maxWidth: .infinity, minHeight: max(44, t.px(height)))
                .background(RoundedRectangle(cornerRadius: t.px(height / 2), style: .circular).fill(strong ? t.color(.accent) : ProgressPaint(t, raised: raised).button))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
    }
}

/// The quiet button left and the strong one right; one under the other, the strong one first, where their words would not
/// stand on one line each.
struct LogPair: View {
    let first: ProgressButton?
    let quiet: ProgressButton?
    /// Both quiet, the first in the action's colour (a notice).
    var soft = false
    var height: CGFloat = 50
    var size: CGFloat = 17
    var gap: CGFloat = 10
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        if let first, let quiet {
            ViewThatFits(in: .horizontal) {
                ProgressColumns(shares: [1, 1], gap: t.px(gap)) {
                    // a notice's own answer stands first
                    if soft { button(first, true); button(quiet, false) } else { button(quiet, false); button(first, true) }
                }
                VStack(spacing: t.px(gap)) { button(first, true); button(quiet, false) }
            }
        } else if let only = first ?? quiet {
            button(only, first != nil)
        }
    }

    private func button(_ b: ProgressButton, _ leads: Bool) -> some View {
        LogButton(title: b.title, strong: leads && !soft, link: leads && soft, height: height, size: size) { press(b.tap) }
            .layoutValue(key: ProgressColumns.Need.self, value: ProgressWords.width(b.title, t.uiFont(.body, size, 600)) + 2 * t.px(14))
    }
}

/// Words of more than one ink in one paragraph.
struct LogWords: View {
    struct Part {
        var text: String
        var ink: ColorToken = .muted
        var weight = 400
        /// Its own size (none: the paragraph's).
        var size: CGFloat?
        /// It never breaks in itself.
        var whole = false
    }

    let parts: [Part]
    let size: CGFloat
    let line: CGFloat
    var em: CGFloat = -0.01
    var centred = false
    @Environment(\.roomTheme) private var t

    var body: some View {
        var all = AttributedString()
        for p in parts {
            var a = AttributedString(p.whole ? p.text.replacingOccurrences(of: " ", with: "\u{00a0}") : p.text)
            a.font = Font(t.uiFont(.body, p.size ?? size, p.weight))
            a.kern = t.tracking(em: em, of: p.size ?? size)
            a.foregroundColor = t.color(p.ink)
            all += a
        }
        return Text(all)
            .cssLineHeight(t.px(line), font: t.uiFont(.body, size, parts.first?.weight ?? 400))
            .multilineTextAlignment(centred ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A sentence in which a number and its unit stay on one line. VoiceOver reads it as it came.
struct LogSentence: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View { Text(verbatim: Self.glued(text)).accessibilityLabel(Text(verbatim: text)) }

    static func glued(_ s: String) -> String {
        s.replacingOccurrences(of: #"(\d) (?=(?:lb|kg|km|mi|min|sets?|reps?|days?|weeks?)\b|×)"#, with: "$1\u{00a0}", options: .regularExpression)
            .replacingOccurrences(of: #"(×|RPE) (?=\d)"#, with: "$1\u{00a0}", options: .regularExpression)
    }
}

enum LogFit {
    /// The widest word of these: what a column must hold so that no name breaks in two.
    static func word(_ text: String, _ size: CGFloat, _ weight: Int, _ em: CGFloat, _ t: RoomTheme) -> CGFloat {
        let font = t.uiFont(.body, size, weight), kern = t.tracking(em: em, of: size)
        return text.split(separator: " ").map { ProgressWords.width(String($0), font, tracking: kern) }.max() ?? 0
    }

    static func line(_ text: String, _ size: CGFloat, _ weight: Int, _ em: CGFloat, _ t: RoomTheme) -> CGFloat {
        ProgressWords.width(text, t.uiFont(.body, size, weight), tracking: t.tracking(em: em, of: size))
    }
}
#endif
