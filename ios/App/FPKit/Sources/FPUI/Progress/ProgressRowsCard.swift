#if os(iOS)
import SwiftUI
import FPCore

/// A card of rows under its head: plain ones, lifts with their small curve, goals with their field.
struct ProgressRowsCard: View {
    let block: ProgressRows
    /// Bare rows with no head go on from a list over them.
    var follows = true
    @Binding var kept: ProgressKept
    let actions: ProgressActions
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let head = block.head { ProgressHead(text: head, sub: block.sub, edge: block.bare ? 20 : 32, under: block.bare ? (block.large ? 0 : 4) : 9) }
            if block.bare {
                ForEach(Array(zip(ProgressWords.keys(block.rows.map(\.id)), block.rows.indices)), id: \.0) { _, i in
                    self.row(block.rows[i]).overlay(alignment: .top) { if i > 0 || follows && block.head == nil { LogHairline().padding(.horizontal, t.px(20)) } }
                }
            } else if !block.rows.isEmpty {
                ProgressCard {
                    // by their names, so a row that joins the card takes no field from under the owner's typing
                    ForEach(Array(zip(ProgressWords.keys(block.rows.map(\.id)), block.rows.enumerated())), id: \.0) { _, at in
                        let (i, row) = at
                        self.row(row).settingsSeparator(i > 0, from: i > 0 && Self.icon(row) && Self.icon(block.rows[i - 1]) ? 60 : 16)
                    }
                }
            }
            if let foot = block.foot { ProgressFoot(text: foot).padding(.top, block.rows.isEmpty ? 0 : t.px(9)) }
        }
    }

    private static func icon(_ row: ProgressRow) -> Bool {
        if case .plain(let r) = row { return r.icon != nil || r.won }
        return false
    }

    @ViewBuilder private func row(_ row: ProgressRow) -> some View {
        switch row {
        case .plain(let r) where block.bare || LogPlainRow.wants(r): LogPlainRow(row: r, bare: block.bare, large: block.large, actions: actions)
        case .plain(let r): pressed(r.tap, r.title, [r.value, r.sub]) { ProgressPlainRow(row: r) }
        case .lift(let r): pressed(r.tap, r.title, ["\(r.num) \(ProgressWords.unit(r.unit))", r.change, r.sub]) { ProgressLiftRow(row: r) }
        case .goal(let r):
            ProgressGoalRow(row: r, typed: kept.typed[r.id]) { text in
                kept.typed[r.id] = text
                actions.goal(r.act, text)
            }
        }
    }

    private func pressed<V: View>(_ tap: ProgressTap?, _ name: String, _ said: [String?], @ViewBuilder _ look: () -> V) -> some View {
        ProgressPressed(tap: tap, words: [name] + said, press: actions.press, look: look)
    }
}

/// The whole of a row is one press, and one sentence.
struct ProgressPressed<Look: View>: View {
    let tap: ProgressTap?
    let words: [String?]
    let press: (ProgressTap) -> Void
    @ViewBuilder let look: Look

    var body: some View {
        let said = words.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        if let tap {
            Button { press(tap) } label: { look }
                .buttonStyle(SettingsRowPress(lit: false))
                .settingsSpoken(said, enabled: true) { press(tap) }
        } else {
            look.accessibilityElement(children: .ignore).accessibilityLabel(Text(verbatim: said))
        }
    }
}

struct ProgressPlainRow: View {
    let row: ProgressRow.Plain
    @Environment(\.roomTheme) private var t

    /// A press does something here and opens nothing: the action's colour and no chevron, as in Settings.
    var acts: Bool {
        if case .act = row.tap { return true }
        return false
    }

    var body: some View {
        SettingsRowFrame(icon: row.won ? nil : row.icon, chevron: row.tap != nil && !acts, two: row.sub != nil) {
            HStack(spacing: t.px(14)) {
                if row.won { won }
                SettingsRowLayout(gap: t.px(14), line: t.px(1)) {
                    Text(verbatim: row.title)
                        .settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t)
                        .foregroundStyle(t.color(acts ? .accent : .text))
                        .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
                    if let sub = row.sub {
                        Text(verbatim: sub)
                            .settingsText(13.5, line: 18, weight: 400, em: -0.009, t)
                            .foregroundStyle(t.color(.muted))
                            .layoutValue(key: SettingsRowLayout.PartKey.self, value: .sub)
                    }
                    if let value = row.value, !value.isEmpty {
                        // a figure in the text's ink; what stands beside an icon only sums up the page behind it
                        let quiet = row.icon != nil && !row.won
                        Text(verbatim: value)
                            .settingsText(17, line: 22, weight: quiet ? 400 : 600, em: t.rowTracking, t)
                            .foregroundStyle(t.color(quiet ? .muted : .text))
                            .layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
                    }
                }
            }
        }
    }

    private var won: some View {
        let p = ProgressPaint(t)
        return RoundedRectangle(cornerRadius: t.px(9), style: .continuous)
            .fill(p.tag)
            .overlay {
                Image(systemName: row.icon ?? "medal").font(.system(size: t.px(15), weight: .medium)).foregroundStyle(p.tagInk)
            }
            .frame(width: t.px(30), height: t.px(30))
            .accessibilityHidden(true)
    }
}

