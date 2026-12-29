import Foundation
import XCTest
import FPCore

/// SettingsModel v1 (build 65): the decoder's rules, on the hand-made `Fixtures/settings/kinds.json` (a row of every
/// kind with its fields, a kind no build knows, an entry that is no row, a row of wrong types) and on small models; and the
/// page-built files beside it, each read whole.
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

    /// Build 69: the rows that lead to the programme, and the page's own way there.
    func testTheProgrammesDoors() throws {
        let m = try SettingsModel.decode(utf8: FixtureFiles.data("settings/native-programme.json"))
        XCTAssertEqual(m.row("programme.routines")?.kind, .nav)
        XCTAssertEqual(m.row("programme.routines")?.page, "pg:plan")
        XCTAssertEqual(m.route?.path, ["pg:plan"])
        XCTAssertEqual(m.logs, 5)
        XCTAssertNotNil(m.page("nativeprogramme"))
        XCTAssertEqual(try SettingsModel.decode(utf8: FixtureFiles.data("settings/native-tabs.json")).row("programme.routines")?.kind, .web, "build 68's binary has the page's own sheet")
    }

    // MARK: The page-built fixtures

    /// The files `tests/golden/dump-settings.js` writes, one for each state it names; kinds.json is written by hand.
    private static let pageStates: Set<String> = ["busy", "coach-off", "empty", "everyday", "kg-miles-lime", "native-programme", "native-tabs", "schedule", "undo-and-warnings"]

    /// What each object of the model may hold, and as what: a key the page sends that is not here, or of another type, is
    /// one the decoder would leave out without a word.
    private enum JSONType { case text, whole, flag, object, list }
    private static let modelKeys: [String: JSONType] = [
        "v": .whole, "rev": .whole, "boot": .text, "room": .text, "paper": .flag, "dynTypeOn": .flag, "tokens": .object,
        "title": .text, "sections": .list, "pages": .list, "route": .object, "logs": .whole,
    ]
    private static let sectionKeys: [String: JSONType] = ["id": .text, "head": .text, "rows": .list]
    private static let pageKeys: [String: JSONType] = ["id": .text, "title": .text, "sections": .list]
    private static let routeKeys: [String: JSONType] = ["path": .list, "at": .text, "n": .whole]
    private static let choiceKeys: [String: JSONType] = ["id": .text, "label": .text]
    private static let rowKeys: [String: JSONType] = [
        "id": .text, "kind": .text, "title": .text, "sub": .text, "value": .text, "tone": .text, "icon": .text, "spoken": .text,
        "busy": .flag, "disabled": .flag,
    ]
    private static let kindKeys: [String: [String: JSONType]] = [
        "nav": ["page": .text, "avatar": .text], "web": [:], "action": ["chevron": .flag, "picker": .text], "toggle": ["on": .flag],
        "choice": ["style": .text, "choices": .list, "chosen": .text], "text": ["placeholder": .text, "max": .whole],
        "secret": ["placeholder": .text, "button": .text], "info": [:], "note": ["text": .text, "act": .object, "centred": .flag],
        "log": ["lines": .list],
    ]

    /// The keys of `o` that are not in `keys`, or not of their type there; and the ones of `must` it does not send.
    private func misfits(_ o: JSONValue, _ keys: [String: JSONType], must: [String]) -> [String] {
        guard let all = o.object else { return ["not an object: \(o.jsonText)"] }
        func fits(_ v: JSONValue, _ t: JSONType) -> Bool {
            switch t {
            case .text: return v.string != nil
            case .whole: return v.int != nil
            case .flag: return v.bool != nil
            case .object: return v.object != nil
            case .list: return v.array != nil
            }
        }
        return all.keys.sorted().compactMap { k in
            guard let v = o[k] else { return nil }
            guard let t = keys[k] else { return "\(k) is no key of the model" }
            return fits(v, t) ? nil : "\(k) is \(v.jsonText)"
        } + must.filter { o[$0] == nil }.map { "\($0) is not sent" }
    }

    /// A decoded row said again as the page says it: every field that is not its default.
    private func said(_ r: SettingsModel.Row) -> JSONValue {
        var o: [String: JSONValue] = ["id": .string(r.id), "kind": .string(r.kind.name)]
        func put(_ k: String, _ v: String?) { if let v { o[k] = .string(v) } }
        if !r.title.isEmpty { put("title", r.title) }
        put("sub", r.sub); put("value", r.value); put("icon", r.icon); put("spoken", r.spoken); put("page", r.page)
        put("avatar", r.avatar); put("picker", r.picker); put("chosen", r.chosen); put("placeholder", r.placeholder)
        put("button", r.button); put("text", r.text)
        if r.tone != .plain { put("tone", r.tone.rawValue) }
        for (k, v) in [("busy", r.busy), ("disabled", r.disabled), ("chevron", r.chevron), ("centred", r.centred)] where v { o[k] = true }
        if r.kind == .toggle { o["on"] = .bool(r.on) }
        if r.kind == .choice {
            put("style", r.style.rawValue)
            o["choices"] = .array(r.choices.map { ["id": .string($0.id), "label": .string($0.label)] })
        }
        if let max = r.max { o["max"] = .number(Double(max)) }
        if let act = r.act { o["act"] = ["id": .string(act.id), "label": .string(act.label)] }
        if !r.lines.isEmpty { o["lines"] = .array(r.lines.map(JSONValue.string)) }
        return .object(o)
    }

    /// A row as the page sent it, without what is as unset (a title that is empty, a flag that is false).
    private func plain(_ row: JSONValue) -> JSONValue {
        guard let all = row.object else { return row }
        var o: [String: JSONValue] = [:]
        for k in all.keys {
            guard let v = row[k] else { continue }
            if k == "title", v.string == "" { continue }
            if k != "on", v.bool == false { continue }
            o[k] = v
        }
        return .object(o)
    }

    func testPageBuiltFixturesHoldTheirStates() {
        let names = Set(FixtureFiles.files(in: "settings").map { $0.deletingPathExtension().lastPathComponent })
        XCTAssertEqual(names.subtracting(["kinds"]), Self.pageStates, "node tests/golden/dump-settings.js writes them")
    }

    /// Every page-built file is the page's whole model: each key it sends one this build reads, of its JSON type, and each
    /// row decoded and said again is the row that was sent. The decoder reads a renamed or retyped key as unset, so a row
    /// that lost its page, its choices or its warning would pass every other case.
    func testEveryPageBuiltFixtureIsAWholeModel() throws {
        for name in Self.pageStates.sorted() {
            let data = try FixtureFiles.data("settings/\(name).json")
            let raw = try JSONText.parse(utf8: data), m = try SettingsModel.decode(utf8: data)
            XCTAssertEqual(misfits(raw, Self.modelKeys, must: Self.modelKeys.keys.filter { $0 != "route" && $0 != "logs" }.sorted()), [], name)
            XCTAssertEqual(raw["logs"]?.int, m.logs, name)
            XCTAssertEqual(m.logs != nil, name == "native-programme", "\(name): sent where a page of the programme can stand over the list")
            XCTAssertEqual(raw["rev"]?.int, m.rev, name)
            XCTAssertGreaterThan(m.rev, 0, "\(name): a push's rev, never the compiled 0")
            XCTAssertEqual(raw["boot"]?.string, m.boot, name)
            XCTAssertFalse(m.boot.isEmpty, "\(name): the page's boot, never the compiled empty one")
            XCTAssertEqual(raw["room"]?.string.map(Room.init(id:)), m.room, name)
            XCTAssertEqual(raw["paper"]?.bool, m.paper, name)
            XCTAssertEqual(m.paper, m.room.isPaper, "\(name): paper is the room's own")
            XCTAssertEqual(raw["dynTypeOn"]?.bool, m.dynTypeOn, name)
            XCTAssertEqual(raw["title"]?.string, m.title, name)
            XCTAssertEqual(m.skipped, 0, name)
            XCTAssertEqual(m.tokens.rejected, [], name)
            if let route = raw["route"] {
                XCTAssertEqual(misfits(route, Self.routeKeys, must: ["path", "n"]), [], "\(name): route")
                XCTAssertEqual(route["path"]?.array?.map(\.string), m.route?.path.map(Optional.some), name)
                XCTAssertEqual([route["at"]?.string, route["n"]?.int.map(String.init)], [m.route?.at, (m.route?.n).map(String.init)], name)
            } else {
                XCTAssertNil(m.route, name)
            }

            let pages = raw["pages"]?.array ?? []
            XCTAssertEqual(pages.map { $0["id"]?.string }, m.pages.map(\.id), name)
            XCTAssertEqual(pages.map { $0["title"]?.string }, m.pages.map(\.title), name)
            for p in pages { XCTAssertEqual(misfits(p, Self.pageKeys, must: ["id", "title", "sections"]), [], "\(name): \(p["id"]?.string ?? "?")") }
            let screens = [("the list", raw["sections"]?.array ?? [], m.sections)] + zip(pages, m.pages).map { ($0["id"]?.string ?? "?", $0["sections"]?.array ?? [], $1.sections) }
            var ids: [String] = []
            for (screen, sent, read) in screens {
                XCTAssertEqual(sent.count, read.count, "\(name): \(screen)")
                for (s, section) in zip(sent, read) {
                    let place = "\(name): \(screen) › \(section.id)"
                    XCTAssertEqual(misfits(s, Self.sectionKeys, must: ["id", "rows"]), [], place)
                    XCTAssertEqual([s["id"]?.string, s["head"]?.string], [section.id, section.head], place)
                    let rows = s["rows"]?.array ?? []
                    XCTAssertEqual(rows.count, section.rows.count, place)
                    for (r, row) in zip(rows, section.rows) {
                        let at = "\(place) › \(row.id)"
                        guard let own = Self.kindKeys[row.kind.name] else { XCTFail("\(at): a kind this build does not draw, \(row.kind.name)"); continue }
                        XCTAssertEqual(misfits(r, Self.rowKeys.merging(own) { $1 }, must: ["id", "kind"] + (row.kind == .note ? ["text"] : row.kind == .choice || row.kind == .text ? [] : ["title"])),
                                       [], at)
                        XCTAssertEqual(said(row), plain(r), at)
                        ids += [row.id] + (row.act.map { [$0.id] } ?? [])
                        for c in r["choices"]?.array ?? [] { XCTAssertEqual(misfits(c, Self.choiceKeys, must: ["id", "label"]), [], at) }
                        if let act = r["act"] { XCTAssertEqual(misfits(act, Self.choiceKeys, must: ["id", "label"]), [], at) }
                        // what a press needs
                        if row.kind == .nav, row.page.flatMap(ProgrammePlace.init(key:)) == nil { XCTAssertNotNil(row.page.flatMap(m.page), "\(at): the page it opens travels with the model") }
                        if row.kind == .choice { XCTAssertTrue(row.chosen == nil || row.choices.contains { $0.id == row.chosen }, "\(at): the chosen one is offered") }
                    }
                }
            }
            XCTAssertEqual(ids.count, Set(ids).count, "\(name): a press names one row: \(Dictionary(grouping: ids) { $0 }.filter { $1.count > 1 }.keys.sorted())")
            XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("\u{FFFD}"), "\(name): U+FFFD")
        }
    }
}
