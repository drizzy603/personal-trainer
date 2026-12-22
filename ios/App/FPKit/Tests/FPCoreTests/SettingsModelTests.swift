import Foundation
import XCTest
import FPCore

/// SettingsModel v1 (build 65): the decoder's rules, on the hand-made `Fixtures/settings/kinds.json` (a row of every
/// kind with its fields, a kind no build knows, an entry that is no row, a row of wrong types) and on small models.
final class SettingsModelTests: XCTestCase {
    private func kinds() throws -> SettingsModel { try SettingsModel.decode(utf8: FixtureFiles.data("settings/kinds.json")) }

    private func decode(_ json: JSONValue) throws -> SettingsModel { try SettingsModel(json: json) }

    /// One row in one section.
    private func row(_ fields: [String: JSONValue]) throws -> SettingsModel.Row {
        try XCTUnwrap(decode(["v": 1, "sections": [["id": "s", "rows": [.object(fields)]]]]).sections.first?.rows.first)
    }

    /// Every settings fixture decodes, from bytes and from text alike.
    func testEverySettingsFixtureDecodes() throws {
        let files = FixtureFiles.files(in: "settings")
        XCTAssertGreaterThanOrEqual(files.count, 1)
        for url in files {
            let data = try Data(contentsOf: url)
            let m = try SettingsModel.decode(utf8: data)
            XCTAssertEqual(m, try SettingsModel.decode(json: String(decoding: data, as: UTF8.self)), url.lastPathComponent)
            XCTAssertEqual(m.v, SettingsModel.version, url.lastPathComponent)
            XCTAssertEqual(m.tokens.rejected, [], url.lastPathComponent)
        }
    }

    func testEveryKindDecodes() throws {
        let m = try kinds()
        XCTAssertEqual([m.v, m.rev], [1, 7])
        XCTAssertEqual(m.boot, "b-kinds")
        XCTAssertEqual(m.room, .heavyweight)
        XCTAssertTrue(m.paper)
        XCTAssertEqual(m.appearance, .light)
        XCTAssertFalse(m.dynTypeOn)
        XCTAssertEqual(m.title, "Settings")
        XCTAssertEqual(m.sections.map(\.id), ["me", "coach", "workout", "data", "odd", "foot"])
        XCTAssertEqual(m.sections.map(\.head), [nil, "AI Coach", "Workout", "Data", nil, nil], "a head of the wrong type is as unset")
        XCTAssertEqual(m.pages.map(\.id), ["name", "errors"])
        XCTAssertEqual(m.page("name")?.title, "Your name")
        XCTAssertNil(m.page("theme"))
        XCTAssertEqual(m.route?.path, ["name"])
        XCTAssertEqual(m.route?.at, "name.first")
        XCTAssertEqual(m.route?.n, 3)

        // the kinds this build draws are the flag's list, and the fixture has a row of each
        XCTAssertEqual(SettingsModel.kinds, ["action", "choice", "info", "log", "nav", "note", "secret", "text", "toggle", "web"])
        let rows = (m.sections + m.pages.flatMap(\.sections)).flatMap(\.rows)
        XCTAssertEqual(Set(rows.map(\.kind.name)), Set(SettingsModel.kinds + ["sparkline"]))
        for k in SettingsModel.kinds { XCTAssertEqual(SettingsModel.Kind(k).name, k) }

        // what every row may have
        let nav = try XCTUnwrap(m.row("name"))
        XCTAssertEqual(nav.kind, .nav)
        XCTAssertEqual([nav.title, nav.sub, nav.value, nav.icon, nav.spoken], ["Sam", "Week 6 of 12", "", "person", "Your name, Sam"])
        XCTAssertEqual(nav.tone, .accent)
        XCTAssertEqual([nav.busy, nav.disabled], [false, false])
        XCTAssertEqual([nav.page, nav.avatar], ["name", "S"])
        let web = try XCTUnwrap(m.row("coach.profile"))
        XCTAssertEqual(web.kind, .web)
        XCTAssertEqual([web.sub, web.value, web.spoken], ["Goals, equipment, injuries", "Saved", "Athlete profile, saved"])
        XCTAssertEqual(web.tone, .orange)
        XCTAssertEqual([web.busy, web.disabled], [true, true])

        // what one kind has
        let action = try XCTUnwrap(m.row("data.import"))
        XCTAssertEqual(action.kind, .action)
        XCTAssertEqual(action.picker, "json")
        XCTAssertTrue(action.chevron)
        XCTAssertEqual(action.tone, .red)
        let toggle = try XCTUnwrap(m.row("workout.reminder"))
        XCTAssertEqual(toggle.kind, .toggle)
        XCTAssertTrue(toggle.on)
        let choice = try XCTUnwrap(m.row("workout.weight"))
        XCTAssertEqual(choice.kind, .choice)
        XCTAssertEqual(choice.style, .segmented)
        XCTAssertEqual(choice.choices.map(\.id), ["lb", "kg"])
        XCTAssertEqual(choice.choices.map(\.label), ["lb", "kg"])
        XCTAssertEqual(choice.chosen, "kg")
        let text = try XCTUnwrap(m.row("name.first"))
        XCTAssertEqual(text.kind, .text)
        XCTAssertEqual([text.value, text.placeholder], ["", "First name"], "an empty text is a value")
        XCTAssertEqual(text.max, 32)
        let secret = try XCTUnwrap(m.row("coach.setkey"))
        XCTAssertEqual(secret.kind, .secret)
        XCTAssertEqual([secret.placeholder, secret.button], ["sk-ant-api03-...", "Save Key"])
        let info = try XCTUnwrap(m.row("coach.key"))
        XCTAssertEqual(info.kind, .info)
        XCTAssertEqual(info.value, "Connected")
        let note = try XCTUnwrap(m.row("about.foot"))
        XCTAssertEqual(note.kind, .note)
        XCTAssertEqual(note.text, "Fitness Programmer")
        XCTAssertTrue(note.centred)
        XCTAssertNil(note.act)
        let log = try XCTUnwrap(m.row("errors.lines"))
        XCTAssertEqual(log.kind, .log)
        XCTAssertEqual(log.lines, ["photo: kept", "share: read"])
    }

