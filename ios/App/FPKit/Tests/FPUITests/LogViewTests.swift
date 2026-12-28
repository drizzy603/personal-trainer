#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The blocks that joined with the native Log (build 67) in a window, on the Log's own ground and on a page over it: what
/// VoiceOver meets, what a press tells, what folds, the sizes a finger needs, and (with FPUI_SHOTS) every typed screen as a
/// picture.
@MainActor
final class LogViewTests: XCTestCase {
    private typealias Rig = ProgressViewTests.Rig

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

    private var rigs: [Rig] = []

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        try await super.tearDown()
    }

    // MARK: Fixtures

    nonisolated static func json(_ name: String, typed: Bool = true) throws -> JSONValue {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/log/\(typed ? "typed/" : "")\(name).json")
        return try JSONText.parse(utf8: Data(contentsOf: file))
    }

    /// What the page itself built (tests/golden/dump-log.js): its models, and its answers for the pages over the Log.
    nonisolated static let models = ["back", "before", "friday", "light", "monday", "none", "notices", "notices-done", "odd", "pages", "places", "places-lime", "rest", "round-held", "round-new", "round-over",
                                     "run-day", "runs-done", "under-way", "under-way-rest", "watch"]
    nonisolated static let answers = ["day", "else", "else-odd", "kinds", "lift", "measured", "move", "move-done", "notices", "readiness", "run", "run-tempo", "week", "week-named", "week-odd", "weighins",
                                      "workout", "workout-plan", "workout-under"].map { "page-\($0)" }

    nonisolated static func real(_ name: String) throws -> LogModel { try LogModel(json: json(name, typed: false)) }
    nonisolated static func answer(_ name: String) throws -> [ProgressBlock] { try ProgressPage(json: XCTUnwrap(json(name, typed: false)["page"])).blocks }

    nonisolated static func model(_ name: String) throws -> LogModel { try LogModel(json: json(name)) }

    /// The page a place opens on, or the day asked for.
    nonisolated static func day(_ name: String, _ day: String? = nil, place: String? = nil) throws -> [ProgressBlock] {
        let m = try model(name), p = place.flatMap { id in m.places.first { $0.id == id } } ?? m.places[0]
        return try XCTUnwrap(p.page(day ?? p.first)).blocks
    }

    nonisolated static func page(_ name: String) throws -> [ProgressBlock] { try ProgressPage(json: json(name)).blocks }

    private func rig(_ blocks: [ProgressBlock], main: Bool = true, lime: Bool = false, size: TextSize = .large, width: CGFloat = 402) throws -> Rig {
        let r = Rig(blocks, theme: try ProgressViewTests.theme(lime, size), width: width, main: main)
        rigs.append(r)
        return r
    }

    // MARK: Exercises

    func testADaysLifts() throws {
        for main in [true, false] {
            let r = try rig(Self.day("work"), main: main)
            let bench = "Bench Press, Main lift, 195 lb, 4 sets of 4, 185 lb × 5 last time, up 10 lb"
            XCTAssertEqual(r.labels.filter { $0.contains("Bench Press") }, [bench], "one element, one sentence")
            r.press(bench)
            XCTAssertEqual(r.told(), ["press page(\"lift:Bench Press\")"])
        }
    }

    func testAWorkoutUnderWay() throws {
        let r = try rig(Self.day("under"))
        XCTAssertNotNil(r.element("Bench Press, Main lift, 195 lb, 4 sets of 4, All 4 sets done"))
        XCTAssertNotNil(r.element("Incline Dumbbell Press, next, 60 lb, 3 sets of 10, 55 lb × 10 last time, up 5 lb"), "\(r.labels)")
        r.press("Discard")
        XCTAssertEqual(r.told(), ["press act(\"discard\", value: nil)"])
    }

    func testADoneDaysLiftsFoldOpen() throws {
        let r = try rig(Self.day("done"))
        let bench = "Bench Press, Main lift, Record, 195 lb, 4 sets of 4, Up 10 lb on last time"
        XCTAssertEqual(r.element(bench)?.value, "Closed", "\(r.labels)")
        XCTAssertNil(r.element("Set 1, 195 lb × 4, effort 8"))
        r.press(bench)
        XCTAssertEqual(r.told(), [], "it opens nothing else")
        XCTAssertEqual(r.element(bench)?.value, "Open")
        XCTAssertNotNil(r.element("Set 4, 195 lb × 4, effort 9"))
        r.press("All of Bench Press")
        XCTAssertEqual(r.told(), ["press page(\"lift:Bench Press\")"])
        // a new model keeps it open
        r.stage.blocks = try Self.day("done")
        r.settle()
        XCTAssertEqual(r.element(bench)?.value, "Open")
        r.press(bench)
        XCTAssertNil(r.element("Set 4, 195 lb × 4, effort 9"))
    }

    private static let superset = """
    {"kind":"exercises","id":"list","rows":[
      {"id":"a","title":"Cable Fly","num":"35","unit":"lb","sets":"3 sets of 12","tap":{"page":"lift:a"}},
      {"id":"b","title":"Triceps Pushdown","num":"55","unit":"lb","sets":"3 sets of 12","joined":true,"tap":{"page":"lift:b"}},
      {"id":"c","title":"Pull-ups","word":"Body weight","sets":"3 sets of 8","sub":"First time"}]}
    """

    func testASuperset() throws {
        let r = try rig(ProgressViewTests.typed(Self.superset))
        XCTAssertEqual(r.labels, ["Superset, Cable Fly, 35 lb, 3 sets of 12", "Triceps Pushdown, 55 lb, 3 sets of 12", "Pull-ups, Body weight, 3 sets of 8, First time"])
        XCTAssertFalse(r.elements[2].traits.contains(.button), "it opens nothing")
    }

    /// A row is 74 high on the ground; where its name and its figure would not stand side by side with every word whole, the
    /// figure goes under the name.
    func testALiftsRowStacks() throws {
        func high(_ title: String, _ width: CGFloat, _ size: TextSize = .large) throws -> CGFloat {
            guard case .exercises(let e) = try ProgressViewTests.typed("""
            {"kind":"exercises","id":"l","rows":[{"id":"a","title":"\(title)","num":"195","unit":"lb","sets":"4 sets of 4","sub":"185 lb × 5 last time","up":"up 10 lb","gain":true}]}
            """)[0] else { return 0 }
            let host = UIHostingController(rootView: LogExerciseRow(row: e.rows[0], leads: false, main: true).environment(\.roomTheme, try ProgressViewTests.theme(false, size)))
            host.safeAreaRegions = []
            return host.sizeThatFits(in: CGSize(width: width, height: 2000)).height
        }
        XCTAssertEqual(try high("Bench Press", 402), 74, accuracy: 0.5)
        XCTAssertLessThan(try high("Incline Dumbbell Press", 320), 110, "the name takes two lines beside its figure")
        XCTAssertGreaterThan(try high("Sternocleidomastoideus", 320, .xxLarge), 140, "one word that has the row to itself")
    }

    // MARK: The small blocks

    func testFactsAndLines() throws {
        let r = try rig(Self.day("done"))
        XCTAssertNotNil(r.element("Nothing left to do today."), "\(r.labels)")
        XCTAssertNotNil(r.element("10,115 lb lifted"))
        XCTAssertNotNil(r.element("1 record"))
        XCTAssertNotNil(r.element("Share or edit"))
        r.press("Share or edit")
        XCTAssertEqual(r.told(), ["press page(\"day:2026-12-21\")"])
    }

    /// Every fact stands whole on one line beside the others on a phone, and goes under them where it cannot.
    func testFactsStandWhole() throws {
        guard case .facts(let f) = try XCTUnwrap(Self.day("done").first(where: { $0.kind == "facts" })) else { return XCTFail("facts") }
        func high(_ width: CGFloat, _ size: TextSize) throws -> CGFloat {
            let host = UIHostingController(rootView: LogFactsView(facts: f.facts).environment(\.roomTheme, try ProgressViewTests.theme(false, size)))
            host.safeAreaRegions = []
            return host.sizeThatFits(in: CGSize(width: width - 40, height: 2000)).height
        }
        XCTAssertEqual(try high(402, .large), 47, accuracy: 0.5)
        XCTAssertEqual(try high(320, .xxLarge), try ProgressViewTests.theme(false, .xxLarge).px(47 + 12 + 47), accuracy: 1.5)
    }

    func testAsking() throws {
        let r = try rig(ProgressViewTests.typed("""
        {"kind":"ask","id":"a","text":"Legs from Thursday is still open.","note":"It counts for this week.","first":{"title":"Do it today","tap":{"act":"start"}},"quiet":{"title":"Leave it out","tap":{"act":"skip:2026-12-24:Legs"}}},
        {"kind":"ask","id":"b","text":"Nothing planned."}
        """))
        XCTAssertEqual(r.labels, ["Legs from Thursday is still open.", "It counts for this week.", "Leave it out", "Do it today", "Nothing planned."])
        let left = try XCTUnwrap(r.element("Leave it out")).frame, right = try XCTUnwrap(r.element("Do it today")).frame
        XCTAssertLessThan(left.maxX, right.minX)
        XCTAssertEqual(left.width, right.width, accuracy: 1)
        r.press("Do it today")
        r.press("Leave it out")
        XCTAssertEqual(r.told(), ["press act(\"start\", value: nil)", "press act(\"skip:2026-12-24:Legs\", value: nil)"])
    }

    func testTheCoach() throws {
        let r = try rig(Self.day("work"))
        XCTAssertNotNil(r.element("Bench is the one that counts today. If the third set gets slow, finish at 190."))
        r.press("Hide until tomorrow")
        r.press("Ask the Coach")
        XCTAssertEqual(r.told(), ["press act(\"coach.hide\", value: nil)", "press chat"])
        let busy = try rig(ProgressViewTests.typed("{\"kind\":\"coach\",\"id\":\"coach\",\"head\":\"Coach\",\"busy\":true,\"hide\":{\"act\":\"coach.hide\"},\"ask\":{\"title\":\"Ask the Coach\",\"tap\":{\"tab\":\"coach\",\"chat\":true}}}"))
        XCTAssertTrue(busy.labels.contains { $0.contains("Writing a note for today") }, "\(busy.labels)")
        XCTAssertNil(busy.element("Hide until tomorrow"), "there is nothing to hide yet")
    }

    func testNotices() throws {
        let r = try rig(Self.day("work"))
        XCTAssertNotNil(r.element("Back Squat and Deadlift are ready for 5 lb more, You did every set last week."), "\(r.labels)")
        r.press("Add 5 lb")
        r.press("Not now")
        r.press("2 more for you")
        XCTAssertEqual(r.told(), ["press act(\"notice:progression.first\", value: nil)", "press act(\"notice:progression.quiet\", value: nil)", "press page(\"notices\")"])
        let all = try rig(Self.page("page-notices"), main: false)
        XCTAssertNotNil(all.element("29,100 lb lifted"))
        XCTAssertEqual(all.labels.filter { $0 == "Not now" }.count, 3)
        XCTAssertNotNil(all.element("See it"))
    }

    /// A number and its unit never part at a line's end, and VoiceOver reads what the page wrote.
    func testANumberKeepsItsUnit() throws {
        let nb = "\u{00a0}"
        XCTAssertEqual(LogSentence.glued("Your Bench Press is ready for 5 lb more, 4 sets of 4 in 12 min"), "Your Bench Press is ready for 5\(nb)lb more, 4\(nb)sets of 4 in 12\(nb)min")
        XCTAssertEqual(LogSentence.glued("7.5 km, 3 mi, 82.5 kg, 1 set"), "7.5\(nb)km, 3\(nb)mi, 82.5\(nb)kg, 1\(nb)set")
        XCTAssertEqual(LogSentence.glued("5 minutes, 2 setbacks, 10 kmh, a lb"), "5 minutes, 2 setbacks, 10 kmh, a lb")
        XCTAssertEqual(LogSentence.glued("5 reps, 185 lb × 5, 8 × 3, RPE 8, 3 days, 1 week"), "5\(nb)reps, 185\(nb)lb ×\(nb)5, 8\(nb)×\(nb)3, RPE\(nb)8, 3\(nb)days, 1\(nb)week")
        let r = try rig(ProgressViewTests.typed("""
        {"kind":"ask","id":"a","text":"Ready for 5 lb more?","note":"4 sets of 4"},{"kind":"coach","id":"c","head":"Coach","text":"Run 5 km easy"},{"kind":"note","id":"n","text":"Up 5 lb"},
        {"kind":"notice","id":"n","notices":[{"id":"a","title":"Up 10 lb","text":"In 3 sets","quiet":{"title":"Later","tap":{"act":"a"}}}]}
        """))
        XCTAssertFalse(r.labels.contains { $0.contains(nb) }, "\(r.labels)")
        XCTAssertTrue(r.labels.contains("Ready for 5 lb more?"), "\(r.labels)")
    }

    func testButtonsAndTiles() throws {
        let r = try rig(Self.day("work"))
        r.press("Move Push to another day")
        r.press("Change the week")
        r.press("0 of 5 days this week")
        XCTAssertEqual(r.told(), ["press page(\"move:2026-12-21\")", "press open(\"schedule\", args: nil)", "press tab(\"progress\")"])
        XCTAssertNotNil(r.element("24 training days without a miss"))
        XCTAssertFalse(try XCTUnwrap(r.element("24 training days without a miss")).traits.contains(.button))
    }

    func testTheGiantNumber() throws {
        let r = try rig(Self.day("work", "2026-12-22"))
        XCTAssertEqual(Array(r.labels.prefix(3)), ["5, km easy run", "Goal pace 5:30 per km", "Heart rate under 150"])
        guard case .big(let b) = try Self.day("work", "2026-12-22")[0] else { return XCTFail("a number") }
        func high(_ main: Bool) throws -> CGFloat {
            let host = UIHostingController(rootView: ProgressBigView(block: b).environment(\.logMain, main).environment(\.roomTheme, try ProgressViewTests.theme(false)))
            host.safeAreaRegions = []
            return host.sizeThatFits(in: CGSize(width: 402, height: 2000)).height
        }
        XCTAssertGreaterThan(try high(true), 100 + 28)
        XCTAssertLessThan(try high(false), 140)
    }

    // MARK: Rows

    func testARowsSmallButtons() throws {
        let rows = """
        {"kind":"rows","id":"r","head":"This week","rows":[
          {"id":"a","title":"Pull","tag":"Best","sub":"Wednesday","tick":true,"value":"5:28","under":"per km","tap":{"page":"day:2026-12-23"}},
          {"id":"b","title":"Legs","sub":"Thursday","button":{"title":"Start","tap":{"act":"start","value":"Legs"}}},
          {"id":"c","title":"Sunday, December 20","value":"180.4 lb","remove":{"act":"delete:weight:900"}}],"bare":%}
        """
        for bare in ["true", "false"] {
            let r = try rig(ProgressViewTests.typed(rows.replacingOccurrences(of: "%", with: bare)), main: bare == "true")
            XCTAssertEqual(r.labels, ["This week", "Pull, Best, done, 5:28, per km, Wednesday", "Legs, Thursday", "Start, Legs", "Sunday, December 20, 180.4 lb", "Delete Sunday, December 20"])
            r.press("Pull, Best, done, 5:28, per km, Wednesday")
            r.press("Start, Legs")
            r.press("Delete Sunday, December 20")
            XCTAssertEqual(r.told(), ["press page(\"day:2026-12-23\")", "press act(\"start\", value: Optional(\"Legs\"))", "press act(\"delete:weight:900\", value: nil)"])
            XCTAssertNil(r.stage.kept.ask, "it asks nothing: the toast has Undo")
        }
    }

    /// Progress' own rows are drawn as they were: only what the Log brought takes its row.
    func testProgressRowsAreAsTheyWere() throws {
        for name in ["main", "main-empty", "page-milestones", "page-day"] {
            for case .rows(let rows) in try ProgressViewTests.blocks(name) {
                XCTAssertFalse(rows.bare || rows.large, name)
                for case .plain(let r) in rows.rows { XCTAssertFalse(LogPlainRow.wants(r), "\(name) \(r.id)") }
            }
        }
    }

    // MARK: Room for a finger, and for the words

    nonisolated static let pages = ["page-else", "page-kinds", "page-measured", "page-move", "page-notices", "page-readiness", "page-run", "page-thisweek", "page-weighins", "page-workout"]

    /// Every page of every place of a typed model.
    nonisolated static func every(_ name: String) throws -> [(String, [ProgressBlock])] {
        try model(name).places.flatMap { p in p.pages.map { ("\(name) \(p.id)/\($0.key)", $0.blocks) } }
    }

    func testEverythingFitsAndCanBePressed() throws {
        var all: [(String, [ProgressBlock], Bool)] = try ["work", "done", "under", "rest", "run", "before", "nothing"].flatMap { try Self.every($0) }.map { ($0.0, $0.1, true) }
        all += try Self.pages.map { ($0, try Self.page($0), false) }
        all += try Self.answers.map { ("the page's \($0)", try Self.answer($0), false) }
        for (name, blocks, main) in all where !blocks.isEmpty {
            // the days of a week are drawn alike
            if name.contains("/2026"), !name.contains("-21"), !name.contains("-22") { continue }
            for (width, size) in [(402, TextSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
                let r = try rig(blocks, main: main, size: size, width: width)
                for el in r.elements where !el.isField {
                    let at = "\(name) \(width) \(size): \(el.label) \(el.frame)"
                    XCTAssertGreaterThanOrEqual(el.frame.minX, -0.5, at)
                    XCTAssertLessThanOrEqual(el.frame.maxX, width + 0.5, at)
                    if el.traits.contains(.button) { XCTAssertGreaterThanOrEqual(el.frame.height, 43.5, at) }
                }
                r.close()
            }
        }
    }

    /// Texts and shapes no fixture holds: nothing here may fall over.
    func testOddShapes() throws {
        let long = "Single Arm Dumbbell Bulgarian Split Squat With A Long Pause 🏋🏽‍♀️"
        for width: CGFloat in [320, 402] {
            for main in [true, false] {
                _ = try rig(ProgressViewTests.typed("""
                {"kind":"exercises","id":"e","rows":[{"id":"x","title":"\(long)","tag":"\(long)","num":"1,234.5","unit":"lb","sets":"\(long)","sub":"\(long)","up":"\(long)","gain":true,"state":"done","mark":"Record"},
                  {"id":"x","title":"\(long)","joined":true},{"id":"y","title":"A","word":"\(long)","lines":["\(long)"],"note":"\(long)","more":{"title":"\(long)","tap":{"page":"p"}}}]},
                {"kind":"facts","id":"f","facts":[["\(long)","\(long)"],["1","a"]]},{"kind":"facts","id":"f","facts":[["1","a"],["2","b"],["3","c"]]},
                {"kind":"line","id":"l","text":"\(long)","tick":true,"action":{"title":"\(long)","tap":{"act":"a"}}},{"kind":"line","id":"l","text":"\(long)","action":{"title":"\(long)","tap":{"act":"a"}}},
                {"kind":"ask","id":"a","text":"\(long)","first":{"title":"\(long)","tap":{"act":"a"}},"quiet":{"title":"\(long)","tap":{"act":"a"}}},
                {"kind":"coach","id":"c","head":"\(long)","text":"\(long)","ask":{"title":"\(long)","tap":{"tab":"coach","chat":true}}},
                {"kind":"notice","id":"n","notices":[{"id":"a","title":"\(long)","facts":[["\(long)","\(long)"]],"quiet":{"title":"\(long)","tap":{"act":"a"}}}],"more":{"title":"\(long)","tap":{"page":"p"}}},
                {"kind":"buttons","id":"b","buttons":[{"title":"\(long)","tap":{"act":"a"}}]},
                {"kind":"big","id":"i","num":"1,234,567.5","unit":"\(long)","words":["\(long)","\(long)"],"tick":true},
                {"kind":"rows","id":"r","large":true,"bare":true,"rows":[{"id":"x","title":"\(long)","value":"\(long)","under":"\(long)","tag":"\(long)","button":{"title":"\(long)","tap":{"act":"a"}}}]},
                {"kind":"tiles","id":"t","bare":true,"tiles":[{"big":"\(long)","words":"\(long)"},{"big":"1","words":"a","note":"\(long)"},{"big":"2","words":"b"}]}
                """), main: main, size: .xxLarge, width: width)
            }
        }
    }

    // MARK: Pictures

    nonisolated static var shots: URL? {
        ProcessInfo.processInfo.environment["FPUI_SHOTS"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    }

    // MARK: A workout's summary

    nonisolated static func summary(_ name: String) throws -> [ProgressBlock] {
        try XCTUnwrap(WorkoutFixtures.model(name).end).page.blocks
    }

    /// What a finished workout came to: its figures one by one, the last with what it is against the last time, and a record
    /// as one thing, not three.
    func testAWorkoutsSummary() throws {
        let r = try rig(Self.summary("end"))
        for words in ["51 minutes", "16 sets", "10,230 lb lifted, 1% more than last time"] { XCTAssertNotNil(r.element(words), "\(words): \(r.labels)") }
        XCTAssertNotNil(r.labels.first { $0.contains("Record, Bench Press") && $0.contains("195 lb × 4") && $0.contains("Your best was 190 lb.") }, "\(r.labels)")
        let one = try rig(Self.summary("end-first"))
        for words in ["1 set", "240 lb lifted"] { XCTAssertNotNil(one.element(words), "\(words): \(one.labels)") }
        XCTAssertNil(one.labels.first { $0.contains("last time") })
    }

    /// Its exercises keep their distance from what stands over them, whatever that is: they began right under a question's button.
    func testTheSummarysListStandsClear() throws {
        for name in ["end", "end-carry", "end-first", "end-tenth"] {
            let b = try Self.summary(name)
            let i = try XCTUnwrap(b.firstIndex { if case .exercises = $0 { return true } else { return false } }, name)
            XCTAssertEqual(ProgressBlocksView.logGap(b[i], after: b[i - 1]), 14, "\(name): after \(b[i - 1].id)")
        }
        // on the Log it follows the day's line of figures or a line of words, or comes first
        let log = try ProgressViewTests.typed("""
        {"kind":"exercises","id":"e","rows":[{"id":"x","title":"A"}]},{"kind":"facts","id":"f","facts":[["1","a"]]},{"kind":"line","id":"l","text":"b"},{"kind":"line","id":"t","text":"b","tick":true}
        """)
        XCTAssertEqual([nil, log[1], log[2], log[3]].map { ProgressBlocksView.logGap(log[0], after: $0) }, [6, 12, 0, 14])
    }

    /// The figures stand whole on the narrowest phone at the largest text, and the last one is the largest thing there.
    func testTheSummarysFiguresStandWhole() throws {
        func high(_ facts: String, _ width: CGFloat, _ size: TextSize, _ lime: Bool) throws -> CGFloat {
            guard case .facts(let f)? = try ProgressViewTests.typed("{\"kind\":\"facts\",\"id\":\"f\",\"big\":true,\(facts)}").first else { throw XCTSkip("facts") }
            let host = UIHostingController(rootView: LogBigFactsView(block: f).environment(\.roomTheme, try ProgressViewTests.theme(lime, size)))
            host.safeAreaRegions = []
            return host.sizeThatFits(in: CGSize(width: width - 40, height: 2000)).height
        }
        let three = "\"facts\":[[\"51\",\"minutes\"],[\"16\",\"sets\"],[\"10,230\",\"lb lifted\"]]", long = "\"facts\":[[\"1,051\",\"minutes\"],[\"116\",\"sets\"],[\"1,110,230\",\"lb lifted\"]]"
        for lime in [false, true] {
            let one = try high("\"facts\":[[\"10,230\",\"lb lifted\"]]", 402, .large, lime), all = try high(three, 402, .large, lime)
            XCTAssertGreaterThan(one, 100, "the last figure")
            XCTAssertGreaterThan(all - one, 80, "the ones before it over it, side by side")
            XCTAssertLessThan(all - one, 110)
            // wider than the screen it goes smaller, never onto a second line
            XCTAssertEqual(try high(long, 320, .large, lime), all, accuracy: 24)
        }
    }

    static func save(_ image: UIImage, _ name: String) throws {
        let dir = try XCTUnwrap(shots)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try XCTUnwrap(image.pngData()).write(to: dir.appendingPathComponent("\(name).png"))
    }

    /// The pages over the Log in both rooms (only with FPUI_SHOTS); its main screens are LogScreenTests'.
    func testPictures() throws {
        guard Self.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            for (name, blocks) in try Self.pages.map({ ($0, try Self.page($0)) }) + Self.answers.map({ ("real-" + $0, try Self.answer($0)) }) + [("superset", try ProgressViewTests.typed(Self.superset))] + ["end", "end-carry", "end-first", "end-tenth"].map({ ("summary-" + $0, try Self.summary($0)) }) {
                for (width, size, tag) in [(402, TextSize.large, "402"), (320, .xxLarge, "320xl")] as [(CGFloat, TextSize, String)] {
                    let t = try ProgressViewTests.theme(lime, size), stage = ProgressViewTests.Stage(blocks)
                    let image = CoachRenderTests.render(ProgressViewTests.Screen(stage: stage, theme: t, main: name == "superset" || name.hasPrefix("summary"), fills: false), size: nil, phone: lime ? .dark : .light, width: width, passes: 8)
                    try Self.save(image, "\(lime ? "lime" : "hw")-\(name)-\(tag)")
                }
            }
        }
    }
}
#endif
