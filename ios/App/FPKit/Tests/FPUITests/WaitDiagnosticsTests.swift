#if os(iOS)
import Foundation
import XCTest

/// WaitDiagnostics.swift's own checks: the failure bracket's text for the three readings a wait that ran out can have
/// (the wall clock jumped, the main thread stood still, the state never came), and one wait whose main thread is held
/// on purpose for 6 s: the wait still passes, its stamps show the gap on uptime and on the wall clock, and the watchdog's
/// capture names the function that held it.
@available(iOS 18.0, *)
@MainActor
final class WaitDiagnosticsTests: XCTestCase {
    private static let host = "host: busy=true ops=0 up=coach mode=stack last=present; stack: depth=2 top=coach selected=true"
        + " native=true held=false inWindow=true waiting=push coach heldByUIKit=false foreignPop=none standingDown=false;"
        + " link: pending=0 inFlight=none"

    private static func frame(_ symbol: String, own: Bool = false) -> WaitFrame {
        WaitFrame(address: 0x1000, symbol: symbol, offset: 8, image: own ? "FPUITests" : "libsystem_kernel.dylib", own: own)
    }

    /// A clock jump: 40 s on the wall clock, under a second on uptime and the continuous clock, the gap on the wall
    /// clock alone.
    func testTheBracketOfAWallClockJump() {
        let n = WaitNumbers(wall: 40.02, up: 0.62, cont: 0.62, polls: 31, gapUp: 0.03, gapUpWall: 0.03, gapUpAt: 0.31,
                            gapWall: 39.43, gapWallUp: 0.02, gapWallAt: 0.58)
        XCTAssertEqual(WaitText.bracket(n, host: Self.host, main: WaitText.main([])),
                       "[wall 40.02 s, up 0.62 s, cont 0.62 s; 31 polls; longest gap 0.03 s (wall 0.03 s) at 0.3 s;"
                       + " longest wall gap 39.43 s (up 0.02 s) at 0.6 s; " + Self.host + "; main: no silence over 5 s]")
    }

    /// The main thread held: one gap of nearly the whole bound on every clock, the first capture's top frames with the
    /// test binary's first frame, and a later capture whose top differs.
    func testTheBracketOfAMainThreadThatStoodStill() {
        let n = WaitNumbers(wall: 40.03, up: 40.02, cont: 40.02, polls: 32, gapUp: 39.41, gapUpWall: 39.42, gapUpAt: 0.6,
                            gapWall: 39.42, gapWallUp: 39.41, gapWallAt: 0.6)
        let first = WaitCapture(silent: 5.0, from: 0.6, frames: [
            Self.frame("__semwait_signal"), Self.frame("nanosleep"), Self.frame("+[NSThread sleepForTimeInterval:]"),
            Self.frame("closure #1 @Sendable () -> () in FPUITests.ShellBridgeTabsTests.test08CoveredFollowsTheCoachTab() async throws -> ()"),
            Self.frame("_dispatch_call_block_and_release"), Self.frame("FPUI.ScreenHost.runPush()", own: true),
        ], failure: nil)
        let same = WaitCapture(silent: 15.0, from: 0.6, frames: first.frames, failure: nil)
        let other = WaitCapture(silent: 30.0, from: 0.6, frames: [Self.frame("mach_msg2_trap"), Self.frame("mach_msg2_internal")],
                                failure: nil)
        XCTAssertEqual(WaitText.bracket(n, host: Self.host, main: WaitText.main([first, same, other])),
                       "[wall 40.03 s, up 40.02 s, cont 40.02 s; 32 polls; longest gap 39.41 s (wall 39.42 s) at 0.6 s; "
                       + Self.host + "; main: silent 5.0 s from 0.6 s: __semwait_signal < nanosleep < +[NSThread sleepForTimeInterval:]"
                       + " < closure #1 in ShellBridgeTabsTests.test08CoveredFollowsTh... ... #5 ScreenHost.runPush;"
                       + " at 30.0 s: mach_msg2_trap < mach_msg2_internal]")
        let failed = WaitCapture(silent: 5.0, from: 0.6, frames: [], failure: "capture failed: 268435459 (thread_get_state)")
        XCTAssertEqual(WaitText.main([failed]), "main: silent 5.0 s from 0.6 s: capture failed: 268435459 (thread_get_state)")
    }

