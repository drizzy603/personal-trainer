#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The sheets over the open workout (build 68), on the workout's own store and a page of the test's: what stands on them, what
/// a finger and the keys do to it, what the page is asked, and what is seen when that goes wrong. Which presses count is
/// WorkoutDeskTests'; that a sheet comes and goes with the workout is ShellBridgeWorkoutTests'.
@MainActor
final class WorkoutSheetTests: XCTestCase {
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

    struct Host: View {
        @ObservedObject var store: WorkoutStore
        /// Not in a scroll view: in one, a test's window hands VoiceOver nothing.
        let whole: Bool
        let tall: (CGFloat) -> Void

        var body: some View {
            switch WorkoutSheetHolder.Drawn(store.desk) {
            case .list(let m)?: WorkoutListView(model: m, actions: store.sheetActions(.list, tall), unscrolled: whole)
            case .numbers(let m, let shown)?: WorkoutNumbersView(model: m, shown: shown, actions: store.sheetActions(shown.fix == nil ? .next : .fix, tall), unscrolled: whole)
            case nil: EmptyView()
            }
        }
    }

    /// The sheet that press brings, up long enough for every press on it to count.
    @MainActor
    final class Glass: GlassRig {
        let page: WorkoutStoreTests.Rig
        private let told: Told
        private final class Told { var tall: CGFloat = 0 }
        var tall: CGFloat { told.tall }

        init(_ model: WorkoutModel, _ open: WorkoutDesk.Press, size: DynamicTypeSize, width: CGFloat, height: CGFloat, whole: Bool) {
            page = WorkoutStoreTests.Rig()
            page.up(model)
            page.store.press(open)
            XCTAssertNotNil(page.store.desk.sheet, "\(open)")
            page.pass(2)
            let told = Told()
            self.told = told
            super.init(Host(store: page.store, whole: whole) { told.tall = $0 }.environment(\.dynamicTypeSize, size), CGSize(width: width, height: height))
        }

        var store: WorkoutStore { page.store }

        /// What the page was asked: of a set the load, the count and the effort.
        func asked() -> [String] {
            defer { page.asked = [] }
            return page.asked.map { i in
                guard case .workoutSet(let id, let lift, let set, let seen, let load, let count, let value, _) = i else {
                    if case .workoutAct(let id, _) = i { return "act \(id)" }
                    return i.name
                }
                return "\(id) \(lift) \(set) of \(seen ?? -1): \(load ?? "-") \(count ?? "-") \(value ?? "-")"
            }
        }

