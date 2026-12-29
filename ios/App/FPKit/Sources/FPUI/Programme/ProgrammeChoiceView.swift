#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The list an exercise is chosen from (build 69): to take another's place, to stand beside those of a day, or as what it
/// really was in a filed workout. What fits and what was done stand there at once; anything else is typed for.
struct ProgrammeChoiceView: View {
    let list: ProgrammeDesk.List
    let look: (String) -> Void
    let pick: (String) -> Void
    let close: () -> Void
    @Environment(\.workoutUnscrolled) private var unscrolled
    @Environment(\.roomTheme) private var t
    @State private var typing = false

    private static let top = "top"

    var body: some View {
        VStack(spacing: 0) {
            LogFormHead(title: list.read?.title ?? " ", save: false, saving: false, cancel: close) {}
            field
            ScrollViewReader { scroller in
                Group {
                    if unscrolled { rows.fixedSize(horizontal: false, vertical: true) } else { ScrollView { rows }.scrollDismissesKeyboard(.immediately) }
                }
                // what is found for other words is another list
                .onChange(of: list.text) { scroller.scrollTo(Self.top, anchor: .top) }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: What is looked for

    private static let hint = "Name, muscle or equipment", short = "Name or muscle"

    private var field: some View {
        HStack(spacing: t.px(10)) {
            Image(systemName: "magnifyingglass").font(.system(size: t.px(18), weight: .semibold)).foregroundStyle(t.color(.muted)).accessibilityHidden(true)
            ProgrammeSearchField(text: list.text, hint: Self.hint, short: Self.short, look: LogFieldLook(t, t.uiFont(.body, 17, 400), align: .left), typing: { typing = $0 }, typed: look)
                .frame(height: max(44, t.px(48)))
            if !list.text.isEmpty {
                Button { look("") } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: t.px(18))).foregroundStyle(t.color(.muted)).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(PressDim(opacity: 0.6))
                .accessibilityLabel(Text(verbatim: "Clear the search"))
            }
        }
        .padding(.leading, t.px(16)).padding(.trailing, 2)
        .background(Capsule().fill(ProgressPaint(t, raised: true).rest))
        .overlay { if typing { Capsule().strokeBorder(t.color(.accent), lineWidth: 2.5) } }
        .padding(.horizontal, t.px(20)).padding(.vertical, t.px(4))
    }

    // MARK: What there is

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0).id(Self.top)
            if let read = list.read {
                if !read.by.isEmpty {
                    FlowLayout(spacing: t.px(8), lineSpacing: t.px(8)) {
                        ForEach(read.by, id: \.self) { word in
                            LogChip(text: word, on: list.text == word) { look(list.text == word ? "" : word) }
                        }
                    }
                    .padding(EdgeInsets(top: t.px(8), leading: t.px(20), bottom: 0, trailing: t.px(20)))
                }
                ForEach(Array(read.lists.enumerated()), id: \.offset) { _, l in
                    if let title = l.title {
                        Text(verbatim: title).settingsText(17, line: 23, weight: 680, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                            .padding(EdgeInsets(top: t.px(20), leading: t.px(20), bottom: t.px(4), trailing: t.px(20)))
                            .accessibilityAddTraits(.isHeader)
                    } else {
                        Color.clear.frame(height: t.px(10))
                    }
                    ForEach(Array(l.rows.enumerated()), id: \.element.id) { i, r in
                        ProgrammeChoiceRow(row: r) { pick(r.id) }
                            .overlay(alignment: .top) { if i > 0 { LogHairline().padding(.horizontal, t.px(20)) } }
                    }
                }
                if let none = read.none {
                    Text(verbatim: none).multilineTextAlignment(.center).settingsText(17, line: 23, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                        .frame(maxWidth: .infinity)
                        .padding(EdgeInsets(top: t.px(34), leading: t.px(20), bottom: t.px(6), trailing: t.px(20)))
                }
                if let make = read.make {
                    LogButton(title: make.title, link: true, height: 50, size: 17) { pick(make.id) }
                        .padding(EdgeInsets(top: t.px(14), leading: t.px(20), bottom: 0, trailing: t.px(20)))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, t.px(34))
    }
}

/// What is looked for: UIKit's field, as high as the place it stands in, so that a finger anywhere on it brings the keys.
struct ProgrammeSearchField: UIViewRepresentable {
    let text: String
    let hint: String
    /// The hint where the whole of it does not fit on the field's one line.
    let short: String
    let look: LogFieldLook
    let typing: (Bool) -> Void
    let typed: (String) -> Void

    final class Field: UITextField {
        var hints: [NSAttributedString] = [] { didSet { setNeedsLayout() } }

        override func layoutSubviews() {
            super.layoutSubviews()
            let room = placeholderRect(forBounds: bounds).width
            guard room > 0, let fits = hints.first(where: { $0.size().width <= room }) ?? hints.last, attributedPlaceholder != fits else { return }
            attributedPlaceholder = fits
        }
    }

    func makeUIView(context: Context) -> Field {
        let f = Field()
        f.delegate = context.coordinator
        f.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        f.autocorrectionType = .no
        f.spellCheckingType = .no
        f.autocapitalizationType = .none
        f.returnKeyType = .search
        f.setContentHuggingPriority(.defaultLow, for: .horizontal)
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return f
    }

    func updateUIView(_ f: Field, context: Context) {
        let c = context.coordinator
        c.parent = self
        if c.dressed != look {
            c.dressed = look
            f.defaultTextAttributes = look.attributes(look.ink)
            f.hints = [hint, short].map { NSAttributedString(string: $0, attributes: look.attributes(look.quiet)) }
            f.tintColor = look.tint
            f.keyboardAppearance = look.style == .dark ? .dark : .light
        }
        f.accessibilityLabel = hint
        if f.text != text { f.text = text }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView f: Field, context: Context) -> CGSize? {
        let own = f.intrinsicContentSize
        return CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? own.width, height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? own.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: ProgrammeSearchField
        var dressed: LogFieldLook?
        init(parent: ProgrammeSearchField) { self.parent = parent }

        @objc func changed(_ f: UITextField) { parent.typed(f.text ?? "") }
        func textFieldDidBeginEditing(_ f: UITextField) { parent.typing(true) }
        func textFieldDidEndEditing(_ f: UITextField) { parent.typing(false) }
        func textFieldShouldReturn(_ f: UITextField) -> Bool {
            f.resignFirstResponder()
            return false
        }
    }
}

/// One exercise of the list: what it works, and what it was last done with.
struct ProgrammeChoiceRow: View {
    let row: ProgrammeChoice.Row
    let pick: () -> Void
    @Environment(\.roomTheme) private var t

    private var spoken: String { [row.title, row.sub, row.off ?? row.last].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ") }

    var body: some View {
        Button(action: pick) {
            HStack(spacing: t.px(12)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: row.title).settingsText(17, line: 22, weight: 620, em: -0.018, t).foregroundStyle(t.color(row.off == nil ? .text : .muted))
                    if let sub = row.sub { Text(verbatim: sub).settingsText(15, line: 20, weight: 400, em: -0.01, t).foregroundStyle(t.color(.muted)) }
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                side
            }
            .padding(.horizontal, t.px(20)).padding(.vertical, t.px(8))
            .frame(maxWidth: .infinity, minHeight: t.px(64))
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false))
        .disabled(row.off != nil)
        .settingsSpoken(spoken, enabled: row.off == nil, act: pick)
    }

    @ViewBuilder private var side: some View {
        if row.off == nil, let fig = row.fig {
            let paper = t.flavor == .paper
            VStack(alignment: .trailing, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: t.px(3)) {
                    Text(verbatim: fig.n).font(Font(t.figure(paper ? 26 : 24, 820))).tracking(paper ? 0 : t.px(-1)).foregroundStyle(t.color(.text))
                    if let unit = fig.unit { Text(verbatim: unit).settingsText(14, line: 18, weight: 400, em: 0, t).foregroundStyle(t.color(.muted)) }
                }
                Text(verbatim: fig.under).settingsText(13, line: 16, weight: 400, em: 0, t).foregroundStyle(t.color(.lite))
            }
            .lineLimit(1).fixedSize()
        } else {
            Text(verbatim: row.off ?? row.last).multilineTextAlignment(.trailing).settingsText(14, line: 18, weight: 400, em: 0, t).foregroundStyle(t.color(row.off == nil ? .lite : .muted))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: t.px(96), alignment: .trailing)
        }
    }
}
#endif
