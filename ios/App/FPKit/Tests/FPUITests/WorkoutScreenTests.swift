#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// All of the full workout (build 68), on the workout's own store, a page of the test's and a glass with the strips of a real
/// iPhone: what stands on it in every state, what its presses and its keys do, and where everything lies. Which presses count
/// is WorkoutDeskTests'; its sheets are WorkoutSheetTests'; where the screen itself stands is ShellBridgeWorkoutTests'.
@MainActor
final class WorkoutScreenTests: XCTestCase {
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

    private var rigs: [Glass] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    /// An iPhone's glass and what its clock and its home bar take of it.
    struct Phone {
        let name: String, size: CGSize, top: CGFloat, bottom: CGFloat
        static let pro = Phone(name: "pro", size: CGSize(width: 402, height: 874), top: 62, bottom: 34)
        static let max = Phone(name: "max", size: CGSize(width: 440, height: 956), top: 62, bottom: 34)
        static let mini = Phone(name: "mini", size: CGSize(width: 375, height: 812), top: 50, bottom: 34)
        /// With a home button.
        static let button = Phone(name: "button", size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
        /// The narrowest: an iPhone whose display is set to larger.
        static let zoomed = Phone(name: "zoomed", size: CGSize(width: 320, height: 693), top: 47, bottom: 34)
        static let least = Phone(name: "least", size: CGSize(width: 320, height: 568), top: 20, bottom: 0)
    }

    @MainActor
    final class Glass: GlassRig {
        let page: WorkoutStoreTests.Rig
        private let told: Told
        private final class Told { var reached: CGFloat = 0, sunk: [Bool] = [] }
        var reached: CGFloat { told.reached }
        var sunk: [Bool] { told.sunk }
        var store: WorkoutStore { page.store }

        init(_ model: WorkoutModel, _ phone: Phone, size: DynamicTypeSize, whole: Bool, before: (WorkoutStoreTests.Rig) -> Void) {
            let page = WorkoutStoreTests.Rig(), told = Told()
            (self.page, self.told) = (page, told)
            page.now = Date()
            page.up(model)
            before(page)
            super.init(WorkoutScreen(store: page.store, reached: { told.reached = $0 }, sunk: { told.sunk.append($0) }).environment(\.dynamicTypeSize, size).environment(\.workoutUnscrolled, whole), phone.size)
            // whatever this simulator has of its own is taken off again
            let own = window.safeAreaInsets
            host.additionalSafeAreaInsets = UIEdgeInsets(top: phone.top - own.top, left: 0, bottom: phone.bottom - own.bottom, right: 0)
            settle()
            XCTAssertEqual(host.view.safeAreaInsets, UIEdgeInsets(top: phone.top, left: 0, bottom: phone.bottom, right: 0), phone.name)
        }

        /// What the page was asked, and the workout's own words for what came of it.
        func asked() -> [String] {
            defer { page.asked = [] }
            return page.asked.map { i in
                switch i {
                case .workoutSet(let id, let lift, let set, _, let load, let count, let value, _): return "\(id) \(lift) \(set) \([load, count, value].map { $0 ?? "-" }.joined(separator: " "))"
                case .workoutAct(let id, let value): return "act \(id)" + (value.map { _ in " with its mark" } ?? "")
                case .workoutOpen(let id, _): return "open \(id)"
                default: return i.name
                }
            }
        }

        /// Presses it, a second after whatever came before.
        func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            page.pass(1)
            press(label, file: file, line: line)
        }
    }

    /// A state of the page's as it is now: its rest, if it has one, with this many seconds to go.
    static func model(_ name: String, rev: Int = 1, left: TimeInterval = 108.5, lime: Bool = false, changing more: [String: Any?] = [:]) throws -> WorkoutModel {
        let look = WorkoutFixtures.object(lime ? "lime" : "first"), now = Date().timeIntervalSince1970
        var change: [String: Any?] = ["room": look["room"], "paper": look["paper"], "tokens": look["tokens"], "started": (now - 18.4 * 60) * 1000]
        if var rest = WorkoutFixtures.object(name)["rest"] as? [String: Any] {
            rest["ends"] = (now + left) * 1000
            change["rest"] = rest
        }
        return try WorkoutStoreTests.model(name, rev: rev, changing: change.merging(more) { $1 })
    }

    private func rig(_ name: String = "first", _ phone: Phone = .pro, left: TimeInterval = 108.5, lime: Bool = false, size: DynamicTypeSize = .large, whole: Bool = true, changing: [String: Any?] = [:],
                     before: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws -> Glass {
        let g = Glass(try Self.model(name, left: left, lime: lime, changing: changing), phone, size: size, whole: whole, before: before)
        rigs.append(g)
        return g
    }

    // MARK: Pictures

    /// Every state on every glass, to be looked at beside the drawing (only with FPUI_SHOTS).
    func testPictures() throws {
        guard LogViewTests.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        let few = ["first", "answered", "pair-a", "next-lift", "record", "odd-held", "skipped"]
        for lime in [false, true] {
            func shoot(_ name: String, _ phone: Phone, _ size: DynamicTypeSize = .large, tag: String = "", left: TimeInterval = 108.5, _ before: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws {
                let g = try rig(name, phone, left: left, lime: lime, size: size, whole: false, before: before)
                try LogViewTests.save(g.picture(), "\(lime ? "lime" : "hw")-\(name)\(tag)-\(phone.name)\(size == .large ? "" : "xl")")
                g.close()
            }
            for name in try WorkoutFixtures.names() where !name.hasPrefix("end") && name != "lime" { try shoot(name, .pro) }
            for name in few { for phone in [Phone.button, .zoomed] { try shoot(name, phone) } }
            for name in few { try shoot(name, .pro, .xxLarge) }
            try shoot("next-lift", .pro, tag: "-looked") { $0.store.press(.pick("Bench Press")) }
            try shoot("skipped", .pro, tag: "-looked") { $0.store.press(.pick("Incline Dumbbell Press")) }
        }
    }
}
#endif
