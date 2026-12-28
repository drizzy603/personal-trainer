#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The fields a form of the native Log is typed in: UIKit's, so that a text is put right as it is typed with the cursor where
// it belongs. Each tells its text at every key and shows the one it is given: what is typed lives in the form's draft, never
// here, so a new model, a new description or a view made anew loses none of it.

/// How a field's words look.
struct LogFieldLook: Equatable {
    let font: UIFont
    var kern: CGFloat = 0
    var ink: UIColor
    let quiet: UIColor
    let tint: UIColor
    let style: UIUserInterfaceStyle
    var align = NSTextAlignment.right
    /// How far one line stands from the next (0: as the face has it).
    var line: CGFloat = 0

    @MainActor
    init(_ t: RoomTheme, _ font: UIFont, kern: CGFloat = 0, align: NSTextAlignment = .right, line: CGFloat = 0) {
        self.line = line
        self.font = font
        self.kern = kern
        self.align = align
        ink = t.uiColor(.text)
        quiet = t.uiColor(.muted)
        tint = t.uiColor(.accent)
        style = t.interfaceStyle
    }

    func attributes(_ color: UIColor) -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.alignment = align
        p.lineSpacing = max(0, line - font.lineHeight)
        return [.font: font, .kern: kern, .foregroundColor: color, .paragraphStyle: p]
    }
}

/// A figure, a time or repetitions: one line.
struct LogFigureField: UIViewRepresentable {
    enum Typing: Equatable {
        case decimal, number, time
        /// "21-15-9"
        case reps

        /// The text as the field keeps it.
        func clean(_ s: String) -> String {
            switch self {
            case .decimal: return LogTyping.number(typed: s, .decimal)
            case .number: return LogTyping.number(typed: s, .number)
            case .time: return LogTyping.time(typed: s)
            case .reps: return String(s.prefix(24))
            }
        }

        /// The text once the field is left.
        func left(_ s: String) -> String { self == .time ? LogTyping.seconds(s).map(LogTyping.clock) ?? "" : s }

        var keys: UIKeyboardType { self == .decimal ? .decimalPad : self == .reps ? .numbersAndPunctuation : .numberPad }
    }

    let text: String
    let typing: Typing
    let label: String
    var hint = ""
    /// What a tool finds it by; nothing says it.
    var id: String?
    /// What VoiceOver says is in it, where that is not its text.
    var says: String?
    let look: LogFieldLook
    /// Takes the keys whenever this has grown.
    var take = 0
    let began: () -> Void
    let typed: (String) -> Void
    let ended: () -> Void

    func makeUIView(context: Context) -> ProgressGoalField.Field {
        let f = ProgressGoalField.Field()
        f.delegate = context.coordinator
        f.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        f.minimumFontSize = 12
        f.autocorrectionType = .no
        f.spellCheckingType = .no
        f.autocapitalizationType = .none
        f.returnKeyType = .done
        f.inputAccessoryView = ProgressGoalField.done(f)
        f.setContentHuggingPriority(.defaultLow, for: .horizontal)
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return f
    }

    func updateUIView(_ f: ProgressGoalField.Field, context: Context) {
        let c = context.coordinator
        c.parent = self
        if c.dressed != look {
            c.dressed = look
            f.defaultTextAttributes = look.attributes(look.ink)
            f.kern = look.kern
            f.tintColor = look.tint
            f.overrideUserInterfaceStyle = look.style
            f.keyboardAppearance = look.style == .dark ? .dark : .light
            f.inputAccessoryView?.tintColor = look.tint
            f.inputAccessoryView?.overrideUserInterfaceStyle = look.style
            c.hint = nil
        }
        if c.hint != hint {
            c.hint = hint
            f.attributedPlaceholder = NSAttributedString(string: hint, attributes: look.attributes(look.quiet))
        }
        if f.keyboardType != typing.keys { f.keyboardType = typing.keys }
        f.accessibilityLabel = label
        f.accessibilityIdentifier = id
        if c.says != says {
            // nil: what is typed there again, as UIKit reads it by itself
            c.says = says
            f.accessibilityValue = says
        }
        if f.text != text { f.text = text }
        c.take(take, f)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView f: ProgressGoalField.Field, context: Context) -> CGSize? {
        let own = f.intrinsicContentSize
        return CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? own.width, height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? own.height)
    }

    /// A field that is taken away with the keys on it was left (`SettingsTextRowField`).
    static func dismantleUIView(_ f: ProgressGoalField.Field, coordinator: Coordinator) {
        coordinator.going = true
        if f.isEditing { f.resignFirstResponder() }
        coordinator.leave(f)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: LogFigureField
        var dressed: LogFieldLook?
        var hint: String?
        var says: String?
        fileprivate var going = false
        private var inside = false
        private var taken = 0

        init(parent: LogFigureField) { self.parent = parent }

        func take(_ n: Int, _ f: UIView) {
            guard n > taken else { return }
            taken = n
            // once it stands in the window
            DispatchQueue.main.async { [weak f] in _ = f?.becomeFirstResponder() }
        }

        func textFieldDidBeginEditing(_ f: UITextField) {
            inside = true
            parent.began()
            // the next digit takes the place of the figure that stands there; the tap sets its cursor after this
            DispatchQueue.main.async { [weak f] in
                guard let f, f.isEditing else { return }
                f.selectedTextRange = f.textRange(from: f.beginningOfDocument, to: f.endOfDocument)
            }
        }

        func textField(_ f: UITextField, shouldChangeCharactersIn range: NSRange, replacementString new: String) -> Bool {
            let was = f.text ?? "", next = (was as NSString).replacingCharacters(in: range, with: new), clean = parent.typing.clean(next)
            if clean == next { return true }
            guard clean != was else { return false }
            f.text = clean
            f.selectedTextRange = f.textRange(from: f.endOfDocument, to: f.endOfDocument)
            parent.typed(clean)
            return false
        }

        @objc func changed(_ f: UITextField) { parent.typed(f.text ?? "") }

        func textFieldShouldReturn(_ f: UITextField) -> Bool {
            f.resignFirstResponder()
            return false
        }

        func textFieldDidEndEditing(_ f: UITextField) { leave(f) }

        func leave(_ f: UITextField) {
            guard inside else { return }
            inside = false
            let p = parent, text = f.text ?? "", tell = {
                let left = p.typing.left(text)
                if left != text { p.typed(left) }
                p.ended()
            }
            if going { DispatchQueue.main.async(execute: tell) } else { tell() }
        }
    }
}

