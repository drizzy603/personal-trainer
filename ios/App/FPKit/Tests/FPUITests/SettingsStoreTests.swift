#if os(iOS)
import XCTest
import FPCore
@testable import FPUI

/// The native Settings' store (build 65): models in order, a press shown at once until the page's word, one intent a
/// row at a time, the pages open, a text saved once, the key and an import's words kept to themselves.
@MainActor
final class SettingsStoreTests: XCTestCase {
    /// The page's side: what it was asked, and its answers when the case gives them.
    @MainActor
    final class Page {
        var asked: [(intent: Intent, done: (PageLink.Outcome) -> Void)] = []
        var toasts: [ToastRequest] = []
        var intents: [Intent] { asked.map(\.intent) }
        /// The intents but `settings.page`.
        var acts: [Intent] { intents.filter { $0.name != "settings.page" } }
        var paths: [[String]] { intents.compactMap { if case .settingsPage(let p) = $0 { return p } else { return nil } } }

        func answer(_ outcome: PageLink.Outcome, last name: String) {
            guard let i = asked.lastIndex(where: { $0.intent.name == name }) else { return XCTFail("\(name) was never asked") }
            asked[i].done(outcome)
        }
    }

    @MainActor
    final class Stage: SettingsStage {
        var paths: [Bool] = []
        var picks: [String] = []
        var ends = 0
        var drops = 0
        func pathChanged(animated: Bool) { paths.append(animated) }
        func modelChanged() {}
        func pickFile(for id: String) { picks.append(id) }
        func dropPicker() { drops += 1 }
        func endEditing() { ends += 1 }
        var titles = 0
        func readTitle() { titles += 1 }
    }

    static let done = PageLink.Outcome.answered(.done(IntentReply(json: try! JSONText.parse("{\"ok\":true}"))))
    static func refused(_ why: String) -> PageLink.Outcome { .answered(.refused(why)) }

    private let page = Page()
    private let stage = Stage()

    private func store(_ change: (inout SettingsFixtures.State) -> Void = { _ in }) -> SettingsStore {
        let s = SettingsStore()
        s.hooks.ask = { [page] in page.asked.append(($0, $1)) }
        s.hooks.toast = { [page] in page.toasts.append($0) }
        s.stage = stage
        s.apply(SettingsFixtures.model(change))
        return s
    }

    private func on(_ s: SettingsStore, _ id: String) -> Bool { s.isOn(s.model!.row(id)!) }

    private func turn(_ seconds: TimeInterval = 0.05) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    /// Turns the run loop until `done` holds: work on another thread takes as long as the Mac is busy (a fixed 0.3 s was too
    /// short for a file's read on the joined tree's first run). The bound only ends a wait for what never comes.
    private func wait(_ what: String, file: StaticString = #filePath, line: UInt = #line, until done: () -> Bool) {
        let end = Date().addingTimeInterval(30)
        while !done() {
            guard Date() < end else { return XCTFail("never: \(what)", file: file, line: line) }
            turn(0.01)
        }
    }

    // MARK: Models

    func testOnlyANewerRevOfItsDocumentReplacesTheModelAndAnotherDocumentsAlways() {
        let s = store { $0.rev = 5 }
        XCTAssertFalse(s.apply(SettingsFixtures.model { $0.rev = 5 }))
        XCTAssertFalse(s.apply(SettingsFixtures.model { $0.rev = 4 }))
        XCTAssertTrue(s.apply(SettingsFixtures.model { $0.rev = 6 }))
        XCTAssertTrue(s.apply(SettingsFixtures.model { $0.rev = 1; $0.boot = "b-2" }))
        XCTAssertEqual(s.model?.boot, "b-2")
    }

    // MARK: A press

    func testAPressShowsTheWantedValueAtOnceAndTheFirstModelAfterTheAnswerDecides() {
        let s = store()
        s.press("tabs.golf", value: "on")
        XCTAssertEqual(page.intents, [.settingsAct(id: "tabs.golf", value: "on")])
        XCTAssertTrue(on(s, "tabs.golf"), "what the owner asked for stands at once")
        // a model from before the answer (the page had it on its way) decides nothing
        s.apply(SettingsFixtures.model { $0.rev = 2 })
        XCTAssertTrue(on(s, "tabs.golf"))
        page.answer(Self.done, last: "settings.act")
        XCTAssertTrue(on(s, "tabs.golf"), "the answer alone changes nothing")
        s.apply(SettingsFixtures.model { $0.rev = 3 })
        XCTAssertFalse(on(s, "tabs.golf"), "a fourth tab: the page says it is still off")
        XCTAssertTrue(page.toasts.isEmpty)
    }

