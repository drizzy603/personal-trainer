#if os(iOS)
import Foundation
import XCTest
import FPCore
@testable import FPUI

/// The store of the tabs drawn from blocks, told it is the Log's (build 67): it asks the page in the Log's words and draws
/// the page a cold start opens on. Everything the two tabs do alike is ProgressStoreTests' to hold.
@MainActor
final class LogStoreTests: XCTestCase {
    /// The Log's model as the page would send it (typed by hand), changed.
    nonisolated static func json(_ name: String = "work", rev: Int = 1, boot: String = "b1", _ change: (inout [String: JSONValue]) -> Void = { _ in }) -> JSONValue {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("FPCoreTests/Fixtures/log/typed/\(name).json")
        var o = try! JSONText.parse(utf8: Data(contentsOf: file)).object!
        o["rev"] = .number(Double(rev))
        o["boot"] = .string(boot)
        change(&o)
        return .object(o)
    }

    private var asked: [Intent] = []
    private var toasts: [String] = []
    private var shared: [String] = []
    private var answers: [String: JSONValue] = [:]

    private func store(_ json: JSONValue = LogStoreTests.json()) throws -> ProgressStore {
        let s = ProgressStore(tab: .log)
        s.hooks.ask = { [weak self] intent, done in
            self?.asked.append(intent)
            guard case .logRead(let what, _, _, _) = intent else { return done(.answered(.done(IntentReply(json: ["ok": true])))) }
            done(.answered(self?.answers[what].map { .done(IntentReply(json: $0)) } ?? .refused("stale")))
        }
        s.hooks.toast = { [weak self] in self?.toasts.append($0.text) }
        s.hooks.share = { [weak self] in self?.shared.append($1) }
        s.native(true)
        s.apply(try LogModel(json: json))
        return s
    }

    /// Today's page of the first place, which is where a cold start opens.
    func testItsFirstScreenIsThePageTheFirstPlaceOpensOn() throws {
        let m = try LogModel(json: Self.json())
        let page = try XCTUnwrap(m.places[0].page(m.places[0].first))
        XCTAssertFalse(page.blocks.isEmpty)
        let s = try store()
        XCTAssertEqual(s.model?.title, page.title)
        XCTAssertEqual(s.model?.blocks, page.blocks)
        XCTAssertNil(s.model?.pill)
        XCTAssertEqual(s.model?.today, m.today)
    }

    /// Every press and every read is one of the Log's own intents: Progress' page would refuse them, or worse, answer.
    func testItAsksInTheLogsOwnWords() throws {
        let s = try store()
        answers["page"] = ["ok": true, "page": ["key": "thisweek", "title": "This week", "blocks": []]]
        s.press(.act("skip:2026-12-24:Legs", value: nil), on: nil)
        s.press(.page("thisweek"), on: nil)
        XCTAssertEqual(s.path, ["thisweek"])
        s.press(.share(what: .week, key: "2026-12-21"), on: "thisweek")
        s.press(.open("build:Arms", args: nil), on: "thisweek")
        XCTAssertEqual(asked, [.logAct(id: "skip:2026-12-24:Legs", value: nil), .logRead(what: "page", key: "thisweek", fields: nil, text: nil),
                               .logShare(what: "week", key: "2026-12-21"), .logOpen(id: "build:Arms", args: nil)])
    }

    /// The picture is read by the Log's own read; one without a name of the page's has the tab's.
    func testItsPictureIsReadAndNamedAsTheLogs() throws {
        let s = try store()
        s.press(.share(what: .workout, key: "7"), on: nil)
        answers["picture"] = ["ok": true, "png": .string(Data([1, 2, 3]).base64EncodedString())]
        s.apply(try LogModel(json: Self.json(rev: 2) { $0["picture"] = ["what": "workout", "key": "7", "state": "ready"] }))
        XCTAssertEqual(asked.last, .logRead(what: "picture", key: "workout:7", fields: nil, text: nil))
        XCTAssertEqual(shared, ["log.png"])
    }

    /// The pages a route asks for come up; the place, the day and the form in it are not this store's.
    func testARoutesPagesComeUp() throws {
        answers["page"] = ["ok": true, "page": ["key": "thisweek", "title": "This week", "blocks": []]]
        let s = try store(Self.json { $0["route"] = ["place": "workout", "path": ["thisweek"], "n": 1] })
        XCTAssertEqual(s.path, ["thisweek"])
        s.retap()
        XCTAssertEqual(s.path, [])
    }
}
#endif
