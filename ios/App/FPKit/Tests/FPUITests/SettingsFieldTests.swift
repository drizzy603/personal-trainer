#if os(iOS)
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The name's field with the keys on it, by the very calls a finger's paste and a shake make. (SettingsViewTests holds
/// how the fields look and what they hand over.)
@MainActor
final class SettingsFieldTests: XCTestCase {
    private var window: UIWindow!

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    /// UIKit keeps an undo for an edit the field did not take as it came, at the ranges it asked for: taking it back was
    /// an NSRangeException, the app gone. A paste that went in whole can still be taken back.
    func testAPasteWithNoRoomLeavesNothingToUndo() {
        let long = "Chest and Back and Shoulders and Arms"
        for (stands, pasted, holds) in [("", long, "Chest and Back and Shoul"), ("Shoulders, Back", " and Core and Arms", "Shoulders, Back and Core"),
                                        ("Shoulders, Back and Core", "abc", "Shoulders, Back and Core")] {
            let (f, delegate) = field(stands)
            f.paste(itemProviders: [NSItemProvider(object: pasted as NSString)])
            settle { f.text == holds && f.undoManager?.canUndo == false }
            XCTAssertEqual(f.text, holds)
            XCTAssertEqual(f.undoManager?.canUndo, false, "an undo of a paste that was cut: \(pasted)")
            f.undoManager?.undo()
            XCTAssertEqual(f.text, holds)
            withExtendedLifetime(delegate) {}
        }
        let (f, delegate) = field("")
        f.paste(itemProviders: [NSItemProvider(object: "Chest and Back" as NSString)])
        settle { f.text == "Chest and Back" }
        XCTAssertEqual(f.undoManager?.canUndo, true)
        f.undoManager?.undo()
        XCTAssertEqual(f.text, "")
        withExtendedLifetime(delegate) {}
    }

    /// A day's page with the keys on its name: the system brings the field alone above them, and the suggestion under it
    /// ("Use ...") stood behind them. Sent where the field asks, the group's heading, the field and the suggestion stand
    /// between the title and the keys, on the smallest and the usual screens, at the usual and the largest text. (The
    /// keys' room is given by hand: a test host has no keyboard, and none of its animated scrolls move.)
    func testASuggestionUnderAFieldStandsAboveTheKeys() throws {
        FPFonts.register()
        for (size, keys) in [(CGSize(width: 402, height: 874), CGFloat(328)), (CGSize(width: 375, height: 667), 260), (CGSize(width: 320, height: 568), 253)] {
            for text in [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge] {
                let what = "\(Int(size.width)) \(text.rawValue)"
                let r = SettingsViewTests.Rig(SettingsFixtures.State(), size: size)
                defer { r.close() }
                r.nav.traitOverrides.preferredContentSizeCategory = text
                r.push { $0.route = ["path": ["schedule", "day.mon"], "n": 1] }
                r.wait("\(what): the day") { r.stack.last == "day.mon" && r.find(UITextField.self).count == 1 }
                let field = try XCTUnwrap(r.find(UITextField.self).first)
                func bottom() -> CGFloat { field.convert(field.bounds, to: nil).maxY + field.bounds.height }   // the suggestion's: a row as tall as the field
                XCTAssertGreaterThan(bottom(), size.height - keys, "\(what): further down at first")
                field.delegate?.textFieldDidBeginEditing?(field)
                let first = try XCTUnwrap(r.store.place, "\(what): the field asks for its place")
                r.wait("\(what): scrolled there") { r.store.place == nil }
                r.nav.additionalSafeAreaInsets.bottom = keys - (r.window.safeAreaInsets.bottom)
                r.settle()
                NotificationCenter.default.post(name: UIResponder.keyboardDidShowNotification, object: nil)
                let asked = try XCTUnwrap(r.store.place, "\(what): and again once they are up")
                XCTAssertNotEqual(asked.seq, first.seq)
                r.wait("\(what): scrolled again") { r.store.place == nil }
                r.push { $0.route = ["path": ["schedule", "day.mon"], "at": asked.at ?? "", "n": 2] }
                r.wait("\(what): sent there") { r.store.place == nil }
                r.settle(15)
                XCTAssertLessThanOrEqual(bottom(), size.height - keys, "\(what): above the keys")
                // the heading's top: a line of 20 and a gap of 9 over the field, at the scale of its 54
                func heading() -> CGFloat { field.convert(field.bounds, to: nil).minY - field.bounds.height * 29 / 54 }
                let title = r.nav.navigationBar.convert(r.nav.navigationBar.bounds, to: nil).maxY
                XCTAssertGreaterThanOrEqual(heading(), title, "\(what): its heading in sight")
                // these pages end before the group is as high as it was sent: with room to spare it stops at its heading
                r.nav.additionalSafeAreaInsets.bottom = size.height - title - 160
                r.settle()
                r.push { $0.route = ["path": ["schedule", "day.mon"], "at": asked.at ?? "", "n": 3] }
                r.wait("\(what): sent there with room to spare") { r.store.place == nil }
                r.settle(15)
                XCTAssertEqual(heading(), title + 12, accuracy: 1.5, "\(what): the heading right under the title")
            }
        }
    }

    /// The text field scrolls the page itself as the keys come up, to where it alone stands on them (`scrollRectToVisible`,
    /// animated, from `keyboardDidShow`). On an iPhone SE that scroll won over the one asked for in the same moment and
    /// left the suggestion behind the keys. Here the page is put where that scroll ends while the other is under way, which
    /// ends it there every time.
    func testTheFieldsOwnScrollDoesNotLeaveTheSuggestionBehindTheKeys() throws {
        FPFonts.register()
        let size = CGSize(width: 375, height: 667), keys: CGFloat = 260
        for wait in [0.05, 0.15, 0.25] {
            let r = SettingsViewTests.Rig(SettingsFixtures.State(), size: size)
            defer { r.close() }
            r.push { $0.route = ["path": ["schedule", "day.mon"], "n": 1] }
            r.wait("the day") { r.stack.last == "day.mon" && r.find(UITextField.self).count == 1 }
            let field = try XCTUnwrap(r.find(UITextField.self).first)
            func bottom() -> CGFloat { field.convert(field.bounds, to: nil).maxY + field.bounds.height }
            field.delegate?.textFieldDidBeginEditing?(field)
            r.wait("as far as it goes without the keys") { r.store.place == nil }
            settle(0.6) { false }
            r.nav.additionalSafeAreaInsets.bottom = keys - r.window.safeAreaInsets.bottom
            r.settle()
            let start = r.scroll.contentOffset.y
            NotificationCenter.default.post(name: UIResponder.keyboardDidShowNotification, object: nil)
            settle { r.store.place == nil }
            settle(wait) { false }
            try XCTSkipIf(r.scroll.contentOffset.y == start, "an iPhone's test host runs no animated scroll: Mac Catalyst does")
            // the field's bottom on the keys
            let alone = field.convert(field.bounds, to: r.scroll).maxY + keys - size.height
            r.scroll.setContentOffset(CGPoint(x: 0, y: alone), animated: false)
            XCTAssertGreaterThan(bottom(), size.height - keys, "\(wait): behind them for a moment")
            settle(2) { false }
            XCTAssertLessThanOrEqual(bottom(), size.height - keys, "\(wait): above the keys")
        }
    }

    private func field(_ text: String) -> (SettingsTextField, SettingsTextRowField.Coordinator) {
        let look = SettingsFieldLook(font: .systemFont(ofSize: 17), color: .black, placeholderColor: .gray, tint: .blue, inset: 16)
        let c = SettingsTextRowField.Coordinator(parent: SettingsTextRowField(text: text, placeholder: "Push", label: "Name this day", max: 24, enabled: true,
                                                                              look: look, began: {}, typed: { _ in }, ended: {}))
        window?.isHidden = true
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        let f = SettingsTextField(frame: CGRect(x: 0, y: 100, width: 402, height: 54))
        f.autocorrectionType = .no
        f.delegate = c
        f.addTarget(c, action: #selector(SettingsTextRowField.Coordinator.changed(_:)), for: .editingChanged)
        f.text = text
        window.rootViewController!.view.addSubview(f)
        XCTAssertTrue(f.becomeFirstResponder())
        settle(0.15) { false }
        f.selectedTextRange = f.textRange(from: f.endOfDocument, to: f.endOfDocument)
        return (f, c)
    }

    /// Runs the main loop until `done`, `bound` seconds at most.
    private func settle(_ bound: Double = 3, _ done: () -> Bool) {
        let end = Date().addingTimeInterval(bound)
        while !done(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }
}
#endif
