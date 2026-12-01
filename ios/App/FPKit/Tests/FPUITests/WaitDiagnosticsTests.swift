#if os(iOS)
import Foundation
import XCTest

/// WaitDiagnostics.swift's own checks: the failure bracket's text for the three readings a wait that ran out can have
/// (the wall clock jumped, the main thread stood still, the state never came), the frames' short names and lines, one
/// wait whose main thread is held on purpose for 9.5 s (the wait still passes, its stamps show the gap on uptime and on
/// the wall clock, and the watchdog's capture names the function that held it, between polls) and one whose condition
/// awaits 9 s with the main thread free (the capture says `in ok()`). `.github/scripts/annotate-xc.sh` leaves this
/// class's silences out of its notice: they are on purpose.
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
        let first = WaitCapture(silent: 5.0, from: 0.6, place: "between polls", frames: [
            Self.frame("__semwait_signal"), Self.frame("nanosleep"), Self.frame("+[NSThread sleepForTimeInterval:]"),
            Self.frame("closure #1 @Sendable () -> () in FPUITests.ShellBridgeTabsTests.test08CoveredFollowsTheCoachTab() async throws -> ()"),
            Self.frame("_dispatch_call_block_and_release"), Self.frame("FPUI.ScreenHost.runPush()", own: true),
        ], failure: nil)
        let same = WaitCapture(silent: 15.0, from: 0.6, place: "between polls", frames: first.frames, failure: nil)
        let other = WaitCapture(silent: 30.0, from: 0.6, place: "between polls",
                                frames: [Self.frame("mach_msg2_trap"), Self.frame("mach_msg2_internal")], failure: nil)
        XCTAssertEqual(WaitText.bracket(n, host: Self.host, main: WaitText.main([first, same, other])),
                       "[wall 40.03 s, up 40.02 s, cont 40.02 s; 32 polls; longest gap 39.41 s (wall 39.42 s) at 0.6 s; "
                       + Self.host + "; main: silent 5.0 s from 0.6 s between polls: __semwait_signal < nanosleep < +[NSThread sleepForTimeInterval:]"
                       + " < closure #1 in ShellBridgeTabsTests.test08CoveredFollowsTh... ... #5 ScreenHost.runPush;"
                       + " at 30.0 s between polls: mach_msg2_trap < mach_msg2_internal]")
        let failed = WaitCapture(silent: 5.0, from: 0.6, place: "between polls", frames: [],
                                 failure: "capture failed: 268435459 (thread_get_state)")
        XCTAssertEqual(WaitText.main([failed]),
                       "main: silent 5.0 s from 0.6 s between polls: capture failed: 268435459 (thread_get_state)")
    }

    /// A slow condition, not a main thread that stood still: the gap near the bound, the captures in ok() with the main
    /// thread in its run loop, and a later capture whose only difference is its place.
    func testTheBracketOfASlowCondition() {
        let n = WaitNumbers(wall: 40.05, up: 40.04, cont: 40.04, polls: 3, gapUp: 39.9, gapUpWall: 39.9, gapUpAt: 0.1,
                            gapWall: 39.9, gapWallUp: 39.9, gapWallAt: 0.1)
        let loop = [Self.frame("mach_msg2_trap"), Self.frame("mach_msg2_internal"), Self.frame("mach_msg_overwrite"),
                    Self.frame("__CFRunLoopServiceMachPort")]
        let inOk = WaitCapture(silent: 5.0, from: 0.1, place: "in ok()", frames: loop, failure: nil)
        let later = WaitCapture(silent: 15.0, from: 0.1, place: "between polls", frames: loop, failure: nil)
        XCTAssertEqual(WaitText.bracket(n, host: nil, main: WaitText.main([inOk, later])),
                       "[wall 40.05 s, up 40.04 s, cont 40.04 s; 3 polls; longest gap 39.90 s (wall 39.90 s) at 0.1 s;"
                       + " host: none; main: silent 5.0 s from 0.1 s in ok(): mach_msg2_trap < mach_msg2_internal"
                       + " < mach_msg_overwrite < __CFRunLoopServiceMachPort; at 15.0 s between polls: mach_msg2_trap"
                       + " < mach_msg2_internal]")
    }

    /// The bracket's names for frames: a Swift function by its last two names, a closure by its function, the rest as is.
    func testTheFramesShortNames() {
        XCTAssertEqual(WaitFrame.shorten("static FPUITests.WaitDiagnosticsTests.blockMainOnPurpose(Swift.Double) -> ()"),
                       "WaitDiagnosticsTests.blockMainOnPurpose")
        XCTAssertEqual(WaitFrame.shorten("closure #2 () -> () in closure #1 @Sendable () -> () in FPUI.ScreenHost.runPush() -> ()"),
                       "closure #2 in closure #1 in ScreenHost.runPush")
        XCTAssertEqual(WaitFrame.shorten("+[NSThread sleepForTimeInterval:]"), "+[NSThread sleepForTimeInterval:]")
        XCTAssertEqual(WaitFrame.shorten("__semwait_signal"), "__semwait_signal")
        // The demangler's wrappings: async resumes, partial applies, extensions and specializations.
        XCTAssertEqual(WaitFrame.shorten("(1) await resume partial function for FPUI.ScreenHost.runPush() async -> ()"),
                       "ScreenHost.runPush")
        XCTAssertEqual(WaitFrame.shorten("(2) suspend resume partial function for closure #1 @Sendable () async -> () in"
                                         + " FPUITests.ShellBridgeTabsTests.test08() async throws -> ()"),
                       "closure #1 in ShellBridgeTabsTests.test08")
        XCTAssertEqual(WaitFrame.shorten("partial apply for closure #3 () -> () in FPUI.ScreenHost.runPush() -> ()"),
                       "closure #3 in ScreenHost.runPush")
        XCTAssertEqual(WaitFrame.shorten("(extension in FPUI):__C.UIViewController.fpTop() -> __C.UIViewController?"),
                       "UIViewController.fpTop")
        XCTAssertEqual(WaitFrame.shorten("closure #1 () -> () in (extension in FPUI):__C.UIView.fpWalk() -> ()"),
                       "closure #1 in UIView.fpWalk")
        XCTAssertEqual(WaitFrame.shorten("generic specialization <Swift.Array<Swift.Int>, () -> ()> of FPUI.Store.load(Swift.Int) -> ()"),
                       "Store.load")
        XCTAssertEqual(WaitFrame.shorten("generic specialization <Swift.Int> of partial apply for closure #2 () -> () in"
                                         + " FPUI.PageLink.send() -> ()"),
                       "closure #2 in PageLink.send")
        XCTAssertEqual(WaitFrame.shorten("(1)"), "(1)")
    }

    /// An FPWATCH frame line stays under 512 bytes with its newline: a long symbol is cut at its end, the image kept.
    func testTheFrameLinesFitOneWrite() {
        let head = "FPWATCH 501.9.1.1 #3 0x10d2be6d0 "
        let tail = " + 60 (FPUITests)"
        let long = "closure #6 @Swift.MainActor @Sendable () -> () in " + String(repeating: "FPUI.ScreenHost.é", count: 60)
        let line = MainWatch.fit(head, long, tail)
        XCTAssertLessThanOrEqual(line.utf8.count, 510)
        XCTAssertTrue(line.hasPrefix(head + "closure #6"), line)
        XCTAssertTrue(line.hasSuffix("..." + tail), line)
        XCTAssertEqual(MainWatch.fit(head, "nanosleep", tail), head + "nanosleep" + tail)
        XCTAssertEqual(MainWatch.cut(String(repeating: "é", count: 300)).utf8.count, 510)
        XCTAssertEqual(MainWatch.fit("a|b", "c\nd", "e"), "a/bc de")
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

    /// A wait whose main thread is held for 9.5 s from 0.3 s in, inside a bound of 30 s: it passes (a capture never
    /// fails a wait), the gap is on uptime and on the wall clock, and the first capture names `blockMainOnPurpose`, a
    /// frame of the test binary, with the poll loop between polls. The hold runs 4.5 s past the capture due at 5 s, so
    /// a watchdog held up for a few seconds on a busy machine still takes it while the main thread is held.
    func testAMainThreadHeldInsideAWaitIsCapturedAndTheWaitStillPasses() async throws {
        let released = Flag()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            Self.blockMainOnPurpose(9.5)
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
        XCTAssertEqual(first.frames.first { $0.symbol.contains("blockMainOnPurpose") }?.own, true,
                       "blockMainOnPurpose is a frame of the test binary: \(first.frames.map(\.full))")
        XCTAssertEqual(first.place, "between polls")
        XCTAssertGreaterThanOrEqual(first.silent, 5)
        XCTAssertNil(r.host, "no host read for a wait that passed")
    }

    /// A wait whose condition awaits 9 s once, the main thread free (as a page read that is slow to answer): it passes,
    /// and its capture says `in ok()`, the reading that keeps a slow condition apart from a main thread that stood still.
    func testASlowConditionIsCapturedInOk() async throws {
        var asked = 0
        let r = try await WaitProbe.poll(for: 30, test: name, words: "the self-test's slow condition", line: #line, host: nil) {
            asked += 1
            if asked == 1 { try? await Task.sleep(nanoseconds: 9_000_000_000) }
            return asked >= 2
        }
        XCTAssertTrue(r.passed, "the wait passed")
        XCTAssertGreaterThanOrEqual(r.numbers.gapUp, 5.5, "the gap on uptime: \(r.bracket)")
        let first = try XCTUnwrap(r.captures.first, "a capture: \(r.bracket)")
        XCTAssertNil(first.failure)
        XCTAssertEqual(first.place, "in ok()", r.bracket)
    }
}
#endif
