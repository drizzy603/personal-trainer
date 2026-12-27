#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The forms of the native Log (build 67) in a window: every kind of field typed in by its own delegate, as the keys do it,
/// what each tells, what is said and shown when something is wrong, what a new model or a new description leaves standing,
/// the sizes a finger needs, and (with FPUI_SHOTS) every form as a picture.
@MainActor
final class LogFormViewTests: XCTestCase {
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
        // no window of a test host sees a scroll on its way: it ends where it began (UIKit's own too)
        UIView.setAnimationsEnabled(false)
    }

    private var rigs: [Rig] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    // MARK: A form in a window

    /// Does with what is typed what the store will.
    @MainActor
    final class Stage: ObservableObject {
        @Published var model: LogModel
        @Published var form: LogForm
        @Published var kept = LogKept()
        @Published var state = LogFormState()
        var told: [String] = []
        var tall: CGFloat = 0

        init(_ model: LogModel, _ form: LogForm) {
            self.model = model
            self.form = form
            state.live = form.live
            kept.open(form)
        }

        var draft: LogDraft { kept.drafts[form.key] ?? LogDraft() }

        /// The page answers no: said at `field`.
        func wrong(_ text: String, at field: String?) { state.fault = .init(field: field, text: text, n: (state.fault?.n ?? 0) + 1) }
    }

    struct Host: View {
        @ObservedObject var stage: Stage
        var unscrolled = false

        var body: some View {
            LogFormView(model: stage.model, form: stage.form, draft: stage.draft, state: stage.state, actions: LogFormActions(
                type: { value, field in stage.kept.type(value, into: field, of: stage.form.key) },
                save: { stage.told.append("save") }, cancel: { stage.told.append("cancel") }, fill: { stage.told.append("fill \($0)") },
                open: { stage.told.append("open \($0)") }, tall: { stage.tall = $0 }), unscrolled: unscrolled)
        }
    }

    @MainActor
    final class Rig {
        let stage: Stage
        let host: UIHostingController<AnyView>
        let window: UIWindow

        init(_ stage: Stage, size: DynamicTypeSize, _ glass: CGSize, whole: Bool) {
            self.stage = stage
            host = UIHostingController(rootView: AnyView(Host(stage: stage, unscrolled: whole).environment(\.dynamicTypeSize, size)))
            window = UIWindow(frame: CGRect(origin: .zero, size: glass))
            window.rootViewController = host
            window.makeKeyAndVisible()
            settle(8)
        }

        func settle(_ turns: Int = 6) {
            for _ in 0..<turns {
                host.view.setNeedsLayout()
                host.view.layoutIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.03))
            }
        }

        func close() {
            window.isHidden = true
            window.rootViewController = nil
        }

        func views<V: UIView>(_ type: V.Type) -> [V] {
            func walk(_ v: UIView) -> [V] { ((v as? V).map { [$0] } ?? []) + v.subviews.flatMap(walk) }
            return walk(host.view)
        }

        /// The labels of what is typed in, from the top down.
        var fields: [String] {
            (views(UITextField.self) as [UIView] + views(UITextView.self)).sorted { a, b in
                let p = a.convert(CGPoint.zero, to: nil), q = b.convert(CGPoint.zero, to: nil)
                return abs(p.y - q.y) > 4 ? p.y < q.y : p.x < q.x
            }.map { $0.accessibilityLabel ?? "" }
        }

        func field(_ label: String, file: StaticString = #filePath, line: UInt = #line) -> UITextField? {
            let f = views(UITextField.self).first { $0.accessibilityLabel == label }
            if f == nil { XCTFail("no field \(label) in \(fields)", file: file, line: line) }
            return f
        }

        func words(_ label: String, file: StaticString = #filePath, line: UInt = #line) -> UITextView? {
            let f = views(UITextView.self).first { $0.accessibilityLabel == label }
            if f == nil { XCTFail("no words \(label) in \(fields)", file: file, line: line) }
            return f
        }

        /// The label of the field with the keys.
        var editing: String? { (views(UITextField.self).first { $0.isFirstResponder } as UIView? ?? views(UITextView.self).first { $0.isFirstResponder })?.accessibilityLabel }

        /// Every key of `text` at the end of a field, as UIKit asks for it.
        func type(_ text: String, into label: String, file: StaticString = #filePath, line: UInt = #line) {
            if let v = views(UITextView.self).first(where: { $0.accessibilityLabel == label }) {
                if !v.isFirstResponder { v.becomeFirstResponder(); settle(2) }
                for c in text {
                    let end = NSRange(location: (v.text as NSString).length, length: 0)
                    guard v.delegate?.textView?(v, shouldChangeTextIn: end, replacementText: String(c)) != false else { continue }
                    v.text += String(c)
                    v.delegate?.textViewDidChange?(v)
                }
            } else if let f = field(label, file: file, line: line) {
                if !f.isFirstResponder { f.becomeFirstResponder(); settle(2) }
                for c in text {
                    let end = NSRange(location: ((f.text ?? "") as NSString).length, length: 0)
                    guard f.delegate?.textField?(f, shouldChangeCharactersIn: end, replacementString: String(c)) != false else { continue }
                    f.text = (f.text ?? "") + String(c)
                    CoachHomeViewTests.send(.editingChanged, from: f)
                }
            }
            settle(3)
        }

        func empty(_ label: String) {
            guard let f = field(label) else { return }
            if !f.isFirstResponder { f.becomeFirstResponder(); settle(2) }
            f.text = ""
            CoachHomeViewTests.send(.editingChanged, from: f)
            settle(2)
        }

        func leave() {
            host.view.endEditing(true)
            settle()
        }

        var elements: [CoachHomeViewTests.AXElement] { CoachHomeViewTests.walk(host.view) }
        var labels: [String] { elements.map(\.label) }
        func element(_ label: String) -> CoachHomeViewTests.AXElement? { elements.first { $0.label == label } }

        func press(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            guard let el = element(label) else { return XCTFail("no \(label) in \(labels)", file: file, line: line) }
            _ = el.object.accessibilityActivate()
            settle()
        }

        func told() -> [String] { defer { stage.told = [] }; return stage.told }
        func text(_ field: String) -> String { stage.draft[field].text }
    }

    // MARK: Fixtures

    /// A form of `Fixtures/log`: "typed/form-run" by hand, "form-run" as the page answers it.
    nonisolated static func json(_ name: String) throws -> JSONValue {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FPCoreTests/Fixtures/log/\(name).json")
        let json = try JSONText.parse(utf8: Data(contentsOf: file))
        return json["form"] ?? json
    }

    nonisolated static func form(_ name: String) throws -> LogForm { try LogForm(json: json(name)) }

    nonisolated static let typed = ["run", "weight", "activity", "crossfit", "measures"].map { "typed/form-\($0)" }
    nonisolated static let real = ["form-run", "form-run-another", "form-run-miles", "form-weight", "form-weight-first", "form-weight-kg", "form-measures",
                                   "form-activity", "form-activity-plain", "form-activity-sets", "form-activity-miles", "form-crossfit"]

    private func model(_ lime: Bool = false) throws -> LogModel { try LogScreenTests().changed("work", lime: lime) }

    /// The whole form, to read and to press.
    private func rig(_ form: LogForm, size: DynamicTypeSize = .large, _ width: CGFloat = 402, lime: Bool = false) throws -> Rig {
        let r = Rig(Stage(try model(lime), form), size: size, CGSize(width: width, height: 2600), whole: true)
        rigs.append(r)
        return r
    }

    private func rig(_ name: String, size: DynamicTypeSize = .large, _ width: CGFloat = 402, lime: Bool = false) throws -> Rig { try rig(Self.form(name), size: size, width, lime: lime) }

    /// The glass of a phone, to scroll.
    private func glass(_ name: String, _ size: CGSize = CGSize(width: 402, height: 874)) throws -> Rig {
        let r = Rig(Stage(try model(), try Self.form(name)), size: .large, size, whole: false)
        rigs.append(r)
        return r
    }

    private func form(_ fields: String) throws -> LogForm { try LogForm(json: JSONText.parse("{\"key\":\"k\",\"title\":\"T\",\"save\":\"Save\",\"fields\":[\(fields)]}")) }

    // MARK: What stands where

    func testItsParts() throws {
        func parts(_ name: String, all: Bool = false) throws -> [String] {
            try LogFormView.parts(Self.form(name).fields, all: all).map {
                switch $0 {
                case .figures(let f): return "figures " + f.map(\.id).joined(separator: "+")
                case .stepper(let f): return "stepper \(f.id)"
                case .faces(let f): return "faces \(f.id)"
                case .chips(let f): return "chips \(f.id)"
                case .moves(let f): return "moves \(f.id)"
                case .describe(let f): return "describe \(f.id)"
                case .rows(let f, let more): return "rows " + f.map(\.id).joined(separator: "+") + (more ? " …" : "")
                }
            }
        }
        XCTAssertEqual(try parts("typed/form-run"), ["figures km+time", "faces feel", "rows date+type+notes …"])
        XCTAssertEqual(try parts("typed/form-run", all: true), ["figures km+time", "faces feel", "rows date+type+notes+hr"])
        XCTAssertEqual(try parts("typed/form-weight"), ["stepper weight", "rows date"])
        XCTAssertEqual(try parts("typed/form-crossfit"), ["chips type", "stepper minutes", "describe describe", "rows f:Workout", "moves moves", "rows date+notes …"])
        XCTAssertEqual(try parts("typed/form-measures"), ["rows waist+chest+arms+hips+thighs+date"])
    }

    func testWhatVoiceOverMeets() throws {
        let r = try rig("typed/form-run")
        XCTAssertEqual(r.labels.filter { !$0.isEmpty }.prefix(3), ["Cancel", "Log a run", "Distance, km"], "\(r.labels)")
        XCTAssertEqual(r.element("Log a run")?.traits.contains(.header), true)
        XCTAssertEqual(r.fields, ["Distance, km", "Time", "Notes"])
        for face in ["Rough", "Hard", "Okay", "Good", "Great"] { XCTAssertEqual(r.element(face)?.traits.contains(.button), true, "\(r.labels)") }
        XCTAssertNotNil(r.element("Date, Today"), "\(r.labels)")
        XCTAssertEqual(r.element("Kind of run")?.value, "Easy", "\(r.elements)")
        XCTAssertEqual(r.labels.last, "Save run")
        XCTAssertNil(r.element("Save"), "nothing is typed: the button at the foot is enough")
        XCTAssertFalse(r.labels.contains("Distance"), "a field's name is said with it")
        XCTAssertEqual(try rig("typed/form-activity").fields.first, "Minutes", "not \"Minutes, minutes\"")
    }

    // MARK: Typing

    func testAFigureAndATime() throws {
        let r = try rig("typed/form-run")
        r.empty("Distance, km")
        r.type("6,4x5", into: "Distance, km")
        XCTAssertEqual(r.text("km"), "6,45")
        r.type("2830", into: "Time")
        XCTAssertEqual(r.text("time"), "28:30", "from the right")
        XCTAssertEqual(r.field("Time")?.text, "28:30")
        XCTAssertEqual(r.editing, "Time")
        r.stage.state.live = "4:25 per km, 65 seconds faster than your goal pace"
        r.settle()
        XCTAssertEqual(r.editing, "Time", "the line under them comes without taking the keys away")
        XCTAssertNotNil(r.element("4:25 per km, 65 seconds faster than your goal pace"), "\(r.labels)")
        r.leave()
        XCTAssertNil(r.editing)
        r.empty("Time")
        r.type("45", into: "Time")
        XCTAssertEqual(r.text("time"), "45")
        r.leave()
        XCTAssertEqual(r.text("time"), "45:00", "two digits alone are minutes, and the field says so once it is left")
        XCTAssertEqual(r.field("Time")?.text, "45:00")
    }

    func testTheKeysOfEachField() throws {
        let r = try rig("typed/form-run")
        r.press("More")
        XCTAssertEqual(r.field("Distance, km")?.keyboardType, .decimalPad)
        XCTAssertEqual(r.field("Time")?.keyboardType, .numberPad)
        XCTAssertEqual(r.field("Heart rate, per minute")?.keyboardType, .numberPad)
        for label in ["Distance, km", "Time", "Heart rate, per minute"] { XCTAssertNotNil(r.field(label)?.inputAccessoryView, "no Done over \(label)") }
        let notes = try XCTUnwrap(r.words("Notes"))
        XCTAssertEqual(notes.returnKeyType, .done)
        r.type("Along the river\n", into: "Notes")
        XCTAssertEqual(r.text("notes"), "Along the river", "Return is Done")
        XCTAssertNil(r.editing)
    }

    func testTheStepper() throws {
        let r = try rig("typed/form-weight")
        XCTAssertNotNil(r.element("The same as yesterday"))
        r.press("0.2 lb more")
        XCTAssertEqual(r.text("weight"), "180.6")
        XCTAssertEqual(r.field("Weight, lb")?.text, "180.6")
        r.press("0.2 lb less")
        r.press("0.2 lb less")
        XCTAssertEqual(r.text("weight"), "180.2")
        r.empty("Weight, lb")
        r.type("179.5", into: "Weight, lb")
        XCTAssertEqual(r.text("weight"), "179.5", "typed in the middle")
        r.press("0.2 lb more")
        XCTAssertEqual(r.text("weight"), "179.6", "the next of the scale")
        XCTAssertEqual(r.editing, "Weight, lb", "a step takes no keys away")
    }

    /// With nothing in the field there is nothing to step from: the keys come.
    func testAStepFromNothing() throws {
        let r = try rig("form-weight-first")
        r.press("0.2 lb more")
        XCTAssertEqual(r.text("weight"), "", "not the least weight there is")
        XCTAssertEqual(r.editing, "Weight, lb")
        r.type("181", into: "Weight, lb")
        r.press("0.2 lb less")
        XCTAssertEqual(r.text("weight"), "180.8")
    }

    /// The figure keeps its size and its place whatever is typed.
    func testTheStepperStandsStill() throws {
        for (width, size) in [(402, DynamicTypeSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
            let r = try rig("typed/form-weight", size: size, width)
            var seen: Set<String> = []
            for text in ["", "9", "80.4", "180.4", "688.8"] {
                r.stage.kept.type(.text(text), into: "weight", of: "weight")
                r.settle(3)
                let f = try XCTUnwrap(r.field("Weight, lb")), at = f.convert(f.bounds, to: nil)
                seen.insert("\(f.font!.pointSize) \(Int(at.midY.rounded()))")
                XCTAssertLessThanOrEqual((text as NSString).size(withAttributes: f.defaultTextAttributes).width, at.width + 0.5, "\(width) \(size) \(text)")
                let minus = try XCTUnwrap(r.element("0.2 lb less")), plus = try XCTUnwrap(r.element("0.2 lb more"))
                XCTAssertGreaterThanOrEqual(at.minX, minus.frame.maxX - 0.5, "\(width) \(size) \(text)")
                XCTAssertLessThanOrEqual(at.maxX, plus.frame.minX + 0.5, "\(width) \(size) \(text)")
            }
            XCTAssertEqual(seen.count, 1, "\(width) \(size): \(seen)")
            // as large as its room allows: UIKit makes nothing smaller that fits
            let lime = try rig("typed/form-weight", size: size, width, lime: true)
            lime.stage.kept.type(.text("688.8"), into: "weight", of: "weight")
            lime.settle()
            let f = try XCTUnwrap(lime.field("Weight, lb"))
            XCTAssertEqual(f.text, "688.8")
            XCTAssertGreaterThan(("688.8" as NSString).size(withAttributes: f.defaultTextAttributes).width, f.bounds.width - 7.5, "\(width) \(size)")
        }
    }

    func testHowItFelt() throws {
        let r = try rig("typed/form-run")
        r.press("Good")
        XCTAssertEqual(r.text("feel"), "4")
        XCTAssertEqual(r.element("Good")?.traits.contains(.selected), true)
        r.press("Hard")
        XCTAssertEqual(r.text("feel"), "2")
        r.press("Hard")
        XCTAssertEqual(r.text("feel"), "", "pressed again it is taken back")
    }

    func testChipsAndTheKindOfActivity() throws {
        let r = try rig("typed/form-activity")
        XCTAssertEqual(r.element("Pickleball")?.traits.contains(.selected), true)
        r.press("Pickleball")
        XCTAssertEqual(r.text("type"), "Pickleball", "one of them is always chosen")
        r.press("Yoga")
        XCTAssertEqual(r.text("type"), "Yoga")
        r.press("More")
        r.press("Change these fields")
        XCTAssertEqual(r.told(), ["open open(\"fields:Pickleball\", args: nil)"])
    }

    func testWordsBesideAndUnderTheirName() throws {
        let r = try rig("typed/form-activity")
        r.type("Sam from the club", into: "Partner")
        XCTAssertEqual(r.text("f:Partner"), "Sam from the club")
        let one = try XCTUnwrap(r.words("Notes")).frame.height
        r.type("A long one, with a word on the wind, a second one on the court, and a third on how it went in the end", into: "Notes")
        XCTAssertGreaterThan(try XCTUnwrap(r.words("Notes")).frame.height, one + 20, "it grows, each line in sight")
        XCTAssertEqual(r.editing, "Notes")
    }

    /// The form's name is in the middle, with Save beside it and without, and a unit ends where the other values do.
    func testWhereNameAndUnitStand() throws {
        for (width, size, lime) in [(402, .large, false), (320, .large, true), (320, .xxLarge, false)] as [(CGFloat, DynamicTypeSize, Bool)] {
            let r = try rig("typed/form-run", size: size, width, lime: lime)
            func middle(_ what: String, line: UInt = #line) throws { XCTAssertEqual(try XCTUnwrap(r.element("Log a run")).frame.midX, width / 2, accuracy: 1, "\(width) \(what)", line: line) }
            try middle("nothing typed")
            r.press("More")
            r.type("152", into: "Heart rate, per minute")
            XCTAssertNotNil(r.element("Save"))
            try middle("with Save")
            let f = try XCTUnwrap(r.field("Heart rate, per minute")), t = try ProgressViewTests.theme(lime, size == .large ? .large : .xxLarge)
            let unit = ProgressWords.width("per minute", t.uiFont(.body, 17, 400), tracking: t.tracking(em: t.rowTracking, of: 17)) + t.px(6)
            XCTAssertEqual(f.convert(f.bounds, to: nil).maxX + unit, width - 2 * t.px(16), accuracy: 3)
        }
    }

    /// A hint of two lines stands on the room its words would have.
    func testAHintHasItsRoom() throws {
        for (width, size) in [(402, DynamicTypeSize.large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
            let r = try rig("form-run", size: size, width), empty = r.stage.tall
            r.stage.kept.type(.text("Route, weather, how it went"), into: "notes", of: r.stage.form.key)
            r.settle()
            XCTAssertEqual(r.stage.tall, empty, accuracy: 1, "\(width)")
        }
    }

    func testTheDay() throws {
        let r = try rig("typed/form-run")
        XCTAssertEqual(r.element("Date, Today")?.value, "Closed", "\(r.elements)")
        r.press("Date, Today")
        XCTAssertEqual(r.element("Date, Today")?.value, "Open")
        let calendar = try XCTUnwrap(r.views(UIDatePicker.self).first)
        XCTAssertEqual(ProgressMoveView.day(calendar.date).iso, "2026-12-21")
        XCTAssertEqual(calendar.maximumDate.map { ProgressMoveView.day($0).iso }, "2026-12-21", "none ahead")
        r.stage.kept.type(.text("2026-12-20"), into: "date", of: "run")
        r.settle()
        XCTAssertNotNil(r.element("Date, Yesterday") ?? r.elements.first { $0.label.hasPrefix("Date, Sunday") }, "\(r.labels)")
        r.type("5", into: "Distance, km")
        XCTAssertTrue(r.views(UIDatePicker.self).isEmpty, "the keys take its place")
    }

    /// A day that was chosen stays the day it is, and says so the morning after: the page's word was for the day it was read on.
    func testADayOfAnotherMorning() throws {
        let r = try rig("typed/form-run")
        r.stage.kept.type(.text("2026-12-20"), into: "date", of: "run")
        r.stage.kept.type(.text("2026-12-21"), into: "date", of: "run")
        r.settle()
        XCTAssertNotNil(r.element("Date, Today"), "\(r.labels)")
        r.stage.model = try LogScreenTests().changed("work", words: [("\"today\":\"2026-12-21\"", "\"today\":\"2026-12-22\"")])
        r.settle()
        XCTAssertEqual(r.text("date"), "2026-12-21")
        XCTAssertNotNil(r.element("Date, Monday, December 21"), "\(r.labels)")
        XCTAssertNil(r.element("Date, Today"))
        // one that was left alone is saved as the day it is by then, and keeps the page's word
        let alone = try rig("typed/form-run")
        alone.stage.model = r.stage.model
        alone.settle()
        XCTAssertNotNil(alone.element("Date, Today"), "\(alone.labels)")
    }

    /// The hint of a field of words is said while the field is empty, as a figure's is.
    func testAHintIsSaid() throws {
        let r = try rig("form-run")
        guard case .text(let hint?, _)? = r.stage.form.field("notes")?.kind else { return XCTFail("no hint") }
        let notes = try XCTUnwrap(r.words("Notes"))
        XCTAssertEqual(notes.accessibilityValue, hint)
        r.type("Along the river", into: "Notes")
        XCTAssertEqual(notes.accessibilityValue, "Along the river")
    }

    /// The line under the figures has its room before its words come, and keeps it when they go: nothing under it moves.
    func testTheLineUnderTheFiguresHasItsRoom() throws {
        let run = try rig("typed/form-run"), empty = run.stage.tall, line = "4:25 per km"
        XCTAssertGreaterThan(empty, 300)
        run.stage.state.live = line
        run.settle()
        XCTAssertNotNil(run.element(line), "\(run.labels)")
        XCTAssertEqual(run.stage.tall, empty, accuracy: 1)
        let weight = try rig("typed/form-weight"), with = weight.stage.tall, said = weight.labels
        XCTAssertNotNil(weight.element("The same as yesterday"))
        weight.stage.state.live = nil
        weight.settle()
        XCTAssertEqual(weight.stage.tall, with, accuracy: 1)
        XCTAssertEqual(weight.labels, said.filter { $0 != "The same as yesterday" }, "and nothing is said in its place")
        // a form that never had one keeps no room for it
        XCTAssertLessThan(try rig("form-weight-first").stage.tall, with - 15)
    }

    func testMore() throws {
        let r = try rig("typed/form-run")
        XCTAssertFalse(r.fields.contains("Heart rate, per minute"))
        r.press("More")
        XCTAssertTrue(r.fields.contains("Heart rate, per minute"))
        XCTAssertNil(r.element("More"))
        // opened anew with something in it: it stands open
        let again = try rig("typed/form-run")
        again.stage.kept.type(.text("152"), into: "hr", of: "run")
        again.settle()
        XCTAssertEqual(again.field("Heart rate, per minute")?.text, "152")
    }

    // MARK: Movements

    func testMovements() throws {
        let r = try rig("typed/form-crossfit")
        XCTAssertEqual(r.fields.filter { $0.contains("ovement") || $0.contains(" of ") },
                       ["Movement 1", "Reps of Thruster", "Load of Thruster, lb", "Movement 2", "Reps of Pull-up", "Load of Pull-up, lb"])
        r.press("Add another")
        XCTAssertEqual(r.stage.draft["moves"].moves.count, 3)
        XCTAssertEqual(r.editing, "Movement 3", "the new one has the keys")
        r.type("b", into: "Movement 3")
        XCTAssertNotNil(r.element("Burpee"), "\(r.labels)")
        XCTAssertNotNil(r.element("Box jump"))
        XCTAssertNotNil(r.element("Wall ball"), "a word of it begins so")
        XCTAssertNil(r.element("Thruster"))
        r.press("Burpee")
        XCTAssertEqual(r.stage.draft["moves"].moves[2].name, "Burpee")
        XCTAssertEqual(r.editing, "Reps of Burpee", "on to how many")
        r.type("21-15-9", into: "Reps of Burpee")
        r.type("20,5kg", into: "Load of Burpee, lb")
        XCTAssertEqual(r.stage.draft["moves"].moves[2], LogForm.Move(name: "Burpee", reps: "21-15-9", load: "20,5"))
        r.leave()
        r.press("Take away Thruster")
        XCTAssertEqual(r.stage.draft["moves"].moves.map(\.name), ["Pull-up", "Burpee"])
        XCTAssertEqual(r.field("Reps of Burpee")?.text, "21-15-9")
        XCTAssertNil(r.editing)
        for name in ["Pull-up", "Burpee"] { r.press("Take away \(name)") }
        XCTAssertEqual(r.stage.draft["moves"].moves, [])
        XCTAssertNotNil(r.element("Add a movement"))
    }

    func testDescribeIt() throws {
        let r = try rig("typed/form-crossfit")
        r.press("Fill it in")
        XCTAssertEqual(r.told(), [], "there is nothing to read")
        r.type("Fran in 6:40, 75 lb", into: "Describe it")
        r.press("Fill it in")
        XCTAssertEqual(r.told(), ["fill Fran in 6:40, 75 lb"])
        r.stage.state.filling = true
        r.settle()
        XCTAssertNotNil(r.elements.first { $0.label.contains("Reading your words") }, "\(r.labels)")
        r.press("Cancel")
        XCTAssertEqual(r.told(), ["cancel"], "the sheet can be left meanwhile")
    }

    // MARK: Its button, and what was wrong

    func testSaveWhileSomethingIsTyped() throws {
        let r = try rig("typed/form-run")
        r.press("Save run")
        XCTAssertEqual(r.told(), ["save"])
        r.type("5", into: "Distance, km")
        XCTAssertNil(r.element("Save run"), "the keys have its place")
        r.press("Save")
        XCTAssertEqual(r.told(), ["save"])
        r.leave()
        XCTAssertNotNil(r.element("Save run"))
        r.stage.state.saving = true
        r.settle()
        r.press("Save run")
        XCTAssertEqual(r.told(), [], "once is enough")
    }

    func testWhatWasWrong() throws {
        let r = try rig("typed/form-run"), text = "Add the time as minutes and seconds, like 28:30."
        r.stage.wrong(text, at: "time")
        r.settle(10)
        XCTAssertNotNil(r.element(text), "\(r.labels)")
        XCTAssertEqual(r.editing, "Time", "its field has the keys")
        r.type("2", into: "Time")
        XCTAssertNil(r.element(text), "typed in, it is no longer said")
        r.stage.wrong(text, at: "time")
        r.settle(10)
        XCTAssertNotNil(r.element(text), "the same thing once more")
        // one behind "More" brings it
        let heart = "Heart rate is between 30 and 250."
        r.stage.wrong(heart, at: "hr")
        r.settle(12)
        XCTAssertEqual(r.editing, "Heart rate, per minute")
        XCTAssertNotNil(r.element(heart))
        // and one at no field stands over the button
        r.leave()
        r.stage.wrong("It could not be saved. Try again.", at: nil)
        r.settle()
        XCTAssertEqual(r.labels.suffix(2), ["It could not be saved. Try again.", "Save run"])
    }

    /// What was wrong at no field is on the glass while a field has the keys too: the button it stands over is gone then.
    func testAFaultAtNoFieldWhileTyping() throws {
        let r = try rig("typed/form-run"), text = "It could not be saved. Try again."
        r.type("5", into: "Distance, km")
        r.stage.wrong(text, at: nil)
        r.settle()
        XCTAssertEqual(r.editing, "Distance, km")
        XCTAssertNotNil(r.element(text), "\(r.labels)")
        // and one at a field this form has not
        r.stage.wrong("Nothing of that name.", at: "gone")
        r.settle()
        XCTAssertNotNil(r.element("Nothing of that name."), "\(r.labels)")
        XCTAssertNil(r.element(text))
        r.leave()
        XCTAssertEqual(r.labels.suffix(2), ["Nothing of that name.", "Save run"], "over the button once the keys are gone")
        XCTAssertEqual(r.labels.filter { $0 == "Nothing of that name." }.count, 1)
    }

    /// The field a fault is said at comes into sight, on a small glass too.
    func testAFaultIsBroughtIntoSight() throws {
        let r = try glass("typed/form-crossfit", CGSize(width: 375, height: 500))
        let s = try XCTUnwrap(r.views(UIScrollView.self).first { !($0 is UITextView) })
        func seen(_ v: UIView?, line: UInt = #line) throws {
            let v = try XCTUnwrap(v), at = v.convert(v.bounds, to: nil), glass = s.convert(s.bounds, to: nil)
            XCTAssertGreaterThanOrEqual(at.minY, glass.minY - 0.5, line: line)
            XCTAssertLessThanOrEqual(at.maxY, glass.maxY + 0.5, line: line)
        }
        r.stage.wrong("Say it in a few words.", at: "notes")
        r.settle(12)
        XCTAssertGreaterThan(s.contentOffset.y, 100)
        try seen(r.words("Notes"))
        XCTAssertEqual(r.editing, "Notes")
        // and back up to one of another kind
        r.stage.wrong("Between 1 and 600 minutes.", at: "minutes")
        r.settle(12)
        try seen(r.field("Minutes"))
        XCTAssertEqual(r.editing, "Minutes")
        // one that takes no keys
        r.stage.wrong("Say what you did.", at: "moves")
        r.settle(12)
        try seen(r.words("Movement 1"))
        try seen(r.field("Load of Pull-up, lb"))
    }

    // MARK: What is typed stays

    func testNothingTypedIsLost() throws {
        let r = try rig("typed/form-run")
        r.empty("Distance, km")
        r.type("7", into: "Distance, km")
        let field = try XCTUnwrap(r.field("Distance, km"))
        // a new model while the keys are up
        r.stage.model = try LogScreenTests().changed("done")
        r.settle()
        XCTAssertTrue(r.field("Distance, km") === field, "the same field")
        XCTAssertEqual(r.editing, "Distance, km")
        XCTAssertEqual(field.text, "7")
        // the form read again
        let again = try LogForm(json: JSONText.parse(String(decoding: try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/log/typed/form-run.json")), as: UTF8.self).replacingOccurrences(of: "\"value\": \"5\"", with: "\"value\": \"10\"").replacingOccurrences(of: "\"Save run\"", with: "\"Save it\"")))
        r.stage.kept.open(again)
        r.stage.form = again
        r.settle()
        XCTAssertTrue(r.field("Distance, km") === field)
        XCTAssertEqual(field.text, "7")
        r.type("5", into: "Distance, km")
        XCTAssertEqual(r.text("km"), "75")
        r.leave()
        XCTAssertNotNil(r.element("Save it"))
        // and in the other room
        r.stage.model = try model(true)
        r.settle()
        XCTAssertEqual(r.field("Distance, km")?.text, "75")
    }

    /// A view taken away with the keys on it was left: a time typed in it is kept as a clock.
    func testAFieldTakenAwayWasLeft() throws {
        let r = try rig("typed/form-run")
        r.type("45", into: "Time")
        r.close()
        r.settle(3)
        XCTAssertEqual(r.text("time"), "45:00")
    }

    // MARK: Its size

    func testHowTallItIs() throws {
        let short = try glass("typed/form-weight"), long = try glass("typed/form-crossfit")
        XCTAssertGreaterThan(short.stage.tall, 250)
        XCTAssertLessThan(short.stage.tall, 420, "as tall as what is in it")
        XCTAssertGreaterThan(long.stage.tall, 874, "more than the glass: the sheet takes all of it")
        let was = short.stage.tall
        short.stage.wrong("Between 50 and 700 lb.", at: "weight")
        short.settle(10)
        XCTAssertGreaterThan(short.stage.tall, was + 15)
    }

    func testEverythingFitsAndCanBePressed() throws {
        for name in Self.typed + Self.real {
            for (width, size) in [(402, DynamicTypeSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
                let r = try rig(name, size: size, width)
                if r.element("More") != nil { r.press("More") }
                for el in r.elements {
                    let at = "\(name) \(width) \(size): \(el.label) \(el.frame)"
                    XCTAssertGreaterThanOrEqual(el.frame.minX, -0.5, at)
                    XCTAssertLessThanOrEqual(el.frame.maxX, width + 0.5, at)
                    if el.traits.contains(.button) { XCTAssertGreaterThanOrEqual(min(el.frame.height, el.frame.width), 43.5, at) }
                }
                for f in r.views(UITextField.self) as [UIView] + r.views(UITextView.self) {
                    let b = f.convert(f.bounds, to: nil), at = "\(name) \(width) \(size): field \(f.accessibilityLabel ?? "") \(b)"
                    XCTAssertGreaterThanOrEqual(b.minX, 15.5, at)
                    XCTAssertLessThanOrEqual(b.maxX, width - 15.5, at)
                    XCTAssertGreaterThanOrEqual(b.width, 40, at)
                    XCTAssertGreaterThanOrEqual(b.height, 43.5, at)
                    if let f = f as? UITextField, let hint = f.placeholder { XCTAssertLessThanOrEqual((hint as NSString).size(withAttributes: f.defaultTextAttributes).width, b.width + 1, "\(at): \(hint)") }
                }
                r.close()
            }
        }
    }

    /// Texts no fixture holds: nothing here may fall over.
    func testOddShapes() throws {
        let long = "Single Arm Dumbbell Bulgarian Split Squat With A Long Pause 🏋🏽‍♀️"
        let odd = try form("""
        {"id":"a","kind":"number","label":"\(long)","value":"abc","unit":"\(long)","big":true},{"id":"b","kind":"time","label":"\(long)","value":"x","big":true,"hint":"\(long)"},{"id":"c","kind":"number","label":"C","value":"1","big":true},
        {"id":"d","kind":"stepper","label":"\(long)","value":"","step":"0.125","unit":"\(long)"},{"id":"e","kind":"faces","label":"","value":"9","names":["\(long)","b","c","d","e"]},
        {"id":"f","kind":"choice","label":"\(long)","value":"gone","options":[["\(long)"],["b","B"]],"chips":true},{"id":"g","kind":"choice","label":"\(long)","value":"gone","options":[["a","\(long)"]]},
        {"id":"h","kind":"date","label":"\(long)","value":"2026-12-21","max":"2026-12-20"},{"id":"i","kind":"text","label":"\(long)","value":"\(long)","hint":"\(long)"},{"id":"j","kind":"text","label":"","value":"","long":true},
        {"id":"k","kind":"moves","label":"","value":[{"name":"\(long)","reps":"\(long)","load":"\(long)"}],"names":[],"unit":""},{"id":"l","kind":"describe","label":"","value":"\(long)","button":"\(long)"},
        {"id":"m","kind":"link","label":"\(long)","value":"","tap":{"open":"x"}}
        """)
        XCTAssertEqual(odd.skipped, [])
        for width: CGFloat in [320, 402] {
            for size in [DynamicTypeSize.large, .xxLarge] {
                let r = try rig(odd, size: size, width)
                XCTAssertGreaterThan(r.stage.tall, 600)
            }
        }
    }

    /// The words of a form can be read on what they stand on, in both rooms (4.5 to 1).
    func testItCanBeRead() throws {
        for lime in [false, true] {
            let m = try model(lime), t = RoomTheme(tokens: m.tokens, paper: m.paper, textSize: .large), p = ProgressPaint(t, raised: true)
            let sheet = ProgressPaint.sheet(t), card = p.card
            for (name, ink, ground) in [("name", t.color(.text), card), ("value", t.color(.lite), card), ("hint", t.color(.muted), card), ("head", t.color(.muted), sheet), ("face", t.color(.lite), sheet),
                                        ("word", t.color(.accent), card), ("cancel", t.color(.accent), sheet), ("fault", p.red, sheet), ("fault in a card", p.red, card),
                                        ("chosen", t.color(.bg), t.color(.text)), ("save", t.color(.onAccent), t.color(.accent)), ("move", t.color(.lite), ProgressPaint(t).rest)] as [(String, Color, Color)] {
                XCTAssertGreaterThanOrEqual(Self.contrast(ink, on: ground, name == "move" ? card : sheet), 4.5, "\(lime ? "lime" : "heavyweight") \(name)")
            }
        }
    }

    static func contrast(_ ink: Color, on ground: Color, _ under: Color) -> CGFloat {
        func rgb(_ c: Color) -> [CGFloat] { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; UIColor(c).getRed(&r, green: &g, blue: &b, alpha: &a); return [r, g, b, a] }
        func over(_ a: [CGFloat], _ b: [CGFloat]) -> [CGFloat] { (0..<3).map { a[$0] * a[3] + b[$0] * (1 - a[3]) } + [1] }
        func light(_ c: [CGFloat]) -> CGFloat { zip(c.prefix(3).map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }, [0.2126, 0.7152, 0.0722]).map(*).reduce(0, +) }
        let g = over(rgb(ground), rgb(under)), i = over(rgb(ink), g), a = light(g), b = light(i)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    // MARK: Pictures

    /// Every form in both rooms (only with FPUI_SHOTS): empty as it opens, and the typed run filled in with one wrong.
    func testPictures() throws {
        guard LogViewTests.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            func shoot(_ name: String, _ tag: String? = nil, _ change: (Stage) -> Void = { _ in }) throws {
                for (width, size, wide) in [(402, .large, "402"), (430, .large, "430"), (375, .large, "375"), (320, .large, "320"), (320, .xxLarge, "320xl")] as [(CGFloat, DynamicTypeSize, String)] {
                    let stage = Stage(try model(lime), try Self.form(name))
                    change(stage)
                    let image = CoachRenderTests.render(Host(stage: stage, unscrolled: true).environment(\.dynamicTypeSize, size), size: nil, phone: lime ? .dark : .light, width: width, passes: 8)
                    try LogViewTests.save(image, "\(lime ? "lime" : "hw")-\(name.replacingOccurrences(of: "typed/", with: "typed-"))\(tag.map { "-" + $0 } ?? "")-\(wide)")
                }
            }
            for name in Self.typed + Self.real { try shoot(name) }
            try shoot("typed/form-run", "filled") { s in
                for (id, v) in [("km", "5"), ("time", "26:40"), ("feel", "4"), ("hr", "152"), ("notes", "Along the river, a little wind on the way back, legs still heavy from Thursday")] { s.kept.type(.text(v), into: id, of: "run") }
                s.state.live = "5:20 per km, 10 seconds faster than your goal pace"
            }
            try shoot("typed/form-run", "wrong") { s in
                s.kept.type(.text("900"), into: "hr", of: "run")
                s.state.fault = .init(field: "hr", text: "Heart rate is between 30 and 250.", n: 1)
            }
            // what was wrong at no field while a field has the keys: under the head
            let typing = Rig(Stage(try model(lime), try Self.form("typed/form-run")), size: .large, CGSize(width: 402, height: 620), whole: false)
            rigs.append(typing)
            typing.type("5", into: "Distance, km")
            typing.stage.wrong("It could not be saved. Try again.", at: nil)
            typing.settle()
            // the window, as CoachRenderTests draws one: the hosting view alone drew nothing here
            try LogViewTests.save(UIGraphicsImageRenderer(bounds: typing.window.bounds).image { c in if !typing.window.drawHierarchy(in: typing.window.bounds, afterScreenUpdates: true) { typing.host.view.layer.render(in: c.cgContext) } }, "\(lime ? "lime" : "hw")-typed-form-run-nowhere-402")
            typing.close()
            try shoot("form-crossfit", "busy") { s in
                s.kept.type(.text("Fran in 6:40, 75 lb"), into: "describe", of: s.form.key)
                s.kept.type(.moves([.init(name: "Thruster", reps: "21-15-9", load: "75"), .init()]), into: "moves", of: s.form.key)
                s.state.filling = true
            }
        }
    }
}
#endif
