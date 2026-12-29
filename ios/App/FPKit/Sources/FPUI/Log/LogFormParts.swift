#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The parts of a form of the native Log, one for each kind of field. A field never goes from one place of the view tree to
// another while it stands there, whatever is typed and however little room there is: it would lose the keys.

extension LogForm.Field {
    var unit: String {
        switch kind {
        case .number(let u, _, _, _), .stepper(let u, _, _, _, _): return u
        default: return ""
        }
    }

    /// "Weight, lb": what is typed there, and in what ("Minutes" says both).
    var spoken: String { unit.isEmpty || unit.lowercased() == label.lowercased() ? label : "\(label), \(unit)" }
}

extension RoomTheme {
    /// The large figures of a form: the display face.
    func figure(_ size: CGFloat, _ weight: Int) -> UIFont {
        FPFonts.uiFont(family: family(.display), weight: flavor == .paper ? 400 : weight, size: px(size))
    }
}

/// The line round the field that has the keys, or round one that is wrong.
struct LogFormRing: ViewModifier {
    let on: Bool
    var top: CGFloat = 14
    var bottom: CGFloat = 14
    var wrong = false
    @Environment(\.roomTheme) private var t

    func body(content: Content) -> some View {
        content.overlay {
            if on || wrong {
                UnevenRoundedRectangle(topLeadingRadius: t.px(top), bottomLeadingRadius: t.px(bottom), bottomTrailingRadius: t.px(bottom), topTrailingRadius: t.px(top), style: .continuous)
                    .strokeBorder(wrong ? ProgressPaint(t).red : t.color(.accent), lineWidth: 2.5).allowsHitTesting(false)
            }
        }
    }
}

/// A − or + that is held down: from a moment on it counts, for as long as it is.
@MainActor
final class StepHold {
    /// One of the buttons: two fingers can hold two.
    typealias Key = UUID
    private var since: [Key: TimeInterval] = [:]

    var counts: Bool { counts(now: ProcessInfo.processInfo.systemUptime) }

    func counts(now: TimeInterval) -> Bool { since.values.contains { now - $0 > 0.3 } }

    func press(_ key: Key, _ on: Bool, now: TimeInterval = ProcessInfo.processInfo.systemUptime) { since[key] = on ? now : nil }
}

private struct StepHoldKey: EnvironmentKey { static let defaultValue: StepHold? = nil }

extension EnvironmentValues {
    /// Where every − and + says that it is held down, for a page that a finger to the side turns.
    var stepHold: StepHold? {
        get { self[StepHoldKey.self] }
        set { self[StepHoldKey.self] = newValue }
    }
}

private struct StepDim: ButtonStyle {
    let hold: StepHold?
    let key: StepHold.Key

    func makeBody(configuration c: Configuration) -> some View {
        c.label.opacity(c.isPressed ? 0.6 : 1).onChange(of: c.isPressed) { _, on in hold?.press(key, on) }
    }
}

/// − or + beside a figure. Held down it goes on.
struct LogStepButton: View {
    let up: Bool
    var side: CGFloat = 60
    /// "5 lb more"
    let spoken: String
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised
    @Environment(\.stepHold) private var hold
    @State private var key = StepHold.Key()

    var body: some View {
        Button(action: act) {
            Image(systemName: up ? "plus" : "minus").font(.system(size: side < 60 ? 18 : 22, weight: .bold)).foregroundStyle(t.color(.text))
                .frame(width: side, height: side)
                .background(Circle().fill(ProgressPaint(t, raised: raised).button))
                .contentShape(Circle())
        }
        .buttonStyle(StepDim(hold: hold, key: key))
        .buttonRepeatBehavior(.enabled)
        .onDisappear { hold?.press(key, false) }
        .accessibilityLabel(Text(verbatim: spoken))
    }
}

// MARK: - The large figures