    /// The bracket's names for frames: a Swift function by its last two names, a closure by its function, the rest as is.
    func testTheFramesShortNames() {
        XCTAssertEqual(WaitFrame.shorten("static FPUITests.WaitDiagnosticsTests.blockMainOnPurpose(Swift.Double) -> ()"),
                       "WaitDiagnosticsTests.blockMainOnPurpose")
        XCTAssertEqual(WaitFrame.shorten("closure #2 () -> () in closure #1 @Sendable () -> () in FPUI.ScreenHost.runPush() -> ()"),
                       "closure #2 in closure #1 in ScreenHost.runPush")
        XCTAssertEqual(WaitFrame.shorten("+[NSThread sleepForTimeInterval:]"), "+[NSThread sleepForTimeInterval:]")
        XCTAssertEqual(WaitFrame.shorten("__semwait_signal"), "__semwait_signal")
    }

    /// The main thread ran (gaps of a poll) and the state never came: the host's state is what is left to read.
    func testTheBracketOfAStateThatNeverCame() {
        let n = WaitNumbers(wall: 40.02, up: 40.01, cont: 40.01, polls: 1873, gapUp: 0.04, gapUpWall: 0.04, gapUpAt: 12.3,
                            gapWall: 0.04, gapWallUp: 0.04, gapWallAt: 12.3)
        XCTAssertEqual(WaitText.bracket(n, host: Self.host, main: WaitText.main([])),
                       "[wall 40.02 s, up 40.01 s, cont 40.01 s; 1873 polls; longest gap 0.04 s (wall 0.04 s) at 12.3 s; "
                       + Self.host + "; main: no silence over 5 s]")
        XCTAssertEqual(WaitText.bracket(n, host: nil, main: WaitText.main([])),
                       "[wall 40.02 s, up 40.01 s, cont 40.01 s; 1873 polls; longest gap 0.04 s (wall 0.04 s) at 12.3 s;"
                       + " host: none; main: no silence over 5 s]")
    }

    /// ScreenHost's `describe()` as the bracket gives it.
    func testTheHostsState() {
        let d: [String: Any] = [
            "busy": true, "ops": 1, "up": ["coach"], "mode": "stack", "transitions": ["present", "dismiss", "present"],
            "stack": ["depth": 2, "top": "coach", "selected": true, "native": true, "held": false, "inWindow": true,
                      "waiting": "push coach", "waitHeldByUIKit": false, "foreignPop": NSNull(), "standingDown": false] as [String: Any],
        ]
        XCTAssertEqual(WaitText.host(d, pending: 0, inFlight: nil),
                       "host: busy=true ops=1 up=coach mode=stack last=dismiss,present; stack: depth=2 top=coach selected=true"
                       + " native=true held=false inWindow=true waiting=push coach heldByUIKit=false foreignPop=none"
                       + " standingDown=false; link: pending=0 inFlight=none")
    }

    private final class Flag: @unchecked Sendable {
        var on = false
    }

    /// Holds the thread it runs on for `seconds`: the frame the watchdog's capture must name.
    @inline(never)
    nonisolated static func blockMainOnPurpose(_ seconds: Double) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// A wait whose main thread is held for 6.2 s from 0.3 s in, inside a bound of 30 s: it passes (a capture never
    /// fails a wait), the gap is on uptime and on the wall clock, and the first capture names `blockMainOnPurpose`.
    func testAMainThreadHeldInsideAWaitIsCapturedAndTheWaitStillPasses() async throws {
        let released = Flag()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            Self.blockMainOnPurpose(6.2)
            released.on = true
        }
        let r = try await WaitProbe.poll(for: 30, test: name, words: "the self-test's hold", line: #line, host: nil) { released.on }
        XCTAssertTrue(r.passed, "the wait passed")
        XCTAssertGreaterThanOrEqual(r.numbers.gapUp, 5.5, "the gap on uptime: \(r.bracket)")
        XCTAssertGreaterThanOrEqual(r.numbers.gapUpWall, 5.5, "the gap on the wall clock: \(r.bracket)")
        let first = try XCTUnwrap(r.captures.first, "a capture: \(r.bracket)")
        XCTAssertNil(first.failure)
        XCTAssertTrue(first.frames.contains { $0.symbol.contains("blockMainOnPurpose") },
                      "the capture names the function: \(first.frames.map(\.full))")
        XCTAssertGreaterThanOrEqual(first.silent, 5)
        XCTAssertNil(r.host, "no host read for a wait that passed")
    }
}
#endif