    func testARefusalAndAFailurePutTheValueBackAndOnlyAFailureHasAToast() {
        let s = store()
        s.press("workout.weight", value: "kg")
        XCTAssertEqual(s.chosen(s.model!.row("workout.weight")!), "kg")
        page.answer(Self.refused("stale"), last: "settings.act")
        XCTAssertEqual(s.chosen(s.model!.row("workout.weight")!), "lb")
        XCTAssertTrue(page.toasts.isEmpty)
        for lost in [PageLink.Outcome.notLinked, .documentGone, .answered(.failed(.timeout))] {
            page.toasts = []
            s.press("workout.weight", value: "kg")
            page.answer(lost, last: "settings.act")
            XCTAssertEqual(s.chosen(s.model!.row("workout.weight")!), "lb", lost.word)
            XCTAssertEqual(page.toasts.map(\.text), ["That didn\u{2019}t go through \u{2014} try again"], lost.word)
            XCTAssertEqual(page.toasts.first?.style, .err)
            turn(0.02)
        }
    }

    func testSeveralIntentsLostAtOnceGiveOneToast() {
        let s = store()
        s.press("tabs.golf", value: "on")
        s.press("tabs.yoga", value: "on")
        s.documentGone(keep: true)
        XCTAssertFalse(on(s, "tabs.golf"))
        page.asked.forEach { $0.done(.documentGone) }
        XCTAssertEqual(page.toasts.count, 1)
    }

    func testWhileAnIntentIsOutItsRowSendsNothingMoreAndAnotherRowDoes() {
        let s = store()
        s.press("tabs.golf", value: "on")
        s.press("tabs.golf", value: "off")
        XCTAssertEqual(page.intents.count, 1)
        XCTAssertTrue(on(s, "tabs.golf"))
        s.press("tabs.yoga", value: "on")
        XCTAssertEqual(page.intents.count, 2)
        page.answer(Self.done, last: "settings.act")
    }

    func testARowThatRunsSomethingTakesNoSecondPressUntilTheModelThatFollows() {
        let s = store()
        for id in ["programme.restore", "programme.routines"] {
            page.asked = []
            s.press(id, value: nil)
            page.asked[0].done(Self.done)
            s.press(id, value: nil)
            XCTAssertEqual(page.intents.count, 1, id)
        }
        s.apply(SettingsFixtures.model { $0.rev = 2 })
        page.asked = []
        s.press("programme.restore", value: nil)
        XCTAssertEqual(page.intents, [.settingsAct(id: "programme.restore", value: nil)])
    }

    func testAnAnswerThatNoModelFollowsPutsTheRowBackByItself() {
        let s = store()
        s.settleSeconds = 0.05
        s.press("tabs.golf", value: "on")
        turn(0.2)
        XCTAssertTrue(on(s, "tabs.golf"), "not before the answer")
        page.answer(Self.done, last: "settings.act")
        wait("the row back") { !on(s, "tabs.golf") }
    }

    func testABusyADisabledAndAnUnknownRowTakeNoPress() {
        let s = store { $0.busy = ["data.export"]; $0.disabled = ["programme.new"] }
        for id in ["data.export", "programme.new", "no.such.row", "about.build", "coach.key.note"] { s.press(id, value: nil) }
        XCTAssertTrue(page.intents.isEmpty)
    }

    func testEachKindSendsItsIntent() {
        let s = store { $0.key = false }
        s.press("about.how", value: nil)
        s.press("programme.new", value: nil)
        s.press("workout.reminder", value: nil)
        s.press("rest.pick", value: "120")
        s.press("coach.setkey", value: "sk-ant-canary-1")
        XCTAssertEqual(page.intents, [.settingsOpen(id: "about.how"), .settingsAct(id: "programme.new", value: nil),
                                      .settingsAct(id: "workout.reminder", value: "off"), .settingsAct(id: "rest.pick", value: "120"),
                                      .settingsSetKey(secret: "sk-ant-canary-1")])
        let k = store()
        page.asked = []
        k.press("coach.usage.reset", value: nil)
        XCTAssertEqual(page.intents, [.settingsAct(id: "coach.usage.reset", value: nil)], "a note's act is a row of its own")
    }

