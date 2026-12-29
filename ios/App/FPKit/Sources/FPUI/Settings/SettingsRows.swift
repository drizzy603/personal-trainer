#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The rows of the native Settings (build 65), drawn from the model alone. Sizes are points at the large text size and go
// through the room's `px`, so a larger text size grows the row as a whole, as the web's zoom does.

extension RoomTheme {
    /// A row's words: between regular and medium, on the side the web's weight (480 and 440) is nearer to.
    var rowWeight: Int { flavor == .paper ? 500 : 400 }
    var rowTracking: CGFloat { flavor == .paper ? -0.012 : -0.018 }
    /// What the room's tokens have no word for.
    var chevron: Color { flavor == .paper ? Color(rgba: RGBA(css: "#b4b1a8")!) : Color(rgba: RGBA(css: "#5c5c62")!) }
    var pressed: Color { flavor == .paper ? Color(rgba: RGBA(css: "rgba(15,15,15,.055)")!) : Color(rgba: RGBA(css: "rgba(255,255,255,.055)")!) }
    var glyph: ColorToken { flavor == .paper ? .accent : .lite }
}

/// Where a row's parts go: the title, the line under it, and what stands at the right (a value, a control). At the right
/// while the title and it fit on one line together; else under the title, the whole width its own, so a long name or a
/// large text size wraps and is never cut or laid over anything.
struct SettingsRowLayout: Layout {
    enum Part { case title, sub, trail }
    struct PartKey: LayoutValueKey { static let defaultValue = Part.title }

    var gap: CGFloat
    /// Between the title and the line under it.
    var line: CGFloat
    /// The trail keeps its place at the right whatever the title's length (a switch): the title wraps beside it.
    var keepsTrail = false

    private func arrange(_ width: CGFloat?, _ subviews: Subviews) -> (size: CGSize, frames: [(Int, CGRect)]) {
        func first(_ p: Part) -> Int? { subviews.indices.first { subviews[$0][PartKey.self] == p } }
        let title = first(.title), sub = first(.sub), trail = first(.trail)
        let one = title.map { subviews[$0].sizeThatFits(.unspecified).width.rounded(.up) } ?? 0
        let end = trail.map { subviews[$0].sizeThatFits(.unspecified) } ?? .zero
        let wide = width.flatMap { $0.isFinite ? $0 : nil }
            ?? max(one, sub.map { subviews[$0].sizeThatFits(.unspecified).width } ?? 0) + (trail == nil ? 0 : gap + end.width)
        let beside = trail == nil || keepsTrail || one + gap + end.width.rounded(.up) <= wide
        let text = max(0, trail != nil && beside ? wide - gap - end.width : wide)
        var frames: [(Int, CGRect)] = [], y: CGFloat = 0
        func stack(_ i: Int?, _ gap: CGFloat) {
            guard let i else { return }
            let size = subviews[i].sizeThatFits(ProposedViewSize(width: text, height: nil))
            if y > 0 { y += gap }
            frames.append((i, CGRect(origin: CGPoint(x: 0, y: y), size: size)))
            y += size.height
        }
        stack(title, 0)
        if !beside { stack(trail, line) }
        stack(sub, line)
        guard let trail, beside else { return (CGSize(width: wide, height: y), frames) }
        let height = max(y, end.height)
        frames = frames.map { ($0.0, $0.1.offsetBy(dx: 0, dy: (height - y) / 2)) }
        frames.append((trail, CGRect(x: wide - end.width, y: (height - end.height) / 2, width: end.width, height: end.height)))
        return (CGSize(width: wide, height: height), frames)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, f) in arrange(bounds.width, subviews).frames {
            subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }
}

/// A row's look around its words: the tile, the words, a chevron.
struct SettingsRowFrame<Words: View>: View {
    var icon: String?
    var red = false
    var chevron = false
    var two = false
    var dim = false
    var busy = false
    @ViewBuilder let words: Words
    @Environment(\.roomTheme) private var t

    var body: some View {
        HStack(spacing: 0) {
            if let icon {
                SettingsTile(icon: icon, red: red, busy: busy).padding(.trailing, t.px(14))
            }
            words.frame(maxWidth: .infinity, alignment: .leading)
            if chevron { SettingsChevron().padding(.leading, t.px(8)) }
        }
        .padding(.horizontal, t.px(16))
        .padding(.vertical, t.px(two ? 11 : 8))
        .frame(maxWidth: .infinity, minHeight: t.px(two ? 66 : 54))
        .opacity(dim ? 0.4 : 1)
        .contentShape(Rectangle())
    }
}