// MARK: - A lift

struct ProgressLiftRow: View {
    let row: ProgressRow.Lift
    @Environment(\.roomTheme) private var t

    var body: some View {
        let font = t.uiFont(.body, 17, t.rowWeight)
        let word = row.title.split(separator: " ").map { ProgressWords.width(String($0), font, tracking: t.tracking(em: t.rowTracking, of: 17)) }.max() ?? 0
        SettingsRowFrame(chevron: row.tap != nil, two: true) {
            ProgressLiftLayout(scale: t.scale, word: word) {
                VStack(alignment: .leading, spacing: t.px(1)) {
                    Text(verbatim: row.title)
                        .settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t)
                        .foregroundStyle(t.color(.text))
                    if let sub = row.sub {
                        Text(verbatim: sub).settingsText(13.5, line: 18, weight: 400, em: -0.012, t).foregroundStyle(t.color(.muted))
                    }
                }
                .layoutValue(key: ProgressLiftLayout.PartKey.self, value: .words)
                if let spark = row.spark, spark.count > 1 {
                    ProgressSparkView(values: spark).layoutValue(key: ProgressLiftLayout.PartKey.self, value: .spark)
                }
                VStack(alignment: .trailing, spacing: 0) {
                    ProgressFigure(number: row.num, unit: row.unit, size: 19, line: 24, weight: 660, em: -0.02, small: 14)
                    if let change = row.change {
                        Text(verbatim: change).settingsText(13.5, line: 18, weight: 400, em: -0.009, t).foregroundStyle(t.color(.muted))
                            .lineLimit(1).fixedSize()
                    }
                }
                .layoutValue(key: ProgressLiftLayout.PartKey.self, value: .figures)
            }
            .frame(minHeight: t.px(52))
        }
    }
}

/// A lift's words, its curve and its figures side by side; the curve and the figures under the words when these would be
/// left too little room (a long word, a narrow phone, large text). Nothing is ever left out for want of room.
struct ProgressLiftLayout: Layout {
    enum Part { case words, spark, figures }
    struct PartKey: LayoutValueKey { static let defaultValue = Part.words }

    let scale: CGFloat
    /// The name's longest word.
    let word: CGFloat

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (height: CGFloat, frames: [(Int, CGRect)]) {
        func first(_ p: Part) -> Int? { subviews.indices.first { subviews[$0][PartKey.self] == p } }
        guard let words = first(.words), let figures = first(.figures) else { return (0, []) }
        let spark = first(.spark), end = subviews[figures].sizeThatFits(.unspecified)
        let column = max(70 * scale, end.width), least = max(word, 96 * scale), high = 30 * scale
        var curve = spark == nil ? 0 : 60 * scale, gap = 12 * scale
        func room() -> CGFloat { width - column - gap - (spark == nil ? 0 : curve + gap) }
        if spark != nil, room() < 110 * scale { curve = 46 * scale; gap = 10 * scale }
        var frames: [(Int, CGRect)] = []
        if room() >= least {
            let text = subviews[words].sizeThatFits(ProposedViewSize(width: room(), height: nil))
            let height = max(text.height, end.height, spark == nil ? 0 : high)
            frames.append((words, CGRect(x: 0, y: (height - text.height) / 2, width: room(), height: text.height)))
            if let spark { frames.append((spark, CGRect(x: width - column - gap - curve, y: (height - high) / 2, width: curve, height: high))) }
            frames.append((figures, CGRect(x: width - end.width, y: (height - end.height) / 2, width: end.width, height: end.height)))
            return (height, frames)
        }
        let text = subviews[words].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let y = text.height + 6 * scale, below = max(end.height, spark == nil ? 0 : high)
        frames.append((words, CGRect(x: 0, y: 0, width: width, height: text.height)))
        if let spark { frames.append((spark, CGRect(x: 0, y: y + (below - high) / 2, width: min(60 * scale, max(0, width - end.width - gap)), height: high))) }
        frames.append((figures, CGRect(x: width - end.width, y: y + (below - end.height) / 2, width: end.width, height: end.height)))
        return (y + below, frames)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 320
        return CGSize(width: width, height: arrange(width, subviews).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, f) in arrange(bounds.width, subviews).frames {
            subviews[i].place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }
}

/// The small curve of a lift's last workouts.
struct ProgressSparkView: View {
    let values: [Double]
    @Environment(\.roomTheme) private var t