/// One or two large figures side by side, and what follows from them; one under the other where they have no room.
struct LogFormFigures: View {
    let fields: [LogForm.Field]
    let words: (String) -> String
    let live: String?
    /// The line's room is kept while it has no words: nothing moves when they come.
    var room = false
    let keys: LogFormKeys
    @Environment(\.roomTheme) private var t

    var body: some View {
        LogFormSides(need: ProgressWords.width("88:88", t.figure(42, 720)) + t.px(32), line: 1) {
            ForEach(Array(fields.enumerated()), id: \.element.id) { i, f in
                if i > 0 { t.color(.border) }
                figure(f)
            }
        }
        if live != nil || room {
            Group {
                if let live {
                    // the figure it comes to, and what that is beside the goal
                    let cut = live.firstIndex(of: ",") ?? live.endIndex
                    LogWords(parts: [.init(text: String(live[..<cut]), ink: .text, weight: 680), .init(text: String(live[cut...]), ink: .lite)], size: 17, line: 22, em: t.rowTracking)
                        .accessibilityAddTraits(.updatesFrequently)
                } else {
                    Color.clear.frame(height: 0).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: t.px(22), alignment: .leading)
            .padding(EdgeInsets(top: t.px(13), leading: t.px(16), bottom: t.px(15), trailing: t.px(16)))
            // the line's rule comes with its words: kept room alone is no row
            .overlay(alignment: .top) { if live != nil { t.color(.border).frame(height: 0.6).allowsHitTesting(false) } }
        }
    }

    private func figure(_ f: LogForm.Field) -> some View {
        let (typing, hint, note) = Self.look(f)
        let look = LogFieldLook(t, t.figure(42, 720), kern: t.flavor == .paper ? 0 : t.px(-1.7), align: .left)
        return VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: f.spoken).settingsText(15, line: 20, weight: 400, em: -0.006, t).foregroundStyle(t.color(.muted)).accessibilityHidden(true)
            LogFigureField(text: words(f.id), typing: typing, label: f.spoken, hint: hint, look: look, take: keys.take(f.id),
                           began: { keys.began(f.id) }, typed: { keys.type($0, f.id) }, ended: { keys.ended(f.id) })
                .frame(height: t.px(50))
            if let note { Text(verbatim: note).settingsText(13, line: 17, weight: 400, em: -0.004, t).foregroundStyle(t.color(.muted)) }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(EdgeInsets(top: t.px(14), leading: t.px(16), bottom: t.px(13), trailing: t.px(16)))
        .frame(maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { keys.ask(f.id) }
        .modifier(LogFormRing(on: keys.editing == f.id, top: 24, bottom: live == nil && !room ? 24 : 14))
    }

    static func look(_ f: LogForm.Field) -> (typing: LogFigureField.Typing, hint: String, note: String?) {
        switch f.kind {
        case .number(_, let keys, _, let hint): return (keys == .decimal ? .decimal : .number, hint ?? "0", nil)
        case .stepper(_, _, _, _, let keys): return (keys == .decimal ? .decimal : .number, "0", nil)
        case .time(let hint, _): return (.time, "0:00", hint)
        default: return (.number, "", nil)
        }
    }
}

/// Two views and the line between them, side by side while each half has `need`; else one under the other. One alone has
/// the whole width.
private struct LogFormSides: Layout {
    let need: CGFloat
    let line: CGFloat

