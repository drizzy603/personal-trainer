#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The main screen of the native Log (build 67) in a window: the head, the places, the week and the button over the bar,
/// what a press tells, what stays where it is while days turn, where a page is found again, and (with FPUI_SHOTS) every
/// typed state as a picture.
@MainActor
final class LogScreenTests: XCTestCase {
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

    // MARK: A screen in a window

    /// Does with a day and a place what the store will.
    @MainActor
    final class Stage: ObservableObject {
        @Published var model: LogModel { didSet { kept.settle(model) } }
        @Published var kept = LogKept()
        @Published var spot: LogSpot?
        var told: [String] = []
        init(_ model: LogModel) { self.model = model }
    }

    struct Host: View {
        @ObservedObject var stage: Stage
        var unscrolled = false
        var bar: CGFloat = 0

        var body: some View {
            LogScreen(model: stage.model, kept: $stage.kept, actions: ProgressActions(press: { stage.told.append("press \($0)") }),
                      day: { stage.told.append("day \($0)"); stage.kept.turn($0, in: stage.model) },
                      place: { stage.told.append("place \($0)"); stage.kept.go($0, in: stage.model) },
                      spot: stage.spot, titleGone: { stage.told.append("title gone \($0)") }, bar: bar, unscrolled: unscrolled)
        }
    }

    @MainActor
    final class Rig {
        let stage: Stage
        let host: UIHostingController<AnyView>
        let window: UIWindow

        /// `whole`: the column as high as it is. (In a test a scroll view gives its elements to nobody.)
        init(_ model: LogModel, size: DynamicTypeSize, _ glass: CGSize, whole: Bool) {
            stage = Stage(model)
            let view = Host(stage: stage, unscrolled: whole).environment(\.dynamicTypeSize, size)
            // the column stands at the top of its window, however high its page is
            host = UIHostingController(rootView: whole ? AnyView(view.frame(maxHeight: .infinity, alignment: .top)) : AnyView(view))
            window = UIWindow(frame: CGRect(origin: .zero, size: glass))
            window.rootViewController = host
            window.makeKeyAndVisible()
            // a bar under it, as the tab root gives it: 83 with the home bar's own
            host.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 83 - window.safeAreaInsets.bottom, right: 0)
            settle(10)
        }

        func settle(_ turns: Int = 14) {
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

        var elements: [CoachHomeViewTests.AXElement] { CoachHomeViewTests.walk(host.view) }
        var labels: [String] { elements.map(\.label) }
        func element(_ label: String) -> CoachHomeViewTests.AXElement? { elements.first { $0.label == label } }

        func press(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            guard let el = element(label) else { return XCTFail("no \(label) in \(labels)", file: file, line: line) }
            _ = el.object.accessibilityActivate()
            settle()
        }

        func told() -> [String] { defer { stage.told = [] }; return stage.told }

        var scroll: UIScrollView? {
            func walk(_ v: UIView) -> UIScrollView? { (v as? UIScrollView) ?? v.subviews.lazy.compactMap(walk).first }
            return walk(host.view)
        }

        /// How far the page is scrolled from its top.
        var offset: CGFloat { scroll.map { $0.contentOffset.y + $0.adjustedContentInset.top } ?? -1 }

        func scroll(to y: CGFloat) {
            guard let s = scroll else { return }
            s.setContentOffset(CGPoint(x: 0, y: y - s.adjustedContentInset.top), animated: false)
            settle(4)
        }
    }

    /// The whole column, to read and to press.
    private func rig(_ model: LogModel, size: DynamicTypeSize = .large, _ width: CGFloat = 402) -> Rig {
        let r = Rig(model, size: size, CGSize(width: width, height: 3200), whole: true)
        rigs.append(r)
        return r
    }

    private func rig(_ name: String, size: DynamicTypeSize = .large, _ width: CGFloat = 402) throws -> Rig {
        rig(try LogViewTests.model(name), size: size, width)
    }

    /// The glass of a phone, to scroll.
    private func glass(_ model: LogModel) -> Rig {
        let r = Rig(model, size: .large, CGSize(width: 402, height: 874), whole: false)
        rigs.append(r)
        return r
    }

