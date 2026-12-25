#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The system's own controls as the rows use them. UIKit's, not SwiftUI's wrappers: each is set to what the store says
// after every touch (a press the store does not take must not leave the control where the finger put it), and a field
// says exactly when it is entered and left.

/// The iPhone's switch in the room's accent.
struct SettingsSwitch: UIViewRepresentable {
    let on: Bool
    let enabled: Bool
    let tint: UIColor
    /// The wanted value; answers what the row shows then.
    let change: (Bool) -> Bool

    func makeUIView(context: Context) -> UISwitch {
        let s = UISwitch()
        s.setContentHuggingPriority(.required, for: .horizontal)
        s.setContentCompressionResistancePriority(.required, for: .horizontal)
        s.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        s.isOn = on
        return s
    }

    func updateUIView(_ s: UISwitch, context: Context) {
        context.coordinator.change = change
        if s.onTintColor != tint { s.onTintColor = tint }
        if s.isEnabled != enabled { s.isEnabled = enabled }
        if s.isOn != on { s.setOn(on, animated: s.window != nil) }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISwitch, context: Context) -> CGSize? {
        // the drawn switch: on iOS 26 it is wider than the size it asks for, and would stand out of the row by the rest
        let drawn = uiView.sizeThatFits(.zero), asked = uiView.intrinsicContentSize
        return CGSize(width: max(drawn.width, asked.width), height: max(drawn.height, asked.height))
    }

    func makeCoordinator() -> Coordinator { Coordinator(change: change) }

    @MainActor
    final class Coordinator: NSObject {
        var change: (Bool) -> Bool
        init(change: @escaping (Bool) -> Bool) { self.change = change }

        @objc func changed(_ s: UISwitch) {
            let shown = change(s.isOn)
            if s.isOn != shown { s.setOn(shown, animated: true) }
        }
    }
}

/// The iPhone's segmented control, for a choice of two or three short words.
struct SettingsSegments: UIViewRepresentable {
    let choices: [SettingsModel.Choice]
    let chosen: String?
    let enabled: Bool
    let font: UIFont
    let chosenFont: UIFont
    let label: String
    let width: CGFloat
    /// The wanted choice; answers the one the row shows then.
    let change: (String) -> String?

    func makeUIView(context: Context) -> UISegmentedControl {
        let c = UISegmentedControl()
        c.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        return c
    }

    func updateUIView(_ c: UISegmentedControl, context: Context) {
        context.coordinator.parent = self
        let titles = (0..<c.numberOfSegments).map { c.titleForSegment(at: $0) ?? "" }
        if titles != choices.map(\.label) {
            c.removeAllSegments()
            for (i, choice) in choices.enumerated() { c.insertSegment(withTitle: choice.label, at: i, animated: false) }
        }
        c.setTitleTextAttributes([.font: font], for: .normal)
        c.setTitleTextAttributes([.font: chosenFont], for: .selected)
        c.accessibilityLabel = label
        if c.isEnabled != enabled { c.isEnabled = enabled }
        let i = Self.index(chosen, in: choices)
        if c.selectedSegmentIndex != i { c.selectedSegmentIndex = i }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        CGSize(width: width, height: uiView.intrinsicContentSize.height)
    }

    static func index(_ id: String?, in choices: [SettingsModel.Choice]) -> Int {
        choices.firstIndex { $0.id == id } ?? UISegmentedControl.noSegment
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject {
        var parent: SettingsSegments
        init(parent: SettingsSegments) { self.parent = parent }

        @objc func changed(_ c: UISegmentedControl) {
            guard parent.choices.indices.contains(c.selectedSegmentIndex) else { return }
            let shown = SettingsSegments.index(parent.change(parent.choices[c.selectedSegmentIndex].id), in: parent.choices)
            if c.selectedSegmentIndex != shown { c.selectedSegmentIndex = shown }
        }
    }
}

/// A field as tall as its row: a tap anywhere in it takes the keys.
final class SettingsTextField: UITextField {
    var inset: CGFloat = 16 { didSet { if inset != oldValue { setNeedsLayout() } } }
    override func textRect(forBounds b: CGRect) -> CGRect { b.insetBy(dx: inset, dy: 0) }
    override func editingRect(forBounds b: CGRect) -> CGRect { b.insetBy(dx: inset, dy: 0) }
    override func placeholderRect(forBounds b: CGRect) -> CGRect { b.insetBy(dx: inset, dy: 0) }
}

/// How a field looks.
struct SettingsFieldLook: Equatable {
    let font: UIFont
    let color: UIColor
    let placeholderColor: UIColor
    let tint: UIColor
    let inset: CGFloat

