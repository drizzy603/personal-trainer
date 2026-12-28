#if os(iOS)
import UIKit
import XCTest
@testable import FPUI

/// The one sheet a native screen has over it (`SheetSlot`). How it comes, goes and waits is held with the workout's own
/// sheets (ShellBridgeWorkoutTests) and the Log's forms (ShellBridgeLogTests).
@MainActor
final class SheetSlotTests: XCTestCase {
    private final class Host: UIViewController {
        /// Something else of the iPhone's that is up over it: a share sheet, an alert.
        var other: UIViewController?
        override var presentedViewController: UIViewController? { other }
    }

    private final class Sheet: UIViewController, RisingSheet { var up = false }

    /// Over something else of the iPhone's no sheet comes, and what was wanted is given up: it does not come up by itself later.
    func testNoneOverSomethingElseOfTheIPhones() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874)), host = Host(), stand = SheetsStandIn()
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        var wanted: String? = "list", given = 0
        let slot = SheetSlot<Sheet>(over: host, wanted: { wanted }, make: { _, _ in Sheet() }, refused: { given += 1; wanted = nil })
        slot.sheets = stand
        host.other = UIViewController()
        slot.follow()
        XCTAssertEqual(given, 1)
        XCTAssertNil(stand.up)
        host.other = nil
        slot.follow()
        XCTAssertNil(stand.up, "nobody wants it any more")
        wanted = "list"
        slot.follow()
        XCTAssertTrue(stand.up is Sheet)
        XCTAssertEqual(given, 1)
    }
}
#endif