    /// Entries that are not what their list holds are left out and counted; a field of the wrong type is as unset.
    func testWrongTypesAreAsUnset() throws {
        XCTAssertEqual(try kinds().skipped, 1, "the text among the rows, and nothing else")
        let r = try XCTUnwrap(kinds().row("odd.types"))
        XCTAssertEqual(r.kind, .choice)
        XCTAssertEqual(r, try row(["id": "odd.types", "kind": "choice", "title": "Wrong types"]), "every other field as if it were not there")
        XCTAssertEqual([r.sub, r.value, r.icon, r.spoken, r.page, r.avatar, r.picker, r.chosen, r.placeholder, r.button, r.text], Array(repeating: nil, count: 11))
        XCTAssertEqual([r.busy, r.disabled, r.chevron, r.on, r.centred], Array(repeating: false, count: 5))
        XCTAssertEqual(r.tone, .plain)
        XCTAssertEqual(r.style, .list)
        XCTAssertEqual(r.choices, [])
        XCTAssertNil(r.max)
        XCTAssertNil(r.act)
        XCTAssertEqual(r.lines, [])

        let m = try decode(["v": 1, "sections": [3, ["id": "s", "rows": [nil, ["id": "c", "kind": "choice", "choices": ["lb", ["id": "kg"]]],
                                                                         ["id": "l", "kind": "log", "lines": ["one", 2, "three"]]]]],
                            "pages": ["name", ["id": "p", "sections": [["rows": [true]]]]]])
        XCTAssertEqual(m.skipped, 6, "a section, a row, a choice, a line, a page and a page's row")
        XCTAssertEqual(m.sections.map(\.id), ["s"])
        XCTAssertEqual(m.row("c")?.choices.map(\.id), ["kg"])
        XCTAssertEqual(m.row("l")?.lines, ["one", "three"])
        XCTAssertEqual(m.pages.map(\.id), ["p"])
        // a path that is not all page ids names no place
        XCTAssertEqual(try decode(["v": 1, "route": ["path": ["schedule", 3], "n": 2]]).route?.path, [])
        XCTAssertNil(try decode(["v": 1, "route": "schedule"]).route)
        // an empty word is as unset where it would draw an empty line
        XCTAssertNil(try row(["id": "x", "sub": "", "icon": ""]).sub)
    }

