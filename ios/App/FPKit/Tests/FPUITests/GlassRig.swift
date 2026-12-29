#if os(iOS)
import SwiftUI
import UIKit
import XCTest
@testable import FPUI

/// A view in a window of its own, typed into by its fields' own delegates as the keys do it, and read and pressed as VoiceOver
/// does.
@MainActor
class GlassRig {
    let host: UIHostingController<AnyView>
    let window: UIWindow

    init(_ view: some View, _ glass: CGSize) {
        host = UIHostingController(rootView: AnyView(view))
        window = UIWindow(frame: CGRect(origin: .zero, size: glass))
        window.rootViewController = host
        window.makeKeyAndVisible()
        settle(8)
    }

    func settle(_ turns: Int = 6) {
        for _ in 0..<turns {
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        }
    }

    func close() {
        window.isHidden = true
        window.rootViewController = nil
    }

    func views<V: UIView>(_ type: V.Type) -> [V] {
        func walk(_ v: UIView) -> [V] { ((v as? V).map { [$0] } ?? []) + v.subviews.flatMap(walk) }
        return walk(host.view)
    }

    /// The labels of what is typed in, from the top down.
    var fields: [String] {
        (views(UITextField.self) as [UIView] + views(UITextView.self)).sorted { a, b in
            let p = a.convert(CGPoint.zero, to: nil), q = b.convert(CGPoint.zero, to: nil)
            return abs(p.y - q.y) > 4 ? p.y < q.y : p.x < q.x
        }.map { $0.accessibilityLabel ?? "" }
    }

    func field(_ label: String, file: StaticString = #filePath, line: UInt = #line) -> UITextField? {
        let f = views(UITextField.self).first { $0.accessibilityLabel == label }
        if f == nil { XCTFail("no field \(label) in \(fields)", file: file, line: line) }
        return f
    }

    func words(_ label: String, file: StaticString = #filePath, line: UInt = #line) -> UITextView? {
        let f = views(UITextView.self).first { $0.accessibilityLabel == label }
        if f == nil { XCTFail("no words \(label) in \(fields)", file: file, line: line) }
        return f
    }

    /// The label of the field with the keys.
    var editing: String? { (views(UITextField.self).first { $0.isFirstResponder } as UIView? ?? views(UITextView.self).first { $0.isFirstResponder })?.accessibilityLabel }

    /// Every key of `text` at the end of a field, as UIKit asks for it.
    func type(_ text: String, into label: String, file: StaticString = #filePath, line: UInt = #line) {
        if let v = views(UITextView.self).first(where: { $0.accessibilityLabel == label }) {
            if !v.isFirstResponder { v.becomeFirstResponder(); settle(2) }
            for c in text {
                let end = NSRange(location: (v.text as NSString).length, length: 0)
                guard v.delegate?.textView?(v, shouldChangeTextIn: end, replacementText: String(c)) != false else { continue }
                v.text += String(c)
                v.delegate?.textViewDidChange?(v)
            }
        } else if let f = field(label, file: file, line: line) {
            if !f.isFirstResponder { f.becomeFirstResponder(); settle(2) }
            for c in text {
                let end = NSRange(location: ((f.text ?? "") as NSString).length, length: 0)
                guard f.delegate?.textField?(f, shouldChangeCharactersIn: end, replacementString: String(c)) != false else { continue }
                f.text = (f.text ?? "") + String(c)
                CoachHomeViewTests.send(.editingChanged, from: f)
            }
        }
        settle(3)
    }

    func empty(_ label: String) {
        guard let f = field(label) else { return }
        if !f.isFirstResponder { f.becomeFirstResponder(); settle(2) }
        f.text = ""
        CoachHomeViewTests.send(.editingChanged, from: f)
        settle(2)
    }

    func leave() {
        host.view.endEditing(true)
        settle()
    }

    var elements: [CoachHomeViewTests.AXElement] { CoachHomeViewTests.walk(host.view) }
    var labels: [String] { elements.map(\.label) }
    func element(_ label: String) -> CoachHomeViewTests.AXElement? { elements.first { $0.label == label } }

    /// What VoiceOver reads there: a field's own text where it was given nothing else to say (UIKit's part, which is not
    /// loaded in a test).
    func value(_ label: String) -> String? {
        guard let el = element(label) else { return nil }
        return el.value ?? (el.object as? UITextField)?.text
    }

