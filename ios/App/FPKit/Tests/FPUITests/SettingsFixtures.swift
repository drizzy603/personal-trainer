#if os(iOS)
import Foundation
import FPCore

/// Settings models as the page builds them, by its table of rows (the everyday state of the demo owner), with whatever a
/// case changes: the owner's words, the room, a row more or less. The page-built files in FPCoreTests' Fixtures/settings
/// are read from there (`names`, `model`).
enum SettingsFixtures {
    static let dir: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("FPCoreTests/Fixtures/settings", isDirectory: true)

    /// Every settings fixture by name (file name without .json), sorted.
    static func names() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }.sorted()
    }

    static func model(_ name: String) throws -> SettingsModel {
        try SettingsModel.decode(utf8: Data(contentsOf: dir.appendingPathComponent(name + ".json")))
    }

    typealias Object = [String: Any]

    static func row(_ id: String, _ kind: String, _ title: String, _ more: Object = [:]) -> Object {
        ["id": id, "kind": kind, "title": title].merging(more) { $1 }
    }

    static func note(_ id: String, _ text: String, _ more: Object = [:]) -> Object {
        ["id": id, "kind": "note", "text": text].merging(more) { $1 }
    }

    static func section(_ id: String, _ head: String?, _ rows: [Object]) -> Object {
        var o: Object = ["id": id, "rows": rows]
        o["head"] = head
        return o
    }

    struct State {
        var rev = 1
        var boot = "b-1"
        var room = "heavyweight"
        var dynTypeOn = true
        var key = true
        var name = "Alex"
        var week = "Week 3 of 12"
        /// The name a lift day carries (`Push`), and what the name's field holds.
        var pushName = ""
        var backupValue: String?
        var backupSub = "Backed up today \u{00B7} iCloud \u{2713}"
        var weight = "lb"
        var on: Set<String> = ["workout.textsize", "workout.reminder", "tabs.run", "tabs.body", "native.switch",
                               "copy.switch", "nativecoach.switch", "bar.switch"]
        var rest = "90"
        var monday = "Push"
        var busy: Set<String> = []
        var disabled: Set<String> = []
        /// Rows and pages left out, by id.
        var without: Set<String> = []
        /// Only these rows of the list, when set.
        var only: Set<String>?
        var route: Object?
        var extra: [Object] = []
    }

    static let days = ["mon": "Monday", "tue": "Tuesday", "wed": "Wednesday", "thu": "Thursday", "fri": "Friday", "sat": "Saturday", "sun": "Sunday"]
    static let order = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
    static let rests = [("60", "1 min"), ("90", "1 min 30 s"), ("120", "2 min"), ("180", "3 min"), ("240", "4 min"), ("300", "5 min")]
    static let groups: [(String, [(String, String)])] = [
        ("Core", [("run", "Run"), ("body", "Body")]),
        ("Cardio", [("cycling", "Cycling"), ("swimming", "Swimming"), ("rowing", "Rowing"), ("hiking", "Hiking")]),
        ("Sports", [("pickleball", "Pickleball"), ("tennis", "Tennis"), ("basketball", "Basketball"), ("soccer", "Soccer"), ("golf", "Golf")]),
        ("Training", [("crossfit", "CrossFit"), ("boxing", "Boxing"), ("climbing", "Climbing"), ("yoga", "Yoga"), ("other", "Other")]),
    ]

    /// The pages that were the page's own sheets, as the page builds them for the everyday state: long rows are in a
    /// model only while their page is open.
    static let sheets = ["copy", "nativecoach", "bar", "health", "errors", "history"]
    static let sheetPages: [Object] = {
        let file = dir.appendingPathComponent("everyday.json")
        // a file that is not there or has another shape is the test's own mistake
        let all = (try! JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! Object)["pages"] as! [Object]
        return sheets.map { id in all.first { $0["id"] as? String == id }! }
    }()

    static func object(_ s: State = State()) -> Object {
        func label(_ type: String) -> String { type == "Push" && !s.pushName.isEmpty ? s.pushName : type }
        let plan = ["mon": s.monday, "tue": "Run", "wed": "Pull", "thu": "Rest", "fri": "Legs", "sat": "Run", "sun": "Rest"]
        func dress(_ rows: [Object]) -> [Object] {
            rows.filter { !s.without.contains($0["id"] as! String) }.map { r in
                var r = r
                let id = r["id"] as! String
                if s.busy.contains(id) { r["busy"] = true }
                if s.disabled.contains(id) { r["disabled"] = true }
                if r["kind"] as? String == "toggle" { r["on"] = s.on.contains(id) }
                return r
            }
        }
        let coach: [Object] = s.key ? [
            row("coach.profile", "web", "Athlete profile", ["icon": "person"]),
            row("coach.key", "info", "API key", ["icon": "key", "value": "Connected"]),
            row("coach.removekey", "action", "Remove key", ["icon": "xmark.circle", "tone": "red"]),
            row("coach.clearchat", "action", "Clear chat history", ["icon": "trash", "tone": "red"]),
            note("coach.key.note", "Your key is stored only on this device. Anthropic bills usage to you, typically a few cents per chat."),
            note("coach.usage", "Your key so far: 42 turns \u{00B7} 310k tokens in (78% from cache) \u{00B7} 24k out \u{00B7} since Nov 30, 2026.",
                 ["act": ["id": "coach.usage.reset", "label": "Reset"]]),
            note("coach.hint", "If the Coach starts hanging on every prompt, clearing old chats (especially ones with attached screenshots) usually fixes it."),
        ] : [
            row("coach.profile", "web", "Athlete profile", ["icon": "person"]),
            row("coach.setkey", "secret", "API key", ["icon": "key", "placeholder": "sk-ant-api03-...", "button": "Save Key"]),
            note("coach.key.note", "Stored only on this device. Get a key from your Anthropic account (console.anthropic.com \u{2192} API Keys); Anthropic bills usage to you, typically a few cents per chat."),
        ]
        var backup = row("data.backup", "info", "Auto-backup", ["icon": "arrow.down.to.line", "sub": s.backupSub])
        if let v = s.backupValue { backup["value"] = v; backup["tone"] = "orange" }
        let sections: [Object] = [
            section("me", nil, dress([row("name", "nav", s.name, ["sub": s.week, "page": "name", "avatar": String(s.name.prefix(1))])])),
            section("programme", "Programme", dress([
                row("programme.schedule", "nav", "Weekly schedule", ["icon": "calendar", "value": "5 days", "page": "schedule"]),
                row("programme.routines", "web", "Routines", ["icon": "list.bullet", "value": s.week]),
                row("programme.new", "action", "New programme", ["icon": "plus", "sub": "Archive current and generate fresh", "tone": "accent"]),
                row("programme.history", "nav", "Programme history", ["icon": "arrow.counterclockwise", "value": "2 archived", "page": "history"]),
                row("programme.restore", "action", "Restore previous programme", ["icon": "arrow.uturn.backward", "sub": "Swaps back the version before the last change", "tone": "accent"]),
                row("programme.library", "web", "Exercise library", ["icon": "book.closed", "value": "264 exercises"]),
            ])),
            section("workout.rest", "Workout", dress([
                row("workout.rest", "nav", "Default rest", ["icon": "stopwatch", "value": rests.first { $0.0 == s.rest }?.1 ?? s.rest, "page": "rest"]),
                note("workout.rest.note", "Used when your programme does not specify a rest period."),
            ])),
            section("workout.units", nil, dress([
                row("workout.weight", "choice", "Weight", ["icon": "dumbbell", "spoken": "Weight unit", "style": "segmented", "chosen": s.weight,
                                                           "choices": [["id": "lb", "label": "lb"], ["id": "kg", "label": "kg"]]]),
                row("workout.distance", "choice", "Distance", ["icon": "point.bottomleft.forward.to.point.topright.scurvepath", "spoken": "Distance unit",
                                                               "style": "segmented", "chosen": "km",
                                                               "choices": [["id": "km", "label": "km"], ["id": "mi", "label": "mi"]]]),
                note("workout.units.note", "Your log stays in lb and km underneath. Going from kg to lb also moves your programme\u{2019}s loads onto lb plates; going back to kg restores the loads you have not changed since."),
            ])),
            section("workout", nil, dress([
                row("workout.textsize", "toggle", "Follow iOS text size", ["icon": "textformat.size", "sub": "Up to 125%"]),
                row("workout.tabs", "nav", "Log tabs", ["icon": "rectangle.split.2x1", "value": "Run, Body", "page": "tabs"]),
                row("workout.reminder", "toggle", "Training-day reminder", ["icon": "bell", "sub": "19:00 on training days"]),
                note("workout.reminder.note", "Reminders cover the next 4 weeks and refresh each time you open Fitness Programmer."),
            ])),
            section("coach", "AI Coach", dress(coach)),
            section("data", "Data", dress([
                row("data.export", "action", "Export backup", ["icon": "square.and.arrow.up", "sub": "Logs, programme, profile and Coach chat", "tone": "accent"]),
                row("data.health", "nav", "Apple Health", ["icon": "heart", "value": "On", "page": "health"]),
                backup,
                row("data.backupnow", "action", "Back up now", ["icon": "arrow.clockwise", "tone": "accent"]),
                row("data.import", "action", "Import backup", ["icon": "square.and.arrow.down", "chevron": true, "picker": "json"]),
                row("data.storage", "nav", "Storage", ["icon": "cylinder.split.1x2", "value": "154 KB", "page": "storage"]),
                note("data.note", "Your data lives on this phone."),
            ])),
            section("about", "About", dress([
                row("about.theme", "nav", "Theme", ["icon": "sun.max", "value": s.room == "dark" ? "Lime" : "Heavyweight", "page": "theme"]),
                row("about.how", "web", "How the app works", ["icon": "info.circle"]),
                row("about.privacy", "web", "Privacy policy", ["icon": "shield"]),
                row("about.build", "info", "App build", ["icon": "arrow.clockwise", "sub": "Up to date", "value": "20261222-2"]),
                row("about.copy", "nav", "Native copy", ["icon": "doc.on.doc", "sub": "In step \u{00B7} 24 items \u{00B7} 176 KB", "page": "copy"]),
                row("about.coach", "nav", "Native Coach", ["icon": "bubble.left", "value": "On", "page": "nativecoach"]),
                row("about.bar", "nav", "Native tab bar", ["icon": "dock.rectangle", "value": "On", "page": "bar"]),
                row("about.set", "nav", "Native Settings", ["icon": "slider.horizontal.3", "value": "On", "page": "native"]),
                row("about.errors", "nav", "Error log", ["icon": "exclamationmark.triangle", "value": "None recorded", "page": "errors"]),
            ])),
            section("foot", nil, [note("about.foot", "Fitness Programmer \u{00B7} All data stored locally", ["centred": true])]),
        ]
        let sheets: [Object] = sheetPages.map { page in
            var page = page
            page["sections"] = (page["sections"] as! [Object]).map { sec in
                var sec = sec
                sec["rows"] = dress(sec["rows"] as! [Object])
                return sec
            }
            return page
        }
        var pages: [Object] = [
            ["id": "name", "title": "Your name", "sections": [section("name", nil, dress([
                row("name.first", "text", "First name", ["spoken": "First name", "placeholder": "First name", "value": s.name, "max": 32]),
            ]))]],
            ["id": "schedule", "title": "Weekly schedule", "sections": [section("schedule", nil, dress(order.map { d in
                row("schedule." + d, "nav", days[d]!, ["value": label(plan[d]!), "page": "day." + d])
            } + [note("schedule.note", "Tap a day, then pick what it holds. Changes apply to every week without its own cadence.")]))]],
            ["id": "rest", "title": "Default rest", "sections": [section("rest", nil, dress([
                row("rest.pick", "choice", "", ["spoken": "Default rest", "style": "list", "chosen": s.rest, "choices": rests.map { ["id": $0.0, "label": $0.1] }]),
                note("rest.note", "Used when your programme does not specify a rest period. Adjust per set with \u{2212}15s / +30s during a workout."),
            ]))]],
            ["id": "theme", "title": "Theme", "sections": [section("theme", nil, dress([
                row("theme.pick", "choice", "", ["spoken": "Theme", "style": "pictures", "chosen": s.room,
                                                 "choices": [["id": "heavyweight", "label": "Heavyweight"], ["id": "dark", "label": "Lime"]]]),
            ]))]],
            ["id": "tabs", "title": "Log tabs", "sections": [section("tabs", nil, dress([
                note("tabs.note", "Pick up to 3. They sit between Workout and + on the Log tab. Other activities stay reachable in the + tab. Run and Body are not in it, so keep the ones you log."),
            ]))] + groups.map { g in section("tabs." + g.0, g.0, dress(g.1.map { row("tabs." + $0.0, "toggle", $0.1) })) }],
            ["id": "storage", "title": "Storage", "sections": [section("storage", nil, dress([
                row("storage.data", "info", "Training data", ["value": "142 KB"]),
                row("storage.chat", "info", "Chat", ["value": "11 KB"]),
                row("storage.cache", "info", "Page cache", ["value": "1 KB"]),
                note("storage.note", "154 KB of about 5 MB on this phone."),
            ]))]],
        ] + sheets + [
            ["id": "native", "title": "Native Settings", "sections": [section("native", nil, dress([
                row("native.switch", "toggle", "Native Settings"),
                note("native.note", "This screen, drawn by the iPhone. The web Settings shows whenever it is off."),
            ]))]],
        ]
        for d in order {
            let type = plan[d]!, lift = ["Push", "Pull", "Legs"].contains(type)
            let types = ["Push", "Pull", "Legs", "Arms", "Run", "Rest"]
            var rows: [Object] = [
                row("day.\(d).pick", "choice", "", ["spoken": days[d]!, "style": "list", "chosen": type,
                                                    "choices": types.map { ["id": $0, "label": $0 == "Arms" ? "Arms \u{00B7} empty" : label($0)] }]),
                note("day.\(d).line", lift ? "~34 min \u{00B7} 4 exercises" : type == "Run" ? "Run day" : "Rest \u{2014} nothing scheduled"),
            ]
            if type == "Arms" { rows[1] = row("day.\(d).build.arms", "web", "Build it", ["sub": "No exercises yet"]) }
            var secs = [section("day.\(d)", nil, dress(rows))]
            if lift {
                let slot = type.lowercased()
                secs.append(section("day.\(d).name", "Name this day", dress([
                    row("day.\(d).name.\(slot)", "text", "Name this day", ["placeholder": type, "value": type == "Push" ? s.pushName : "", "max": 24]),
                    row("day.\(d).autoname.\(slot)", "action", "Use \u{201C}Chest + Back\u{201D}", ["tone": "accent"]),
                ])))
            }
            pages.append(["id": "day." + d, "title": days[d]!, "sections": secs])
        }
        let shown: [Object] = s.only.map { only in
            sections.map { sec in
                var sec = sec
                sec["rows"] = (sec["rows"] as! [Object]).filter { only.contains($0["id"] as! String) }
                return sec
            }.filter { !($0["rows"] as! [Object]).isEmpty }
        } ?? sections
        var o: Object = [
            "v": 1, "rev": s.rev, "boot": s.boot, "room": s.room, "paper": s.room != "dark", "dynTypeOn": s.dynTypeOn,
            "title": "Settings", "sections": shown + s.extra, "pages": pages.filter { !s.without.contains($0["id"] as! String) },
        ]
        o["route"] = s.route
        return o
    }

    static func model(_ s: State = State()) -> SettingsModel {
        // a mistake in the builder above is the test's own
        try! SettingsModel.decode(utf8: JSONSerialization.data(withJSONObject: object(s)))
    }

    static func model(_ change: (inout State) -> Void) -> SettingsModel {
        var s = State()
        change(&s)
        return model(s)
    }
}
#endif