    private func beside(_ width: CGFloat) -> Bool { (width - line) / 2 >= need }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? need * 2 + line
        func high(_ i: Int, _ w: CGFloat) -> CGFloat { subviews[i].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }
        guard subviews.count > 2 else { return CGSize(width: width, height: subviews.isEmpty ? 0 : high(0, width)) }
        let half = (width - line) / 2
        return CGSize(width: width, height: beside(width) ? max(high(0, half), high(2, half)) : high(0, width) + line + high(2, width))
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        func put(_ i: Int, _ r: CGRect) { subviews[i].place(at: r.origin, proposal: ProposedViewSize(r.size)) }
        guard subviews.count > 2 else { if !subviews.isEmpty { put(0, b) }; return }
        let half = (b.width - line) / 2, inset: CGFloat = 14
        if beside(b.width) {
            put(0, CGRect(x: b.minX, y: b.minY, width: half, height: b.height))
            put(1, CGRect(x: b.minX + half, y: b.minY + inset, width: line, height: max(0, b.height - 2 * inset)))
            put(2, CGRect(x: b.minX + half + line, y: b.minY, width: half, height: b.height))
        } else {
            let first = subviews[0].sizeThatFits(ProposedViewSize(width: b.width, height: nil)).height
            put(0, CGRect(x: b.minX, y: b.minY, width: b.width, height: first))
            put(1, CGRect(x: b.minX + inset, y: b.minY + first, width: b.width - 2 * inset, height: line))
            put(2, CGRect(x: b.minX, y: b.minY + first + line, width: b.width, height: max(0, b.height - first - line)))
        }
    }
}

// MARK: - A figure with a step down and up

struct LogFormStepper: View {
    let field: LogForm.Field
    let text: String
    let keys: LogFormKeys
    @Environment(\.roomTheme) private var t

    var body: some View {
        if case .stepper(let unit, let step, let least, let most, _) = field.kind {
            let size: CGFloat = t.flavor == .paper ? 76 : 66
            let probe = Self.probe(step, most)
            GeometryReader { g in
                let side: CGFloat = 60, edge = t.px(18), room = max(1, g.size.width - 2 * (edge + side + 6))
                let small = t.uiFont(.body, 21, 500), tail = unit.isEmpty ? 0 : ProgressWords.width(unit, small) + t.px(6)
                let full = width(probe, size), beside = full + tail <= room || tail < t.px(44)
                // one size whatever is typed: that of the widest figure it takes
                let k = min(1, (beside ? room - tail : room) / full), look = LogFieldLook(t, t.figure(size * k, 830), kern: kern(size * k), align: .center)
                HStack(spacing: 6) {
                    LogStepButton(up: false, spoken: "\(Self.words(step)) \(unit) less") { go(-1, step, least, most) }
                    AnyLayout(beside ? AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: t.px(6))) : AnyLayout(VStackLayout(spacing: t.px(-3)))) {
                        LogFigureField(text: text, typing: LogFormFigures.look(field).typing, label: field.spoken, hint: "0", look: look,
                                       take: keys.take(field.id), began: { keys.began(field.id) }, typed: { keys.type($0, field.id) }, ended: { keys.ended(field.id) })
                            .frame(width: min(beside ? room - tail : room, max(width(text.isEmpty ? "0" : text, size * k) + 6, t.px(44))), height: t.px(beside ? 88 : 72))
                            .alignmentGuide(.lastTextBaseline) { d in d.height / 2 + look.font.capHeight / 2 }
                        if !unit.isEmpty { Text(verbatim: unit).font(Font(small)).foregroundStyle(t.color(.muted)).lineLimit(1).fixedSize().accessibilityHidden(true) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { keys.ask(field.id) }
                    .modifier(LogFormRing(on: keys.editing == field.id, top: 22, bottom: 22))
                    LogStepButton(up: true, spoken: "\(Self.words(step)) \(unit) more") { go(1, step, least, most) }
                }
                .padding(.horizontal, edge)
            }
            .frame(height: t.px(96))
        }
    }

    private func kern(_ size: CGFloat) -> CGFloat { t.flavor == .paper ? 0 : t.tracking(em: -0.05, of: size) }
    private func width(_ s: String, _ size: CGFloat) -> CGFloat { ProgressWords.width(s, t.figure(size, 830), tracking: kern(size)) }

    static func words(_ step: Double) -> String { LogTyping.stepped("0", by: 1, step: step, least: 0, most: .greatestFiniteMagnitude) }

    /// As wide as any figure it takes.
    static func probe(_ step: Double, _ most: Double) -> String {
        let whole = String(repeating: "8", count: min(5, String(Int(min(most, 99_999))).count)), places = words(step).split(separator: ".").dropFirst().first?.count ?? 0
        return places == 0 ? whole : whole + "." + String(repeating: "8", count: places)
    }