    /// A typed model with something of it changed: words of its text, or its room and places.
    func changed(_ name: String, words: [(String, String)] = [], lime: Bool? = nil, typed: Bool = true, _ change: (inout [String: Any]) -> Void = { _ in }) throws -> LogModel {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FPCoreTests/Fixtures")
        func read(_ path: String) throws -> [String: Any] {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: fixtures.appendingPathComponent(path))) as? [String: Any])
        }
        var o = try read("log/\(typed ? "typed/" : "")\(name).json")
        if let lime {
            let look = try read(lime ? "progress/typed/main-lime.json" : "log/typed/work.json")
            for key in ["room", "paper", "tokens"] { o[key] = look[key] }
        }
        change(&o)
        var text = String(decoding: try JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .withoutEscapingSlashes]), as: UTF8.self)
        for (was, now) in words {
            XCTAssertTrue(text.contains(was), "no \(was)")
            text = text.replacingOccurrences(of: was, with: now)
        }
        return try LogModel.decode(json: text)
    }

    // MARK: What stands where

    func testWhatVoiceOverMeets() throws {
        let r = try rig("work"), labels = r.labels
        XCTAssertEqual(Array(labels.prefix(7)), ["Push day", "Monday, December 21", "Week 10 of 12", "Workout", "Run", "Body", "Activities"])
        XCTAssertEqual(labels[7], "Monday, December 21, Push, today")
        XCTAssertEqual(labels[13], "Sunday, December 27, rest day")
        XCTAssertTrue(labels[14].hasPrefix("Bench Press"))
        XCTAssertEqual(labels.last, "Start Push", "the button comes after the list")
        XCTAssertEqual(r.elements.filter { $0.traits.contains(.selected) }.map(\.label), ["Workout", "Monday, December 21, Push, today"])
        r.press("Week 10 of 12")
        r.press("Start Push")
        XCTAssertEqual(r.told(), ["press page(\"thisweek\")", "press act(\"start\", value: Optional(\"Push\"))"])
    }

    /// Two lines of a title belong together: .94 of its size apart, as the page's; one line is as high as Settings' own.
    func testATitleOnTwoLines() throws {
        for lime in [false, true] {
            let t = try ProgressViewTests.theme(lime)
            func high<V: View>(_ v: V, _ width: CGFloat = 402) -> CGFloat {
                let host = UIHostingController(rootView: v.environment(\.roomTheme, t))
                host.safeAreaRegions = []
                return host.sizeThatFits(in: CGSize(width: width, height: 2000)).height
            }
            XCTAssertEqual(high(LogTitle(text: "Push day")), high(SettingsLargeTitle(text: "Push day")), accuracy: 1)
            let step = (lime ? 37 : 44) * 0.94, more = (high(LogTitle(text: "Let’s build your programme"), 320) - high(LogTitle(text: "Let’s"), 320)) / step
            XCTAssertGreaterThanOrEqual(more, 0.99)
            XCTAssertEqual(more, more.rounded(), accuracy: 0.03, "\(lime)")
        }
    }

    func testTurningADay() throws {
        let r = try rig("work"), wednesday = "Wednesday, December 23, Pull"
        let fixed = ["Workout", "Monday, December 21, Push, today", wednesday]
        func frames() -> [CGRect?] { fixed.map { r.element($0)?.frame } }
        let before = frames()
        r.press(wednesday)
        XCTAssertEqual(r.told(), ["day 2026-12-23"])
        XCTAssertEqual(r.labels.first, "Pull day")
        XCTAssertEqual(r.elements.filter { $0.traits.contains(.selected) }.map(\.label), ["Workout", wednesday])
        XCTAssertEqual(frames(), before, "the head stays where it is")
        XCTAssertFalse(r.labels.contains { $0.hasPrefix("Bench Press") })
        r.press("Back to today")
        XCTAssertEqual(r.told(), ["day 2026-12-21"])
        XCTAssertNil(r.element("Back to today"))
        XCTAssertEqual(frames(), before)
        XCTAssertLessThanOrEqual(LogScreen.turn, 0.25)
    }

    /// The longest name of the week, the way back under it included, keeps its room on every day.
    func testTheHeadIsAsHighOnEveryDay() throws {
        let m = try changed("work", words: [("Pull day", "Chest and back and shoulders")])
        for (width, size) in [(402, TextSize.large), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
            let t = try ProgressViewTests.theme(false, size)
            let high = m.places[0].pages.map { page -> CGFloat in
                let host = UIHostingController(rootView: LogHead(place: m.places[0], page: page, press: { _ in }, back: {}).environment(\.roomTheme, t))
                host.safeAreaRegions = []
                return host.sizeThatFits(in: CGSize(width: width, height: 2000)).height
            }
            XCTAssertEqual(Set(high).count, 1, "\(width) \(size): \(high)")
        }
    }

    /// The room a longer title of another day keeps lies over the title: the date's line stands on the places on every day.
    func testTheHeadStandsOnThePlaces() throws {
        for (name, width, size) in [("before", 402, .large), ("friday", 320, .xxLarge)] as [(String, CGFloat, DynamicTypeSize)] {
            let m = try LogViewTests.real(name), r = rig(m, size: size, width), place = m.places[0]
            var gaps: [CGFloat] = []
            for key in [place.first] + place.pages.map(\.key).filter({ $0 != place.first }) {
                if key != place.first { r.stage.kept.turn(key, in: m); r.settle(5) }
                let line = try XCTUnwrap(place.page(key)?.line), date = try XCTUnwrap(r.element(line.text), "\(name) \(key): \(r.labels.prefix(4))").frame
                // the week's button is pressed 44 high, half of it over and under its line
                let week = line.more.flatMap { r.element($0.text)?.frame }
                let places = try XCTUnwrap(r.element(place.spoken), "\(name): \(r.labels.prefix(6))").frame
                gaps.append(places.minY - max(date.maxY, week.map { $0.midY + date.height / 2 } ?? 0))
            }
            XCTAssertEqual(gaps.count, place.pages.count)
            XCTAssertLessThanOrEqual((gaps.max() ?? 0) - (gaps.min() ?? 0), 1.5, "\(name) \(width): \(gaps)")
        }
    }

    /// The way back to today stands beside a short title at every size: no day keeps a line free for another one's.
    func testTheWayBackTakesNoLine() throws {
        for lime in [false, true] {
            let place = try changed("work", lime: lime).places[0]
            func high(_ size: TextSize, _ width: CGFloat) throws -> CGFloat {
                let t = try ProgressViewTests.theme(lime, size)
                let host = UIHostingController(rootView: LogHead(place: place, page: place.pages[0], press: { _ in }, back: {}).environment(\.roomTheme, t))
                host.safeAreaRegions = []
                return host.sizeThatFits(in: CGSize(width: width, height: 2000)).height / t.px(1)
            }
            XCTAssertEqual(try high(.xxLarge, 320), try high(.large, 402), accuracy: 6, "\(lime)")
        }
    }

    func testThePlaces() throws {
        let r = try rig("work")
        r.press("Tuesday, December 22, Run")
        r.press("Body")
        XCTAssertEqual(r.told(), ["day 2026-12-22", "place body"])
        XCTAssertEqual(r.labels.first, "Body")
        XCTAssertFalse(r.labels.contains { $0.hasPrefix("Tuesday, December 22") }, "no week there")
        r.press("Workout")
        XCTAssertEqual(r.labels.first, "Run day", "on the day it was left on")
        r.press("Activities")
        XCTAssertEqual(r.elements.last?.label, "Log an activity")
    }

    /// A place is found again where it was left, a day at its top.
    func testWhereAPageStands() throws {
        let r = glass(try changed("work", words: [("{\"act\":\"start\",\"value\":\"Pull\"}", "{\"day\":\"2026-12-23\"}")])), m = r.stage.model
        func does(_ change: () -> Void, _ y: CGFloat, _ what: String, line: UInt = #line) {
            change()
            r.settle()
            // the way up takes its time on a busy machine
            for _ in 0..<20 where abs(r.offset - y) > 1 { r.settle(5) }
            XCTAssertEqual(r.offset, y, accuracy: 1, what, line: line)
        }
        r.scroll(to: 260)
        r.stage.kept.scroll[r.stage.kept.name(in: m)] = 260
        does({}, 260, "a word kept moves nothing")
        does({ r.stage.kept.go("run", in: m) }, 0, "a place not seen yet")
        does({ r.stage.kept.go("workout", in: m) }, 260, "where it was left")
        does({ r.stage.kept.turn("2026-12-23", in: m) }, 0, "a day at its top")
        r.scroll(to: 120)
        does({ r.press(r.labels.last ?? "") }, 0, "the day on the glass pressed again")
        XCTAssertEqual(r.told().filter { $0.hasPrefix("day") }, ["day 2026-12-23"])
        r.stage.spot = LogSpot(at: "more", n: 1)
        r.settle()
        XCTAssertGreaterThan(r.offset, 40, "a block asked for")
        does({ r.stage.spot = LogSpot(at: nil, n: 2) }, 0, "the top asked for")
    }

    /// A new model that brings another day under a glass that was scrolled: that day stands at its top.
    func testAnotherDayByANewModel() throws {
        let g = glass(try LogViewTests.real("round-over"))
        g.scroll(to: 300)
        XCTAssertEqual(g.offset, 300, accuracy: 1)
        g.stage.model = try LogViewTests.real("friday")
        g.settle()
        // the way up takes its time on a busy machine
        for _ in 0..<20 where g.offset > 1 { g.settle(5) }
        XCTAssertEqual(g.stage.kept.page(in: g.stage.model).key, "2026-12-18", "today's page")
        XCTAssertEqual(g.offset, 0, accuracy: 1)
        // and a place left further down is found again there
        g.scroll(to: 200)
        g.stage.kept.scroll[g.stage.kept.name(in: g.stage.model)] = 200
        g.stage.kept.go("run", in: g.stage.model)
        g.settle()
        g.stage.kept.go("workout", in: g.stage.model)
        g.settle()
        for _ in 0..<20 where abs(g.offset - 200) > 1 { g.settle(5) }
        XCTAssertEqual(g.offset, 200, accuracy: 1)
    }

    /// Each place comes to rest under a bar the safe area names: a page that is laid out without end never gets here.
    func testEveryPlaceComesToRest() throws {
        let m = try LogViewTests.model("work")
        for p in m.places {
            let stage = Stage(m)
            stage.kept.go(p.id, in: m)
            let image = CoachRenderTests.render(Host(stage: stage).safeAreaPadding(EdgeInsets(top: 59, leading: 0, bottom: 83, trailing: 0)), size: CGSize(width: 402, height: 874), phone: .light, width: 402, passes: 3)
            XCTAssertEqual(image.size.height, 874, p.id)
        }
    }

    func testTheTitleGoesToTheBar() throws {
        let r = glass(try LogViewTests.model("work"))
        r.scroll(to: 200)
        r.settle()
        XCTAssertEqual(r.told(), ["title gone true"])
        r.scroll(to: 0)
        r.settle()
        XCTAssertEqual(r.told(), ["title gone false"])
    }

    /// The button stands 12 points over the bar, whatever day is on the glass, and the list ends clear of it.
    func testTheButtonOverTheBar() throws {
        let r = glass(try LogViewTests.model("under")), m = r.stage.model
        let resume = try XCTUnwrap(r.element("Resume, 7 of 16 sets"), "\(r.labels)")
        XCTAssertEqual(resume.frame.maxY, 874 - 83 - 12, accuracy: 1)
        XCTAssertEqual(resume.frame.height, 58, accuracy: 1)
        let s = try XCTUnwrap(r.scroll)
        XCTAssertGreaterThanOrEqual(s.adjustedContentInset.bottom, 874 - resume.frame.minY)
        r.stage.kept.turn("2026-12-22", in: m)
        r.settle()
        XCTAssertEqual(r.elements.last?.label, "Log this run today")
        XCTAssertEqual(r.elements.last?.frame, resume.frame)
        r.press("Log this run today")
        XCTAssertEqual(r.told(), ["press form(\"run\")"])
        r.stage.kept.go("body", in: m)
        r.settle()
        XCTAssertEqual(r.elements.last?.frame, resume.frame)
    }

    func testAPressInAPage() throws {
        let m = try changed("work", words: [("{\"page\":\"else\"}", "{\"day\":\"2026-12-23\"}"), ("{\"open\":\"schedule\"}", "{\"place\":\"run\"}")])
        let r = rig(m)
        r.press("Another workout")
        XCTAssertEqual(r.told(), ["day 2026-12-23"])
        r.press("Back to today")
        r.press("Change the week")
        XCTAssertEqual(r.told(), ["day 2026-12-21", "place run"])
    }

    /// A new model leaves the glass as it is.
    func testANewModel() throws {
        let r = try rig("done")
        let bench = try XCTUnwrap(r.labels.first { $0.hasPrefix("Bench Press") })
        r.press(bench)
        r.stage.model = try LogViewTests.model("done")
        r.settle()
        XCTAssertEqual(r.element(bench)?.value, "Open")
        r.stage.model = try LogViewTests.model("nothing")
        r.settle()
        XCTAssertEqual(r.labels.first, r.stage.model.places[0].pages[0].title)
        XCTAssertFalse(r.labels.contains { $0.hasPrefix("Monday, December 21, Push") })
        let g = glass(try LogViewTests.model("done"))
        g.scroll(to: 60)
        g.stage.model = try LogViewTests.model("done")
        g.settle()
        XCTAssertEqual(g.offset, 60, accuracy: 1)
    }

    // MARK: The places' widths

    func testThePlacesWidths() {
        XCTAssertEqual(LogPlacesLayout.lines([60, 40, 50, 40], 400), [[100, 100, 100, 100]])
        // no longer equal: each what it asks and its part of what is left
        XCTAssertEqual(LogPlacesLayout.lines([130, 40, 50, 40], 300), [[140, 50, 60, 50]])
        XCTAssertEqual(LogPlacesLayout.lines([90, 60, 60, 90, 90, 40], 288), [[96, 96, 96], [96, 96, 96]])
        XCTAssertEqual(LogPlacesLayout.lines([300, 300], 300), [[150, 150]], "two never go under each other")
        XCTAssertEqual(LogPlacesLayout.lines([], 300), [])
    }

    private func six(lime: Bool = false) throws -> LogModel {
        try changed("work", lime: lime) { o in
            guard var places = o["places"] as? [[String: Any]] else { return }
            for (id, name) in [("sport:Cycling", "Bike"), ("sport:CrossFit", "CrossFit")] {
                var p = places[1]
                p["id"] = id
                p["name"] = name
                places.insert(p, at: places.count - 1)
            }
            o["places"] = places
        }
    }

    func testSixPlaces() throws {
        for (width, size) in [(402, .large), (375, .large), (320, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
            let r = rig(try six(), size: size, width)
            let names = ["Workout", "Run", "Body", "Bike", "CrossFit", "Activities"]
            let frames = try names.map { try XCTUnwrap(r.element($0), "\(width) \($0)").frame }
            for (a, b) in zip(frames, frames.dropFirst()) { XCTAssertTrue(a.maxX <= b.minX + 0.5 || a.maxY <= b.minY + 0.5, "\(width) \(size) \(frames)") }
            for f in frames { XCTAssertGreaterThanOrEqual(f.height, 43.5) }
            r.press("CrossFit")
            XCTAssertEqual(r.told(), ["place sport:CrossFit"])
        }
    }

    // MARK: The week

    /// Seven days stand beside each other, each a finger wide, on the narrowest phone too.
    func testADayIsAFingerWide() throws {
        for size in [DynamicTypeSize.large, .xxLarge] {
            let m = try LogViewTests.real("friday"), r = rig(m, size: size, 320)
            let days = try XCTUnwrap(m.places[0].strip).map { try XCTUnwrap(r.element($0.spoken), $0.spoken).frame }
            for f in days { XCTAssertGreaterThanOrEqual(f.width, 43.9, "\(size): \(days)") }
            XCTAssertGreaterThanOrEqual(days[0].minX, 0)
            XCTAssertLessThanOrEqual(days[6].maxX, 320)
        }
    }

    /// A day's tick lies on nothing of the next day's number: in the largest text on the narrowest phone the numbers
    /// grow no further than their columns hold.
    func testATickLeavesTheNextNumberAlone() throws {
        // every second day ticked, and the numbers of the days after them taken away to find their pixels
        func strip(ticked: Int?, blank: Int?) throws -> [LogModel.Day] {
            try XCTUnwrap(changed("friday", typed: false) { o in
                guard var places = o["places"] as? [[String: Any]], var days = places[0]["strip"] as? [[String: Any]] else { return }
                for i in days.indices {
                    days[i]["done"] = i % 2 == ticked
                    if i % 2 == blank { days[i]["num"] = "" }
                }
                places[0]["strip"] = days
                o["places"] = places
            }.places[0].strip)
        }
        for lime in [false, true] {
            for (width, size) in [(402, TextSize.large), (402, .xxLarge), (375, .xxLarge), (320, .large), (320, .xxLarge)] as [(CGFloat, TextSize)] {
                let t = try ProgressViewTests.theme(lime, size)
                func picture(ticked: Int? = nil, blank: Int? = nil) throws -> [UInt8] {
                    let view = LogStrip(days: try strip(ticked: ticked, blank: blank), shown: "2026-12-16") { _ in }.environment(\.roomTheme, t).background(t.color(.bg))
                    return CoachRenderTests.bytes(try XCTUnwrap(CoachRenderTests.render(view, size: nil, phone: lime ? .dark : .light, width: width, passes: 4).cgImage))
                }
                func differ(_ a: [UInt8], _ b: [UInt8], _ i: Int) -> Bool { (0..<3).contains { abs(Int(a[i + $0]) - Int(b[i + $0])) > 24 } }
                let plain = try picture()
                for ticked in [0, 1] {
                    let numbers = try picture(blank: 1 - ticked), ticks = try picture(ticked: ticked)
                    XCTAssertEqual(numbers.count, plain.count)
                    XCTAssertEqual(ticks.count, plain.count)
                    var digits = 0, covered = 0
                    for i in stride(from: 0, to: plain.count, by: 4) where differ(plain, numbers, i) {
                        digits += 1
                        if differ(plain, ticks, i) { covered += 1 }
                    }
                    XCTAssertGreaterThan(digits, 300, "the numbers were found")
                    XCTAssertEqual(covered, 0, "\(lime ? "lime" : "heavyweight") \(width) \(size), the ticks of the \(ticked == 0 ? "even" : "odd") days: \(covered) of \(digits) pixels of the next numbers")
                }
            }
        }
    }

    // MARK: Room for a finger, and for the words

    func testEverythingFitsAndCanBePressed() throws {
        for name in ["work", "done", "under", "rest", "run", "before", "nothing"] {
            for (width, size) in [(402, .large), (320, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
                let r = try rig(name, size: size, width)
                for el in r.elements where !el.isField {
                    let at = "\(name) \(width) \(size): \(el.label) \(el.frame)"
                    // a paragraph is as wide as whole pixels
                    XCTAssertGreaterThanOrEqual(el.frame.minX, -1, at)
                    XCTAssertLessThanOrEqual(el.frame.maxX, width + 1, at)
                    // a day of the week is a seventh of the glass
                    if el.traits.contains(.button) { XCTAssertGreaterThanOrEqual(el.frame.height, 43.5, at) }
                }
                r.close()
            }
        }
    }

    /// The page's own models: every place, as it opens.
    func testThePagesOwnModelsFit() throws {
        for name in LogViewTests.models {
            let m = try LogViewTests.real(name)
            for (width, size) in [(402, .large), (320, .xxLarge)] as [(CGFloat, DynamicTypeSize)] {
                let r = rig(m, size: size, width)
                for p in m.places {
                    if p.id != m.places[0].id { r.stage.kept.go(p.id, in: m); r.settle(5) }
                    for el in r.elements where !el.isField {
                        let at = "\(name) \(p.id) \(width) \(size): \(el.label) \(el.frame)"
                        XCTAssertFalse(el.label.isEmpty, at)
                        XCTAssertGreaterThanOrEqual(el.frame.minX, -1, at)
                        XCTAssertLessThanOrEqual(el.frame.maxX, width + 1, at)
                        if el.traits.contains(.button) { XCTAssertGreaterThanOrEqual(el.frame.height, 43.5, at) }
                    }
                }
                r.close()
            }
        }
    }

    /// The words can be read on what they stand on, in both rooms (4.5 to 1).
    func testItCanBeRead() throws {
        for lime in [false, true] {
            let t = try ProgressViewTests.theme(lime), p = ProgressPaint(t), bg = t.color(.bg), seg = ProgressPaint.seg(t)
            for (name, ink, ground) in [("title", t.color(.text), bg), ("date", t.color(.muted), bg), ("week", t.color(.lite), bg), ("place", t.color(.muted), seg.ground), ("chosen place", t.color(.text), seg.thumb),
                                        ("row's button", t.color(.accent), p.button), ("quiet button", t.color(.text), p.button), ("float", t.color(.text), ProgressPaint.soft(t)), ("start", t.color(.onAccent), t.color(.accent)),
                                        ("discard", p.red, bg), ("coach's field", ProgressPaint.hint(t), p.rest), ("mark", p.tagInk, p.tag), ("today", t.color(lime ? .bg : .onAccent), t.color(lime ? .text : .accent))] as [(String, Color, Color)] {
                XCTAssertGreaterThanOrEqual(LogFormViewTests.contrast(ink, on: ground, bg), 4.5, "\(lime ? "lime" : "heavyweight") \(name)")
            }
        }
    }

    // MARK: Pictures

    /// Every typed state in both rooms: the glass of a phone, and the whole column (only with FPUI_SHOTS).
    func testPictures() throws {
        guard LogViewTests.shots != nil else { throw XCTSkip("no FPUI_SHOTS") }
        for lime in [false, true] {
            func shoot(_ m: LogModel, _ name: String, day: String? = nil, place: String? = nil) throws {
                for (width, height, size, tag) in [(402, 874, .large, "402"), (430, 932, .large, "430"), (375, 667, .large, "375"), (320, 568, .large, "320"), (320, 568, .xxLarge, "320xl")] as [(CGFloat, CGFloat, DynamicTypeSize, String)] {
                    let stage = Stage(m)
                    if let place { stage.kept.go(place, in: m) }
                    if let day { stage.kept.turn(day, in: m) }
                    func save<V: View>(_ v: V, _ glass: CGSize?, _ kind: String) throws {
                        let image = CoachRenderTests.render(v.environment(\.dynamicTypeSize, size), size: glass, phone: lime ? .dark : .light, width: width, passes: 8)
                        try LogViewTests.save(image, "\(lime ? "lime" : "hw")-\(kind)-\(name)-\(tag)")
                    }
                    let edges = EdgeInsets(top: height > 800 ? 59 : 20, leading: 0, bottom: 83, trailing: 0)
                    try save(Host(stage: stage).safeAreaPadding(edges), CGSize(width: width, height: height), "glass")
                    if ["402", "320xl"].contains(tag) { try save(Host(stage: stage, unscrolled: true), nil, "long") }
                }
            }
            for name in ["work", "done", "under", "rest", "run", "before", "nothing"] { try shoot(changed(name, lime: lime), name) }
            let work = try changed("work", lime: lime)
            try shoot(work, "work-pull", day: "2026-12-23")
            for place in ["run", "body", "plus"] { try shoot(work, "work-\(place)", place: place) }
            try shoot(six(lime: lime), "six")
            // a day whose title is a line shorter than today's stands on the places
            try shoot(changed("before", lime: lime, typed: false), "real-before-push", day: "2026-12-14")
            // the page's own, each place once
            for name in LogViewTests.models {
                let m = try changed(name, lime: lime, typed: false)
                try shoot(m, "real-" + name)
                if ["monday", "none", "runs-done", "places", "odd"].contains(name) { for p in m.places.dropFirst() { try shoot(m, "real-\(name)-\(p.id.replacingOccurrences(of: ":", with: "-"))", place: p.id) } }
            }
        }
    }
}
#endif