    /// What the window shows now.
    struct Shot {
        let bytes: [UInt8], wide: Int, high: Int, scale: CGFloat
        /// Every colour drawn there, as red, green and blue in one number.
        func colours(_ r: CGRect) -> Set<Int> {
            var out: Set<Int> = []
            for y in max(0, Int(r.minY * scale))..<max(0, min(high, Int(r.maxY * scale))) {
                for x in max(0, Int(r.minX * scale))..<max(0, min(wide, Int(r.maxX * scale))) {
                    let i = (y * wide + x) * 4
                    out.insert(Int(bytes[i]) << 16 | Int(bytes[i + 1]) << 8 | Int(bytes[i + 2]))
                }
            }
            return out
        }
    }

    func picture() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (2, true)
        return UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { ctx in
            if !window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) { host.view.layer.render(in: ctx.cgContext) }
        }
    }

    func shot() -> Shot {
        let c = picture().cgImage!
        return Shot(bytes: CoachRenderTests.bytes(c), wide: c.width, high: c.height, scale: 2)
    }

    func press(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let el = element(label) else { return XCTFail("no \(label) in \(labels)", file: file, line: line) }
        _ = el.object.accessibilityActivate()
        settle()
    }
}

/// What brings a sheet up in a test: with no app around the tests UIKit never ends a sheet's way up.
@MainActor
final class SheetsStandIn: FormSheets {
    private(set) var up: UIViewController?
    private(set) var moves: [String] = []
    /// Not nil: the moves' ends wait for `release()`.
    var held: [() -> Void]?

    func bring(_ sheet: UIViewController, over host: UIViewController, done: @escaping () -> Void) {
        up = sheet
        moves.append("up")
        end(done)
    }

    func send(_ sheet: UIViewController, done: @escaping () -> Void) {
        moves.append("down")
        end { [weak self] in
            if self?.up === sheet { self?.up = nil }
            done()
        }
    }

    func stands(_ sheet: UIViewController) -> Bool { up === sheet }

    /// The sheet on a phone's glass of its own, from `top` down, as UIKit has it once it stands.
    static func glass(_ sheet: UIViewController, top: CGFloat) -> UIWindow {
        let w = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        w.isHidden = false
        sheet.view.frame = CGRect(x: 0, y: top, width: 402, height: 874 - top)
        w.addSubview(sheet.view)
        w.layoutIfNeeded()
        return w
    }

    /// A finger dragged it down: UIKit took it away by itself.
    func dragged(_ sheet: UIViewController) { if up === sheet { up = nil } }

    func release() {
        let ends = held ?? []
        if held != nil { held = [] }
        ends.forEach { $0() }
    }

    private func end(_ done: @escaping () -> Void) {
        if held != nil { held?.append(done) } else { DispatchQueue.main.async(execute: done) }
    }
}

/// A finger as a gesture's delegate hears of it: it comes down somewhere, and by the time the gesture may begin it has gone a
/// way. Of its speed UIKit knows nothing then (`velocity(in:)` is zero) while all of that way came in one movement, as the
/// first one of a quick flick does: so it is here.
final class GoingFinger: UIPanGestureRecognizer {
    private final class Touch: UITouch {
        var at = CGPoint.zero, up = false
        override func location(in view: UIView?) -> CGPoint { view?.convert(at, from: nil) ?? at }
        override var phase: UITouch.Phase { up ? .ended : .began }
    }

    private let touch = Touch()
    private var others: [Touch] = []
    private var at = CGPoint.zero

    override func location(in view: UIView?) -> CGPoint { view?.convert(at, from: nil) ?? at }

    /// Points of the window.
    func begins(_ d: any UIGestureRecognizerDelegate, at from: CGPoint = CGPoint(x: 200, y: 400), by x: CGFloat = 0, _ y: CGFloat = 0) -> Bool {
        (touch.at, at) = (from, CGPoint(x: from.x + x, y: from.y + y))
        return (d.gestureRecognizer?(self, shouldReceive: touch) ?? true) && (d.gestureRecognizerShouldBegin?(self) ?? true)
    }

    /// Another one comes down in the very same moment: whether it counts, and whether the first may begin without having moved.
    func besideIt(_ d: any UIGestureRecognizerDelegate, at p: CGPoint) -> [Bool] {
        let other = Touch()
        other.at = p
        others.append(other)
        return [d.gestureRecognizer?(self, shouldReceive: other) ?? true, d.gestureRecognizerShouldBegin?(self) ?? true]
    }

    /// The first one is lifted.
    func lifts() { touch.up = true }
}
#endif