    private func go(_ way: Int, _ step: Double, _ least: Double, _ most: Double) {
        // nothing to step from: the least there is would be nobody's figure
        guard LogTyping.number(text) != nil else { return keys.ask(field.id) }
        keys.type(LogTyping.stepped(text, by: way, step: step, least: least, most: most), field.id)
    }
}

// MARK: - How it felt

struct LogFormFaces: View {
    let field: LogForm.Field
    let chosen: String
    let choose: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        if case .faces(let names) = field.kind {
            ProgressColumns(shares: names.map { _ in 1 }, gap: 0) {
                ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                    let value = String(i + 1), on = chosen == value
                    // the one chosen, pressed again, is taken back
                    Button { choose(on ? "" : value) } label: {
                        VStack(spacing: t.px(5)) {
                            LogFace(i: i).stroke(style: StrokeStyle(lineWidth: 1.6 * 32 / 24, lineCap: .round, lineJoin: .round)).frame(width: 32, height: 32)
                            Text(verbatim: name).font(Font(t.uiFont(.body, 14, on ? 620 : 400))).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(t.color(on ? .bg : .lite))
                        .padding(.vertical, t.px(7)).padding(.horizontal, 2)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: t.px(18), style: .continuous).fill(on ? t.color(.text) : .clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressDim(opacity: 0.6))
                    .accessibilityLabel(Text(verbatim: name))
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .layoutValue(key: ProgressColumns.Need.self, value: 0)
                }
            }
            .padding(.horizontal, t.px(12))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: field.label))
        }
    }
}

/// One of the five faces, drawn on a square of 24.
struct LogFace: Shape {
    let i: Int

    func path(in r: CGRect) -> Path {
        var p = Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))
        for x in [9.0, 15] {
            p.move(to: CGPoint(x: x, y: 9))
            p.addLine(to: CGPoint(x: x, y: 10.4))
        }
        func mouth(_ x: CGFloat, _ y: CGFloat, _ by: CGFloat) {
            p.move(to: CGPoint(x: x, y: y))
            p.addQuadCurve(to: CGPoint(x: 24 - x, y: y), control: CGPoint(x: 12, y: y + by))
        }
        switch i {
        case 0: mouth(8, 16.8, -5)
        case 1: mouth(8.5, 15.9, -2.6)
        case 2: mouth(8.5, 15, 0)
        case 3: mouth(8.2, 14.2, 3.8)
        default:
            mouth(7.6, 13.5, 7.6)
            p.closeSubpath()
        }
        return p.applying(CGAffineTransform(scaleX: r.width / 24, y: r.height / 24)).offsetBy(dx: r.minX, dy: r.minY)
    }
}

// MARK: - Choices

/// Every option in sight, on as many lines as they take.
struct LogFormChips: View {
    let field: LogForm.Field
    let chosen: String
    let choose: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        if case .choice(let options, let none, _) = field.kind {
            FlowLayout(spacing: t.px(8), lineSpacing: t.px(8)) {
                ForEach(options, id: \.value) { o in
                    let on = chosen == o.value
                    LogChip(text: o.words, on: on) { if !on { choose(o.value) } else if none { choose("") } }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, t.px(16))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: field.label))
        }
    }
}