/// A row's icon, and in its place the spinner while the row is at work, where it takes no room from the words: beside
/// them it wrapped the line under the title, and the rows below went down and up again with it.
struct SettingsTile: View {
    let icon: String
    var red = false
    var busy = false
    @Environment(\.roomTheme) private var t

    var body: some View {
        RoundedRectangle(cornerRadius: t.px(9), style: .continuous)
            .fill(t.color(.card2))
            .overlay {
                if busy {
                    ProgressView().controlSize(.small).tint(t.color(red ? .red : t.glyph))
                } else {
                    Image(systemName: icon)
                        .font(.system(size: t.px(15), weight: .medium))
                        .foregroundStyle(t.color(red ? .red : t.glyph))
                }
            }
            .frame(width: t.px(30), height: t.px(30))
            .accessibilityHidden(true)
    }
}

struct SettingsChevron: View {
    @Environment(\.roomTheme) private var t
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: t.px(15), weight: .semibold))
            .foregroundStyle(t.chevron)
            .accessibilityHidden(true)
    }
}

/// The words of a row: the title in its tone, the line under it, and the value or the control at the right.
struct SettingsRowWords<Trail: View>: View {
    let row: SettingsModel.Row
    var title: String?
    var bold = false
    var keepsTrail = false
    /// False: nothing stands at the right.
    var hasTrail = true
    @ViewBuilder let trail: Trail
    @Environment(\.roomTheme) private var t

    var body: some View {
        SettingsRowLayout(gap: t.px(14), line: t.px(1), keepsTrail: keepsTrail) {
            Text(verbatim: title ?? row.title)
                .settingsText(17, line: 22, weight: bold ? 600 : t.rowWeight, em: t.rowTracking, t)
                .foregroundStyle(t.color(row.tone == .red ? .red : row.tone == .accent ? .accent : .text))
                .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
            if let sub = row.sub {
                Text(verbatim: sub)
                    .settingsText(13.5, line: 18, weight: 400, em: -0.009, t)
                    .foregroundStyle(t.color(.muted))
                    .layoutValue(key: SettingsRowLayout.PartKey.self, value: .sub)
            }
            if hasTrail { trail.layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail) }
        }
    }
}

extension View {
    func settingsText(_ size: CGFloat, line: CGFloat, weight: Int, em: CGFloat, _ t: RoomTheme) -> some View {
        let font = t.uiFont(.body, size, weight)
        return self.font(Font(font))
            .tracking(t.tracking(em: em, of: size))
            .cssLineHeight(t.px(line), font: font)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A row's value, or in its place the spinner of a row that has no icon (`SettingsTile`).
struct SettingsValue: View {
    let text: String?
    let orange: Bool
    let busy: Bool
    @Environment(\.roomTheme) private var t

    var body: some View {
        if busy {
            ProgressView().controlSize(.small).tint(t.color(.muted))
        } else if let text {
            Text(verbatim: text)
                .settingsText(17, line: 22, weight: 400, em: t.rowTracking, t)
                .foregroundStyle(t.color(orange ? .orange : .muted))
        }
    }
}

/// A finger on a row lights the row; it goes out when the finger lifts or the list scrolls. `lit`: the page it opened is
/// still over the list, and it fades as that page goes.
struct SettingsRowPress: ButtonStyle {
    let lit: Bool
    /// It has come loose and goes with the finger (`ProgrammeRows`): what is carried is not pressed.
    var loose = false
    @Environment(\.roomTheme) private var t

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !loose
        configuration.label
            .background {
                t.pressed
                    .opacity(pressed || lit ? 1 : 0)
                    .animation(pressed ? nil : .easeOut(duration: 0.3), value: pressed || lit)
            }
    }
}

/// One row of a card, by its kind.
struct SettingsRowView: View {
    let row: SettingsModel.Row
    @ObservedObject var store: SettingsStore
    /// The page the row stands on (nil: the list).
    let page: String?
    @Environment(\.roomTheme) private var t
    @State private var key = SettingsKeyField.KeyBox()

    private var busy: Bool { store.isBusy(row) }
    private var enabled: Bool { !busy && !row.disabled }
    /// The spinner stands at the right: the row has no icon to give its place.
    private var spins: Bool { busy && row.icon == nil }
    private var value: String? { row.value.flatMap { $0.isEmpty ? nil : $0 } }
    private var name: String { row.spoken ?? row.title }

