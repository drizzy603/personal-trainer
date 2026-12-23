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
