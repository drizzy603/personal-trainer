#if os(iOS)
import XCTest
import FPCore
@testable import FPUI

/// The native Progress' store (build 66): models in order, what only the glass knows kept through them, the pages open,
/// the reads behind them, and none of the owner's words in what it reports.
@MainActor
final class ProgressStoreTests: XCTestCase {
    /// The page's side: what it was asked, and its answers when the case gives them.
    @MainActor
    final class Page {
        var asked: [(intent: Intent, done: (PageLink.Outcome) -> Void)] = []
        var toasts: [ToastRequest] = []
        /// The keys read, in order.
        var reads: [String] { asked.compactMap { if case .progressRead("page", let key) = $0.intent { return key } else { return nil } } }
    }

    final class Stage: TabStage {
        var paths: [Bool] = []
        var ends = 0
        func pathChanged(animated: Bool) { paths.append(animated) }
        func modelChanged() {}
        func endEditing() { ends += 1 }
        func readTitle() {}
    }

    private let page = Page()
    private let stage = Stage()

    /// The main screen's model as the page would send it, changed.
    nonisolated static func json(rev: Int = 1, boot: String = "b1", _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> JSONValue {
        var o = try! ProgressViewTests.json("main").object!
        o["rev"] = .number(Double(rev))
        o["boot"] = .string(boot)
        change(&o)
        return .object(o)
    }

    nonisolated static func model(rev: Int = 1, boot: String = "b1", _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> ProgressModel {
        try! ProgressModel(json: json(rev: rev, boot: boot, change))
    }

    nonisolated static func route(_ path: [String], at: String? = nil, n: Int) -> JSONValue {
        .object(["path": .array(path.map(JSONValue.string)), "at": at.map(JSONValue.string) ?? .null, "n": .number(Double(n))])
    }

    private func store(_ m: ProgressModel? = ProgressStoreTests.model()) -> ProgressStore {
        let s = ProgressStore()
        s.hooks.ask = { [page] in page.asked.append(($0, $1)) }
        s.hooks.toast = { [page] in page.toasts.append($0) }
        s.stage = stage
        if let m { s.apply(m) }
        return s
    }

    private var month: ProgressMonths {
        for case .month(let m) in Self.model().blocks { return m }
        fatalError("the fixture has a month")
    }

    // MARK: Models

    func testOnlyANewerRevOfItsDocumentReplacesTheModelAndAnotherDocumentsAlways() {
        let s = store(Self.model(rev: 5))
        XCTAssertFalse(s.apply(Self.model(rev: 5)))
        XCTAssertFalse(s.apply(Self.model(rev: 4)))
        XCTAssertTrue(s.apply(Self.model(rev: 6)))
        XCTAssertTrue(s.apply(Self.model(rev: 1, boot: "b2")))
        XCTAssertEqual(s.model?.boot, "b2")
    }

    /// The month paged to, a switch's side and a range stay through a new model and through a new document; what was typed
    /// is in the model now, and a month that is gone goes.
    func testWhatOnlyTheGlassKnowsStaysThroughANewModelAndANewDocument() {
        let s = store()
        var k = ProgressKept()
        k.months = ["month": "2026-11"]
        k.tabs = ["weeks": "run"]
        k.typed = ["goal.bench": "225"]
        s.keep(k, on: nil)
        s.apply(Self.model(rev: 2))
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"])
        XCTAssertEqual(s.kept(on: nil).tabs, ["weeks": "run"])
        XCTAssertEqual(s.kept(on: nil).typed, [:])
        s.documentGone(keep: true)
        XCTAssertNotNil(s.model, "drawn until the next document's")
        s.apply(Self.model(boot: "b2"))
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"])
        XCTAssertNil(s.place, "and the place it was scrolled to")
        s.apply(Self.model(rev: 2, boot: "b2") { o in
            o["blocks"] = .array(o["blocks"]!.array!.filter { $0["kind"]?.string != "month" })
        })
        XCTAssertEqual(s.kept(on: nil).months, ["month": "2026-11"], "no month to be gone from")
        s.documentGone(keep: false)
        XCTAssertNil(s.model)
        XCTAssertEqual(s.kept(on: nil), ProgressKept(), "Progress is the page's: nothing of it is left")
    }

    /// Once per document and number; a tap on the tab goes to the top.
    func testAPlaceIsFollowedOnceAndATapOnTheTabGoesToTheTop() {
        let s = store(Self.model { $0["route"] = Self.route([], at: "weeks", n: 1) })
        let first = s.place
        XCTAssertEqual(first?.at, "weeks")
        XCTAssertNil(first?.page)
        XCTAssertEqual(first?.animated, false)
        s.placed(first!)
        XCTAssertNil(s.place)
        s.apply(Self.model(rev: 2) { $0["route"] = Self.route([], at: "weeks", n: 1) })
        XCTAssertNil(s.place, "the same number again")
        s.apply(Self.model(rev: 3) { $0["route"] = Self.route([], at: "month", n: 2) })
        XCTAssertEqual(s.place?.at, "month")
        s.apply(Self.model(rev: 1, boot: "b2") { $0["route"] = Self.route([], at: "weeks", n: 1) })
        XCTAssertEqual(s.place?.at, "weeks", "another document counts anew")
        s.retap()
        XCTAssertNil(s.place?.at)
        XCTAssertEqual(s.place?.animated, true)
        XCTAssertTrue(stage.paths.isEmpty)
    }

    func testAnUnknownBlockIsSaidOnce() {
        let odd: (inout [String: JSONValue]) -> Void = { o in o["blocks"] = .array(o["blocks"]!.array! + [.object(["kind": "wheel", "id": "w"])]) }
        let s = store(Self.model(odd))
        s.apply(Self.model(rev: 2, odd))
        XCTAssertEqual(s.events.filter { $0.contains("wheel") }.count, 1)
        XCTAssertEqual(s.model?.blocks.count, Self.model().blocks.count)
    }

    func testAShortWordOfAScreensIsAToast() {
        let s = store()
        s.actions(on: nil).say("Nothing logged on December 3")
        XCTAssertEqual(page.toasts.map(\.text), ["Nothing logged on December 3"])
        XCTAssertEqual(page.toasts.first?.style, .ok)
    }

    func testAVisitAndLeavingTakeTheKeysFromAField() {
        let s = store()
        s.visit(true)
        XCTAssertTrue(s.visiting)
        XCTAssertEqual(stage.ends, 1)
        s.visit(false)
        XCTAssertEqual(stage.ends, 1)
        s.left()
        XCTAssertEqual(stage.ends, 2)
    }

    /// Lift names, titles, figures and what is typed are the owner's: none of it is in the report.
    func testTheReportHoldsNoneOfTheOwnersWords() {
        let s = store()
        var k = s.kept(on: nil)
        k.typed = ["goal.bench": "SECRETTEXT"]
        k.open = ["log/SECRETTEXT/0"]
        s.keep(k, on: nil)
        let said = String(describing: s.describe())
        for word in ["Bench", "Squat", "SECRETTEXT", "185", "207"] { XCTAssertFalse(said.contains(word), word) }
        XCTAssertTrue(said.contains("month"))
        XCTAssertEqual((s.describe()["main"] as? [String: Any])?["typed"] as? Int, 1)
        XCTAssertEqual(ProgressStore.word("lift:Bench Press"), "lift")
        XCTAssertEqual(ProgressStore.word(["lift:Bench Press", "day:2026-12-17"]), "lift > day")
    }
}
#endif
