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

    private final class Sheet: UIViewController, RisingSheet {
        var up = false
        var reach: CGFloat = 0 { didSet { moved() } }
        var moved: () -> Void = {}
    }

    private func host(_ window: UIWindow) -> Host {
        let h = Host()
        window.rootViewController = h
        window.isHidden = false
        return h
    }

    private let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))

    override func tearDown() async throws {
        window.isHidden = true
        window.rootViewController = nil
        try await super.tearDown()
    }

    /// One that was to go before it stood, and that UIKit then took away without a word, leaves its place to the next.
    func testOneThatVanishedLeavesItsPlace() throws {
        let host = host(window), stand = SheetsStandIn()
        var wanted: String? = "list"
        let slot = SheetSlot<Sheet>(over: host, wanted: { wanted }, make: { _, _ in Sheet() }, refused: {}, moved: {})
        slot.sheets = stand
        stand.held = []
        slot.follow()
        let first = try XCTUnwrap(stand.up)
        wanted = nil
        slot.follow()
        XCTAssertEqual(stand.moves, ["up"], "it waits until it stands")
        stand.dragged(first)
        wanted = "next"
        slot.follow()
        XCTAssertEqual(stand.moves, ["up", "up"])
        XCTAssertTrue(stand.up is Sheet && stand.up !== first)
    }

    /// Over something else of the iPhone's no sheet comes, and what was wanted is given up: it does not come up by itself later.
    func testNoneOverSomethingElseOfTheIPhones() {
        let host = host(window), stand = SheetsStandIn()
        var wanted: String? = "list", given = 0
        let slot = SheetSlot<Sheet>(over: host, wanted: { wanted }, make: { _, _ in Sheet() }, refused: { given += 1; wanted = nil }, moved: {})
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

    /// How far the sheet reaches up is told as it changes, and it is none from the moment the sheet is to go, whoever takes it
    /// away: the shell's messages stand over it.
    func testHowFarItReachesUp() throws {
        let host = host(window), stand = SheetsStandIn()
        var wanted: String? = "list", told = 0, gone: () -> Void = {}
        let slot = SheetSlot<Sheet>(over: host, wanted: { wanted }, make: { _, drop in gone = drop; return Sheet() }, refused: {}, moved: { told += 1 })
        slot.sheets = stand
        XCTAssertEqual(slot.reach, 0)
        slot.follow()
        let first = try XCTUnwrap(stand.up as? Sheet)
        told = 0
        first.reach = 400
        XCTAssertEqual([slot.reach, CGFloat(told)], [400, 1])
        wanted = nil
        slot.follow()
        XCTAssertEqual([slot.reach, CGFloat(told)], [0, 2], "on its way down")
        first.reach = 200
        XCTAssertEqual(slot.reach, 0, "it is no longer the one that is up")
        wanted = "list"
        stand.dragged(first)
        slot.follow()
        let second = try XCTUnwrap(stand.up as? Sheet)
        second.reach = 300
        told = 0
        gone()
        XCTAssertEqual([slot.reach, CGFloat(told)], [0, 1], "a finger dragged it away")
    }
}
#endif
