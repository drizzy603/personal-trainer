#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// A page of the programme on its tab's stack (build 69), on its own store and a page of the test's.
@MainActor
final class ProgrammeScreenTests: XCTestCase {
    nonisolated override class func setUp() {
        super.setUp()
        ProgressViewTests.axOn()
    }

    nonisolated override class func tearDown() {
        ProgressViewTests.axOff()
        super.tearDown()
    }

    override func setUp() async throws {
        try await super.setUp()
        FPFonts.register()
        UIView.setAnimationsEnabled(false)
    }

    private var rigs: [GlassRig] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    /// The screen, its store, and what the store asked of the page.
    @MainActor
    private final class Asked { var all: [(intent: Intent, done: (PageLink.Outcome, IntentReply?) -> Void)] = [] }

    private func screen(_ key: String, width: CGFloat = 402) throws -> (ProgrammeStore, Asked, GlassRig) {
        let store = try XCTUnwrap(ProgrammeStore(key: key, logs: 1)), asked = Asked()
        store.hooks.ask = { asked.all.append(($0, $1)) }
        store.shown()
        let r = GlassRig(ProgrammeScreen(store: store, look: { nil }, room: .heavyweight, paper: true, unscrolled: true), CGSize(width: width, height: 1200))
        r.host.safeAreaRegions = []
        r.settle()
        rigs.append(r)
        return (store, asked, r)
    }

    private static let log = "pg:log:1791280800000:2026-10-06"

    func testAFiledWorkoutsPage() throws {
        let (store, asked, r) = try screen(Self.log)
        XCTAssertEqual(r.labels, [], "it is on its way")
        asked.all.last?.done(.answered(.done(IntentReply(json: .object(["ok": true, "log": try ProgrammeViewTests.json("log")])))), nil)
        r.settle()
        XCTAssertEqual(r.labels.first, "Tuesday, October 6, 7 sets, 4,345 lb lifted")
        r.press("Set 3, 185 lb, 5 reps, to the limit")
        XCTAssertEqual(store.desk.set?.name, "Bench Press")
    }

    /// A page whose first read came to nothing says so, and can be asked for again; nothing else stands there.
    func testAPageThatCouldNotBeRead() throws {
        for key in [Self.log, "pg:plan"] {
            let (_, asked, r) = try screen(key), was = asked.all.count
            asked.all.last?.done(.answered(.failed(.timeout)), nil)
            r.settle()
            XCTAssertEqual(r.labels, [key == Self.log ? "This workout could not be read." : "Your programme could not be read.", "Try again"])
            r.press("Try again")
            XCTAssertEqual(asked.all.count, was + 1)
        }
    }
}
#endif