    func testAValueTheRowAlreadyShowsOrDoesNotOfferIsNotSent() {
        let s = store()
        s.press("rest.pick", value: "90")
        s.press("rest.pick", value: "95")
        s.press("rest.pick", value: nil)
        s.press("tabs.run", value: "on")
        s.press("tabs.run", value: "maybe")
        XCTAssertTrue(page.intents.isEmpty)
    }

    // MARK: The pages

    func testARowOpensItsPageOverTheScreenItStandsOnAndThePageIsTold() {
        let s = store()
        s.press("programme.schedule", value: nil)
        s.press("programme.schedule", value: nil)
        s.press("schedule.wed", value: nil)
        XCTAssertEqual(s.path, ["schedule", "day.wed"])
        XCTAssertEqual(page.intents, [.settingsPage(path: ["schedule"]), .settingsPage(path: ["schedule", "day.wed"])])
        XCTAssertEqual(stage.paths, [true, true])
        s.stackIs(["schedule"])
        XCTAssertEqual(page.paths.last, ["schedule"])
        XCTAssertEqual(stage.paths.count, 2, "UIKit moved the stack itself")
        XCTAssertEqual(s.focus?.id, "schedule.wed", "VoiceOver goes back to the row that opened the page")
    }

    /// Six of the page's sheets are pages of the list: their rows open a page, never a sheet, and the page is told which,
    /// since it builds a page's long rows only while that page is open.
    func testTheRowsWhoseSheetsBecamePagesOpenThem() {
        let rows = ["programme.history": "history", "data.health": "health", "about.copy": "copy",
                    "about.coach": "nativecoach", "about.bar": "bar", "about.errors": "errors"]
        XCTAssertEqual(rows.values.sorted(), SettingsFixtures.sheets.sorted())
        for (row, opens) in rows {
            let s = store()
            page.asked = []
            s.press(row, value: nil)
            XCTAssertEqual(s.path, [opens], row)
            XCTAssertEqual(page.intents, [.settingsPage(path: [opens])], row)
        }
    }