    func testAnUnknownKindKeepsItsTitleAndValue() throws {
        let r = try XCTUnwrap(kinds().row("data.trend"))
        XCTAssertEqual(r.kind, .unknown("sparkline"))
        XCTAssertEqual([r.title, r.value, r.icon], ["Storage", "154 KB", "chart.line.uptrend.xyaxis"])
        XCTAssertFalse(SettingsModel.kinds.contains("sparkline"))
        let none = try row(["id": "x", "title": "No kind", "value": "3"])
        XCTAssertEqual(none.kind, .unknown(""), "a row that names no kind is drawn the same way")
        XCTAssertEqual([none.title, none.value], ["No kind", "3"])
    }

    func testOnlyVIsRequired() throws {
        let m = try SettingsModel.decode(json: #"{"v":1}"#)
        XCTAssertEqual(m.v, 1)
        XCTAssertEqual(m.rev, 0)
        XCTAssertEqual(m.boot, "")
        XCTAssertEqual(m.room, .heavyweight)
        XCTAssertTrue(m.paper)
        XCTAssertTrue(m.dynTypeOn)
        XCTAssertEqual(m.tokens, Tokens.defaults(for: .heavyweight))
        XCTAssertEqual(m.title, "Settings")
        XCTAssertEqual(m.sections, [])
        XCTAssertEqual(m.pages, [])
        XCTAssertNil(m.route)
        XCTAssertEqual(m.skipped, 0)
        XCTAssertNil(m.row(""))
        XCTAssertFalse(try decode(["v": 1, "room": "dark"]).paper, "Lime is dark unless the model says otherwise")
        XCTAssertThrowsError(try decode(["rev": 7])) { XCTAssertEqual($0 as? SettingsModel.DecodeError, .version(nil)) }
        XCTAssertThrowsError(try decode(["v": 2])) { XCTAssertEqual($0 as? SettingsModel.DecodeError, .version(2)) }
        XCTAssertThrowsError(try decode(["v": "1"])) { XCTAssertEqual($0 as? SettingsModel.DecodeError, .version(nil)) }
        XCTAssertThrowsError(try decode([1])) { XCTAssertEqual($0 as? SettingsModel.DecodeError, .notAnObject) }
        XCTAssertThrowsError(try SettingsModel.decode(json: "{")) { XCTAssertTrue($0 is JSONText.Failure, "\($0)") }
    }

    func testANotesActAnswersAsARow() throws {
        let m = try kinds()
        let note = try XCTUnwrap(m.row("coach.usage"))
        XCTAssertEqual(note.kind, .note)
        XCTAssertEqual(note.act?.id, "coach.usage.reset")
        XCTAssertEqual(note.act?.label, "Reset")
        let act = try XCTUnwrap(m.row("coach.usage.reset"))
        XCTAssertEqual(act.id, "coach.usage.reset")
        XCTAssertEqual(act.kind, .action)
        XCTAssertEqual(act.title, "Reset")
        XCTAssertTrue(act.busy, "as busy as its note")
        XCTAssertNil(m.row("coach.usage.other"))
        // only a note has one; one without an id is none
        let web: JSONValue = ["v": 1, "sections": [["rows": [["id": "w", "kind": "web", "act": ["id": "w.act", "label": "Go"]]]]]]
        XCTAssertNil(try decode(web).row("w.act"))
        XCTAssertNil(try row(["id": "n", "kind": "note", "act": ["label": "Reset"]]).act)
    }
}
