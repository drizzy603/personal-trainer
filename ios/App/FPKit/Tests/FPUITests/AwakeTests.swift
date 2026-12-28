#if os(iOS)
import XCTest
@testable import FPUI

/// The iPhone's screen kept on for the open workout and for a reply that is typing (`Awake`).
@MainActor
final class AwakeTests: XCTestCase {
    private final class Phone { var on = false }

    /// It stays on until the last of them has let go, whichever that is.
    func testUntilTheLastLetsGo() {
        for last in ["workout", "stream"] {
            let p = Phone(), a = Awake(isOn: { p.on }, set: { p.on = $0 }), first = last == "workout" ? "stream" : "workout"
            a.hold(first, true)
            XCTAssertTrue(p.on)
            a.hold(last, true)
            a.hold(first, false)
            XCTAssertTrue(p.on, "\(last) still needs it")
            XCTAssertEqual([a.holds(first), a.holds(last)], [false, true])
            a.hold(first, false)
            XCTAssertTrue(p.on, "let go twice")
            a.hold(last, false)
            XCTAssertFalse(p.on)
        }
    }

    /// Whoever kept it on before all of them keeps it, that time and no other.
    func testWhoeverKeptItOnBeforeKeepsIt() {
        let p = Phone(), a = Awake(isOn: { p.on }, set: { p.on = $0 })
        p.on = true
        a.hold("workout", true)
        a.hold("workout", false)
        XCTAssertTrue(p.on)
        a.hold("workout", true)
        p.on = false
        a.hold("workout", false)
        XCTAssertFalse(p.on, "they let go meanwhile: it is not put on again")
        a.hold("workout", true)
        XCTAssertTrue(p.on)
        a.hold("workout", false)
        XCTAssertFalse(p.on)
    }
}
#endif
