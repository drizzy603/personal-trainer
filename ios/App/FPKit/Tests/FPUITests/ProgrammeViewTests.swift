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
            let step = 370.0 / 12, right = CGRect(x: step * 4, y: 26, width: step * 8, height: 150), left = CGRect(x: 0, y: 26, width: step * 2 - 4, height: 150), dot = CGRect(x: step * 2, y: 26, width: step, height: 130)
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
        let r = try climb("lift-open")
        XCTAssertEqual(r.labels, ["You choose the weight as you train."])
        XCTAssertNil(finger(r.host.view), "there is nothing to read under a finger")
        XCTAssertFalse(try XCTUnwrap(r.elements.first).traits.contains(.adjustable))
    }

    /// An exercise of the body alone has no weights to draw, and nothing is said of it.
    func testTheBodyAloneHasNoPicture() throws {
        for file in ["lift-body", "lift-held"] {
            let (_, r) = try numbers(file)
            XCTAssertFalse(r.labels.contains { $0.hasPrefix("Week by week") || $0.hasPrefix("You choose") }, "\(file): \(r.labels)")
            XCTAssertNil(finger(r.host.view), file)
        }
    }

    /// At every size of the words and on the narrowest phone they stand beside each other or give way, never over the edge.
    func testTheClimbFits() throws {
        for (width, size) in [(288, TextSize.large), (288, .xxLarge), (370, .xxLarge)] as [(CGFloat, TextSize)] {
            for file in ["lift", "lift-typed", "lift-kg", "lift-open"] {
                let r = try climb(file, size: size, width: width)
                for e in r.elements {
                    XCTAssertGreaterThanOrEqual(e.frame.minX, -0.5, "\(file) \(width) \(size): \(e)")
                    XCTAssertLessThanOrEqual(e.frame.maxX, width + 0.5, "\(file) \(width) \(size): \(e)")
                }
            }
        }
    }

    // MARK: An exercise's numbers

    /// The numbers of an exercise over their foot, on a desk that is asked as the screen asks it and answered with the page's files.
    @MainActor
    final class Numbers: ObservableObject {
        @Published var desk = ProgrammeDesk(place: .plan(week: nil, day: nil), seed: "s", logs: 1)
        var now = Date(timeIntervalSince1970: 1000)
        var told: [String] = []
        /// What the page was asked and has not answered.
        var asked: [(Intent, ProgrammeDesk.Source)] = []

        init(_ file: String) throws {
            take(desk.shown())
            try answer("plan", "plan")
            take(desk.press(.lift(try ProgrammeViewTests.lift(file).key), now: now))
            try answer("lift", file)
        }

        func take(_ orders: [ProgrammeDesk.Order]) {
            for o in orders {
                if case .ask(let i, let source) = o { asked.append((i, source)) } else { told.append("\(o)") }
            }
        }

        func answer(_ what: String, _ file: String, say: String? = nil) throws {
            let source = try XCTUnwrap(asked.last { if case .read = $0.1 { return true } else { return false } }).1
            asked = []
            now += 2
            var json = try ProgrammeViewTests.json(file)
            if let say, case .object(var o) = json { o["say"] = .string(say); json = .object(o) }
            take(desk.answered(source, .ok(.object(["ok": true, what: json])), now: now))
        }

        var actions: ProgrammeLiftActions {
            ProgrammeLiftActions(step: { [unowned self] f, way in told.append("step \(f) \(way)"); take(desk.step(f, way, now: now + 1)) },
                                 type: { [unowned self] text, f in told.append("type \(f) \(text)"); take(desk.type(text, f)) },
                                 answer: { [unowned self] v, id in told.append("answer \(id) \(v)"); take(desk.answer(v, id, now: now + 1)) },
                                 tap: { [unowned self] tap in told.append("tap \(tap)") },
                                 save: { [unowned self] in told.append("save") })
        }

        func news() -> [String] { defer { told = [] }; return told }
    }

    private struct Shown: View {
        @ObservedObject var numbers: Numbers
        var place: CGFloat?
        @State private var editing: String?
        @State private var asked = LogFormWish()
        var body: some View {
            if let lift = numbers.desk.lift, let read = lift.read, let plan = numbers.desk.plan {
                VStack(spacing: 0) {
                    ProgrammeLiftFields(lift: lift, read: read, plan: plan, place: place, keys: keys, actions: numbers.actions)
                    ProgrammeLiftFoot(lift: lift, read: read, saving: false, actions: numbers.actions)
                }
            }
        }
        private var keys: LogFormKeys {
            LogFormKeys(editing: editing, asked: asked, ask: { asked.ask($0) }, began: { editing = $0; asked.met() }, ended: { if editing == $0 { editing = nil } },
                        type: { text, id in ProgrammeDesk.Field(rawValue: id).map { numbers.actions.type(text, $0) } })
        }
    }

    private func numbers(_ file: String, lime: Bool = false, size: TextSize = .large, width: CGFloat = 376, place: CGFloat? = nil) throws -> (Numbers, GlassRig) {
        let n = try Numbers(file)
        return (n, rig(Shown(numbers: n, place: place), try ProgressViewTests.theme(lime, size), CGSize(width: width, height: 900)))
    }

    func testAnExercisesNumbers() throws {
        let (n, r) = try numbers("lift")
        XCTAssertEqual(r.fields, ["Weight, lb", "Sets", "Reps"])
        XCTAssertEqual(["Weight, lb", "Sets", "Reps"].map(r.value), ["185", "4", "6"])
        XCTAssertEqual(r.labels.filter { !$0.contains(", lb") && !["Sets", "Reps"].contains($0) },
                       ["5 lb less", "5 lb more", "1 set less", "1 set more", "1 rep less", "1 rep more", "Stop with 2 more possible", "Week by week, 185 lb in week 3, 225 lb by week 11", Self.foot, "Save"])
        XCTAssertFalse(r.labels.contains("For how long"), "nothing is typed: nothing is asked")
        XCTAssertEqual(r.element("Save")?.traits.contains(.notEnabled), true)
        r.press("5 lb more")
        XCTAssertEqual(n.news(), ["step load 1"])
        XCTAssertEqual(r.value("Weight, lb"), "190", "at once, whatever the page says of it")
        XCTAssertEqual(n.asked.map(\.0), [.programmeRead(what: "lift", key: "3/Push/Bench Press", fields: ["load": "190"], text: nil)])
        XCTAssertEqual(r.element("Save")?.traits.contains(.notEnabled), false, "it can be saved before the page has said a word")
        r.press("1 set more")
        r.press("1 rep less")
        XCTAssertEqual(n.news(), ["step sets 1", "step count -1"])
        XCTAssertEqual(["Sets", "Reps"].map(r.value), ["5", "5"])
        r.press("Save")
        XCTAssertEqual(n.news(), ["save"])
    }

    /// What is asked once something is typed, and what the change will do.
    func testWhatIsAskedOfAChange() throws {
        let (n, r) = try numbers("lift")
        r.press("5 lb more")
        try n.answer("lift", "lift-typed")
        r.settle()
        XCTAssertTrue(r.labels.contains("5 sets of 5 at 195 lb from week 3 on, up to 230 lb by week 11. Weeks 9 to 11 have 5 sets of 4. Lighter weeks keep their own sets and reps."), "\(r.labels)")
        let sides = r.views(UISegmentedControl.self)
        XCTAssertEqual(sides.map(\.accessibilityLabel), ["For how long", "Which weeks get 5 sets of 5"])
        XCTAssertEqual(sides.map { c in (0..<c.numberOfSegments).map { c.titleForSegment(at: $0) ?? "" } }, [["From week 3 on", "Only week 3"], ["Those with 4 sets of 6", "All but lighter weeks"]])
        XCTAssertEqual(sides.map(\.selectedSegmentIndex), [0, 0])
        _ = n.news()
        ProgressViewTests.choose(1, sides[0])
        r.settle()
        XCTAssertEqual(n.news(), ["answer for only"])
        XCTAssertEqual(r.views(UISegmentedControl.self).first?.selectedSegmentIndex, 1)
    }

    /// An answer is never cut, whatever the phone and the size of the words.
    func testNoAnswerIsCut() throws {
        for (width, size) in [(376, .large), (294, .large), (376, .xxLarge), (294, .xxLarge)] as [(CGFloat, TextSize)] {
            for file in ["lift-typed", "lift-flat"] {
                let (n, r) = try numbers(file, size: size, width: width)
                n.take(n.desk.type("105", .load))
                try n.answer("lift", file)
                r.settle()
                let sides = r.views(UISegmentedControl.self)
                XCTAssertEqual(sides.count, 2)
                XCTAssertEqual(sides.flatMap(Self.cut), [], "\(file) \(width) \(size)")
            }
        }
    }

    private static func words(_ c: UISegmentedControl) -> [String] { (0..<c.numberOfSegments).map { c.titleForSegment(at: $0) ?? "" } }
    /// The segments' words that do not stand in their half.
    private static func cut(_ c: UISegmentedControl) -> [String] {
        func labels(_ v: UIView) -> [UILabel] { (v as? UILabel).map { [$0] } ?? v.subviews.flatMap(labels) }
        let all = labels(c)
        XCTAssertGreaterThanOrEqual(all.count, c.numberOfSegments, "it can read them")
        return all.filter { $0.intrinsicContentSize.width > $0.bounds.width + 0.5 }.compactMap(\.text)
    }

    /// Where the words are too long even at their smallest, the page's shorter ones stand; the whole ones again where there is room.
    func testAnAnswerInFewerWords() throws {
        let choices = [ProgressSegments.Choice(id: "a", title: "Those with 4 sets of 12, 10, 8 and 6", short: "Those like this one"), .init(id: "b", title: "All but lighter weeks", short: "All but lighter")]
        let host = UIHostingController(rootView: ProgressSegments(choices: choices, chosen: "b", label: "Which weeks") { _ in })
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 268, height: 200))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil }
        func find(_ v: UIView) -> UISegmentedControl? { (v as? UISegmentedControl) ?? v.subviews.lazy.compactMap(find).first }
        for (width, whole) in [(268, false), (402, true), (268, false)] as [(CGFloat, Bool)] {
            window.frame.size.width = width
            for _ in 0..<5 { host.view.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.03)) }
            let c = try XCTUnwrap(find(host.view))
            XCTAssertEqual(Self.words(c), choices.map { whole ? $0.title : $0.short ?? "" }, "\(width)")
            XCTAssertEqual(Self.cut(c), [], "\(width)")
            XCTAssertEqual(c.selectedSegmentIndex, 1)
        }
    }

    func testTheEffortIsALineThatOpens() throws {
        let (n, r) = try numbers("lift")
        XCTAssertNil(r.element("4 or more"))
        r.press("Stop with 2 more possible")
        XCTAssertTrue(r.labels.contains("How many more reps should you have left?"))
        XCTAssertEqual(r.element("2")?.traits.contains(.selected), true)
        r.press("4 or more")
        XCTAssertEqual(n.news(), ["answer effort 6"])
        XCTAssertNil(r.element("4 or more"), "answered: it is a line again")
        // nobody asks of a hold
        XCTAssertFalse(try numbers("lift-held").1.labels.contains { $0.hasPrefix("Stop") || $0.hasPrefix("How many") })
    }

    func testAHoldABodyAndASpan() throws {
        let held = try numbers("lift-held").1
        XCTAssertEqual(held.fields, ["Weight, lb", "Sets", "Seconds"])
        XCTAssertEqual(held.value("Weight, lb"), "Body weight")
        XCTAssertEqual(held.labels.filter { $0.contains("second") }, ["5 seconds less", "5 seconds more"])
        // a span is read, not typed over
        let (n, span) = try numbers("lift-span")
        XCTAssertEqual(span.fields, ["Weight, lb", "Sets"])
        XCTAssertTrue(span.labels.contains("12 to 15 reps"), "\(span.labels)")
        XCTAssertFalse(span.labels.contains("1 rep more"))
        let why = "Your coach set these reps."
        XCTAssertTrue(span.labels.contains(why), "\(span.labels)")
        span.press("1 set more")
        XCTAssertEqual(n.news(), ["step sets 1"])
        XCTAssertFalse(span.labels.contains(why), "its place is the change's")
    }

    /// What cannot be is said in the sentence's place, and its field has a red ring.
    func testWhatCannotBe() throws {
        let (n, r) = try numbers("lift")
        r.type("0", into: "Sets")
        XCTAssertEqual(r.editing, "Sets")
        try n.answer("lift", "lift-bad")
        r.leave()
        XCTAssertTrue(r.labels.contains("From 1 to 20 sets."), "\(r.labels)")
        XCTAssertEqual(r.element("Save")?.traits.contains(.notEnabled), true)
        let red = ProgressPaint(try ProgressViewTests.theme(false)).red.resolve(in: EnvironmentValues())
        let ink = Int((red.red * 255).rounded()) << 16 | Int((red.green * 255).rounded()) << 8 | Int((red.blue * 255).rounded())
        let sets = try XCTUnwrap(r.field("Sets")), at = sets.convert(sets.bounds, to: nil).insetBy(dx: -8, dy: -14)
        XCTAssertTrue(r.shot().colours(at).contains(ink))
        let reps = try XCTUnwrap(r.field("Reps"))
        XCTAssertFalse(r.shot().colours(reps.convert(reps.bounds, to: nil)).contains(ink))
    }

    func testWhatTheCoachHad() throws {
        let (n, r) = try numbers("lift-coach")
        XCTAssertTrue(r.labels.contains("The coach had 3 sets of 10, 95 lb."))
        r.press("Take the coach\u{2019}s")
        XCTAssertEqual(n.news().count, 1)
        r.press("1 set more")
        XCTAssertFalse(r.labels.contains("The coach had 3 sets of 10, 95 lb."), "with a change typed its place is the questions'")
    }

    /// A week gone by is read: its numbers as they were, where a change begins, and the way there.
    func testAWeekGoneBy() throws {
        let (n, r) = try numbers("lift-gone")
        XCTAssertEqual(r.fields, [])
        XCTAssertEqual(r.labels, ["180 lb, 4 sets of 6", "Week by week, 180 lb in week 2, 225 lb by week 11", Self.foot, "Week 2 is over. A change starts in week 3.", "Change it from week 3 on"])
        r.press("Change it from week 3 on")
        XCTAssertEqual(n.news().count, 1)
    }

    /// The picture takes what the rest leaves: nothing over it moves when a question comes, and the whole keeps its height.
    func testNothingOverThePictureMoves() throws {
        let (n, r) = try numbers("lift", place: 520)
        func top(_ label: String) throws -> CGFloat { try XCTUnwrap(r.elements.first { $0.label.hasPrefix(label) }, "no \(label) in \(r.labels)").frame.minY }
        func high() throws -> CGFloat { try XCTUnwrap(r.elements.first { $0.label.hasPrefix("Week by week") }).frame.height }
        let was = try (top("Week by week"), top("Save"), high())
        r.press("5 lb more")
        try n.answer("lift", "lift-typed", say: "5 sets of 5 at 195 lb from week 3 on, up to 230 lb by week 11.")   // of two lines: the sheet gives a longer one its room
        r.settle()
        XCTAssertEqual(try top("Week by week"), was.0, accuracy: 0.5)
        XCTAssertEqual(try top("Save"), was.1, accuracy: 0.5)
        XCTAssertLessThan(try high(), was.2 - 60)
        XCTAssertGreaterThanOrEqual(try high(), 84 + 24)
        // the answers of the effort take from it as well
        r.press("Stop with 2 more possible")
        XCTAssertEqual(try top("Save"), was.1, accuracy: 60, "with everything open at once it may be higher than its place")
    }

    /// Whatever stands there, at every size of the words and on every phone: each thing to press has its 44 points, and
    /// nothing goes over an edge.
    func testTheNumbersFitAndCanBePressed() throws {
        for (width, size) in [(376, TextSize.large), (376, .xxLarge), (349, .large), (294, .large), (294, .xxLarge)] as [(CGFloat, TextSize)] {
            for file in ["lift", "lift-typed", "lift-held", "lift-open", "lift-span", "lift-kg", "lift-swap", "lift-gone", "lift-coach"] {
                let (n, r) = try numbers(file, size: size, width: width)
                if file == "lift-typed" { n.take(n.desk.type("1", .load)); try n.answer("lift", file); r.settle() }
                try fits(r, width, "\(file) \(width) \(size)")
            }
        }
    }

    // MARK: The list

    /// The list over the programme, or whatever `open` brings, on the same desk.
    private struct Listed: View {
        @ObservedObject var numbers: Numbers
        var body: some View {
            if let list = numbers.desk.list {
                ProgrammeChoiceView(list: list, look: { [n = numbers] text in n.told.append("look \(text)"); n.take(n.desk.look(text)) },
                                    pick: { [n = numbers] id in n.told.append("pick \(id)") }, close: { [n = numbers] in n.told.append("close") })
            }
        }
    }

    private func list(_ file: String, lime: Bool = false, size: TextSize = .large, width: CGFloat = 402) throws -> (Numbers, GlassRig) {
        let n = try Numbers("lift"), key = try XCTUnwrap(Self.json(file)["key"]?.string)
        n.take(n.desk.press(.tap(.page(key)), now: n.now))
        try n.answer("choose", file)
        return (n, rig(Listed(numbers: n).environment(\.workoutUnscrolled, true), try ProgressViewTests.theme(lime, size), CGSize(width: width, height: 1400)))
    }

    private static let search = "Name, muscle or equipment"

    func testTheListToChooseFrom() throws {
        let (n, r) = try list("choose")
        XCTAssertEqual(r.fields, [Self.search])
        XCTAssertNil(r.editing, "the list first: the keys come when they are asked for")
        XCTAssertEqual(r.labels.filter { $0 != Self.search }.prefix(11), ["Cancel", "Instead of Overhead Press", "Chest", "Back", "Shoulders", "Legs", "Arms", "Core", "Works the same muscles",
                                                                         "Arnold Press, Shoulders (dumbbells), 35 lb last time", "Seated DB Shoulder Press, Shoulders, triceps (dumbbells, bench), New for you"])
        XCTAssertTrue(r.labels.contains("Plank, Abs, sides, 45 s last time"), "\(r.labels)")
        r.press("Arnold Press, Shoulders (dumbbells), 35 lb last time")
        r.press("Cancel")
        XCTAssertEqual(n.news(), ["pick Arnold Press", "close"])
    }

    /// A word to look by is typed for the owner, and pressed again it is taken back.
    func testLookingForOne() throws {
        let (n, r) = try list("choose")
        r.press("Chest")
        XCTAssertEqual(n.news(), ["look Chest"])
        XCTAssertEqual(r.element("Chest")?.traits.contains(.selected), true)
        XCTAssertEqual(r.field(Self.search)?.text, "Chest")
        r.press("Chest")
        XCTAssertEqual(n.news(), ["look "])
        XCTAssertNil(r.element("Clear the search"))
        r.type("ben", into: Self.search)
        XCTAssertEqual(n.news(), ["look b", "look be", "look ben"])
        r.press("Clear the search")
        XCTAssertEqual(n.news(), ["look "])
    }

    func testWhatIsFound() throws {
        let found = try list("choose-found")
        let bench = try XCTUnwrap(found.1.elements.first { $0.label.hasPrefix("Bench Press,") })
        XCTAssertEqual(bench.label, "Bench Press, Chest, front shoulders (barbell, bench), On this day")
        XCTAssertTrue(bench.traits.contains(.notEnabled))
        found.1.press("Make \u{201c}press\u{201d} your own exercise")
        XCTAssertEqual(found.0.news(), ["pick press"])
        let none = try list("choose-none")
        XCTAssertTrue(none.1.labels.contains("Nothing called \u{201c}qqq\u{201d}."))
        none.1.press("Make \u{201c}qqq\u{201d} your own exercise")
        XCTAssertEqual(none.0.news(), ["pick qqq"])
    }

    func testTheListFitsAndCanBePressed() throws {
        for (width, size) in [(402, TextSize.large), (402, .xxLarge), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
            for file in ["choose", "choose-log", "choose-found", "choose-none"] {
                let (_, r) = try list(file, size: size, width: width), field = try XCTUnwrap(r.field(Self.search)), hint = try XCTUnwrap(field.attributedPlaceholder)
                // on its one line whole, in other words where the first ones are too long for it
                XCTAssertLessThanOrEqual(hint.size().width, field.placeholderRect(forBounds: field.bounds).width + 0.5, "\(width) \(size)")
                XCTAssertEqual(hint.string, width == 320 && size == .xxLarge ? "Name or muscle" : Self.search, "\(width) \(size)")
                try fits(r, width, "\(file) \(width) \(size)")
            }
        }
    }

    /// Nothing over an edge, and 44 points for whatever is pressed.
    private func fits(_ r: GlassRig, _ width: CGFloat, _ of: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertGreaterThan(r.elements.count, 1, of, file: file, line: line)
        for e in r.elements {
            // a view of UIKit's (a field, a menu's button) says where it is by itself, not to VoiceOver in this process
            let at = (e.object as? UIView).map { $0.convert($0.bounds, to: nil) } ?? e.frame
            XCTAssertGreaterThanOrEqual(at.minX, -0.5, "\(of): \(e)", file: file, line: line)
            XCTAssertLessThanOrEqual(at.maxX, width + 0.5, "\(of): \(e)", file: file, line: line)
            guard e.traits.contains(.button) || e.isField else { continue }
            XCTAssertGreaterThanOrEqual(at.height, 43.5, "\(of): \(e)", file: file, line: line)
            // two numbers side by side on the narrowest iPhone, each between its two buttons: their fields are 32 wide there
            XCTAssertGreaterThanOrEqual(at.width, e.isField ? 32 : 43.5, "\(of): \(e)", file: file, line: line)
        }
        rigs.removeAll { $0 === r }
        r.close()
    }

    // MARK: A workout that is filed

    @MainActor
    private final class Filed: ObservableObject {
        @Published var desk: ProgrammeDesk
        var told: [ProgrammeDesk.Press] = []
        let now = Date(timeIntervalSince1970: 1000)

        init(_ file: String) throws {
            let json = try ProgrammeViewTests.json(file)
            desk = ProgrammeDesk(place: .log(try XCTUnwrap(json["key"]?.string)), seed: "s", logs: 1)
            guard case .ask(_, let source)? = desk.shown().last else { XCTFail("no read"); return }
            _ = desk.answered(source, .ok(.object(["ok": true, "log": json])), now: now)
        }
    }

    private func filed(_ lime: Bool = false, size: TextSize = .large, width: CGFloat = 402, _ change: (inout [String: JSONValue]) -> Void = { _ in }) throws -> (Told, GlassRig) {
        var o = try XCTUnwrap(Self.json("log").object)
        change(&o)
        let told = Told()
        return (told, rig(ProgrammeLogView(log: try ProgrammeLog(json: .object(o))) { told.presses.append($0) }, try ProgressViewTests.theme(lime, size), CGSize(width: width, height: 900)))
    }

    private final class Told { var presses: [ProgrammeDesk.Press] = [] }

    func testAWorkoutThatIsFiled() throws {
        let (told, r) = try filed()
        XCTAssertEqual(r.labels, ["Tuesday, October 6, 7 sets, 4,345 lb lifted", "Tap a set to put it right. Your records and your working weights follow.",
                                  "Bench Press", "Bench Press, more", "Set 1, 185 lb, 6 reps, 3 more possible", "Set 2, 185 lb, 6 reps, 2 more possible", "Set 3, 185 lb, 5 reps, to the limit", "Add a set of Bench Press"]
                       + Array(r.labels.dropFirst(8)))
        XCTAssertEqual(r.labels.last, "Add an exercise")
        r.press("Set 3, 185 lb, 5 reps, to the limit")
        r.press("Add a set of Bench Press")
        r.press("Add an exercise")
        XCTAssertEqual(told.presses, [.set(lift: 0, set: 2), .set(lift: 0, set: 3), .tap(.page("log:1791280800000:2026-10-06"))])
        let more = try XCTUnwrap(r.views(UIButton.self).first { $0.accessibilityLabel == "Bench Press, more" })
        XCTAssertEqual(more.menu?.children.map(\.title), ["This was another exercise", "Take it out of this workout"])
    }

    /// Every field of the workout has one width, so that the sets stand under each other from one exercise to the next.
    func testItsFieldsHaveOneWidth() throws {
        for (width, columns) in [(402, 4), (320, 4)] as [(CGFloat, Int)] {
            let (_, r) = try filed(width: width)
            let fields = r.elements.filter { $0.label.hasPrefix("Set ") || $0.label.hasPrefix("Add a set") }
            XCTAssertEqual(Set(fields.map { $0.frame.width.rounded() }).count, 1, "\(fields)")
            XCTAssertEqual(Set(fields.map { $0.frame.minX.rounded() }).count, columns, "\(fields)")
        }
    }

    func testAWorkoutWithManySets() throws {
        for (width, size) in [(402, TextSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
            let (_, r) = try filed(size: size, width: width) { o in
                var lifts = o["lifts"]?.array ?? [], bench = lifts[0].object ?? [:]
                bench["sets"] = .array((1...9).map { n in
                    var s = bench["sets"]?.array?.first?.object ?? [:]
                    (s["n"], s["lines"]) = (.number(Double(n)), .array([.string("102.5 kg"), .string("12 reps")]))
                    s["spoken"] = .string("Set \(n)")
                    return .object(s)
                })
                lifts[0] = .object(bench)
                o["lifts"] = .array(lifts)
            }
            XCTAssertEqual(r.labels.filter { $0.hasPrefix("Set ") && !$0.contains(",") }.count, 9)
            try fits(r, width, "\(width) \(size)")
        }
    }

    // MARK: Its set's sheet

    private struct SetShown: View {
        @ObservedObject var filed: Filed
        let room: WorkoutNumbersView.Room
        var body: some View {
            if let set = filed.desk.set {
                ProgrammeSetView(room: room, set: set, saving: false, actions: WorkoutSheetActions(
                    step: { [f = filed] in _ = f.desk.step($0 == .load ? .load : .count, $1, now: f.now + 60) }, type: { [f = filed] in _ = f.desk.type($0, $1 == .load ? .load : .count) },
                    choose: { [f = filed] in _ = f.desk.answer($0, "effort", now: f.now + 60) }, save: { [f = filed] in f.told.append(.save) }, close: { [f = filed] in f.told.append(.close) }, remove: { [f = filed] in f.told.append(.less) }))
            }
        }
    }

    private func set(_ lift: Int, _ n: Int, lime: Bool = false) throws -> (Filed, GlassRig) {
        let f = try Filed("log"), t = try ProgressViewTests.theme(lime)
        _ = f.desk.press(.set(lift: lift, set: n), now: f.now)
        return (f, rig(SetShown(filed: f, room: .init(tokens: t.tokens, paper: t.paper, dynTypeOn: true)).environment(\.workoutUnscrolled, true), t, CGSize(width: 402, height: 700)))
    }

    func testASetsSheet() throws {
        let (f, r) = try set(0, 2)
        XCTAssertTrue(Set(["Cancel", "Set 3", "Bench Press", "How many more could you have done?", "Save", "Remove this set"]).isSubset(of: r.labels), "\(r.labels)")
        XCTAssertEqual(["Weight, lb", "Reps"].map(r.value), ["185", "5"])
        XCTAssertEqual(r.element("None")?.traits.contains(.selected), true)
        r.press("1 rep more")
        r.press("1")
        XCTAssertEqual(r.value("Reps"), "6")
        XCTAssertEqual(r.element("1")?.traits.contains(.selected), true)
        r.press("Save")
        r.press("Remove this set")
        r.press("Cancel")
        XCTAssertEqual(f.told, [.save, .less, .close])
    }

    func testOneMoreSetsSheet() throws {
        let (f, r) = try set(0, 3)
        XCTAssertTrue(r.labels.contains("Set 4"), "\(r.labels)")
        XCTAssertNil(r.element("Remove this set"), "it is not filed yet")
        r.press("Save")
        XCTAssertEqual(f.told, [.save])
    }

    // MARK: A day with nothing on it

    private func start(on: [String], lime: Bool = false, size: TextSize = .large, width: CGFloat = 402) throws -> (Told, GlassRig) {
        let plan = try ProgrammePlan(json: Self.json("plan")), told = Told()
        return (told, rig(ProgrammeStartView(start: try XCTUnwrap(plan.empty["Arms"]), day: "Arms", name: "Arms", on: on, week: 3) { told.presses.append($0) },
                          try ProgressViewTests.theme(lime, size), CGSize(width: width, height: 900)))
    }

    func testAnEmptyDay() throws {
        let (told, r) = try start(on: ["Close Grip Bench Press", "Barbell Curl", "Skull Crushers"])
        XCTAssertEqual(r.labels, ["Nothing on Arms yet.", "Tick what you want on it.", "Choose others", "Close Grip Bench Press, Your load, 3 sets of 6", "Barbell Curl, Your load, 3 sets of 10", "Skull Crushers, Your load, 3 sets of 10", "Hammer Curl, Your load, 3 sets of 10",
                                  "Cable Crunch, Your load, 3 sets of 10", "Ask the Coach to build it"])
        XCTAssertEqual(r.elements.filter { $0.traits.contains(.selected) }.count, 3)
        r.press("Hammer Curl, Your load, 3 sets of 10")
        r.press("Choose others")
        r.press("Ask the Coach to build it")
        XCTAssertEqual(told.presses, [.tick(day: "Arms", name: "Hammer Curl"), .tap(.page("add:3/Arms")), .tap(.open("coach:Arms", args: nil))])
        XCTAssertEqual([0, 1, 5].map { ProgrammeStartView.title($0, "Arms") }, ["Put them on Arms", "Put it on Arms", "Put these 5 on Arms"])
    }

    func testAnEmptyDayFits() throws {
        for (width, size) in [(402, TextSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
            try fits(try start(on: ["Barbell Curl"], size: size, width: width).1, width, "\(width) \(size)")
        }
    }

    // MARK: The weeks as bars

    func testTheWeekUnderAFinger() {
        // twelve weeks over 368 points: each has 30.67 of them
        XCTAssertEqual([0, 30, 31, 200, 367].map { ProgrammeWeeks.week(at: $0, of: 12, width: 368) }, [1, 1, 2, 7, 12])
        XCTAssertEqual([-40, 900].map { ProgrammeWeeks.week(at: $0, of: 12, width: 368) }, [1, 12], "past the ends the last one there")
        XCTAssertEqual(ProgrammeWeeks.week(at: 0, of: 1, width: 368), 1)
    }

    /// Every number while there is room; else some, and always the one on the glass and the one it is.
    func testTheNumbersUnderTheBars() {
        XCTAssertEqual(ProgrammeWeeks.numbered(12, step: 30, least: 19, always: [3, 3]), Array(1...12))
        XCTAssertEqual(ProgrammeWeeks.numbered(12, step: 15, least: 19, always: [3, 8]), [1, 3, 5, 8, 11], "7 and 9 would touch the 8")
        XCTAssertEqual(ProgrammeWeeks.numbered(24, step: 15, least: 19, always: [24, 2]).suffix(3), [19, 21, 24])
        XCTAssertEqual(ProgrammeWeeks.numbered(1, step: 300, least: 19, always: [1, 1]), [1])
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
            for file in ["lift", "lift-typed", "lift-flat", "lift-span", "lift-swap", "lift-open", "lift-kg", "lift-gone"] { try shoot(climb(file, lime: lime), "\(room)-climb-\(file)") }
            try shoot(climb("lift-typed", finger: 9, lime: lime), "\(room)-climb-finger")
            try shoot(climb("lift-typed", finger: 9, lime: lime, size: .xxLarge, width: 288), "\(room)-climb-finger-320xl")
            try shoot(climb("lift", lime: lime, size: .xxLarge, width: 288), "\(room)-climb-320xl")
        }
    }

    func testPicturesOfTheNumbers() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            let room = lime ? "lime" : "heavyweight"
            for file in ["lift", "lift-typed", "lift-flat", "lift-held", "lift-open", "lift-span", "lift-kg", "lift-swap", "lift-gone", "lift-coach", "lift-bad"] {
                for (width, size, tag) in [(376, TextSize.large, "402"), (294, .large, "320"), (294, .xxLarge, "320xl")] as [(CGFloat, TextSize, String)] {
                    if tag != "402", !["lift-typed", "lift-span"].contains(file) { continue }
                    let (n, r) = try numbers(file, lime: lime, size: size, width: width, place: tag == "402" ? 540 : nil)
                    if ["lift-typed", "lift-flat", "lift-kg", "lift-swap", "lift-open", "lift-bad"].contains(file) { n.take(n.desk.type("1", .load)); try n.answer("lift", file); n.take(n.desk.type(n.desk.lift?.read?.edit?.load.text ?? "", .load)); r.settle() }
                    try shoot(r, "\(room)-numbers-\(file)-\(tag)")
                }
            }
            let (_, open) = try numbers("lift", lime: lime, place: 540)
            open.press("Stop with 2 more possible")
            try shoot(open, "\(room)-numbers-effort")
        }
    }

    func testPicturesOfTheRest() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            let room = lime ? "lime" : "heavyweight"
            for file in ["choose", "choose-found", "choose-none", "choose-log"] { try shoot(list(file, lime: lime).1, "\(room)-\(file)") }
            try shoot(list("choose", lime: lime, size: .xxLarge, width: 320).1, "\(room)-choose-320xl")
            try shoot(filed(lime).1, "\(room)-log")
            try shoot(filed(lime, size: .xxLarge, width: 320).1, "\(room)-log-320xl")
            try shoot(set(0, 2, lime: lime).1, "\(room)-set")
            try shoot(set(0, 3, lime: lime).1, "\(room)-set-more")
            try shoot(start(on: ["Close Grip Bench Press", "Barbell Curl", "Skull Crushers"], lime: lime).1, "\(room)-start")
            try shoot(start(on: ["Barbell Curl"], lime: lime, size: .xxLarge, width: 320).1, "\(room)-start-320xl")
        }
    }
}
#endif