    func testAPageThatLeavesTheModelGoesBackToTheLastOneThatIsThere() {
        let s = store()
        s.press("programme.schedule", value: nil)
        s.press("schedule.wed", value: nil)
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.without = ["day.wed"] })
        XCTAssertEqual(s.path, ["schedule"])
        XCTAssertEqual(page.paths.last, ["schedule"])
        XCTAssertEqual(s.page("day.wed")?.title, "Wednesday", "it keeps its words while it slides away")
        s.apply(SettingsFixtures.model { $0.rev = 3; $0.without = ["day.wed", "schedule"] })
        XCTAssertEqual(s.path, [])
    }

    func testARouteIsFollowedOncePerDocumentAndNumberAndThePageIsToldWhereItStands() {
        let s = store { $0.route = ["path": ["schedule", "day.wed"], "n": 1] }
        XCTAssertEqual(s.path, ["schedule", "day.wed"])
        XCTAssertEqual(page.paths, [["schedule", "day.wed"]])
        XCTAssertEqual(stage.paths, [false], "a place asked for is there at once")
        s.stackIs([])
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.route = ["path": ["schedule", "day.wed"], "n": 1] })
        XCTAssertEqual(s.path, [], "once")
        s.apply(SettingsFixtures.model { $0.rev = 3; $0.route = ["path": [], "at": "programme", "n": 2] })
        XCTAssertEqual(s.place?.at, "programme")
        XCTAssertNil(s.place?.page)
        XCTAssertEqual(page.paths.last, [], "told even where nothing moved")
        s.apply(SettingsFixtures.model { $0.boot = "b-2"; $0.route = ["path": ["storage"], "n": 1] })
        XCTAssertEqual(s.path, ["storage"], "another document counts from one again")
        s.apply(SettingsFixtures.model { $0.boot = "b-2"; $0.rev = 2; $0.route = ["path": ["schedule", "nowhere"], "n": 2] })
        XCTAssertEqual(s.path, ["schedule"], "as far as the pages are there")
    }

    func testANewDocumentIsToldThePageThatIsOpen() {
        let s = store()
        s.linked()
        XCTAssertTrue(page.intents.isEmpty)
        s.press("about.theme", value: nil)
        s.documentGone(keep: true)
        XCTAssertEqual(s.path, ["theme"])
        XCTAssertNotNil(s.model)
        s.linked()
        XCTAssertEqual(page.paths, [["theme"], ["theme"]])
        s.documentGone(keep: false)
        XCTAssertNil(s.model)
        XCTAssertEqual(s.path, [])
    }

    func testARetapGoesBackToTheListAndThenToItsTop() {
        let s = store()
        s.press("programme.schedule", value: nil)
        s.press("schedule.wed", value: nil)
        s.retap()
        XCTAssertEqual(s.path, [])
        XCTAssertNil(s.place)
        s.retap()
        XCTAssertEqual(s.place, SettingsStore.Place(seq: s.place!.seq, page: nil, at: nil, animated: true))
    }

    // MARK: Texts

    func testATextSavesOnceWhenItsFieldIsLeftAndOnlyWhenItChanged() {
        let s = store()
        s.press("name", value: nil)
        s.began("name.first")
        s.typed("name.first", "Alexa")
        XCTAssertTrue(page.acts.isEmpty, "not while it is typed")
        s.ended("name.first")
        XCTAssertEqual(page.acts, [.settingsAct(id: "name.first", value: "Alexa")])
        XCTAssertEqual(s.text(s.model!.row("name.first")!), "Alexa")
        s.left()
        s.stackIs([])
        XCTAssertEqual(page.acts.count, 1, "once")
        page.answer(Self.done, last: "settings.act")
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.name = "Alexa" })
        for same in ["Alexa", " Alexa "] {
            s.began("name.first")
            s.typed("name.first", same)
            s.ended("name.first")
        }
        XCTAssertEqual(page.acts.count, 1)
    }

    /// Every way out of a field that is not the field's own: the back button or a swipe, another tab or the app going
    /// away, another row, a retap, a sheet of the page's.
    func testATextSavesWhicheverWayItsFieldIsLeftAndBeforeAnythingElseOfThatMoment() {
        let ways: [(String, (SettingsStore) -> Void)] = [
            ("back", { $0.stackIs(["schedule"]) }), ("left", { $0.left() }), ("retap", { $0.retap() }), ("visit", { $0.visit(true) }),
            ("another row", { $0.press("day.mon.pick", value: "Pull") }), ("a row that is busy", { $0.press("data.export", value: nil) }),
        ]
        for (name, leave) in ways {
            page.asked = []
            let s = store { $0.busy = ["data.export"] }
            s.press("programme.schedule", value: nil)
            s.press("schedule.mon", value: nil)
            s.began("day.mon.name.push")
            s.typed("day.mon.name.push", "Heavy day")
            page.asked = []
            leave(s)
            XCTAssertEqual(page.intents.first, .settingsAct(id: "day.mon.name.push", value: "Heavy day"), name)
            s.ended("day.mon.name.push")
            XCTAssertEqual(page.intents.filter { $0 == .settingsAct(id: "day.mon.name.push", value: "Heavy day") }.count, 1, name)
        }
    }

    func testARefusedNameGivesTheOldOneBackAndIsNotSentAgain() {
        let s = store { $0.pushName = "Chest" }
        s.began("day.mon.name.push")
        s.typed("day.mon.name.push", "Pull")
        s.left()
        page.answer(Self.done, last: "settings.act")
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.pushName = "Chest" })
        s.ended("day.mon.name.push")
        XCTAssertEqual(page.acts.count, 1, "the page has said no to this one")
        XCTAssertEqual(s.text(s.model!.row("day.mon.name.push")!), "Chest")
        s.began("day.mon.name.push")
        s.typed("day.mon.name.push", "Pull")
        s.ended("day.mon.name.push")
        XCTAssertEqual(page.acts.count, 2, "typed anew, it is asked anew")
    }

    /// The field is left before the page has answered: a refused name is still sent once, and words typed after it go.
    func testANameRefusedAfterItsFieldWasLeftIsNotSentAgain() {
        for later in [nil, "Back"] {
            page.asked = []
            let s = store { $0.pushName = "Chest" }
            s.began("day.mon.name.push")
            s.typed("day.mon.name.push", "Pull")
            s.away()
            if let later { s.typed("day.mon.name.push", later) }
            s.ended("day.mon.name.push")
            page.asked[0].done(Self.refused("invalid"))
            XCTAssertEqual(page.acts, [.settingsAct(id: "day.mon.name.push", value: "Pull")]
                                       + (later.map { [.settingsAct(id: "day.mon.name.push", value: $0)] } ?? []), later ?? "nothing more")
            guard later == nil else { continue }
            XCTAssertEqual(s.text(s.model!.row("day.mon.name.push")!), "Chest")
            s.began("day.mon.name.push")
            s.typed("day.mon.name.push", "Pull")
            s.ended("day.mon.name.push")
            XCTAssertEqual(page.acts.count, 2, "typed anew, it is asked anew")
        }
    }

    func testWordsTypedWhileTheirRowsIntentIsOutGoAfterItsAnswer() {
        let s = store()
        s.began("name.first")
        s.typed("name.first", "Al")
        s.ended("name.first")
        s.began("name.first")
        s.typed("name.first", "Alba")
        s.ended("name.first")
        XCTAssertEqual(page.acts.count, 1)
        page.asked[0].done(Self.done)
        XCTAssertEqual(page.acts.last, .settingsAct(id: "name.first", value: "Alba"))
    }

    func testANameWhoseRowLeftTheModelWhileItWasTypedStillGoesToItsDay() {
        let s = store()
        s.began("day.mon.name.push")
        s.typed("day.mon.name.push", "Heavy day")
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.monday = "Rest" })
        s.ended("day.mon.name.push")
        XCTAssertEqual(page.acts, [.settingsAct(id: "day.mon.name.push", value: "Heavy day")])
    }

    // MARK: The key

    func testAHalfTypedKeyGoesWithTheListTheAppAndTheDocument() {
        let ways: [(String, (SettingsStore) -> Void)] = [
            ("left", { $0.left() }), ("a page over the list", { $0.press("about.theme", value: nil) }),
            ("the document", { $0.documentGone(keep: false) }), ("torn down", { $0.tearDown() }),
            ("the row went", { $0.apply(SettingsFixtures.model { $0.rev = 2 }) }),
        ]
        for (name, leave) in ways {
            let s = store { $0.key = false }
            s.keyTyped(true)
            let field = s.keyField
            leave(s)
            XCTAssertNotEqual(s.keyField, field, name)
            XCTAssertFalse(s.keyTyped, name)
        }
        let s = store { $0.key = false }
        s.keyTyped(true)
        let field = s.keyField
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.key = false })
        s.press("tabs.golf", value: "on")
        XCTAssertEqual(s.keyField, field, "a model of the same rows, or another row, leaves it alone")
        s.away()
        XCTAssertEqual(s.keyField, field, "and so does the app covered for a moment (Control Centre, Face ID)")
        XCTAssertTrue(s.keyTyped)
    }

    func testNoPrintedFormHoldsTheKeyATextOrTheWordsOfAFile() {
        let canary = "canary-7731"
        let s = store { $0.key = false }
        s.press("coach.setkey", value: "sk-ant-" + canary)
        page.answer(.answered(.failed(.timeout)), last: "settings.setKey")
        s.press("data.import", value: "{\"kt_sessions\":\"\(canary)\"}")
        page.answer(.documentGone, last: "settings.restore")
        s.began("name.first")
        s.typed("name.first", canary)
        s.left()
        page.answer(Self.refused("stale"), last: "settings.act")
        XCTAssertEqual(page.acts.count, 3)
        var printed = "\(s.describe())\(s.events)\(s.outcomes)\(s.toasts)\(page.toasts)"
        printed += page.acts.filter { $0.name != "settings.act" }.map { "\($0)" }.joined()
        XCTAssertFalse(printed.contains(canary), printed)
    }

    // MARK: A file

    func testAFileIsReadAwayFromTheMainThreadAndHandedOverOnce() throws {
        let s = store()
        s.readFile = { _ in
            XCTAssertFalse(Thread.isMainThread)
            Thread.sleep(forTimeInterval: 0.5)   // a slow file: what is asked in the meantime waits for it
            return .text("{}")
        }
        s.press("data.import", value: nil)
        s.press("data.import", value: nil)
        XCTAssertEqual(stage.picks, ["data.import"], "one picker")
        s.picked("data.import", URL(fileURLWithPath: "/dev/null"))
        XCTAssertTrue(s.isBusy(s.model!.row("data.import")!))
        s.press("data.import", value: nil)
        wait("the file handed over") { !page.intents.isEmpty }
        turn()
        XCTAssertEqual(page.intents, [.settingsRestore(text: "{}")])
        XCTAssertTrue(s.isBusy(s.model!.row("data.import")!), "it spins until the model says otherwise")
        page.answer(Self.done, last: "settings.restore")
        XCTAssertTrue(s.isBusy(s.model!.row("data.import")!))
        s.apply(SettingsFixtures.model { $0.rev = 2 })
        XCTAssertFalse(s.isBusy(s.model!.row("data.import")!))
        XCTAssertEqual(stage.picks.count, 1)
    }

    func testAPickerClosedWithoutAFileSendsNothing() {
        let s = store()
        s.press("data.import", value: nil)
        s.picked("data.import", nil)
        turn()
        XCTAssertTrue(page.intents.isEmpty)
        XCTAssertFalse(s.isBusy(s.model!.row("data.import")!))
        s.press("data.import", value: nil)
        XCTAssertEqual(stage.picks.count, 2)
    }

    /// Settings went back to the page with the picker still up: it goes, and what it may still bring is nobody's.
    func testAPickerStillUpGoesWhenSettingsIsThePagesAgain() {
        let s = store()
        s.setAside()
        XCTAssertEqual(stage.drops, 0, "none is up")
        s.press("data.import", value: nil)
        s.setAside()
        XCTAssertEqual(stage.drops, 1)
        s.picked("data.import", URL(fileURLWithPath: "/dev/null"))
        turn()
        XCTAssertTrue(page.intents.isEmpty)
        s.press("data.import", value: nil)
        XCTAssertEqual(stage.picks.count, 2, "and the row works again")
    }

    func testAFileTooLargeOrNotTextIsRefusedHere() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("set-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func file(_ name: String, _ data: Data) throws -> URL {
            let u = dir.appendingPathComponent(name)
            try data.write(to: u)
            return u
        }
        let text = try file("a.json", Data("\u{FEFF}{\"a\":\"\u{00E9}\"}".utf8))
        XCTAssertEqual(SettingsImport.read(text), .text("{\"a\":\"\u{00E9}\"}"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: text.path), "the copy goes again")
        XCTAssertEqual(SettingsImport.read(try file("b.json", Data([0x7B, 0xFF, 0xFE, 0x7D]))), .unreadable)
        XCTAssertEqual(SettingsImport.read(dir.appendingPathComponent("none.json")), .gone, "no word on what stood in it")
        XCTAssertEqual(SettingsImport.read(try file("c.json", Data(count: SettingsImport.limit + 1))), .tooLarge)
        for (answer, words) in [(SettingsImport.Read.tooLarge, "Import failed \u{2014} the file is over 20 MB"),
                                (.gone, "Import failed \u{2014} try again"),
                                (.unreadable, "Import failed \u{2014} invalid file")] {
            page.toasts = []
            let s = store()
            s.readFile = { _ in answer }
            s.press("data.import", value: nil)
            s.picked("data.import", dir)
            wait("its words") { !page.toasts.isEmpty }
            turn()
            XCTAssertEqual(page.toasts.map(\.text), [words])
            XCTAssertFalse(s.isBusy(s.model!.row("data.import")!))
        }
        XCTAssertTrue(page.intents.isEmpty)
    }

    // MARK: A visit, the end

    func testAVisitTakesTheKeysAndItsEndGivesVoiceOverTheRowThatOpenedIt() {
        let s = store()
        s.press("about.how", value: nil)
        page.answer(Self.done, last: "settings.open")
        s.visit(true)
        XCTAssertEqual(stage.ends, 1)
        XCTAssertNil(s.focus)
        s.visit(false)
        XCTAssertEqual(s.focus?.id, "about.how")
        s.press("about.how", value: nil)
        XCTAssertEqual(page.acts.count, 2, "the row opens again")
        let seq = s.focus?.seq
        page.answer(Self.refused("busy"), last: "settings.open")
        s.visit(true)
        s.visit(false)
        XCTAssertEqual(s.focus?.seq, seq, "a sheet the page opened by itself has no row")
    }

    /// The shell's question over the list goes and VoiceOver is back on the row that asked, or, when the answer's work took
    /// that row away (Remove key), on the first row of its section, a section gone too on the title.
    func testAQuestionsEndGivesVoiceOverTheRowThatAsked() {
        let s = store()
        s.press("coach.removekey", value: nil)
        XCTAssertFalse(s.returnsFocus, "no question yet")
        s.question(true)
        XCTAssertTrue(s.returnsFocus)
        XCTAssertNil(s.focus)
        s.question(false)
        XCTAssertFalse(s.returnsFocus, "once")
        XCTAssertEqual(s.focus?.id, "coach.removekey", "answered: the row, whatever the answer")
        page.answer(Self.done, last: "settings.act")
        let said = s.focus?.seq
        s.apply(SettingsFixtures.model { $0.rev = 2 })
        XCTAssertEqual(s.focus?.seq, said, "a model that keeps the row says nothing again")
        s.apply(SettingsFixtures.model { $0.rev = 3; $0.key = false })
        XCTAssertEqual(s.focus?.id, "coach.profile", "the row went with the key: the first of its section")
        s.apply(SettingsFixtures.model { $0.rev = 4 })
        s.apply(SettingsFixtures.model { $0.rev = 5; $0.without = ["coach.profile"] })
        XCTAssertEqual(s.focus?.id, "coach.profile", "that is the end of it")

        // the row gone while its question was open, and its section with it: the title
        s.press("programme.restore", value: nil)
        s.question(true)
        s.apply(SettingsFixtures.model { $0.rev = 6; $0.only = ["name", "data.export"] })
        XCTAssertTrue(s.returnsFocus)
        s.question(false)
        XCTAssertEqual(s.focus?.id, SettingsStore.title)
        XCTAssertEqual(stage.titles, 0, "the list draws its title itself")
    }

    /// An import asks once its file is read; a question no row asked for, one whose page was left, and one answered long
    /// before a row goes move VoiceOver nowhere of the store's.
    func testOnlyARowThatAskedTakesVoiceOverBack() {
        let s = store()
        s.question(true)
        XCTAssertFalse(s.returnsFocus, "nothing was pressed")
        s.question(false)
        XCTAssertNil(s.focus)
        s.press("data.import", value: "{}")
        s.question(true)
        s.question(true)   // another took its place
        s.question(false)
        XCTAssertEqual(s.focus?.id, "data.import")
        let seq = s.focus?.seq
        s.press("programme.schedule", value: nil)
        s.question(true)
        XCTAssertFalse(s.returnsFocus, "the list was left since")
        s.question(false)
        s.stackIs([])
        s.returnSeconds = 0
        s.press("data.export", value: nil)
        s.question(true)
        s.question(false)
        XCTAssertEqual(s.focus?.id, "data.export")
        XCTAssertNotEqual(s.focus?.seq, seq)
        turn()
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.without = ["data.export"] })
        XCTAssertEqual(s.focus?.id, "data.export", "long after: VoiceOver may be anywhere by now")
        // on a page the title is the bar's
        s.returnSeconds = 5
        s.press("programme.schedule", value: nil)
        s.press("schedule.mon", value: nil)
        s.press("day.mon.autoname.push", value: nil)
        s.question(true)
        s.question(false)
        XCTAssertEqual(s.focus?.id, "day.mon.autoname.push")
        s.apply(SettingsFixtures.model { $0.rev = 3; $0.monday = "Run" })
        XCTAssertEqual(stage.titles, 1)
    }

    /// A name's field with a row under it goes up, its group's heading with it, as it takes the keys, and once more when
    /// they are up (before, the page may end too soon to go that far). A field with nothing under it stays where it is.
    func testAFieldWithARowUnderItGoesUpWhenItTakesTheKeys() {
        let s = store()
        s.press("programme.schedule", value: nil)
        s.press("schedule.mon", value: nil)
        s.began("day.mon.name.push")
        let first = s.place
        XCTAssertEqual(first?.page, "day.mon")
        XCTAssertEqual(first?.at, "day.mon.name")
        XCTAssertEqual(first?.animated, true)
        if let first { s.placed(first) }
        s.keysAreUp()
        XCTAssertEqual(s.place?.at, "day.mon.name")
        XCTAssertNotEqual(s.place?.seq, first?.seq)
        if let p = s.place { s.placed(p) }
        s.keysAreUp()
        XCTAssertNil(s.place, "another keyboard while it is typed in moves nothing")
        s.ended("day.mon.name.push")
        s.began("day.mon.name.push")
        if let p = s.place { s.placed(p) }
        s.ended("day.mon.name.push")
        s.keysAreUp()
        XCTAssertNil(s.place, "left before they were up")
        s.apply(SettingsFixtures.model { $0.rev = 2; $0.without = ["day.mon.autoname.push"] })
        s.began("day.mon.name.push")
        s.keysAreUp()
        XCTAssertNil(s.place, "nothing under it")
        s.ended("day.mon.name.push")
        s.stackIs([])
        s.press("name", value: nil)
        s.began("name.first")
        s.keysAreUp()
        XCTAssertNil(s.place, "nor under the name's")
    }

    /// The text field's own scroll, which starts as the keys are up, can win over the one asked for then, and it ends with
    /// the field on the keys and the row under it behind them (an iPhone SE, two real taps of nine). Where a page comes to
    /// rest it is asked again, until it rests where it did before.
    func testAPageThatRestsElsewhereIsAskedAgain() {
        let s = store()
        s.press("programme.schedule", value: nil)
        s.press("schedule.mon", value: nil)
        func asked() -> SettingsStore.Place? {
            defer { if let p = s.place { s.placed(p) } }
            return s.place
        }
        /// The page comes to rest and nothing touches it for a moment.
        func rests(_ page: String, _ y: CGFloat) -> SettingsStore.Place? {
            s.rested(page, at: y)
            XCTAssertNil(s.place, "never within the scroll view's own update")
            RunLoop.main.run(until: Date().addingTimeInterval(0.15))
            return asked()
        }
        func up() {
            s.began("day.mon.name.push")
            _ = asked()
        }
        up()
        XCTAssertNil(rests("day.mon", -55.5), "the keys are not up yet")
        s.keysAreUp()
        XCTAssertNotNil(asked())
        XCTAssertNil(rests("schedule", 10), "another page's")
        let again = rests("day.mon", 94.5)
        XCTAssertEqual(again?.at, "day.mon.name")
        XCTAssertEqual(again?.animated, true)
        XCTAssertNil(rests("day.mon", 94.5), "it goes no further")
        XCTAssertNil(rests("day.mon", 172.5), "and that was the end of it")
        s.ended("day.mon.name.push")

        up()
        s.keysAreUp()
        _ = asked()
        _ = rests("day.mon", 94.5)
        XCTAssertEqual(rests("day.mon", 120)?.animated, false, "a second time it goes there at once")
        s.ended("day.mon.name.push")

        // a finger on the page, before the keys are up or after: it stays where the owner puts it
        up()
        s.movedByHand("day.mon")
        s.keysAreUp()
        XCTAssertNil(asked())
        s.ended("day.mon.name.push")
        up()
        s.keysAreUp()
        _ = asked()
        s.rested("day.mon", at: 17)
        s.movedByHand("day.mon")
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertNil(asked(), "a finger that stops a scroll is a rest first")
        XCTAssertNil(rests("day.mon", 94.5))
        s.ended("day.mon.name.push")

        // the field left, and long after (VoiceOver scrolls to what it reads)
        up()
        s.keysAreUp()
        _ = asked()
        s.rested("day.mon", at: 94.5)
        s.ended("day.mon.name.push")
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        XCTAssertNil(asked())
        XCTAssertNil(rests("day.mon", 120))
        s.raiseSeconds = 0
        up()
        s.keysAreUp()
        _ = asked()
        XCTAssertNil(rests("day.mon", 94.5))
    }

    /// Two rows tapped almost at once opened one of the page's sheets on top of the other.
    func testOneOfThePagesScreensOpensAtATime() {
        let s = store()
        s.press("programme.routines", value: nil)
        s.press("coach.profile", value: nil)
        XCTAssertEqual(page.acts, [.settingsOpen(id: "programme.routines")])
        page.answer(Self.done, last: "settings.open")
        s.press("programme.library", value: nil)
        XCTAssertEqual(page.acts.count, 1, "answered, its sheet still on its way")
        s.visit(true)
        // a finger that was on the list when the sheet came up lifts now
        s.press("coach.profile", value: nil)
        s.press("programme.restore", value: nil)
        s.press("tabs.golf", value: "on")
        s.press("programme.schedule", value: nil)
        XCTAssertEqual(page.acts.count, 1, "nothing under the page's sheet is pressed")
        XCTAssertEqual(s.path, [])
        s.visit(false)
        XCTAssertEqual(s.focus?.id, "programme.routines", "the row that opened it")
        s.press("coach.profile", value: nil)
        XCTAssertEqual(page.acts.last, .settingsOpen(id: "coach.profile"))
        page.answer(Self.refused("busy"), last: "settings.open")
        s.press("programme.library", value: nil)
        XCTAssertEqual(page.acts.last, .settingsOpen(id: "programme.library"), "one the page refused stands in nobody's way")
        s.settleSeconds = 0.05
        page.answer(Self.done, last: "settings.open")
        wait("a sheet that never came forgotten") {
            s.press("about.how", value: nil)
            return page.acts.last == .settingsOpen(id: "about.how")
        }
    }

    func testAnAnswerAfterTheEndIsIgnored() {
        let s = store()
        s.press("tabs.golf", value: "on")
        s.tearDown()
        page.answer(.documentGone, last: "settings.act")
        XCTAssertTrue(page.toasts.isEmpty)
        XCTAssertNil(s.model)
        XCTAssertEqual(s.path, [])
    }
}
#endif
