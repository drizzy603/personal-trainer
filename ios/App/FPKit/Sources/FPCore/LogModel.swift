import Foundation

/// The native Log (build 67): its places (Workout, Run, Body, the owner's own, +), the days of the week under the first of
/// them, and a page for each, all of it built by the page (`_logModel`). Decoding is lenient like Progress': an entry this
/// build does not read is left out alone and named in `skipped`; only the version is strict.
public struct LogModel: Equatable, Sendable {
    public static let version = 1
    /// The kinds of block its pages are made of, sorted: what the flag of a binary with the native Log tells the page, for
    /// Progress too. `records` is the workout's summary's own and stands in no flag: the piece `workout` says it.
    public static let kinds = ["ask", "bars", "big", "buttons", "coach", "curve", "empty", "exercises", "facts", "line", "log", "month", "note", "notice",
                               "rows", "stepper", "tiles"]
    /// The places that fit the control.
    public static let most = 6

    public let v: Int
    /// Rises with every model the page builds in one boot: an older rev never replaces a newer one.
    public let rev: Int
    /// The page's boot id: a model from another boot (a reload) is stale.
    public let boot: String
    public let room: Room
    public let paper: Bool
    public let dynTypeOn: Bool
    public let tokens: Tokens
    public let today: ProgressDay?
    /// Moves with every change of the owner's data: a page behind is read again when it does.
    public let logs: Int
    public let places: [Place]
    /// A picture asked for with `log.share`.
    public let picture: ProgressModel.Picture?
    public let route: Route?
    /// What was left out, each named once by its place and what was missing.
    public let skipped: [String]

    public var appearance: Appearance { paper ? .light : .dark }

    public struct Place: Equatable, Sendable {
        /// "workout", "run", "body", "sport:Cycling", "plus".
        public let id: String
        public let name: String
        /// Its name for VoiceOver.
        public let spoken: String
        /// The page it opens on: today's, or its only one.
        public let first: String
        /// The week, Monday to Sunday; nil: this place has no days.
        public let strip: [Day]?
        /// One at least.
        public let pages: [ProgressPage]

        public func page(_ id: String) -> ProgressPage? { pages.first { $0.key == id } }
    }

    public struct Day: Equatable, Sendable {
        /// Its page's id, the day itself.
        public let id: String
        /// "Tue".
        public let dow: String
        /// "22".
        public let num: String
        /// "Pull".
        public let word: String
        public let done: Bool
        /// Left out this week.
        public let out: Bool
        public let rest: Bool
        public let today: Bool
        /// All of it for VoiceOver.
        public let spoken: String
    }

    /// A place the page asks the shell to show: `path` the pages to open over it, outermost first, `form` a form to open,
    /// `at` a block to scroll to, `n` its number in the document (each followed once).
    public struct Route: Equatable, Sendable {
        public let place: String?
        public let day: String?
        public let path: [String]
        public let form: String?
        public let at: String?
        public let n: Int
        public init(place: String?, day: String?, path: [String], form: String?, at: String?, n: Int) {
            self.place = place; self.day = day; self.path = path; self.form = form; self.at = at; self.n = n
        }
    }

    public enum DecodeError: Error, Equatable, CustomStringConvertible {
        case notAnObject
        case version(Int?)
        case noPlaces

        public var description: String {
            switch self {
            case .notAnObject: return "the log model is not a JSON object"
            case .version(let v): return "log model v\(v.map(String.init) ?? "?") (this build reads v\(LogModel.version))"
            case .noPlaces: return "the log model holds no place that can be read"
            }
        }
    }

    /// From the JSON text the page sends (mended before decoding).
    public static func decode(json text: String) throws -> LogModel { try LogModel(json: JSONText.parse(text)) }

    /// From UTF-8 bytes (a fixture, a file).
    public static func decode(utf8 data: Data) throws -> LogModel { try LogModel(json: JSONText.parse(utf8: data)) }

    public init(json: JSONValue) throws {
        guard json.object != nil else { throw DecodeError.notAnObject }
        guard let v = json["v"]?.int, v == LogModel.version else { throw DecodeError.version(json["v"]?.int) }
        var out: [String] = []
        self.v = v
        rev = json["rev"]?.int ?? 0
        boot = json["boot"]?.string ?? ""
        room = Room(id: json["room"]?.string ?? "heavyweight")
        paper = json["paper"]?.bool ?? room.isPaper ?? true
        dynTypeOn = json["dynTypeOn"]?.bool ?? true
        tokens = Tokens(room: room, paper: paper, overrides: json["tokens"])
        today = json["today"]?.string.flatMap(ProgressDay.init(_:))
        logs = json["logs"]?.int ?? 0
        var places: [Place] = []
        for (i, raw) in (json["places"]?.array ?? []).enumerated() {
            var skips = Skips(at: "places[\(i)]")
            do {
                guard places.count < LogModel.most else { throw Missing("more than \(LogModel.most) places") }
                let place = try Place(json: raw, out: &skips)
                guard !places.contains(where: { $0.id == place.id }) else { throw Missing("a place twice") }
                places.append(place)
            } catch {
                skips.add((error as? Missing)?.what ?? "\(error)")
            }
            out += skips.lines
        }
        // a Log without a place has nothing to stand on: the page keeps its own
        guard !places.isEmpty else { throw DecodeError.noPlaces }
        self.places = places
        picture = json["picture"].flatMap(ProgressModel.Picture.init(json:))
        route = json["route"].flatMap { r in
            guard r.object != nil else { return nil }
            return Route(place: progressText(r["place"]), day: progressText(r["day"]), path: ProgressModel.Route.path(r["path"]), form: progressText(r["form"]),
                         at: progressText(r["at"]), n: r["n"]?.int ?? 0)
        }
        skipped = out
    }
}

extension LogModel.Place {
    init(json: JSONValue, out: inout Skips) throws {
        id = try need(try object(json), "id")
        name = try need(json, "name")
        spoken = progressText(json["spoken"]) ?? name
        var pages: [ProgressPage] = []
        for (i, raw) in (json["pages"]?.array ?? []).enumerated() {
            guard let page = try? ProgressPage(json: raw) else { out.add("pages[\(i)] no id"); continue }
            pages.append(page)
            page.skipped.forEach { out.add("pages[\(i)] \($0)") }
        }
        guard let one = pages.first else { throw Missing("no pages") }
        self.pages = pages
        let asked = progressText(json["first"])
        let first = pages.contains { $0.key == asked } ? asked : nil
        if first == nil { out.add("first names no page") }
        self.first = first ?? one.key
        // the days as a list, or in `days`
        let days = json["strip"]?.array != nil ? json["strip"] : json["strip"]?["days"]
        var seen: Set<String> = []
        let strip = out.list(days, "strip") { d, _ -> LogModel.Day in
            let id = try need(try object(d), "id")
            // a press on it would turn to nothing
            guard pages.contains(where: { $0.key == id }) else { throw Missing("no page") }
            guard seen.insert(id).inserted else { throw Missing("a day twice") }
            let dow = d["dow"]?.string ?? "", num = d["num"]?.string ?? "", word = d["word"]?.string ?? ""
            return LogModel.Day(id: id, dow: dow, num: num, word: word, done: d["done"]?.bool ?? false, out: d["out"]?.bool ?? false, rest: d["rest"]?.bool ?? false,
                                today: d["today"]?.bool ?? false, spoken: progressText(d["spoken"]) ?? [dow, num, word].filter { !$0.isEmpty }.joined(separator: " "))
        }
        self.strip = strip.isEmpty ? nil : strip
    }
}
