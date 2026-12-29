import Foundation

// Settings model v1: what the native Settings tab lists, built by the page (build 65). The page sends it in
// `model {screen:'settings', rev, json}` with json = _nativeJSON(_settingsModel(rev)), and answers
// `settings.snapshot` with it. A few KB.
//
// The page decides what stands in the list, in which order and with which words; Swift draws each row by its kind and
// sends what was pressed back by the row's id. The model never carries the API key nor a part of it (`coach.key` says
// only that one is saved).
//
// Decoding is tolerant, as CoachHomeModel's: only `v` is required and must be SettingsModel.version (the model's own
// version, never the shell contract's); every other field has a default, unknown fields are ignored, a field of the
// wrong type is as unset, an entry of a list that is not what the list holds (a section, page, row or choice that is
// no object, a log line that is no text) is left out and counted in `skipped`.
//
//   {
//     "v": 1, "rev": 7, "boot": "b-…",              rev rises with every model of a boot
//     "room": "heavyweight", "paper": true, "dynTypeOn": true, "tokens": {…},      as the chat's
//     "title": "Settings",
//     "sections": [{"id": "programme", "head": "Programme", "rows": [<row>]}],      the list
//     "pages": [{"id": "schedule", "title": "Weekly schedule", "sections": [<section>]}],
//     "route": {"path": ["schedule", "day.wed"], "at": "<section or row id>", "n": 3}
//   }                                               a place the page asks for, each n of a boot once
//
//   A row: "id", "kind", "title", "sub", "value", "tone" (accent, red, orange), "icon" (an SF Symbol's name), "spoken"
//   (read in place of the title), "busy", "disabled", and by kind
//     nav     "page", "avatar" (the name card's letter)      its page slides in
//     web                                                    the page's own sheet: settings.open
//     action  "chevron", "picker": "json"                    settings.act; with a picker settings.restore
//     toggle  "on"                                           settings.act, value on or off
//     choice  "style" (segmented, list, pictures), "choices": [{"id", "label"}], "chosen"
//                                                            settings.act, value the choice's id
//     text    "value", "placeholder", "max"                  settings.act, value its text, on leaving the field
//     secret  "placeholder", "button"                        settings.setKey
//     info                                                   nothing
//     note    "text", "act": {"id", "label"}, "centred"      its act alone: settings.act with the act's id
//     log     "lines": [text]                                nothing
//   A kind this build does not know keeps its title and value and does nothing.

/// The model of the native Settings tab: the list, its pages, and the place the page asks for.
public struct SettingsModel: Equatable, Sendable {
    public static let version = 1

    public let v: Int
    /// Rises with every model the page builds in one boot: an older rev never replaces a newer one.
    public let rev: Int
    /// The page's boot id: a model from another boot (a reload) is stale.
    public let boot: String
    public let room: Room
    public let paper: Bool
    public let dynTypeOn: Bool
    public let tokens: Tokens
    public let title: String
    /// The list, top to bottom.
    public let sections: [Section]
    /// The pages its `nav` rows (and their own) open, by id.
    public let pages: [Page]
    public let route: Route?
    /// Rises whenever something the programme reads has changed (build 69): its page over this list is read again. nil: not sent.
    public let logs: Int?
    /// List entries that were left out: sections, pages, rows and choices that are no objects, log lines that are no
    /// text.
    public let skipped: Int

    public var appearance: Appearance { paper ? .light : .dark }

    public enum DecodeError: Error, Equatable, CustomStringConvertible {
        case notAnObject
        case version(Int?)

        public var description: String {
            switch self {
            case .notAnObject: return "the settings model is not a JSON object"
            case .version(let v): return "settings model v\(v.map(String.init) ?? "?") (this build reads v\(SettingsModel.version))"
            }
        }
    }

    /// From the JSON text the page sends (mended before decoding).
    public static func decode(json text: String) throws -> SettingsModel {
        try SettingsModel(json: JSONText.parse(text))
    }

    /// From UTF-8 bytes (a fixture, a file).
    public static func decode(utf8 data: Data) throws -> SettingsModel {
        try SettingsModel(json: JSONText.parse(utf8: data))
    }