struct LogChip: View {
    let text: String
    var on = false
    let act: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        Button(action: act) {
            Text(verbatim: text).settingsText(16, line: 21, weight: 560, em: t.rowTracking, t)
                .foregroundStyle(t.color(on ? .bg : .text))
                .padding(.horizontal, t.px(14)).padding(.vertical, t.px(6))
                .frame(minHeight: max(44, t.px(44)))
                .background(RoundedRectangle(cornerRadius: t.px(22), style: .circular).fill(on ? t.color(.text) : ProgressPaint(t, raised: true).button))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A row whose value is chosen in the iPhone's own menu.
struct LogFormChoice: View {
    let label: String
    let options: [LogForm.Option]
    let none: Bool
    let chosen: String
    let choose: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        let words = options.first { $0.value == chosen }?.words ?? chosen
        Menu {
            Picker(selection: Binding { chosen } set: { choose($0) }) {
                if none { Text(verbatim: "None").tag("") }
                ForEach(options, id: \.value) { Text(verbatim: $0.words).tag($0.value) }
            } label: { EmptyView() }
                .pickerStyle(.inline)
        } label: {
            LogFormLine(label: label, value: words.isEmpty ? LogFormRow.optional : words, quiet: words.isEmpty, symbol: "chevron.up.chevron.down")
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(verbatim: words.isEmpty ? LogFormRow.optional : words))
    }
}

/// A row's name, its value at the right (under it where both do not fit) and a mark after it.
struct LogFormLine: View {
    let label: String
    let value: String
    var quiet = false
    let symbol: String
    var turned = false
    @Environment(\.roomTheme) private var t

    var body: some View {
        HStack(spacing: t.px(8)) {
            SettingsRowLayout(gap: t.px(12), line: t.px(1)) {
                Text(verbatim: label).settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                    .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
                Text(verbatim: value).settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(quiet ? .muted : .lite))
                    .layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: symbol).font(.system(size: t.px(13), weight: .semibold)).foregroundStyle(t.chevron).rotationEffect(.degrees(turned ? 90 : 0)).accessibilityHidden(true)
        }
        .padding(.horizontal, t.px(16)).padding(.vertical, t.px(8))
        .frame(maxWidth: .infinity, minHeight: t.px(54))
        .contentShape(Rectangle())
    }
}

// MARK: - The day

/// The day in words; pressed, the iPhone's calendar opens under it.
struct LogFormDate: View {
    let field: LogForm.Field
    let text: String
    let max: ProgressDay
    let words: String?
    let today: ProgressDay?
    let open: Bool
    let toggle: () -> Void
    let choose: (ProgressDay) -> Void
    @Environment(\.roomTheme) private var t
    @State private var wide: CGFloat = 0