/// Words: as many lines as they take, each of them in sight; Return is Done.
struct LogWordsField: UIViewRepresentable {
    let text: String
    let label: String
    /// What is drawn in its place while it is empty, said then as a figure's is.
    var hint = ""
    let look: LogFieldLook
    /// The line's height.
    let line: CGFloat
    var take = 0
    var capitals = UITextAutocapitalizationType.sentences
    let began: () -> Void
    let typed: (String) -> Void
    let ended: () -> Void

    func makeUIView(context: Context) -> UITextView {
        let v = UITextView()
        v.delegate = context.coordinator
        v.backgroundColor = .clear
        v.isScrollEnabled = false
        v.textContainer.lineFragmentPadding = 0
        v.returnKeyType = .done
        v.autocapitalizationType = capitals
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return v
    }

    func updateUIView(_ v: UITextView, context: Context) {
        let c = context.coordinator
        c.parent = self
        if c.dressed != look {
            c.dressed = look
            let at = v.selectedRange
            v.attributedText = NSAttributedString(string: v.text, attributes: look.attributes(look.ink))
            v.selectedRange = at
            v.tintColor = look.tint
            v.overrideUserInterfaceStyle = look.style
            v.keyboardAppearance = look.style == .dark ? .dark : .light
        }
        // 44 to press at least, one line in its middle
        let edge = max(0, (max(44, line * 2) - look.font.lineHeight) / 2)
        if v.textContainerInset.top != edge { v.textContainerInset = UIEdgeInsets(top: edge, left: 0, bottom: edge, right: 0) }
        v.accessibilityLabel = label
        v.accessibilityValue = text.isEmpty ? hint : text
        if v.text != text { v.attributedText = NSAttributedString(string: text, attributes: look.attributes(look.ink)) }
        if text.isEmpty { v.typingAttributes = look.attributes(look.ink) }
        c.take(take, v)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView v: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return CGSize(width: v.sizeThatFits(CGSize(width: 10_000, height: 10_000)).width, height: line * 2) }
        return CGSize(width: width, height: v.sizeThatFits(CGSize(width: width, height: 100_000)).height)
    }

    static func dismantleUIView(_ v: UITextView, coordinator: Coordinator) {
        coordinator.going = true
        if v.isFirstResponder { v.resignFirstResponder() }
        coordinator.leave()
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: LogWordsField
        var dressed: LogFieldLook?
        fileprivate var going = false
        private var inside = false
        private var taken = 0

        init(parent: LogWordsField) { self.parent = parent }

        func take(_ n: Int, _ v: UIView) {
            guard n > taken else { return }
            taken = n
            DispatchQueue.main.async { [weak v] in _ = v?.becomeFirstResponder() }
        }

        func textViewDidBeginEditing(_ v: UITextView) {
            inside = true
            parent.began()
        }

        func textView(_ v: UITextView, shouldChangeTextIn range: NSRange, replacementText new: String) -> Bool {
            guard new == "\n" else { return true }
            v.resignFirstResponder()
            return false
        }

        func textViewDidChange(_ v: UITextView) { parent.typed(v.text) }

        func textViewDidEndEditing(_ v: UITextView) { leave() }

        func leave() {
            guard inside else { return }
            inside = false
            let ended = parent.ended
            if going { DispatchQueue.main.async(execute: ended) } else { ended() }
        }
    }
}
#endif
