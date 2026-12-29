#if os(iOS)
import SwiftUI
import UIKit
import XCTest
@testable import FPCore
@testable import FPUI

/// The programme's views (build 69), each in a window of its own and drawn from the page's own answers (`Fixtures/programme`):
/// what is seen, what VoiceOver meets, what a finger needs, and what a press tells. Which press counts is ProgrammeDeskTests'.
@MainActor
final class ProgrammeViewTests: XCTestCase {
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

    private func rig(_ view: some View, _ t: RoomTheme, _ glass: CGSize) -> GlassRig {
        let r = GlassRig(view.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(t.color(.bg)).environment(\.roomTheme, t), glass)
        r.host.safeAreaRegions = []
        r.settle()
        rigs.append(r)
        return r
    }

    // MARK: The page's answers

    static func json(_ file: String) throws -> JSONValue {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FPCoreTests/Fixtures/programme/\(file).json")
        return try JSONText.parse(utf8: try Data(contentsOf: url))
    }

    static func lift(_ file: String, _ change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> ProgrammeLift {
        var o = try XCTUnwrap(json(file).object)
        change(&o)
        return try ProgrammeLift(json: .object(o))
    }

    /// Weeks 4, 8 and 12 of the programme in the files; it is week 3.
    static let light = (1...12).map { $0 % 4 == 0 }

    // MARK: The climb

    private func climb(_ file: String, finger: Int? = nil, lime: Bool = false, size: TextSize = .large, width: CGFloat = 370, _ change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> GlassRig {
        let t = try ProgressViewTests.theme(lime, size)
        return rig(ProgrammeClimb(lift: try Self.lift(file, change), light: Self.light, now: 3, height: 160, finger: finger), t, CGSize(width: width, height: 260))
    }

    private static let foot = "Weeks 4, 8 and 12 are lighter."

    func testTheClimbIsOneElement() throws {
        let r = try climb("lift")
        XCTAssertEqual(r.labels, ["Week by week, 185 lb in week 3, 225 lb by week 11", Self.foot])
        var e = try XCTUnwrap(r.elements.first)
        XCTAssertTrue(e.traits.contains(.adjustable))
        XCTAssertEqual(e.value, "Week 3, 185 lb, 4 sets of 6")
        e.object.accessibilityIncrement()
        r.settle()
        e = try XCTUnwrap(r.elements.first)
        XCTAssertEqual(e.value, "Week 4, 130 lb, 2 sets of 6")
        for _ in 0..<14 { r.elements.first?.object.accessibilityDecrement(); r.settle(1) }
        XCTAssertEqual(r.elements.first?.value, "Week 1, 175 lb, 4 sets of 6")
        for _ in 0..<14 { r.elements.first?.object.accessibilityIncrement(); r.settle(1) }
        XCTAssertEqual(r.elements.first?.value, "Week 12, 130 lb, 2 sets of 4")
    }

    /// The finger's own recogniser, as UIKit tells it.
    private func finger(_ v: UIView) -> ProgressFinger.Coordinator? {
        for g in v.gestureRecognizers ?? [] { if let c = g.delegate as? ProgressFinger.Coordinator { return c } }
        return v.subviews.lazy.compactMap(finger).first
    }

    /// The column of the week that is read lies behind it: its colour is the ground's a little darker.
    private func column(_ r: GlassRig) -> Int? {
        let step = 370.0 / 12, ground = r.shot().colours(CGRect(x: 1, y: 250, width: 2, height: 2))
        // the picture stands under a line of words; a few points over its axis every working week is filled, so it is read at its top
        return (0..<12).first { i in r.shot().colours(CGRect(x: Double(i) * step + step / 2 - 1, y: 30, width: 2, height: 2)) != ground }.map { $0 + 1 }
    }

    func testAFingerReadsAWeek() throws {
        let r = try climb("lift-typed")
        XCTAssertEqual(column(r), 3)
        let f = try XCTUnwrap(finger(r.host.view))
        f.parent.at(370 / 12 * 6.5)
        r.settle()
        XCTAssertEqual(column(r), 7)
        XCTAssertEqual(r.elements.first?.value, "Week 3, 195 lb, 5 sets of 5", "a finger is not VoiceOver's")
        f.parent.at(-20)
        r.settle()
        XCTAssertEqual(column(r), 1)
        f.parent.at(900)
        r.settle()
        XCTAssertEqual(column(r), 12)
        f.parent.at(nil)
        r.settle()
        XCTAssertEqual(column(r), 3)
    }

    /// In the accent only what a change will do, and the dot on its week.
    func testWhatIsDrawnInTheAccent() throws {
        for lime in [false, true] {
            let t = try ProgressViewTests.theme(lime), ink = t.rgba(.accent)
            let accent = Int((ink.red * 255).rounded()) << 16 | Int((ink.green * 255).rounded()) << 8 | Int((ink.blue * 255).rounded())
            let step = 370.0 / 12, right = CGRect(x: step * 4, y: 26, width: step * 8, height: 150), left = CGRect(x: 0, y: 26, width: step * 2, height: 150), dot = CGRect(x: step * 2, y: 26, width: step, height: 130)
            let still = try climb("lift", lime: lime).shot()
            XCTAssertFalse(still.colours(right).contains(accent))
            XCTAssertTrue(still.colours(dot).contains(accent))
            let typed = try climb("lift-typed", lime: lime).shot()
            XCTAssertTrue(typed.colours(right).contains(accent))
            XCTAssertFalse(typed.colours(left).contains(accent), "the weeks before the change stay as they are")
        }
    }

    /// Under a finger its week is said in the place of the words that stand there; with other weights typed those are the two
    /// lines' names. Nothing under them moves.
    func testTheWordsOverIt() throws {
        func words(_ file: String, _ finger: Int? = nil, _ change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> ProgrammeClimb.Words {
            ProgrammeClimb(lift: try Self.lift(file, change), light: Self.light, now: 3, height: 160).words(finger)
        }
        XCTAssertEqual(try words("lift"), .ends(["185 lb in week 3", "225 lb by week 11"]))
        XCTAssertEqual(try words("lift", 7), .week("Week 7, 205 lb, 4 sets of 6"))
        XCTAssertEqual(try words("lift-typed"), .lines)
        XCTAssertEqual(try words("lift-typed", 1), .week("Week 1, 175 lb, 4 sets of 6"))
        XCTAssertEqual(try words("lift-span"), .ends(["It stays at 20 lb"]))
        XCTAssertEqual(try words("lift-swap"), .ends(["It stays at 35 lb"]), "nothing stood there before")
        // other sets at the same weights: there is but one line
        XCTAssertEqual(try words("lift") { $0["next"] = $0["was"] }, .ends(["185 lb in week 3", "225 lb by week 11"]))
        let high = try [climb("lift"), climb("lift", finger: 7), climb("lift-typed")].map { r in try XCTUnwrap(r.elements.last { $0.label == Self.foot }).frame.minY }
        XCTAssertEqual(high[0], high[1], accuracy: 0.5)
        XCTAssertEqual(high[0], high[2], accuracy: 0.5)
    }

    func testNothingIsLoaded() throws {
        let r = try climb("lift-body")
        XCTAssertEqual(r.labels, ["You choose the weight as you train."])
        XCTAssertNil(finger(r.host.view), "there is nothing to read under a finger")
        XCTAssertFalse(try XCTUnwrap(r.elements.first).traits.contains(.adjustable))
    }

    /// At every size of the words and on the narrowest phone they stand beside each other or give way, never over the edge.
    func testTheClimbFits() throws {
        for (width, size) in [(288, TextSize.large), (288, .xxLarge), (370, .xxLarge)] as [(CGFloat, TextSize)] {
            for file in ["lift", "lift-typed", "lift-kg", "lift-body"] {
                let r = try climb(file, size: size, width: width)
                for e in r.elements {
                    XCTAssertGreaterThanOrEqual(e.frame.minX, -0.5, "\(file) \(width) \(size): \(e)")
                    XCTAssertLessThanOrEqual(e.frame.maxX, width + 0.5, "\(file) \(width) \(size): \(e)")
                }
            }
        }
    }

    // MARK: Pictures

    private nonisolated static var shots: URL? {
        ProcessInfo.processInfo.environment["FPUI_SHOTS"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func shoot(_ r: GlassRig, _ name: String) throws {
        let dir = try XCTUnwrap(Self.shots)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try XCTUnwrap(r.picture().pngData()).write(to: dir.appendingPathComponent(name + ".png"))
    }

    func testPicturesOfTheClimb() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            let room = lime ? "lime" : "heavyweight"
            for file in ["lift", "lift-typed", "lift-flat", "lift-swap", "lift-kg", "lift-body", "lift-gone"] { try shoot(climb(file, lime: lime), "\(room)-climb-\(file)") }
            try shoot(climb("lift-typed", finger: 9, lime: lime), "\(room)-climb-finger")
            try shoot(climb("lift-typed", finger: 9, lime: lime, size: .xxLarge, width: 288), "\(room)-climb-finger-320xl")
            try shoot(climb("lift", lime: lime, size: .xxLarge, width: 288), "\(room)-climb-320xl")
        }
    }
}
#endif