    var body: some View {
        let day = ProgressDay(text) ?? max
        let said = text == field.value.text ? words ?? day.words(today: today) : day.words(today: today)
        VStack(spacing: 0) {
            Button(action: toggle) { LogFormLine(label: field.label, value: said, symbol: "chevron.right", turned: open) }
                .buttonStyle(SettingsRowPress(lit: false))
                .settingsSpoken("\(field.label), \(said)", value: open ? "Open" : "Closed", enabled: true, act: toggle)
            if open, wide > 0 {
                let days = wide - t.px(24), narrow = days < 296, k = min(1, days / ProgressDayPicker.wheel.width)
                ProgressDayPicker(date: Binding { ProgressMoveView.date(day) } set: { choose(ProgressMoveView.day($0)) }, last: ProgressMoveView.date(max), calendar: ProgressMoveView.calendar(.current),
                                  style: narrow ? .wheels : .inline, width: narrow ? ProgressDayPicker.wheel.width : days)
                    .scaleEffect(narrow ? k : 1)
                    .frame(width: days, height: narrow ? ProgressDayPicker.wheel.height * k : nil)
                    .padding(.bottom, t.px(8))
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
    }
}

// MARK: - Rows

/// A row in the action's colour.
struct LogFormWord: View {
    let text: String
    let act: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        Button(action: act) {
            Text(verbatim: text).settingsText(17, line: 22, weight: 560, em: t.rowTracking, t).foregroundStyle(t.color(.accent))
                .padding(.horizontal, t.px(16)).padding(.vertical, t.px(8))
                .frame(maxWidth: .infinity, minHeight: t.px(54), alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// A row that is typed in: its name, and at the right the field and its unit; more than a few words stand under the name.
struct LogFormRow: View {
    let field: LogForm.Field
    let text: String
    let first: Bool
    let last: Bool
    let keys: LogFormKeys
    @Environment(\.roomTheme) private var t

    /// What stands in a field nobody has to fill in, where the page has no hint for it.
    static let optional = "Optional"

    var body: some View {
        let id = field.id
        content
            .contentShape(Rectangle())
            .onTapGesture { keys.ask(id) }
            .modifier(LogFormRing(on: keys.editing == id, top: first ? 26 : 14, bottom: last ? 26 : 14))
    }

    private var name: some View {
        Text(verbatim: field.label).settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t).foregroundStyle(t.color(.text)).accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch field.kind {
        case .text(let hint, true):
            VStack(alignment: .leading, spacing: 0) {
                name
                LogFormWords(id: field.id, text: text, label: field.label, hint: hint ?? Self.optional, keys: keys)
            }
            .padding(.horizontal, t.px(16)).padding(.top, t.px(15)).padding(.bottom, t.px(4))
        case .text(let hint, _):
            LogFormRowLayout(gap: t.px(12), need: t.px(110)) {
                name
                LogFormWords(id: field.id, text: text, label: field.label, hint: hint ?? Self.optional, align: .right, capitals: .words, keys: keys)
            }
            .padding(.horizontal, t.px(16)).padding(.vertical, t.px(5))
        default:
            let unit = field.unit
            LogFormRowLayout(gap: t.px(12), need: t.px(74) + ProgressWords.width(unit, t.uiFont(.body, 17, 400))) {
                name
                HStack(spacing: t.px(6)) {
                    LogFigureField(text: text, typing: LogFormFigures.look(field).typing, label: field.spoken, hint: hint, look: LogFieldLook(t, t.uiFont(.body, 17, text.isEmpty ? 400 : 560)),
                                   take: keys.take(field.id), began: { keys.began(field.id) }, typed: { keys.type($0, field.id) }, ended: { keys.ended(field.id) })
                        .frame(maxWidth: .infinity).frame(height: max(44, t.px(44)))
                    // "Optional" alone, never "Optional in"
                    if !unit.isEmpty, !text.isEmpty || hint != Self.optional || keys.editing == field.id { Text(verbatim: unit).settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted)).fixedSize().accessibilityHidden(true) }
                }
            }
            .padding(.horizontal, t.px(16)).padding(.vertical, t.px(5))
        }
    }

    private var hint: String {
        switch field.kind {
        case .number(_, _, _, let hint?): return hint
        case .time(let hint, _): return hint ?? "0:00"
        default: return Self.optional
        }
    }
}

/// A name and what is typed beside it, which has the rest of the row; under the name where that is less than it needs.
struct LogFormRowLayout: Layout {
    let gap: CGFloat
    let need: CGFloat

    private func arrange(_ width: CGFloat, _ v: Subviews) -> (height: CGFloat, name: CGRect, field: CGRect) {
        guard v.count == 2 else { return (0, .zero, .zero) }
        let own = v[0].sizeThatFits(.unspecified), rest = width - own.width.rounded(.up) - gap
        if rest >= need {
            let high = v[1].sizeThatFits(ProposedViewSize(width: rest, height: nil)).height, all = max(own.height, high)
            return (all, CGRect(x: 0, y: (all - own.height) / 2, width: own.width.rounded(.up), height: own.height), CGRect(x: width - rest, y: (all - high) / 2, width: rest, height: high))
        }
        let name = v[0].sizeThatFits(ProposedViewSize(width: width, height: nil)), high = v[1].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        // what stands beside it has as much over it
        let top = gap * 0.75
        return (top + name.height + high, CGRect(origin: CGPoint(x: 0, y: top), size: name), CGRect(x: 0, y: top + name.height, width: width, height: high))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 320
        return CGSize(width: width, height: arrange(width, subviews).height)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let a = arrange(b.width, subviews)
        for (v, f) in zip(subviews, [a.name, a.field]) { v.place(at: CGPoint(x: b.minX + f.minX, y: b.minY + f.minY), proposal: ProposedViewSize(f.size)) }
    }
}

/// Words with a hint in their place while there are none.
struct LogFormWords: View {
    let id: String
    let text: String
    let label: String
    let hint: String
    var align = NSTextAlignment.left
    var capitals = UITextAutocapitalizationType.sentences
    let keys: LogFormKeys
    @Environment(\.roomTheme) private var t

    var body: some View {
        ZStack(alignment: align == .right ? .topTrailing : .topLeading) {
            // a hint of two lines has the room of two lines
            if text.isEmpty {
                Text(verbatim: hint).multilineTextAlignment(align == .right ? .trailing : .leading)
                    .settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).fixedSize(horizontal: false, vertical: true).padding(.vertical, max(22, t.px(22)) / 2)
                    .foregroundStyle(t.color(.muted)).accessibilityHidden(true).allowsHitTesting(false)
            }
            LogWordsField(text: text, label: label, hint: hint, look: LogFieldLook(t, t.uiFont(.body, 17, 400), kern: t.tracking(em: t.rowTracking, of: 17), align: align, line: t.px(22)), line: t.px(22), take: keys.take(id), capitals: capitals,
                          began: { keys.began(id) }, typed: { keys.type($0, id) }, ended: { keys.ended(id) })
        }
    }
}

// MARK: - The movements of a workout

/// One under the other: the name, its repetitions and its load, a button that takes it away, and one that adds the next.
struct LogFormMoves: View {
    let field: LogForm.Field
    let moves: [LogForm.Move]
    let editing: String?
    let keys: LogFormKeys
    let type: ([LogForm.Move]) -> Void
    let rest: () -> Void
    @Environment(\.roomTheme) private var t

