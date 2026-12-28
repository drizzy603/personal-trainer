#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The workout made small (build 68): what stands in the bar over the tab bar in every state, what its right side is while a
/// rest runs and as it ends, and what VoiceOver meets. Where the bar stands is RootTabControllerTests' (section 17).
@MainActor
final class WorkoutBarTests: XCTestCase {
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
    }

    @MainActor
    private final class Told { var taps: [String] = [] }

    private func bar(_ m: WorkoutModel, over: Bool = false, _ told: Told? = nil) -> some View {
        WorkoutBarContent(model: m, over: over, open: { told?.taps.append("open") }, press: { told?.taps.append("press") })
            .environment(\.roomTheme, RoomTheme(tokens: m.tokens, paper: m.paper, textSize: .large)).dynamicTypeSize(.large)
    }

    /// A state of the page's, its rest (if there is one) with this many seconds to go.
    private func model(_ name: String, left: TimeInterval = 108.5, lime: Bool = false) throws -> WorkoutModel {
        let look = WorkoutFixtures.object(lime ? "lime" : "first")
        var change: [String: Any?] = ["room": look["room"], "paper": look["paper"], "tokens": look["tokens"]]
        if var rest = WorkoutFixtures.object(name)["rest"] as? [String: Any] {
            rest["ends"] = (Date().timeIntervalSince1970 + left) * 1000
            change["rest"] = rest
        }
        return try WorkoutStoreTests.model(name, changing: change)
    }

    /// The clock opens the workout as the rest of the bar does; from its end on the place is the button's.
    func testWhatStandsAtTheRight() throws {
        let rest = try XCTUnwrap(try model("answered").rest), end = rest.ends
        typealias B = WorkoutBarContent
        XCTAssertEqual(B.right(rest, over: false, now: end.addingTimeInterval(-60)), .clock)
        XCTAssertEqual(B.right(rest, over: false, now: end.addingTimeInterval(-0.2)), .clock)
        XCTAssertEqual(B.right(rest, over: true, now: end), .go)
        XCTAssertEqual(B.right(rest, over: false, now: end.addingTimeInterval(5)), .go, "the page has not answered yet")
        XCTAssertEqual(B.right(nil, over: true, now: end), .go, "it has, and the second is not up")
        XCTAssertEqual(B.right(nil, over: false, now: end), .button)
    }

    func testWhatVoiceOverMeets() throws {
        for (name, label, value) in [("first", "Bench Press, Set 1 of 4, 195 lb × 4", ""), ("answered", "Bench Press, Set 3 of 4", "1 minute 4"), ("waiting", "Incline Dumbbell Press, 7 of 16 sets", "")] {
            let m = try model(name), told = Told(), g = GlassRig(bar(m, told), CGSize(width: 360, height: 48))
            XCTAssertEqual(g.elements.count, 1, "\(g.elements)")
            let el = try XCTUnwrap(g.elements.first)
            XCTAssertEqual(el.label, label)
            let said = el.value ?? ""
            XCTAssertTrue(value.isEmpty ? said.isEmpty : said.hasPrefix(value) && said.hasSuffix(" seconds left"), "\(name): \(said)")
            XCTAssertTrue(el.traits.contains(.button))
            _ = el.object.accessibilityActivate()
            XCTAssertEqual(told.taps, ["open"])
            let act = try XCTUnwrap(el.object.accessibilityCustomActions?.first { $0.name == m.button.title }, "\(el.object.accessibilityCustomActions?.map(\.name) ?? [])")
            _ = act.actionHandler?(act)
            XCTAssertEqual(told.taps, ["open", "press"])
            g.close()
        }
    }

    // MARK: Pictures (only with FPUI_SHOTS)

    func testPictures() throws {
        guard LogViewTests.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            var rows: [UIImage] = []
            func add(_ m: WorkoutModel, over: Bool = false, width: CGFloat = 360) {
                rows.append(CoachRenderTests.render(bar(m, over: over).background(Color(uiColor: lime ? .black : .white)), size: CGSize(width: width, height: 48), phone: lime ? .dark : .light, passes: 4))
            }
            for name in ["first", "answered", "record", "waiting", "watch", "pair-a", "pair-b", "odd", "odd-held", "odd-limit", "done"] { add(try model(name, lime: lime)) }
            add(try model("answered", left: 725, lime: lime))
            add(try model("answered", left: 5.5, lime: lime))
            add(try model("answered", left: -2, lime: lime))
            add(try model("first", lime: lime), over: true)
            for name in ["first", "answered", "watch"] { add(try model(name, lime: lime), width: 280) }
            let high = CGFloat(rows.count) * 58, sheet = UIGraphicsImageRenderer(size: CGSize(width: 380, height: high)).image { c in
                UIColor.systemRed.withAlphaComponent(0.2).setFill()
                c.fill(CGRect(x: 0, y: 0, width: 380, height: high))
                for (i, r) in rows.enumerated() { r.draw(at: CGPoint(x: 10, y: CGFloat(i) * 58 + 5)) }
            }
            try LogViewTests.save(sheet, "\(lime ? "lime" : "hw")-bar")
        }
    }
}
#endif