    @MainActor
    func dress(_ f: SettingsTextField, placeholder: String) {
        if f.font != font { f.font = font }
        if f.textColor != color { f.textColor = color }
        if f.tintColor != tint { f.tintColor = tint }
        f.inset = inset
        // a name too long for its field is drawn smaller before it is cut
        f.adjustsFontSizeToFitWidth = true
        f.minimumFontSize = 14
        let empty = NSAttributedString(string: placeholder, attributes: [.font: font, .foregroundColor: placeholderColor])
        if f.attributedPlaceholder != empty { f.attributedPlaceholder = empty }
    }
}

/// A name's field. While it is typed in, no model touches its words. It takes no more than `max` units (UTF-16, as a field
/// of the page's own counts): what has no room does not go in, and a longer name that was saved stays as it is.
struct SettingsTextRowField: UIViewRepresentable {
    let text: String
    let placeholder: String
    let label: String
    let max: Int?
    let enabled: Bool
    let look: SettingsFieldLook
    let began: () -> Void
    let typed: (String) -> Void
    let ended: () -> Void

    func makeUIView(context: Context) -> SettingsTextField {
        let f = SettingsTextField()
        f.delegate = context.coordinator
        f.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        f.returnKeyType = .done
        f.autocorrectionType = .no
        f.spellCheckingType = .no
        f.autocapitalizationType = .words
        f.clearButtonMode = .whileEditing
        f.setContentHuggingPriority(.defaultLow, for: .horizontal)
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return f
    }

    func updateUIView(_ f: SettingsTextField, context: Context) {
        context.coordinator.parent = self
        look.dress(f, placeholder: placeholder)
        f.accessibilityLabel = label
        if f.isEnabled != enabled { f.isEnabled = enabled }
        if !f.isEditing, f.text != text { f.text = text }
    }