    /// As many as a page asks for.
    static let most = 20

    var body: some View {
        if case .moves(let names, let unit) = field.kind {
            ForEach(moves.indices, id: \.self) { i in
                move(i, names, unit).settingsSeparator(i > 0, from: 16)
            }
            if moves.count < Self.most {
                LogFormWord(text: moves.isEmpty ? "Add a movement" : "Add another") {
                    type(moves + [LogForm.Move()])
                    keys.ask(id(moves.count, "name"))
                    rest()
                }
                .settingsSeparator(!moves.isEmpty, from: 16)
            }
        }
    }

    private func id(_ i: Int, _ part: String) -> String { "\(field.id).\(i).\(part)" }

    /// The keys of one field of a movement: its text goes back with all of them.
    private func own(_ i: Int, _ part: WritableKeyPath<LogForm.Move, String>) -> LogFormKeys {
        var k = keys
        k.type = { text, _ in
            guard moves.indices.contains(i) else { return }
            var all = moves
            all[i][keyPath: part] = text
            type(all)
        }
        return k
    }

    private func move(_ i: Int, _ names: [String], _ unit: String) -> some View {
        let m = moves[i], said = m.name.isEmpty ? "Movement \(i + 1)" : m.name, nameId = id(i, "name")
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                LogFormWords(id: nameId, text: m.name, label: "Movement \(i + 1)", hint: "Name", capitals: .words, keys: own(i, \.name)).frame(maxWidth: .infinity).logPlace(nameId)
                Button {
                    var all = moves
                    all.remove(at: i)
                    keys.ask("")
                    type(all)
                    rest()
                } label: {
                    Image(systemName: "xmark").font(.system(size: t.px(13), weight: .semibold)).foregroundStyle(t.color(.muted)).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(PressDim(opacity: 0.6))
                .accessibilityLabel(Text(verbatim: "Take away \(said)"))
                .padding(.trailing, -14)
            }
            // what the page knows by these letters
            let found = editing == nameId ? Self.found(m.name, names) : []
            if !found.isEmpty {
                FlowLayout(spacing: t.px(8), lineSpacing: t.px(8)) {
                    ForEach(found, id: \.self) { name in
                        LogChip(text: name) {
                            own(i, \.name).type(name, nameId)
                            keys.ask(id(i, "reps"))
                        }
                    }
                }
                .padding(.bottom, t.px(10))
            }
            LogFormSides(need: room(unit), line: t.px(10)) {
                small(i, "reps", "Reps", m.reps, .reps, "", said).logPlace(id(i, "reps"))
                Color.clear
                small(i, "load", "Load", m.load, .decimal, unit, said).logPlace(id(i, "load"))
            }
        }
        .padding(.horizontal, t.px(16)).padding(.top, t.px(5)).padding(.bottom, t.px(14))
    }