    var body: some View {
        switch row.kind {
        case .nav where row.avatar != nil: button { card }
        case .nav: button { line(chevron: true) }
        case .web: button { line(chevron: true) }
        case .action: button { line(chevron: row.chevron) }
        case .toggle: toggle
        case .choice:
            switch row.style {
            case .segmented: segmented
            case .list: list
            case .pictures:
                SettingsPictures(row: row, chosen: store.chosen(row), enabled: enabled, word: store.model?.title ?? "") {
                    store.press(row.id, value: $0)
                }
                .opacity(row.disabled ? 0.4 : 1)
            }
        case .text: field
        case .secret: secret
        case .log: log
        case .info, .note, .unknown:
            line(chevron: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: name))
                .accessibilityValue(Text(verbatim: said))
        }
    }

    // MARK: Pressed as a whole

    /// Title, then value, then the line under it.
    private var said: String { [value, row.sub].compactMap { $0 }.joined(separator: ", ") }

    private func button<V: View>(@ViewBuilder _ label: () -> V) -> some View {
        let depth = page.flatMap { store.path.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
        let lit = row.kind == .nav && row.page != nil && store.path.indices.contains(depth) && store.path[depth] == row.page
        return Button { store.press(row.id, value: nil) } label: { label() }
            .buttonStyle(SettingsRowPress(lit: lit))
            .disabled(!enabled)
            .settingsSpoken(name, value: said, enabled: enabled) { store.press(row.id, value: nil) }
    }

    private func line(chevron: Bool) -> some View {
        SettingsRowFrame(icon: row.icon, red: row.tone == .red, chevron: chevron, two: row.sub != nil, dim: row.disabled, busy: busy) {
            SettingsRowWords(row: row, hasTrail: spins || value != nil) {
                SettingsValue(text: value, orange: row.tone == .orange, busy: spins)
            }
        }
    }

    /// The owner's name on top of the list.
    private var card: some View {
        let title = t.uiFont(.body, 21, 600), sub = t.uiFont(.body, 14, 400)
        let paper = t.flavor == .paper
        return HStack(spacing: 0) {
            Circle()
                .fill(t.color(paper ? .accent : .card2))
                .overlay(Circle().strokeBorder(t.color(.border), lineWidth: 0.5))
                .overlay {
                    Text(verbatim: row.avatar ?? "")
                        .font(t.font(.body, 25 / t.scale, 600))
                        .foregroundStyle(t.color(paper ? .onAccent : .text))
                }
                // the circle keeps its size: at a large text size the room goes to the name
                .frame(width: 60, height: 60)
                .padding(.trailing, 15)
            VStack(alignment: .leading, spacing: t.px(1)) {
                Text(verbatim: row.title)
                    .font(Font(title)).tracking(t.tracking(em: -0.02, of: 21)).cssLineHeight(t.px(26), font: title)
                    .foregroundStyle(t.color(.text))
                if let s = row.sub {
                    Text(verbatim: s)
                        .font(Font(sub)).tracking(t.tracking(em: -0.009, of: 14)).cssLineHeight(t.px(18), font: sub)
                        .foregroundStyle(t.color(.muted))
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if busy { SettingsValue(text: nil, orange: false, busy: true) }
            SettingsChevron().padding(.leading, t.px(8))
        }
        .padding(.horizontal, t.px(16))
        .padding(.vertical, t.px(14))
        .frame(maxWidth: .infinity, minHeight: t.px(88))
        .opacity(row.disabled ? 0.4 : 1)
        .contentShape(Rectangle())
    }

    // MARK: Controls

    private var toggle: some View {
        SettingsRowFrame(icon: row.icon, red: row.tone == .red, two: row.sub != nil, dim: row.disabled, busy: busy) {
            SettingsRowWords(row: row, keepsTrail: true) {
                HStack(spacing: t.px(10)) {
                    if spins { SettingsValue(text: nil, orange: false, busy: true) }
                    SettingsSwitch(on: store.isOn(row), enabled: enabled, tint: t.uiColor(.accent)) { on in
                        store.press(row.id, value: on ? "on" : "off")
                        return store.isOn(store.model?.row(row.id) ?? row)
                    }
                    .fixedSize()
                }
            }
        }
        // the system's own reading of a switch
        .accessibilityRepresentation {
            Toggle(isOn: Binding(get: { store.isOn(row) }, set: { store.press(row.id, value: $0 ? "on" : "off") })) {
                Text(verbatim: [name, row.sub].compactMap { $0 }.joined(separator: ", "))
            }
            .disabled(!enabled)
        }
    }

    private var segmented: some View {
        SettingsRowFrame(icon: row.icon, two: row.sub != nil, dim: row.disabled, busy: busy) {
            SettingsRowWords(row: row) {
                HStack(spacing: t.px(10)) {
                    if spins { SettingsValue(text: nil, orange: false, busy: true) }
                    SettingsSegments(choices: row.choices, chosen: store.chosen(row), enabled: enabled,
                                     font: t.uiFont(.body, 15, 500), chosenFont: t.uiFont(.body, 15, 600),
                                     label: name, width: t.px(116)) { id in
                        store.press(row.id, value: id)
                        return store.chosen(store.model?.row(row.id) ?? row)
                    }
                    .fixedSize()
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: name))
        }
    }

    /// A row for each choice, the chosen one ticked.
    private var list: some View {
        VStack(spacing: 0) {
            if !row.title.isEmpty { line(chevron: false).accessibilityHidden(true) }
            ForEach(Array(row.choices.enumerated()), id: \.element.id) { i, choice in
                let on = store.chosen(row) == choice.id
                Button { store.press(row.id, value: choice.id) } label: {
                    SettingsRowFrame(dim: row.disabled) {
                        SettingsRowWords(row: row, title: choice.label, bold: on, keepsTrail: true) {
                            Image(systemName: "checkmark")
                                .font(.system(size: t.px(17), weight: .semibold))
                                .foregroundStyle(t.color(.accent))
                                .opacity(on ? 1 : 0)
                        }
                    }
                }
                .buttonStyle(SettingsRowPress(lit: false))
                .disabled(!enabled)
                .settingsSeparator(i > 0 || !row.title.isEmpty, from: 16)
                .settingsSpoken(choice.label, selected: on, enabled: enabled) { store.press(row.id, value: choice.id) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: name))
    }

    private func look(inset: CGFloat) -> SettingsFieldLook {
        SettingsFieldLook(font: t.uiFont(.body, 17, t.rowWeight), color: t.uiColor(.text), placeholderColor: t.uiColor(.muted),
                          tint: t.uiColor(.accent), inset: t.px(inset))
    }

    private var field: some View {
        SettingsTextRowField(text: store.text(row), placeholder: row.placeholder ?? "", label: row.spoken ?? (row.title.isEmpty ? row.placeholder ?? "" : row.title),
                             max: row.max, enabled: enabled, look: look(inset: 16),
                             began: { store.began(row.id) }, typed: { store.typed(row.id, $0) }, ended: { store.ended(row.id) })
            .frame(maxWidth: .infinity)
            .frame(height: t.px(54))
            .opacity(row.disabled ? 0.4 : 1)
    }

    /// The key: its field and its button under the title.
    private var secret: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsRowFrame(icon: row.icon, two: row.sub != nil, dim: row.disabled, busy: busy) {
                SettingsRowWords(row: row, hasTrail: spins) { SettingsValue(text: nil, orange: false, busy: true) }
            }
            .accessibilityHidden(true)
            VStack(spacing: t.px(10)) {
                SettingsKeyField(placeholder: row.placeholder ?? "", label: name, enabled: enabled, look: look(inset: 14), box: key,
                                 began: { store.keyEntered(row.id, on: page) }, typed: { store.keyTyped($0) }, submit: save)
                    .id(store.keyField)
                    .frame(maxWidth: .infinity)
                    .frame(height: t.px(48))
                    .background(RoundedRectangle(cornerRadius: t.px(14), style: .continuous).fill(t.color(.card2)))
                if let label = row.button {
                    Button(action: save) {
                        Text(verbatim: label)
                            .font(t.font(.body, 17, 600))
                            .tracking(t.tracking(em: t.rowTracking, of: 17))
                            .foregroundStyle(t.color(.onAccent))
                            .frame(maxWidth: .infinity, minHeight: t.px(48))
                            .background(Capsule().fill(t.color(.accent)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(SettingsKeyPress())
                    .disabled(!enabled)
                    .opacity(enabled ? 1 : 0.5)
                }
            }
            .padding(EdgeInsets(top: 0, leading: t.px(16), bottom: t.px(16), trailing: t.px(16)))
        }
    }

    private func save() { store.press(row.id, value: key.text) }

    private var log: some View {
        VStack(alignment: .leading, spacing: t.px(6)) {
            if !row.title.isEmpty { Text(verbatim: row.title).settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t).foregroundStyle(t.color(.text)) }
            ForEach(Array(row.lines.enumerated()), id: \.offset) { _, l in
                Text(verbatim: l).settingsText(13.5, line: 18, weight: 400, em: 0, t).foregroundStyle(t.color(.muted))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, t.px(16))
        .padding(.vertical, t.px(14))
    }
}

private struct SettingsKeyPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension View {
    /// What VoiceOver meets in this view's place: one button by this name (a plain one, so one that takes no press now is
    /// dimmed, which an element made by hand never is).
    func settingsSpoken(_ label: String, value: String = "", selected: Bool = false, enabled: Bool, act: @escaping () -> Void) -> some View {
        accessibilityRepresentation {
            Button(action: act) { Text(verbatim: label) }
                .accessibilityValue(Text(verbatim: value))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .disabled(!enabled)
        }
    }

    /// The line over a row that is not its card's first, from under the words to the row's inner edge.
    func settingsSeparator(_ on: Bool, from leading: CGFloat) -> some View { modifier(SettingsSeparator(on: on, leading: leading)) }
}

private struct SettingsSeparator: ViewModifier {
    let on: Bool
    let leading: CGFloat
    @Environment(\.roomTheme) private var t

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if on {
                t.color(.border).frame(height: 0.6)
                    .padding(.leading, t.px(leading)).padding(.trailing, t.px(16))
                    .allowsHitTesting(false)
            }
        }
    }
}

/// The small text under a card, with its one act at its end (`Reset`).
struct SettingsNote: View {
    let row: SettingsModel.Row
    @ObservedObject var store: SettingsStore
    @Environment(\.roomTheme) private var t

    var body: some View {
        let font = t.uiFont(.body, 13, 400)
        words
            .font(Font(font))
            .tracking(t.tracking(em: -0.003, of: 13))
            .cssLineHeight(t.px(18), font: font)
            .foregroundStyle(t.color(.muted))
            .multilineTextAlignment(row.centred ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: row.centred ? .center : .leading)
            .modifier(SettingsNoteAct(row: row, enabled: enabled) { store.press($0, value: nil) })
            .padding(.horizontal, t.px(32))
    }

    private var enabled: Bool { !row.busy && !row.disabled && row.act.map { store.out[$0.id] == nil } ?? true }

    private var words: Text {
        let text = Text(verbatim: row.text ?? "")
        guard let act = row.act else { return text }
        let label = Text(verbatim: act.label.replacingOccurrences(of: " ", with: "\u{00A0}"))
            .font(t.font(.body, 13, 600)).foregroundColor(t.color(.accent).opacity(enabled ? 1 : 0.4))
        if #available(iOS 18.0, *) { return Text("\(text) \(label.customAttribute(SettingsActMark()))") }
        return Text("\(text) \(label)")
    }
}

/// Marks a note's act among its words, so its button can be laid over it where the line broke.
@available(iOS 18.0, *)
private struct SettingsActMark: TextAttribute {}

/// A note's act as a button over its words, larger than they are (a finger's size).
private struct SettingsNoteAct: ViewModifier {
    let row: SettingsModel.Row
    let enabled: Bool
    let press: (String) -> Void

    func body(content: Content) -> some View {
        if let act = row.act {
            if #available(iOS 18.0, *) {
                content
                    .accessibilityLabel(Text(verbatim: row.text ?? ""))
                    .overlayPreferenceValue(Text.LayoutKey.self) { value in
                        GeometryReader { geo in
                            if let frame = Self.frame(value, geo) {
                                button(act).frame(width: frame.width + 32, height: frame.height + 28)
                                    .position(x: frame.midX, y: frame.midY)
                            }
                        }
                    }
            } else {
                content.overlay(alignment: .bottomTrailing) { button(act).frame(width: 88, height: 44) }
            }
        } else {
            content
        }
    }

    private func button(_ act: SettingsModel.Choice) -> some View {
        Button { press(act.id) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .accessibilityLabel(Text(verbatim: act.label))
    }

    @available(iOS 18.0, *)
    private static func frame(_ value: Text.LayoutKey.Value, _ geo: GeometryProxy) -> CGRect? {
        for l in value {
            let origin = geo[l.origin]
            for run in l.layout.flatMap({ $0 }) where run[SettingsActMark.self] != nil {
                return run.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
            }
        }
        return nil
    }
}
#endif