    var body: some View {
        let ink = GraphicsContext.Shading.color(t.color(.accent)), s = t.scale
        Canvas { ctx, size in
            let spots = ProgressSpark.spots(values, width: size.width / s, height: size.height / s)
            guard let first = spots.first, let last = spots.last else { return }
            ctx.scaleBy(x: s, y: s)
            let line = Path { p in
                p.move(to: CGPoint(first))
                p.add(ProgressPlot.line(through: spots))
            }
            ctx.stroke(line, with: ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            ctx.fill(.circle(CGPoint(last), 3.2), with: ink)
        }
        .accessibilityHidden(true)
    }
}

extension CGPoint {
    init(_ s: ProgressPlot.Spot) { self.init(x: s.x, y: s.y) }
}

extension Path {
    mutating func add(_ line: [ProgressPlot.Segment]) {
        for s in line { addCurve(to: CGPoint(s.to), control1: CGPoint(s.c1), control2: CGPoint(s.c2)) }
    }

    static func circle(_ c: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
}

// MARK: - A goal

struct ProgressGoalRow: View {
    let row: ProgressRow.Goal
    /// What was typed and is on its way.
    let typed: String?
    /// The field was left with another text in it.
    let set: (String) -> Void
    @Environment(\.roomTheme) private var t
    /// The field of a goal not set yet was asked for.
    @State private var opened = false
    @State private var editing = false

    private var value: String { typed ?? row.value }

    var body: some View {
        if opened || editing || !value.isEmpty { field } else { empty }
    }

    private var title: some View {
        Text(verbatim: row.title)
            .settingsText(17, line: 22, weight: t.rowWeight, em: t.rowTracking, t)
            .foregroundStyle(t.color(.text))
            .layoutValue(key: SettingsRowLayout.PartKey.self, value: .title)
    }

    private var sub: some View {
        Text(verbatim: row.sub ?? "")
            .settingsText(13.5, line: 18, weight: 400, em: -0.009, t)
            .foregroundStyle(t.color(.muted))
    }

    private var empty: some View {
        Button { opened = true } label: {
            SettingsRowFrame(two: row.sub != nil) {
                SettingsRowLayout(gap: t.px(14), line: t.px(1)) {
                    title
                    if row.sub != nil { sub.layoutValue(key: SettingsRowLayout.PartKey.self, value: .sub) }
                    Text(verbatim: row.set)
                        .settingsText(17, line: 22, weight: 600, em: t.rowTracking, t)
                        .foregroundStyle(t.color(.accent))
                        .layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
                }
            }
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .settingsSpoken([row.title, row.sub, row.set].compactMap { $0 }.joined(separator: ", "), enabled: true) { opened = true }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsRowLayout(gap: t.px(10), line: t.px(8)) {
                title.accessibilityHidden(true)
                box.layoutValue(key: SettingsRowLayout.PartKey.self, value: .trail)
            }
            if let part = row.part, !value.isEmpty { ProgressPart(part: part).padding(.top, t.px(12)) }
            if row.sub != nil { sub.padding(.top, t.px(8)) }
        }
        .padding(EdgeInsets(top: t.px(15), leading: t.px(16), bottom: t.px(16), trailing: t.px(16)))
    }

    private var box: some View {
        let unit = t.uiFont(.body, 16, 400), high = max(44, t.px(44))
        let after = row.unit.isEmpty ? 0 : ProgressWords.width(row.unit, unit) + t.px(6)
        let shape = RoundedRectangle(cornerRadius: t.px(14), style: .continuous)
        return ProgressGoalField(text: value, clock: row.keys == .clock, label: row.spoken, takeKeys: opened,
                                 font: t.uiFont(.body, 17, 600), ink: t.uiColor(.text), tint: t.uiColor(.accent), style: t.interfaceStyle,
                                 before: t.px(8), after: t.px(14) + after,
                                 began: { editing = true }, ended: ended)
            .frame(width: t.px(68) + t.px(8) + after, height: high)
            .overlay(alignment: .trailing) {
                Text(verbatim: row.unit).font(Font(unit)).foregroundStyle(t.color(.muted)).lineLimit(1).fixedSize()
                    .padding(.trailing, t.px(14)).allowsHitTesting(false).accessibilityHidden(true)
            }
            .background(shape.fill(ProgressPaint(t).rest))
            .overlay { if editing { shape.strokeBorder(t.color(.accent), lineWidth: 2).allowsHitTesting(false) } }
    }

