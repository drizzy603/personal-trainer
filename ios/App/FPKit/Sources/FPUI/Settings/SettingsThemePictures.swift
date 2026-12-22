#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The two looks as two small phones side by side, the chosen one ticked (`choice`, style `pictures`). A picture is the
/// room's own: its ground, its cards, its title face and its accent.
struct SettingsPictures: View {
    let row: SettingsModel.Row
    let chosen: String?
    let enabled: Bool
    /// The word on the pictures: the screen's own title.
    let word: String
    let press: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        // at a large text size a narrow iPhone has no room for two full pictures: they grow as far as it goes
        ViewThatFits(in: .horizontal) {
            phones(t.scale)
            phones(min(t.scale, 1.1))
            phones(1)
        }
        .padding(EdgeInsets(top: t.px(20), leading: t.px(12), bottom: t.px(18), trailing: t.px(12)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: row.spoken ?? row.title))
    }

    private func phones(_ scale: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 16) {
            ForEach(row.choices, id: \.id) { choice in
                Button { press(choice.id) } label: { picture(choice, scale) }
                    .buttonStyle(SettingsPicturePress())
                    .disabled(!enabled)
                    .settingsSpoken(choice.label, selected: choice.id == chosen, enabled: enabled) { press(choice.id) }
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func picture(_ choice: SettingsModel.Choice, _ scale: CGFloat) -> some View {
        VStack(spacing: 0) {
            SettingsMiniPhone(room: Room(id: choice.id), word: word, scale: scale)
            Text(verbatim: choice.label)
                .font(t.font(.body, 17, t.rowWeight))
                .tracking(t.tracking(em: t.rowTracking, of: 17))
                .foregroundStyle(t.color(.text))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, t.px(12))
            ring(choice.id == chosen)
                .padding(.top, t.px(9))
        }
        .contentShape(Rectangle())
    }

    private func ring(_ on: Bool) -> some View {
        ZStack {
            if on {
                Circle().fill(t.color(.accent))
                Image(systemName: "checkmark")
                    .font(.system(size: t.px(12), weight: .bold))
                    .foregroundStyle(t.color(.onAccent))
            } else {
                Circle().strokeBorder(t.color(.muted), lineWidth: 1.5)
            }
        }
        .frame(width: t.px(24), height: t.px(24))
    }
}

/// A finger on a picture dims it.
private struct SettingsPicturePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A small phone showing Settings in one room (drawn from the room's own colours, 104 × 178).
struct SettingsMiniPhone: View {
    let room: Room
    let word: String
    let scale: CGFloat

    private var t: RoomTheme { RoomTheme.defaults(room) }
    private func px(_ v: CGFloat) -> CGFloat { v * scale }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: px(22), style: .continuous)
        VStack(alignment: .leading, spacing: px(6)) {
            title.padding(.bottom, px(3))
            ForEach(0..<5, id: \.self) { i in line(i.isMultiple(of: 2)) }
        }
        .padding(EdgeInsets(top: px(20), leading: px(10), bottom: 0, trailing: px(10)))
        .frame(width: px(104), height: px(178), alignment: .top)
        .background(t.color(.bg))
        .clipShape(shape)
        .overlay(shape.stroke(Color(white: 0.5, opacity: 0.28), lineWidth: 1))
        .accessibilityHidden(true)
    }

    private var title: some View {
        let paper = t.flavor == .paper
        let font = FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 800, size: px(paper ? 19 : 16.5))
        return Text(verbatim: paper ? word.uppercased() : word)
            .font(Font(font))
            .tracking(paper ? 0 : px(-0.7))
            .foregroundStyle(t.color(.text))
            .fixedSize()
            .frame(height: px(19))
    }

    private func line(_ wide: Bool) -> some View {
        HStack {
            Capsule().fill(t.color(.text).opacity(0.75)).frame(width: px(wide ? 34 : 26), height: px(4))
            Spacer(minLength: 0)
            Capsule()
                .fill(wide ? t.color(.accent) : t.color(.muted).opacity(0.6))
                .frame(width: px(wide ? 16 : 12), height: px(wide ? 10 : 4))
        }
        .padding(.horizontal, px(6))
        .frame(height: px(21))
        .background(RoundedRectangle(cornerRadius: px(7), style: .continuous).fill(t.color(.card)))
        .overlay(RoundedRectangle(cornerRadius: px(7), style: .continuous).stroke(t.color(.border), lineWidth: 0.5))
    }
}
#endif