        /// Presses it, a second after whatever came before.
        func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            page.pass(1)
            press(label, file: file, line: line)
        }
    }

    private func model(_ name: String = "next-lift", lime: Bool = false) throws -> WorkoutModel {
        let look = WorkoutFixtures.object(lime ? "lime" : "first")
        return try WorkoutStoreTests.model(name, changing: ["room": look["room"], "paper": look["paper"], "tokens": look["tokens"]])
    }

    private func rig(_ name: String = "next-lift", _ lift: String = "Bench Press", _ set: Int = 1, lime: Bool = false, size: DynamicTypeSize = .large, width: CGFloat = 402,
                     height: CGFloat = 1400, whole: Bool = true) throws -> Glass {
        try rig(name, open: .open(lift: lift, set: set), lime: lime, size: size, width: width, height: height, whole: whole)
    }

    private func rig(_ name: String, open: WorkoutDesk.Press, lime: Bool = false, size: DynamicTypeSize = .large, width: CGFloat = 402, height: CGFloat = 1400, whole: Bool = true) throws -> Glass {
        let g = Glass(try model(name, lime: lime), open, size: size, width: width, height: height, whole: whole)
        rigs.append(g)
        return g
    }

    // MARK: All its exercises

    /// Every exercise as the Log has it: a press on one with sets to do makes it the next one, on one that is done or left out
    /// shows it, and the sheet is gone.
    func testAllTheExercises() throws {
        let g = try rig("skipped", open: .list)
        XCTAssertEqual(g.labels.filter { !$0.isEmpty }, ["Push day", "Done", "Bench Press, Record, 195 lb, 4 sets of 4, 185 lb × 5 last time, up 10 lb", "Overhead Press, next, 115 lb, 3 sets of 6, 1 of 3 sets done",
                                                         "Incline Dumbbell Press, 60 lb, 3 sets of 10, Skipped", "Superset, Cable Fly, 35 lb, 3 sets of 12, 35 lb × 12 last time, same again",
                                                         "Triceps Pushdown, 55 lb, 3 sets of 12, 50 lb × 12 last time, up 5 lb"], "\(g.elements)")
        XCTAssertEqual(g.element("Push day")?.traits.contains(.header), true)
        XCTAssertEqual(g.elements.filter { $0.value == "Done" }.map { String($0.label.prefix(11)) }, ["Bench Press"])
        // the next one itself, one that is left out, one with sets to do
        for (row, asks, shows) in [("Overhead Press", [], "Overhead Press"), ("Incline", [], "Incline Dumbbell Press"), ("Triceps", ["act go"], "Overhead Press")] {
            let g = try rig("skipped", open: .list)
            g.tap(try XCTUnwrap(g.labels.first { $0.hasPrefix(row) }))
            XCTAssertNil(g.store.desk.sheet, row)
            XCTAssertEqual(g.asked().map { $0.split(separator: ":")[0] }.map(String.init), asks, row)
            XCTAssertEqual(g.store.desk.lift?.key, shows)
        }
        g.tap("Done")
        XCTAssertNil(g.store.desk.sheet)
        XCTAssertEqual(g.asked(), [])
    }

    // MARK: The next set's numbers

    /// While the clock runs they are changed on a sheet, and count at once.
    func testTheNextSetsNumbers() throws {
        let g = try rig("answered", open: .numbers)
        XCTAssertEqual(g.labels.filter { !$0.isEmpty }, ["Set 3 of 4", "Done", "Bench Press", "5 lb less", "Weight, lb", "5 lb more", "45, 25 and 5 on each side", "1 rep less", "Reps", "1 rep more"], "\(g.elements)")
        g.tap("5 lb more")
        XCTAssertEqual(g.store.desk.text(.load), "200")
        g.empty("Reps")
        g.type("5", into: "Reps")
        XCTAssertEqual(g.store.desk.text(.count), "5")
        XCTAssertNotNil(g.element("Done"), "it stays while something is typed")
        g.leave()
        g.page.pass(1)
        XCTAssertEqual(g.asked().first, "numbers Bench Press 2 of -1: 200 5 -")
        g.tap("Done")
        XCTAssertNil(g.store.desk.sheet)
        XCTAssertEqual(g.store.desk.text(.load), "200", "nothing is taken back")
        XCTAssertEqual(g.asked(), [])
    }

    // MARK: What stands on it

    func testWhatVoiceOverMeets() throws {
        let g = try rig()
        XCTAssertEqual(g.labels.filter { !$0.isEmpty }, ["Cancel", "Set 2", "Bench Press", "5 lb less", "Weight, lb", "5 lb more", "45, 25 and 5 on each side", "1 rep less", "Reps", "1 rep more",
                                                         "How many more could you have done?", "None", "1", "2", "3", "4 or more", "Save", "Remove this set"], "\(g.elements)")
        XCTAssertEqual(g.element("Set 2")?.traits.contains(.header), true)
        XCTAssertEqual([g.value("Weight, lb"), g.value("Reps")], ["195", "4"])
        XCTAssertEqual(g.elements.filter { $0.traits.contains(.selected) }.map(\.label), ["2"], "an effort of 8 left two")
        XCTAssertEqual([g.field("Weight, lb")?.keyboardType, g.field("Reps")?.keyboardType], [.decimalPad, .numberPad])
        for label in ["Weight, lb", "Reps"] { XCTAssertNotNil(g.field(label)?.inputAccessoryView, "no Done over \(label)") }
    }

    /// A lift done with the body alone has a word where its 0 stands, and one more step makes it a weight.
    func testAWordInPlaceOfAZero() throws {
        let g = try rig("odd-body", "Pull Up", 0)
        XCTAssertEqual(g.value("Weight, lb"), "Body weight")
        XCTAssertNil(g.element("On top of your body weight"))
        let count = try XCTUnwrap(g.element("Reps")).frame
        g.tap("2.5 lb more")
        XCTAssertEqual(g.value("Weight, lb"), "2.5")
        XCTAssertNotNil(g.element("On top of your body weight"), "\(g.labels)")
        XCTAssertEqual(try XCTUnwrap(g.element("Reps")).frame.midY, count.midY, accuracy: 0.5, "the line's room was there")
        g.tap("2.5 lb less")
        XCTAssertEqual(g.value("Weight, lb"), "Body weight")
        // with the keys in it the 0 is a number like any other
        g.store.begin(.load, .fix)
        g.field("Weight, lb")?.becomeFirstResponder()
        g.settle()
        XCTAssertEqual(g.value("Weight, lb"), "0")
        g.leave()
        XCTAssertEqual(g.value("Weight, lb"), "Body weight")
    }

    /// A hold counts seconds, and nobody asks how many more there were.
    func testAHold() throws {
        let g = try rig("odd-held", "Plank", 0)
        XCTAssertEqual(g.labels.filter { !$0.isEmpty }, ["Cancel", "Set 1", "Plank", "2.5 lb less", "Weight, lb", "2.5 lb more", "5 seconds less", "Seconds", "5 seconds more", "Save", "Remove this set"], "\(g.elements)")
        g.tap("5 seconds more")
        g.tap("Save")
        XCTAssertEqual(g.asked(), ["fix Plank 0 of 1: - 50 -"])
    }

    // MARK: Putting it right

    func testStepsTypingAndAnAnswer() throws {
        let g = try rig()
        g.tap("5 lb more")
        XCTAssertEqual(g.value("Weight, lb"), "200")
        XCTAssertNotNil(g.element("45, 25, 5 and 2.5 on each side"), "\(g.labels)")
        g.empty("Weight, lb")
        g.type("185,0", into: "Weight, lb")
        XCTAssertNotNil(g.element("45 and 25 on each side"), "\(g.labels)")
        XCTAssertNotNil(g.element("Save"), "the head has it while something is typed")
        XCTAssertNil(g.element("Remove this set"), "its place is the keys'")
        g.leave()
        XCTAssertEqual(g.value("Weight, lb"), "185")
        g.tap("1 rep less")
        g.tap("None")
        XCTAssertEqual(g.elements.filter { $0.traits.contains(.selected) }.map(\.label), ["None"])
        XCTAssertEqual(g.asked(), [], "nothing is told before Save")
        g.tap("Save")
        XCTAssertEqual(g.asked(), ["fix Bench Press 1 of 4: 185 3 10"])
        XCTAssertEqual(g.element("Save")?.traits.contains(.notEnabled), true, "it is on its way")
        g.tap("Remove this set")
        XCTAssertEqual(g.asked(), [])
        g.page.answer()
        g.settle()
        XCTAssertNil(g.store.desk.fix)
        XCTAssertEqual(g.page.heard, [])
    }

    func testTakingItOutAndCancel() throws {
        let g = try rig()
        g.tap("Remove this set")
        XCTAssertEqual(g.asked(), ["remove Bench Press 1 of 4: - - -"])
        g.page.answer()
        XCTAssertNil(g.store.desk.fix)
        let h = try rig()
        h.tap("5 lb more")
        h.tap("Cancel")
        XCTAssertNil(h.store.desk.fix)
        XCTAssertEqual(h.asked(), [])
    }

    /// What the page finds wrong stands at its number, in red, and the number has the keys.
    func testWhatIsWrong() throws {
        for (field, label, words) in [("count", "Reps", "Reps go from 1 to 100."), ("load", "Weight, lb", "That is more than 5,000 lb.")] {
            let g = try rig()
            g.tap("1 rep more")
            g.tap("Save")
            g.page.answer(.answered(.refused("invalid")), IntentReply(json: try JSONText.parse(#"{"ok":false,"error":"invalid","field":"\#(field)","text":"\#(words)"}"#)))
            g.settle(10)
            XCTAssertNotNil(g.element(words), "\(g.labels)")
            XCTAssertEqual(g.editing, label)
            XCTAssertEqual(g.page.heard, ["say \(words)"])
            if field == "load" { XCTAssertNil(g.element("45, 25 and 5 on each side"), "in the place of the plates") }
            g.type("0", into: label)
            XCTAssertNil(g.element(words), "typed in, it is no longer said")
            XCTAssertEqual(g.editing, label)
        }
    }

    /// No answer, or none that says why: what was put in stays, the words stand over the button, and no toast lies under it.
    func testItDidntGoThrough() throws {
        let g = try rig()
        g.tap("5 lb more")
        g.tap("Save")
        g.page.answer(.notLinked)
        g.settle()
        XCTAssertNotNil(g.element(WorkoutStore.notThrough), "\(g.labels)")
        XCTAssertEqual(g.page.heard, ["say \(WorkoutStore.notThrough)"])
        XCTAssertEqual(g.value("Weight, lb"), "200")
        _ = g.asked()
        g.tap("Save")
        XCTAssertNil(g.element(WorkoutStore.notThrough))
        XCTAssertEqual(g.asked(), ["fix Bench Press 1 of 4: 200 - -"])
        g.page.answer(.answered(.refused("stale")))
        g.settle()
        XCTAssertNil(g.store.desk.fix, "the sets are others now")
        XCTAssertEqual(g.page.heard.last, "toast \(WorkoutStore.notThrough)")
    }

    // MARK: Its measures

    func testHowLargeTheFiguresAre() {
        // 402 wide: 232 for the figure, 104 to either side of its middle
        XCTAssertEqual(WorkoutFigures.scale(110, 26, in: 232), 1, "it has its room")
        XCTAssertEqual(WorkoutFigures.scale(170, 26, in: 232), 156 / 170, accuracy: 0.001, "smaller, still in the middle")
        XCTAssertEqual(WorkoutFigures.scale(210, 26, in: 232), 0.78, accuracy: 0.001, "no smaller for the middle's sake")
        XCTAssertEqual(WorkoutFigures.scale(300, 26, in: 232), 182.0 / 300, accuracy: 0.001, "the two of them share the place")
        XCTAssertEqual(WorkoutFigures.scale(0, 0, in: 232), 1)
        XCTAssertEqual(WorkoutFigures.shift(110, 26, in: 232), 0)
        XCTAssertEqual(WorkoutFigures.shift(170, 26, in: 232), 7)
        // "seconds" on the narrowest phone: smaller, so that the number has its half
        XCTAssertEqual(WorkoutFigures.unit(26, in: 150), 1)
        XCTAssertEqual(WorkoutFigures.unit(120, in: 150), 63 / 120, accuracy: 0.001)
        XCTAssertEqual(WorkoutFigures.unit(0, in: 150), 1)
        // whatever stands there, neither end is passed, and the figure has 0.78 of its size or half of the place
        for place in stride(from: 100 as CGFloat, through: 300, by: 10) {
            for figure in stride(from: 10 as CGFloat, through: 400, by: 13) {
                for unit in stride(from: 0 as CGFloat, through: 200, by: 11) {
                    let tail = unit * WorkoutFigures.unit(unit, in: place), s = WorkoutFigures.scale(figure, tail, in: place)
                    let from = place / 2 - s * figure / 2 - WorkoutFigures.shift(s * figure, tail, in: place), at = "\(place) \(figure) \(unit)"
                    XCTAssertGreaterThanOrEqual(from, WorkoutFigures.air - 0.01, at)
                    XCTAssertLessThanOrEqual(from + s * figure + tail, place - WorkoutFigures.air + 0.01, at)
                    XCTAssertGreaterThanOrEqual(s * figure, min(figure * WorkoutFigures.least, (place - 2 * WorkoutFigures.air) / 2) - 0.01, at)
                }
            }
        }
    }

    /// Both numbers have one size, and neither leaves its place, whatever is typed and however long its unit is.
    func testBothNumbersHaveOneSize() throws {
        for (width, size) in [(402, DynamicTypeSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
            for (lime, name, lift, of) in [(false, "next-lift", "Bench Press", "Reps"), (true, "next-lift", "Bench Press", "Reps"), (false, "odd-held", "Plank", "Seconds"), (true, "odd-held", "Plank", "Seconds")] {
                let g = try rig(name, lift, 0, lime: lime, size: size, width: width)
                for (load, count) in [("195", "4"), ("0", "45"), ("102.5", "12"), ("1002.5", "100"), ("12345.67", "9999"), ("", "")] {
                    g.store.type(load, into: .load, .fix)
                    g.store.type(count, into: .count, .fix)
                    g.settle(3)
                    let a = try XCTUnwrap(g.field("Weight, lb")), b = try XCTUnwrap(g.field(of)), at = "\(width) \(size) lime \(lime): \(load) \(count) \(of)"
                    XCTAssertEqual(a.font!.pointSize, b.font!.pointSize, at)
                    if load.count < 6 { XCTAssertGreaterThan(b.font!.pointSize, 30, "it can be read: \(at)") }
                    for (f, text) in [(a, load), (b, count)] {
                        let r = f.convert(f.bounds, to: nil)
                        XCTAssertGreaterThanOrEqual(r.minX, 18 + 60 - 0.5, at)
                        XCTAssertLessThanOrEqual(r.maxX, width - 18 - 60 + 0.5, at)
                        XCTAssertLessThanOrEqual((text as NSString).size(withAttributes: f.defaultTextAttributes).width, r.width + 0.5, at)
                    }
                }
                g.close()
            }
        }
    }

    /// Neither a number nor its unit touches − or +, whatever stands there: the ground shows between them.
    func testTheGroundShowsBesideTheButtons() throws {
        for (name, lift, load, count) in [("kg", "Bench Press", "102.25", "4"), ("odd-held", "Plank", "0", "45"), ("odd-held", "Plank", "12.5", "120"), ("next-lift", "Bench Press", "1002.5", "100")] {
            for (width, size) in [(402, DynamicTypeSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
                for lime in [false, true] {
                    let g = try rig(name, lift, 0, lime: lime, size: size, width: width, height: 900)
                    g.store.type(load, into: .load, .fix)
                    g.store.type(count, into: .count, .fix)
                    g.settle(3)
                    let shot = g.shot(), sides = g.elements.filter { $0.label != "4 or more" && ($0.label.hasSuffix(" less") || $0.label.hasSuffix(" more")) }
                    XCTAssertEqual(sides.count, 4)
                    for el in sides {
                        let f = el.frame, less = el.label.hasSuffix(" less")
                        let beside = shot.colours(CGRect(x: less ? f.maxX + 1 : f.minX - 5, y: f.minY, width: 4, height: f.height)), ground = shot.colours(CGRect(x: 4, y: f.midY, width: 4, height: 4))
                        XCTAssertEqual(ground.count, 1)
                        XCTAssertGreaterThan(shot.colours(f).subtracting(ground).count, 1, "nothing is drawn at \(el.label)")
                        XCTAssertEqual(beside, ground, "\(name) \(load) \(count), \(width) \(size), lime \(lime): beside \(el.label)")
                    }
                    g.close()
                }
            }
        }
    }

    private static let glasses: [(CGFloat, DynamicTypeSize)] = [(402, .large), (320, .large), (320, .xxLarge)]

    /// Nothing is cut at a side, and what is pressed is large enough.
    private func fits(_ g: Glass, _ width: CGFloat, _ at: String) {
        for el in g.elements {
            XCTAssertGreaterThanOrEqual(el.frame.minX, -0.5, "\(at): \(el.label) \(el.frame)")
            XCTAssertLessThanOrEqual(el.frame.maxX, width + 0.5, "\(at): \(el.label) \(el.frame)")
            if el.traits.contains(.button) { XCTAssertGreaterThanOrEqual(min(el.frame.height, el.frame.width), 43.5, "\(at): \(el.label) \(el.frame)") }
        }
    }

    func testEverythingFitsAndCanBePressed() throws {
        for (name, lift, set) in [("next-lift", "Bench Press", 1), ("odd-body", "Pull Up", 1), ("odd-held", "Plank", 0), ("kg", "Bench Press", 0), ("done", "Incline Dumbbell Press", 2)] {
            for (width, size) in Self.glasses {
                let g = try rig(name, lift, set, size: size, width: width), at = "\(name) \(width) \(size)"
                fits(g, width, at)
                // it stands in the middle of the window, so half of what it says it is lies on either side of that
                let low = try XCTUnwrap(g.element("Remove this set")).frame.maxY, high = try XCTUnwrap(g.element("Cancel")).frame.minY
                let middle = g.host.view.safeAreaLayoutGuide.layoutFrame.midY
                XCTAssertEqual(middle + g.tall / 2 - low, 8, accuracy: 4, at)
                XCTAssertEqual(high - (middle - g.tall / 2), 16, accuracy: 5, at)
                g.close()
            }
        }
    }

    /// The two others: every exercise on its row, and the next set's numbers while the clock runs.
    func testTheListAndTheNextSetFit() throws {
        for (width, size) in Self.glasses {
            for name in ["next-lift", "pair-a", "skipped", "odd-sets", "done"] {
                let g = try rig(name, open: .list, size: size, width: width), at = "the list of \(name) \(width) \(size)", m = try XCTUnwrap(g.store.model)
                fits(g, width, at)
                let rows = g.elements.filter { $0.traits.contains(.button) && $0.label != "Done" }.map(\.frame)
                XCTAssertEqual(rows.count, m.lifts.count, at)
                XCTAssertEqual(rows.map(\.minY), rows.map(\.minY).sorted(), at)
                for (a, b) in zip(rows, rows.dropFirst()) { XCTAssertLessThanOrEqual(a.maxY, b.minY + 0.5, "\(at): \(a) over \(b)") }
                g.close()
            }
            for name in ["answered", "kg", "odd-body", "odd-held"] {
                let g = try rig(name, open: .numbers, size: size, width: width)
                fits(g, width, "the next set of \(name) \(width) \(size)")
                g.close()
            }
        }
    }

    /// The iPhone's sheet is as tall as what stands on it, and while it slides away that still stands there.
    func testTheSheetFollowsWhatStandsOnIt() throws {
        let page = WorkoutStoreTests.Rig(), window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        page.up(try model("next-lift"))
        page.store.press(.open(lift: "Bench Press", set: 1))
        let sheet = WorkoutSheet(store: page.store) {}
        window.rootViewController = sheet
        window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil }
        func settle() { for _ in 0..<8 { sheet.view.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.03)) } }
        settle()
        XCTAssertEqual(sheet.tall, try rig().tall, accuracy: 2)
        func labels() -> [String] { CoachHomeViewTests.walk(sheet.form.view).map(\.label) }
        XCTAssertTrue(labels().contains("Set 2"), "\(labels())")
        page.pass(2)
        page.store.press(.close)
        XCTAssertNil(page.store.desk.sheet)
        settle()
        XCTAssertTrue(labels().contains("Set 2"), "\(labels())")
    }

    /// On a small phone with the largest words the sheet scrolls, and the field with the keys is in sight.
    func testTheFieldWithTheKeysIsInSight() throws {
        let g = try rig(size: .xxLarge, width: 320, height: 330, whole: false)
        g.field("Reps")?.becomeFirstResponder()
        g.settle(10)
        let f = try XCTUnwrap(g.field("Reps")), r = f.convert(f.bounds, to: nil)
        XCTAssertGreaterThanOrEqual(r.minY, 60)
        XCTAssertLessThanOrEqual(r.maxY, 330.5)
    }

    func testItCanBeRead() throws {
        for lime in [false, true] {
            let m = try model(lime: lime), t = RoomTheme(tokens: m.tokens, paper: m.paper, textSize: .large), p = ProgressPaint(t, raised: true), sheet = ProgressPaint.sheet(t)
            for (name, ink, ground) in [("the name", t.color(.lite), sheet), ("figure", t.color(.text), sheet), ("unit", t.color(.muted), sheet), ("wrong", p.red, sheet), ("answer", t.color(.text), p.button),
                                        ("chosen", t.color(.onAccent), t.color(.accent)), ("remove", p.red, sheet)] as [(String, Color, Color)] {
                XCTAssertGreaterThanOrEqual(LogFormViewTests.contrast(ink, on: ground, sheet), 4.5, "\(lime ? "lime" : "heavyweight") \(name)")
            }
        }
    }

    // MARK: Pictures (only with FPUI_SHOTS)

    func testPictures() throws {
        guard LogViewTests.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            func shoot(_ tag: String, _ name: String = "next-lift", _ lift: String = "Bench Press", _ set: Int = 1, _ change: (WorkoutStoreTests.Rig) -> Void = { _ in }) throws {
                for (width, size, wide) in [(402, .large, "402"), (320, .large, "320"), (320, .xxLarge, "320xl")] as [(CGFloat, DynamicTypeSize, String)] {
                    let page = WorkoutStoreTests.Rig()
                    page.up(try model(name, lime: lime))
                    page.store.press(.open(lift: lift, set: set))
                    page.pass(2)
                    change(page)
                    let image = CoachRenderTests.render(Host(store: page.store, whole: true) { _ in }.environment(\.dynamicTypeSize, size), size: nil, phone: lime ? .dark : .light, width: width, passes: 8)
                    try LogViewTests.save(image, "\(lime ? "lime" : "hw")-fix-\(tag)-\(wide)")
                }
            }
            for (tag, name, press) in [("list", "next-lift", .list), ("list-skipped", "skipped", .list), ("next", "answered", .numbers), ("next-kg", "kg", .numbers)] as [(String, String, WorkoutDesk.Press)] {
                for (width, size) in Self.glasses {
                    let page = WorkoutStoreTests.Rig()
                    page.up(try model(name, lime: lime))
                    page.store.press(press)
                    let image = CoachRenderTests.render(Host(store: page.store, whole: true) { _ in }.environment(\.dynamicTypeSize, size), size: nil, phone: lime ? .dark : .light, width: width, passes: 8)
                    try LogViewTests.save(image, "\(lime ? "lime" : "hw")-\(tag)-\(Int(width))\(size == .xxLarge ? "xl" : "")")
                }
            }
            try shoot("bench")
            try shoot("zero", "odd-body", "Pull Up", 0)
            try shoot("added", "odd-body", "Pull Up", 1)
            try shoot("plank", "odd-held", "Plank", 0)
            try shoot("hands", "done", "Incline Dumbbell Press", 2)
            try shoot("kg", "kg", "Bench Press", 0) { p in p.store.type("102.25", into: .load, .fix) }
            try shoot("wrong") { p in
                p.store.type("150", into: .count, .fix)
                p.store.press(.save)
                p.answer(.answered(.refused("invalid")), try? IntentReply(json: JSONText.parse(#"{"ok":false,"error":"invalid","field":"count","text":"Reps go from 1 to 100."}"#)))
            }
            try shoot("failed") { p in
                p.store.step(.load, 1, .fix)
                p.store.press(.save)
                p.answer(.notLinked)
            }
        }
    }
}
#endif