    /// A field that is taken away with the keys on it was left. Told once SwiftUI is done with it: what that publishes
    /// while a whole screen goes is a fatal access conflict on iOS 26.5. Seen only for a field that was told it was entered
    /// and never had the keys, as a test does it: with the keys on it UIKit ends the typing before SwiftUI takes it apart.
    static func dismantleUIView(_ f: SettingsTextField, coordinator: Coordinator) {
        coordinator.going = true
        if f.isEditing { f.resignFirstResponder() }
        coordinator.leave()
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    /// `text` cut to `max` UTF-16 units (the page's own count), never through a character.
    static func cut(_ text: String, to max: Int?) -> String {
        guard let max, text.utf16.count > max else { return text }
        var out = "", n = 0
        for c in text {
            n += String(c).utf16.count
            if n > max { break }
            out.append(c)
        }
        return out
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SettingsTextRowField
        private var inside = false
        /// SwiftUI is taking the field away.
        fileprivate var going = false
        /// Whether anything was typed since the field was entered, and the length of its text after the last edit.
        private var edited = false
        private var length = 0
        init(parent: SettingsTextRowField) { self.parent = parent }

        func textFieldDidBeginEditing(_ f: UITextField) {
            inside = true
            edited = false
            length = (f.text ?? "").utf16.count
            parent.began()
        }

        /// What has no room is not taken (of a paste, what fits is), and nothing that stands in the field makes way for it.
        func textField(_ f: UITextField, shouldChangeCharactersIn range: NSRange, replacementString new: String) -> Bool {
            guard let max = parent.max, f.markedTextRange == nil else { return true }
            let now = (f.text ?? "") as NSString
            let room = range.length + Swift.max(0, max - now.length)
            guard new.utf16.count > room else { return true }
            let fits = SettingsTextRowField.cut(new, to: room)
            defer { forgetUndo(f) }
            guard !fits.isEmpty else { return false }
            f.text = now.replacingCharacters(in: range, with: fits)
            if let caret = f.position(from: f.beginningOfDocument, offset: range.location + fits.utf16.count) {
                f.selectedTextRange = f.textRange(from: caret, to: caret)
            }
            changed(f)
            return false
        }

        /// UIKit keeps an undo for an edit it was told not to make, at the ranges of what was pasted: taking it back is an
        /// NSRangeException, the app gone. So once it is done with such an edit its list goes.
        private func forgetUndo(_ f: UITextField) {
            DispatchQueue.main.async { [weak f] in f?.undoManager?.removeAllActions() }
        }

        @objc func changed(_ f: UITextField) {
            edited = true
            // a syllable still being composed is let finish
            if f.markedTextRange == nil { trim(f) }
            parent.typed(f.text ?? "")
        }

        /// For what reached the field another way (a composed syllable): never shorter than it was before the edit.
        private func trim(_ f: UITextField) {
            let text = f.text ?? ""
            let cut = SettingsTextRowField.cut(text, to: parent.max.map { Swift.max($0, length) })
            if cut != text { f.text = cut }
            length = cut.utf16.count
        }

        func textFieldShouldReturn(_ f: UITextField) -> Bool {
            f.resignFirstResponder()
            return false
        }

        func textFieldDidEndEditing(_ f: UITextField) {
            if edited {
                let text = f.text
                trim(f)
                if f.text != text { parent.typed(f.text ?? "") }
            }
            leave()
        }

        func leave() {
            guard inside else { return }
            inside = false
            let ended = parent.ended
            if going { DispatchQueue.main.async { ended() } } else { ended() }
        }
    }
}

/// The key's field. What it holds is in no other place until its button is pressed: it tells only whether it holds
/// anything. A new one (its view's identity, `SettingsStore.keyField`) is empty.
struct SettingsKeyField: UIViewRepresentable {
    let placeholder: String
    let label: String
    let enabled: Bool
    let look: SettingsFieldLook
    let box: KeyBox
    let began: () -> Void
    let typed: (Bool) -> Void
    let submit: () -> Void

    /// Lets the row's button read the field.
    @MainActor
    final class KeyBox {
        fileprivate weak var field: UITextField?
        var text: String { field?.text ?? "" }
        func leave() { field?.resignFirstResponder() }
    }

    func makeUIView(context: Context) -> SettingsTextField {
        let f = SettingsTextField()
        f.isSecureTextEntry = true
        f.delegate = context.coordinator
        f.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        // no content type: the iPhone offers to save no password
        f.returnKeyType = .go
        f.keyboardType = .asciiCapable
        f.autocorrectionType = .no
        f.spellCheckingType = .no
        f.autocapitalizationType = .none
        f.setContentHuggingPriority(.defaultLow, for: .horizontal)
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        box.field = f
        return f
    }

    func updateUIView(_ f: SettingsTextField, context: Context) {
        context.coordinator.parent = self
        box.field = f
        look.dress(f, placeholder: placeholder)
        f.accessibilityLabel = label
        if f.isEnabled != enabled { f.isEnabled = enabled }
    }

    static func dismantleUIView(_ f: SettingsTextField, coordinator: Coordinator) {
        f.resignFirstResponder()
        f.text = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SettingsKeyField
        init(parent: SettingsKeyField) { self.parent = parent }

        func textFieldDidBeginEditing(_ f: UITextField) { parent.began() }

        @objc func changed(_ f: UITextField) { parent.typed(!(f.text ?? "").isEmpty) }

        func textFieldShouldReturn(_ f: UITextField) -> Bool {
            parent.submit()
            return false
        }
    }
}
#endif