    private func ended(_ text: String) {
        editing = false
        opened = false
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text != value { set(text) }
    }
}

/// A goal's field: digits, right against its unit. A model that comes while it is typed in leaves its text alone, and it
/// tells its text once, when it is left.
struct ProgressGoalField: UIViewRepresentable {
    let text: String
    let clock: Bool
    let label: String
    /// Takes the keys as it comes.
    let takeKeys: Bool
    let font: UIFont
    let ink: UIColor
    let tint: UIColor
    let style: UIUserInterfaceStyle
    let before: CGFloat
    let after: CGFloat
    let began: () -> Void
    let ended: (String) -> Void

    /// The longest text a goal needs: "12345.5", "1:02:10".
    static let longest = 8

    final class Field: UITextField {
        var insets = UIEdgeInsets.zero { didSet { if insets != oldValue { setNeedsLayout() } } }
        /// The space its text's letters are given (the Log's large figures).
        var kern: CGFloat = 0
        override func textRect(forBounds b: CGRect) -> CGRect { b.inset(by: insets) }
        override func editingRect(forBounds b: CGRect) -> CGRect { b.inset(by: insets) }

        /// UIKit draws a text smaller well before it is too wide: only one that is may shrink.
        override func layoutSubviews() {
            let wide = ((text ?? "") as NSString).size(withAttributes: font.map { kern == 0 ? [.font: $0] : [.font: $0, .kern: kern] }).width > textRect(forBounds: bounds).width
            if adjustsFontSizeToFitWidth != wide { adjustsFontSizeToFitWidth = wide }
            super.layoutSubviews()
        }
    }

    /// The bar over the keys: the number pad has no key that ends the typing.
    static func done(_ f: UITextField) -> UIToolbar {
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        bar.items = [UIBarButtonItem(systemItem: .flexibleSpace),
                     UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak f] _ in f?.resignFirstResponder() })]
        return bar
    }

    func makeUIView(context: Context) -> Field {
        let f = Field()
        f.delegate = context.coordinator
        f.textAlignment = .right
        f.minimumFontSize = 12
        f.autocorrectionType = .no
        f.spellCheckingType = .no
        f.returnKeyType = .done
        f.text = text
        f.inputAccessoryView = Self.done(f)
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if takeKeys {
            // once it stands in the window
            DispatchQueue.main.async { [weak f] in f?.becomeFirstResponder() }
        }
        return f
    }

    func updateUIView(_ f: Field, context: Context) {
        context.coordinator.parent = self
        if f.font != font { f.font = font }
        if f.textColor != ink { f.textColor = ink }
        if f.tintColor != tint { f.tintColor = tint }
        if f.overrideUserInterfaceStyle != style { f.overrideUserInterfaceStyle = style }
        f.keyboardAppearance = style == .dark ? .dark : .light
        if let bar = f.inputAccessoryView {
            if bar.tintColor != tint { bar.tintColor = tint }
            if bar.overrideUserInterfaceStyle != style { bar.overrideUserInterfaceStyle = style }
        }
        f.insets = UIEdgeInsets(top: 0, left: before, bottom: 0, right: after)
        let keys: UIKeyboardType = clock ? .numbersAndPunctuation : .decimalPad
        if f.keyboardType != keys { f.keyboardType = keys }
        f.accessibilityLabel = label
        if !f.isEditing, f.text != text { f.text = text }
    }

    /// A field taken away with the keys on it was left; told once SwiftUI is done taking it apart (`SettingsTextRowField`).
    static func dismantleUIView(_ f: Field, coordinator: Coordinator) {
        coordinator.going = true
        if f.isEditing { f.resignFirstResponder() }
        coordinator.leave(f)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: ProgressGoalField
        fileprivate var going = false
        private var inside = false
        init(parent: ProgressGoalField) { self.parent = parent }

        func textFieldDidBeginEditing(_ f: UITextField) {
            inside = true
            parent.began()
        }

        func textField(_ f: UITextField, shouldChangeCharactersIn range: NSRange, replacementString new: String) -> Bool {
            (f.text ?? "").utf16.count - range.length + new.utf16.count <= ProgressGoalField.longest || new.isEmpty
        }

        func textFieldShouldReturn(_ f: UITextField) -> Bool {
            f.resignFirstResponder()
            return false
        }

        func textFieldDidEndEditing(_ f: UITextField) { leave(f) }

        func leave(_ f: UITextField) {
            guard inside else { return }
            inside = false
            let ended = parent.ended, text = f.text ?? ""
            if going { DispatchQueue.main.async { ended(text) } } else { ended(text) }
        }
    }
}
#endif