    public init(json: JSONValue) throws {
        guard json.object != nil else { throw DecodeError.notAnObject }
        guard let v = json["v"]?.int, v == SettingsModel.version else { throw DecodeError.version(json["v"]?.int) }
        var dropped = 0
        self.v = v
        rev = json["rev"]?.int ?? 0
        boot = json["boot"]?.string ?? ""
        room = Room(id: json["room"]?.string ?? "heavyweight")
        paper = json["paper"]?.bool ?? room.isPaper ?? true
        dynTypeOn = json["dynTypeOn"]?.bool ?? true
        tokens = Tokens(room: room, paper: paper, overrides: json["tokens"])
        title = json["title"]?.string ?? "Settings"
        sections = Section.list(json["sections"], dropped: &dropped)
        pages = Self.objects(json["pages"], dropped: &dropped) { o, dropped in
            Page(id: o["id"]?.string ?? "", title: o["title"]?.string ?? "", sections: Section.list(o["sections"], dropped: &dropped))
        }
        route = Route(json: json["route"])
        logs = json["logs"]?.int
        skipped = dropped
    }

    /// The page with this id.
    public func page(_ id: String) -> Page? { pages.first { $0.id == id } }

    /// The row with this id, the list's first, then the pages' in their order. A note's act answers as an action of its
    /// own (its label the title, as busy or disabled as its note), so what presses a row presses it too.
    public func row(_ id: String) -> Row? {
        for section in sections + pages.flatMap(\.sections) {
            for row in section.rows {
                if row.id == id { return row }
                if row.kind == .note, let act = row.act, act.id == id {
                    return Row(id: act.id, kind: .action, title: act.label, busy: row.busy, disabled: row.disabled)
                }
            }
        }
        return nil
    }

    /// The objects of a list; its other entries are counted.
    private static func objects<T>(_ json: JSONValue?, dropped: inout Int, _ make: (JSONValue, inout Int) -> T) -> [T] {
        var out: [T] = []
        for raw in json?.array ?? [] {
            if raw.object != nil { out.append(make(raw, &dropped)) } else { dropped += 1 }
        }
        return out
    }

    /// A text that says something: an empty one is as unset.
    private static func text(_ json: JSONValue?) -> String? { json?.string.flatMap { $0.isEmpty ? nil : $0 } }

    // MARK: Parts

    /// A run of rows under a head (nil: none). A page may leave its rows out: the section is then empty.
    public struct Section: Equatable, Sendable {
        public let id: String
        public let head: String?
        public let rows: [Row]

        static func list(_ json: JSONValue?, dropped: inout Int) -> [Section] {
            SettingsModel.objects(json, dropped: &dropped) { o, dropped in
                Section(id: o["id"]?.string ?? "", head: SettingsModel.text(o["head"]),
                        rows: SettingsModel.objects(o["rows"], dropped: &dropped) { Row(json: $0, dropped: &$1) })
            }
        }
    }

    /// A page that slides in over the list.
    public struct Page: Equatable, Sendable {
        public let id: String
        public let title: String
        public let sections: [Section]
    }

    /// A place the page asks the shell to show: `path` the pages to open, outermost first, `at` a section or a row to
    /// scroll to, `n` its number in the document (each followed once).
    public struct Route: Equatable, Sendable {
        public let path: [String]
        public let at: String?
        public let n: Int