    /// What half a line has to hold: "Load", "21-15-9" and the unit.
    private func room(_ unit: String) -> CGFloat {
        func wide(_ s: String, _ size: CGFloat, _ weight: Int) -> CGFloat { ProgressWords.width(s, t.uiFont(.body, size, weight)) }
        return max(wide("Reps", 15, 400), wide("Load", 15, 400)) + wide("21-15-9", 17, 560) + wide(unit, 15, 400) + t.px(34)
    }

    /// Four names at most that begin with what is typed, or hold a word that does.
    static func found(_ typed: String, _ names: [String]) -> [String] {
        let s = typed.trimmingCharacters(in: .whitespaces).lowercased()
        guard !s.isEmpty, !names.contains(where: { $0.lowercased() == s }) else { return [] }
        let first = names.filter { $0.lowercased().hasPrefix(s) }
        return Array((first + names.filter { !first.contains($0) && $0.lowercased().contains(" " + s) }).prefix(4))
    }

    private func small(_ i: Int, _ part: String, _ label: String, _ text: String, _ typing: LogFigureField.Typing, _ unit: String, _ name: String) -> some View {
        let id = id(i, part), k = own(i, part == "reps" ? \.reps : \.load)
        return HStack(spacing: t.px(5)) {
            Text(verbatim: label).settingsText(15, line: 20, weight: 400, em: -0.006, t).foregroundStyle(t.color(.lite)).accessibilityHidden(true)
            LogFigureField(text: text, typing: typing, label: "\(label) of \(name)" + (unit.isEmpty ? "" : ", \(unit)"), look: LogFieldLook(t, t.uiFont(.body, 17, 560)),
                           take: k.take(id), began: { k.began(id) }, typed: { k.type($0, id) }, ended: { k.ended(id) })
                .frame(maxWidth: .infinity).frame(height: max(44, t.px(44)))
            if !unit.isEmpty { Text(verbatim: unit).settingsText(15, line: 20, weight: 400, em: -0.006, t).foregroundStyle(t.color(.lite)).fixedSize().accessibilityHidden(true) }
        }
        .padding(.horizontal, t.px(12))
        .background(RoundedRectangle(cornerRadius: t.px(14), style: .continuous).fill(ProgressPaint(t).rest))
        .contentShape(Rectangle())
        .onTapGesture { keys.ask(id) }
        .modifier(LogFormRing(on: editing == id))
    }
}

// MARK: - In one's own words

/// What it was in the owner's words, and the button that has them read into the fields.
struct LogFormDescribe: View {
    let field: LogForm.Field
    let text: String
    let busy: Bool
    let keys: LogFormKeys
    let fill: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        if case .describe(let hint, let button) = field.kind {
            let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
            VStack(alignment: .leading, spacing: t.px(6)) {
                LogFormWords(id: field.id, text: text, label: field.label, hint: hint ?? "", keys: keys)
                LogButton(title: button, link: true) {
                    keys.ask("")
                    fill(words)
                }
                .opacity(busy ? 0 : words.isEmpty ? 0.45 : 1)
                .overlay {
                    if busy {
                        HStack(spacing: t.px(10)) {
                            ProgressView().tint(t.color(.muted))
                            Text(verbatim: "Reading your words").settingsText(16, line: 21, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .disabled(busy || words.isEmpty)
            }
            .padding(EdgeInsets(top: t.px(6), leading: t.px(16), bottom: t.px(16), trailing: t.px(16)))
            .contentShape(Rectangle())
            .onTapGesture { keys.ask(field.id) }
            .modifier(LogFormRing(on: keys.editing == field.id, top: 26, bottom: 26))
        }
    }
}
#endif