        init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            // a path with an entry that is no text is no path: dropping the entry would name another place
            let ids = json["path"]?.array ?? []
            let path = ids.compactMap(\.string)
            self.path = path.count == ids.count ? path : []
            at = SettingsModel.text(json["at"])
            n = json["n"]?.int ?? 0
        }
    }

    /// An option of a `choice` row, or the small act at the end of a note.
    public struct Choice: Equatable, Sendable {
        public let id: String
        public let label: String

        init(json: JSONValue) {
            id = json["id"]?.string ?? ""
            label = json["label"]?.string ?? ""
        }
    }

    /// What a row is: how it is drawn and what a tap on it does.
    public enum Kind: Equatable, Hashable, Sendable {
        case nav, web, action, toggle, choice, text, secret, info, note, log
        /// A newer page's kind ("" for a row that names none): title and value, no tap.
        case unknown(String)

        static let known: [String: Kind] = [
            "nav": .nav, "web": .web, "action": .action, "toggle": .toggle, "choice": .choice, "text": .text,
            "secret": .secret, "info": .info, "note": .note, "log": .log,
        ]

        public init(_ name: String) { self = Self.known[name] ?? .unknown(name) }

        /// The page's word for it.
        public var name: String {
            if case .unknown(let name) = self { return name }
            return Self.known.first { $0.value == self }?.key ?? ""
        }
    }

    /// The kinds this build draws, sorted: the flag's `settings.kinds`.
    public static let kinds: [String] = Kind.known.keys.sorted()

    /// The colour of a row's words: `accent` and `red` the title's, `orange` the value's.
    public enum Tone: String, Equatable, Sendable {
        case plain, accent, red, orange
    }

    /// How a `choice` row offers its choices.
    public enum Style: String, Equatable, Sendable {
        case segmented, list, pictures
    }

    /// One row. Every field but the id and the kind may be unset; the fields a kind does not use are left as they came.
    public struct Row: Equatable, Sendable {
        public let id: String
        public let kind: Kind
        public let title: String
        /// The line under the title.
        public let sub: String?
        /// The word at the right; a `text` row's text (it may be empty).
        public let value: String?
        public let tone: Tone
        /// An SF Symbol's name.
        public let icon: String?
        /// What VoiceOver reads in place of the title.
        public let spoken: String?
        /// The row is at work, or its question is open: a spinner, and it takes no press.
        public let busy: Bool
        public let disabled: Bool
        /// `nav`: the id of the page it opens, and the name card's letter.
        public let page: String?
        public let avatar: String?
        /// `action`: the picker it opens first ("json"), and whether it is drawn with a chevron.
        public let picker: String?
        public let chevron: Bool
        /// `toggle`: whether it is on.
        public let on: Bool
        /// `choice`: how it is drawn (a list unless it says otherwise), its options and the id of the chosen one.
        public let style: Style
        public let choices: [Choice]
        public let chosen: String?
        /// `text`, `secret`: the empty field's words; `text`: the most characters it takes; `secret`: its button's label.
        public let placeholder: String?
        public let max: Int?
        public let button: String?
        /// `note`: its words, the act at their end, and whether they stand centred.
        public let text: String?
        public let act: Choice?
        public let centred: Bool
        /// `log`: its lines.
        public let lines: [String]

        /// A row that carries only what every row has (a note's act as an action).
        init(id: String, kind: Kind, title: String, busy: Bool, disabled: Bool) {
            self.id = id
            self.kind = kind
            self.title = title
            self.busy = busy
            self.disabled = disabled
            sub = nil; value = nil; tone = .plain; icon = nil; spoken = nil; page = nil; avatar = nil; picker = nil
            chevron = false; on = false; style = .list; choices = []; chosen = nil; placeholder = nil; max = nil
            button = nil; text = nil; act = nil; centred = false; lines = []
        }

        init(json: JSONValue, dropped: inout Int) {
            id = json["id"]?.string ?? ""
            kind = Kind(json["kind"]?.string ?? "")
            title = json["title"]?.string ?? ""
            sub = SettingsModel.text(json["sub"])
            value = json["value"]?.string
            tone = json["tone"]?.string.flatMap(Tone.init(rawValue:)) ?? .plain
            icon = SettingsModel.text(json["icon"])
            spoken = SettingsModel.text(json["spoken"])
            busy = json["busy"]?.bool ?? false
            disabled = json["disabled"]?.bool ?? false
            page = SettingsModel.text(json["page"])
            avatar = SettingsModel.text(json["avatar"])
            picker = SettingsModel.text(json["picker"])
            chevron = json["chevron"]?.bool ?? false
            on = json["on"]?.bool ?? false
            style = json["style"]?.string.flatMap(Style.init(rawValue:)) ?? .list
            choices = SettingsModel.objects(json["choices"], dropped: &dropped) { o, _ in Choice(json: o) }
            chosen = json["chosen"]?.string
            placeholder = json["placeholder"]?.string
            max = json["max"]?.int
            button = SettingsModel.text(json["button"])
            text = json["text"]?.string
            // an act without an id has nothing to send: none
            act = json["act"].flatMap { $0.object == nil ? nil : Choice(json: $0) }.flatMap { $0.id.isEmpty ? nil : $0 }
            centred = json["centred"]?.bool ?? false
            let raw = json["lines"]?.array ?? []
            lines = raw.compactMap(\.string)
            dropped += raw.count - lines.count
        }
    }
}
