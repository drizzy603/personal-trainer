import Foundation

// Progress model v1 (build 66): what the native Progress tab draws, built by the page. The page sends its main screen in
// `model {screen:'progress', rev, json}` and answers `progress.read {what:'page', key}` with one of the pages behind it.
//
// Both are one thing: a title and a list of blocks, top to bottom. The page decides what stands where, with every word
// and every figure; Swift draws the kinds it knows, places points on a scale, and keeps what only the glass knows (the
// month on screen, a chart's range, a line folded open). Neither ever carries the API key.
//
// Decoding is strict on `v` alone. A block, a row, a bar or a point that cannot be read is left out and the rest of the
// screen stands; `skipped` names each one by its place and what was missing, for one line in the log, and never by an id
// or a word (a lift's id holds its name).

/// A day of the calendar with no clock and no time zone: what the page writes as "2026-12-17".
public struct ProgressDay: Equatable, Hashable, Comparable, Sendable {
    /// Days since January 1, 1970: two days' distance is the difference.
    public let number: Int
    public let year: Int
    public let month: Int
    public let day: Int

    /// From "YYYY-MM-DD", nil for anything else and for a day no month has.
    public init?(_ iso: String) {
        let u = Array(iso.utf8)
        guard u.count == 10, u[4] == 45, u[7] == 45 else { return nil }
        func n(_ r: Range<Int>) -> Int? {
            var v = 0
            for c in u[r] { guard (48...57).contains(c) else { return nil }; v = v * 10 + Int(c - 48) }
            return v
        }
        guard let y = n(0..<4), let m = n(5..<7), let d = n(8..<10), (1...12).contains(m), d >= 1, d <= Self.count(year: y, month: m) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
        // the civil calendar's days, counted in eras of 400 years that begin on March 1
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        number = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
    }

    public init(number: Int) {
        let z = number + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let m = mp < 10 ? mp + 3 : mp - 9
        self.init(year: yoe + era * 400 + (m <= 2 ? 1 : 0), month: m, day: doy - (153 * mp + 2) / 5 + 1)
    }

    public static func < (a: ProgressDay, b: ProgressDay) -> Bool { a.number < b.number }

    /// How many days the month has.
    public static func count(year: Int, month: Int) -> Int {
        switch month {
        case 2: return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// Monday 0 to Sunday 6.
    public var weekday: Int { ((number + 3) % 7 + 7) % 7 }

    public var iso: String { "\(Self.pad(year, 4))-\(Self.pad(month, 2))-\(Self.pad(day, 2))" }

    /// "Thursday, December 17", with the year when it is not today's.
    public func words(today: ProgressDay?) -> String {
        let s = "\(Self.weekdays[weekday]), \(Self.months[month - 1]) \(day)"
        return today.map { $0.year == year } ?? true ? s : "\(s), \(year)"
    }

    /// "Dec 17", under a chart.
    public var short: String { "\(monthShort) \(day)" }
    /// "Dec", under a chart.
    public var monthShort: String { String(Self.months[month - 1].prefix(3)) }

    static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    private static func pad(_ n: Int, _ width: Int) -> String {
        let s = String(n)
        return String(repeating: "0", count: max(0, width - s.count)) + s
    }
}

/// What was done on a day: one digit, the sum of these.
public struct ProgressKinds: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let workout = ProgressKinds(rawValue: 1)
    public static let run = ProgressKinds(rawValue: 2)
    public static let activity = ProgressKinds(rawValue: 4)

    /// The kinds in it, in the order they are drawn.
    public var each: [ProgressKinds] { [.workout, .run, .activity].filter { contains($0) } }

    /// One kind alone, as a log or the legend names it.
    static func one(_ json: JSONValue?) -> ProgressKinds? {
        guard let n = json?.int, [1, 2, 4].contains(n) else { return nil }
        return ProgressKinds(rawValue: n)
    }
}

/// What a press asks for: exactly one of these. The page's words for them are in the comments.
public enum ProgressTap: Equatable, Hashable, Sendable {
    /// `{page: key}`: read and open that page.
    case page(String)
    /// `{act: id, value?}`: `progress.act`.
    case act(String, value: String?)
    /// `{open: id, args?}`: `progress.open`, one of the page's own screens.
    case open(String, args: JSONValue?)
    /// `{share: {what, key}}`: `progress.share`, then the iPhone's share sheet.
    case share(what: ProgressPicture, key: String)
    /// `{tab: id}`: select that tab.
    case tab(String)
    /// `{tab: 'coach', chat: true}`: the Coach's chat.
    case chat
    /// `{day: iso}`: the native Log turns to that day.
    case day(String)
    /// `{place: id}`: the native Log goes to that place.
    case place(String)
    /// `{form: key}`: that form of the native Log.
    case form(String)

    /// Nil for a tap this build does not know, and for one that names two things or none.
    init?(json: JSONValue?) {
        guard let o = json?.object else { return nil }
        let names = ["page", "act", "open", "share", "tab", "day", "place", "form"].filter { o[$0] != nil }
        guard names.count == 1 else { return nil }
        if names[0] == "share" {
            guard let what = o["share"]?["what"]?.string.flatMap(ProgressPicture.init(rawValue:)), let key = progressText(o["share"]?["key"]) else { return nil }
            self = .share(what: what, key: key)
            return
        }
        guard let id = progressText(o[names[0]]) else { return nil }
        switch names[0] {
        case "page": self = .page(id)
        case "act":
            // a value that is no text would go to the page as none
            if let v = o["value"], !v.isNull, v.string == nil { return nil }
            self = .act(id, value: o["value"]?.string)
        case "open": self = .open(id, args: o["args"])
        case "day":
            guard ProgressDay(id) != nil else { return nil }
            self = .day(id)
        case "place": self = .place(id)
        case "form": self = .form(id)
        default:
            guard ShellTabs.isTab(id) else { return nil }
            self = id == "coach" && o["chat"]?.bool == true ? .chat : .tab(id)
        }
    }
}

/// A picture the page can draw for the share sheet.
public enum ProgressPicture: String, Equatable, Hashable, Sendable {
    case month, week, workout
}

/// A word that can be pressed: the week beside the title, the button under an empty screen.
public struct ProgressPill: Equatable, Sendable {
    public let text: String
    public let tap: ProgressTap
    public init(text: String, tap: ProgressTap) { self.text = text; self.tap = tap }
}

/// A button of its own on the screen: under the list, beside a question, over the tab bar.
public struct ProgressButton: Equatable, Sendable {
    public let title: String
    /// Said after the title, quieter: ", 7 of 16 sets".
    public let note: String?
    public let tap: ProgressTap
    /// Not the first thing to press here.
    public let quiet: Bool

    /// One without words or without a tap this build knows has nothing to do.
    init(json: JSONValue) throws {
        title = try need(try object(json), "title")
        guard let tap = ProgressTap(json: json["tap"]) else { throw Missing("unknown tap") }
        self.tap = tap
        note = progressText(json["note"])
        quiet = json["quiet"]?.bool ?? false
    }
}

/// A figure and its word: "37.8 km", "run".
public struct ProgressFact: Equatable, Sendable {
    public let value: String
    public let words: String
    public init(value: String, words: String) { self.value = value; self.words = words }

    init?(json: JSONValue) {
        guard let a = json.array, a.count == 2, let value = progressText(a[0]), let words = a[1].string else { return nil }
        self.init(value: value, words: words)
    }
}

// MARK: - The main screen and the pages

public struct ProgressModel: Equatable, Sendable {
    public static let version = 1
    /// The kinds of block Progress' own screens are made of, sorted (build 66's `progress.kinds`). A build with the native
    /// Log draws all of `LogModel.kinds` on either tab.
    public static let kinds = ["bars", "big", "curve", "empty", "log", "month", "note", "rows", "stepper", "tiles"]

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
    public let title: String
    /// The week, beside the title.
    public let pill: ProgressPill?
    public let blocks: [ProgressBlock]
    /// A picture asked for with `progress.share`.
    public let picture: Picture?
    public let route: Route?
    /// What was left out, each named once by its place and what was missing.
    public let skipped: [String]

    public var appearance: Appearance { paper ? .light : .dark }

    public struct Picture: Equatable, Sendable {
        public let what: ProgressPicture
        public let key: String
        /// Ready to be read; else drawing it failed.
        public let ready: Bool
        public init(what: ProgressPicture, key: String, ready: Bool) { self.what = what; self.key = key; self.ready = ready }

        init?(json: JSONValue) {
            guard let what = json["what"]?.string.flatMap(ProgressPicture.init(rawValue:)), let key = progressText(json["key"]), let state = json["state"]?.string,
                  ["ready", "failed"].contains(state) else { return nil }
            self.init(what: what, key: key, ready: state == "ready")
        }
    }

    /// A place the page asks the shell to show: `path` the pages to open, outermost first, `at` a block to scroll to,
    /// `n` its number in the document (each followed once).
    public struct Route: Equatable, Sendable {
        public let path: [String]
        public let at: String?
        public let n: Int
        public init(path: [String], at: String?, n: Int) { self.path = path; self.at = at; self.n = n }

        /// A path with an entry that is no text is no path: dropping the entry would name another place.
        static func path(_ json: JSONValue?) -> [String] {
            let ids = json?.array ?? [], path = ids.compactMap(\.string)
            return path.count == ids.count ? path : []
        }
    }

    public enum DecodeError: Error, Equatable, CustomStringConvertible {
        case notAnObject
        case version(Int?)

        public var description: String {
            switch self {
            case .notAnObject: return "the progress model is not a JSON object"
            case .version(let v): return "progress model v\(v.map(String.init) ?? "?") (this build reads v\(ProgressModel.version))"
            }
        }
    }

    /// From the JSON text the page sends (mended before decoding).
    public static func decode(json text: String) throws -> ProgressModel { try ProgressModel(json: JSONText.parse(text)) }

    /// From UTF-8 bytes (a fixture, a file).
    public static func decode(utf8 data: Data) throws -> ProgressModel { try ProgressModel(json: JSONText.parse(utf8: data)) }

    public init(json: JSONValue) throws {
        guard json.object != nil else { throw DecodeError.notAnObject }
        guard let v = json["v"]?.int, v == ProgressModel.version else { throw DecodeError.version(json["v"]?.int) }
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
        title = progressText(json["title"]) ?? "Progress"
        pill = ProgressPill(json: json["pill"], words: "text", at: "pill", out: &out)
        blocks = ProgressBlock.list(json["blocks"], out: &out)
        picture = json["picture"].flatMap(Picture.init(json:))
        route = json["route"].flatMap { r in
            guard r.object != nil else { return nil }
            return Route(path: Route.path(r["path"]), at: progressText(r["at"]), n: r["n"]?.int ?? 0)
        }
        skipped = out
    }
}

/// A page: one behind the main screen (the answer to a read), or a place or a day of the native Log (in its model).
public struct ProgressPage: Equatable, Sendable {
    /// What it was read by: "lift:Bench Press", "day:2026-12-17"; a page of the Log's model by its `id`.
    public let key: String
    public let title: String
    /// It comes up as the card over the main screen; every other page is pushed.
    public let card: Bool
    /// The neighbours' keys (a day's), nil at the ends.
    public let prev: String?
    public let next: String?
    /// The words under the Log's title.
    public let line: Line?
    /// A day of the Log that is not today's: the way back, beside its title.
    public let back: String?
    public let blocks: [ProgressBlock]
    /// The one thing to do here, over the tab bar.
    public let float: ProgressButton?
    public let skipped: [String]

    /// "Monday, December 21", and after it "Week 10 of 12", which opens its page.
    public struct Line: Equatable, Sendable {
        public let text: String
        /// Where the long one has no room: "Mon, Dec 21".
        public let short: String
        public let more: ProgressPill?
    }

    public enum DecodeError: Error, Equatable, CustomStringConvertible {
        case notAPage
        public var description: String { "the answer holds no page" }
    }

    /// From the page's whole answer, `{ok: true, page: {…}}`.
    public init(answer: JSONValue) throws { try self.init(json: answer["page"] ?? .null) }

    /// From the page itself.
    public init(json: JSONValue) throws {
        guard let key = progressText(json["key"]) ?? progressText(json["id"]) else { throw DecodeError.notAPage }
        var out: [String] = []
        self.key = key
        title = json["title"]?.string ?? ""
        card = json["card"]?.bool ?? false
        prev = progressText(json["prev"])
        next = progressText(json["next"])
        back = progressText(json["back"])
        if let l = json["line"], let text = progressText(l["text"]) {
            line = Line(text: text, short: progressText(l["short"]) ?? text, more: ProgressPill(json: l["more"], words: "text", at: "line", out: &out))
        } else {
            line = nil
        }
        blocks = ProgressBlock.list(json["blocks"], out: &out)
        var skips = Skips(at: "float")
        float = skips.button(json["float"])
        out += skips.lines
        skipped = out
    }
}

// MARK: - Blocks

public enum ProgressBlock: Equatable, Sendable {
    case month(ProgressMonths)
    case tiles(ProgressTiles)
    case rows(ProgressRows)
    case bars(ProgressBars)
    case curve(ProgressCurve)
    case big(ProgressBig)
    case log(ProgressLog)
    case stepper(ProgressStepper)
    case note(ProgressNote)
    case empty(ProgressEmpty)
    case exercises(ProgressExercises)
    case facts(ProgressFacts)
    case line(ProgressLine)
    case ask(ProgressAsk)
    case coach(ProgressCoach)
    case notice(ProgressNotices)
    case buttons(ProgressButtonList)
    case records(ProgressRecords)

    public var id: String {
        switch self {
        case .month(let b): return b.id
        case .tiles(let b): return b.id
        case .rows(let b): return b.id
        case .bars(let b): return b.id
        case .curve(let b): return b.id
        case .big(let b): return b.id
        case .log(let b): return b.id
        case .stepper(let b): return b.id
        case .note(let b): return b.id
        case .empty(let b): return b.id
        case .exercises(let b): return b.id
        case .facts(let b): return b.id
        case .line(let b): return b.id
        case .ask(let b): return b.id
        case .coach(let b): return b.id
        case .notice(let b): return b.id
        case .buttons(let b): return b.id
        case .records(let b): return b.id
        }
    }

    /// The page's word for its kind.
    public var kind: String {
        switch self {
        case .month: return "month"
        case .tiles: return "tiles"
        case .rows: return "rows"
        case .bars: return "bars"
        case .curve: return "curve"
        case .big: return "big"
        case .log: return "log"
        case .stepper: return "stepper"
        case .note: return "note"
        case .empty: return "empty"
        case .exercises: return "exercises"
        case .facts: return "facts"
        case .line: return "line"
        case .ask: return "ask"
        case .coach: return "coach"
        case .notice: return "notice"
        case .buttons: return "buttons"
        case .records: return "records"
        }
    }

    /// Every kind this build draws, sorted.
    public static let kinds: [String] = readers.keys.sorted()

    typealias Reader = @Sendable (String, JSONValue, inout Skips) throws -> ProgressBlock

    static let readers: [String: Reader] = [
        "month": { .month(try ProgressMonths(id: $0, json: $1, out: &$2)) },
        "tiles": { .tiles(try ProgressTiles(id: $0, json: $1, out: &$2)) },
        "rows": { .rows(try ProgressRows(id: $0, json: $1, out: &$2)) },
        "bars": { .bars(try ProgressBars(id: $0, json: $1, out: &$2)) },
        "curve": { .curve(try ProgressCurve(id: $0, json: $1, out: &$2)) },
        "big": { id, json, _ in .big(try ProgressBig(id: id, json: json)) },
        "exercises": { .exercises(try ProgressExercises(id: $0, json: $1, out: &$2)) },
        "facts": { .facts(try ProgressFacts(id: $0, json: $1, out: &$2)) },
        "line": { .line(try ProgressLine(id: $0, json: $1, out: &$2)) },
        "ask": { .ask(try ProgressAsk(id: $0, json: $1, out: &$2)) },
        "coach": { .coach(try ProgressCoach(id: $0, json: $1, out: &$2)) },
        "notice": { .notice(try ProgressNotices(id: $0, json: $1, out: &$2)) },
        "buttons": { .buttons(try ProgressButtonList(id: $0, json: $1, out: &$2)) },
        "records": { .records(try ProgressRecords(id: $0, json: $1, out: &$2)) },
        "log": { .log(try ProgressLog(id: $0, json: $1, out: &$2)) },
        "stepper": { .stepper(try ProgressStepper(id: $0, json: $1, out: &$2)) },
        "note": { id, json, _ in .note(try ProgressNote(id: id, json: json)) },
        "empty": { .empty(try ProgressEmpty(id: $0, json: $1, out: &$2)) },
    ]

    /// The blocks that can be read, in their order.
    static func list(_ json: JSONValue?, out: inout [String]) -> [ProgressBlock] {
        var blocks: [ProgressBlock] = []
        for (i, raw) in (json?.array ?? []).enumerated() {
            guard raw.object != nil else { out.append("blocks[\(i)]: not an object"); continue }
            let kind = raw["kind"]?.string ?? ""
            guard let read = readers[kind] else { out.append("blocks[\(i)]: unknown kind \(kind.prefix(24))"); continue }
            var skips = Skips(at: "blocks[\(i)] \(kind)")
            do {
                guard let id = progressText(raw["id"]) else { throw Missing("no id") }
                blocks.append(try read(id, raw, &skips))
            } catch {
                skips.add((error as? Missing)?.what ?? "\(error)")
            }
            out += skips.lines
        }
        return blocks
    }
}

/// What a part of the model lacks to be drawn.
struct Missing: Error {
    let what: String
    init(_ what: String) { self.what = what }
}

/// What a block left out of itself, each with the block's place before it.
struct Skips {
    let at: String
    private(set) var lines: [String] = []
    init(at: String) { self.at = at }
    mutating func add(_ what: String) { lines.append("\(at): \(what)") }

    /// The entries of a list that can be read; each other one is named by its place.
    mutating func list<T>(_ json: JSONValue?, _ name: String, _ make: (JSONValue, inout Skips) throws -> T) -> [T] {
        var made: [T] = []
        for (i, raw) in (json?.array ?? []).enumerated() {
            var inner = Skips(at: "\(at): \(name)[\(i)]")
            do { made.append(try make(raw, &inner)) } catch { inner.add((error as? Missing)?.what ?? "\(error)") }
            lines += inner.lines.map { $0.replacingOccurrences(of: "\(name)[\(i)]: ", with: "\(name)[\(i)] ") }
        }
        return made
    }

    /// The tap of a row or a button: none, or one that is named and leaves the thing plain.
    mutating func tap(_ json: JSONValue?) -> ProgressTap? {
        guard let json, !json.isNull else { return nil }
        let tap = ProgressTap(json: json)
        if tap == nil { add("unknown tap") }
        return tap
    }

    /// A button that need not be there; one that is there and cannot be read is named.
    mutating func button(_ json: JSONValue?, _ name: String? = nil) -> ProgressButton? {
        guard let json, !json.isNull else { return nil }
        do { return try ProgressButton(json: json) } catch { add([name, (error as? Missing)?.what ?? "\(error)"].compactMap { $0 }.joined(separator: " ")); return nil }
    }

    /// The same of a word that can be pressed.
    mutating func pill(_ json: JSONValue?, _ name: String) -> ProgressPill? {
        var lines: [String] = []
        let pill = ProgressPill(json: json, words: "title", at: name, out: &lines)
        lines.forEach { add($0) }
        return pill
    }

    /// Figures with their words.
    mutating func facts(_ json: JSONValue?) -> [ProgressFact] {
        list(json, "facts") { f, _ in
            guard let fact = ProgressFact(json: f) else { throw Missing("no figure") }
            return fact
        }
    }
}

/// A text that says something: an empty one is as unset.
func progressText(_ json: JSONValue?) -> String? { json?.string.flatMap { $0.isEmpty ? nil : $0 } }

func need(_ json: JSONValue, _ key: String, _ what: String? = nil) throws -> String {
    guard let s = progressText(json[key]) else { throw Missing(what ?? "no \(key)") }
    return s
}

func object(_ json: JSONValue) throws -> JSONValue {
    guard json.object != nil else { throw Missing("not an object") }
    return json
}

/// How far to a goal: 0 to 1.
private func part(_ json: JSONValue?) -> Double? { json?.double.map { min(1, max(0, $0)) } }

extension ProgressPill {
    init?(json: JSONValue?, words: String, at: String, out: inout [String]) {
        guard let json, !json.isNull else { return nil }
        guard let text = progressText(json[words]), let tap = ProgressTap(json: json["tap"]) else { out.append("\(at): no words or unknown tap"); return nil }
        self.init(text: text, tap: tap)
    }
}

/// `month`: the calendar, one month at a time, from the first with a log.
public struct ProgressMonths: Equatable, Sendable {
    public let id: String
    public let months: [Month]
    public let legend: [Legend]
    /// "Nothing logged on": said with the day, at a press on a day without a log.
    public let empty: String
    /// Two days can be compared: the words of it.
    public let compare: Compare?
    public let shareTitle: String

    public struct Month: Equatable, Sendable {
        /// "2026-12".
        public let id: String
        public let name: String
        public let year: String
        /// The first of the month.
        public let first: ProgressDay
        /// What was done, a day each.
        public let days: [ProgressKinds]
        public let big: String
        public let words: String
        /// Three places; one with nothing to say is nil and keeps its place.
        public let facts: [ProgressFact?]
        public let share: ProgressTap?

        /// The day at this place (0: the first).
        public func day(_ i: Int) -> ProgressDay { ProgressDay(number: first.number + i) }
    }

    public struct Legend: Equatable, Sendable {
        public let kind: ProgressKinds
        public let words: String
    }

    public struct Compare: Equatable, Sendable {
        public let title: String
        public let first: String
        public let second: String
        public let cancel: String
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        months = out.list(json["months"], "months") { m, out in
            let id = try need(try object(m), "id")
            guard id.utf8.count == 7, let first = ProgressDay(id + "-01") else { throw Missing("no month") }
            let digits = m["days"]?.string ?? "", n = digits.count
            guard n == ProgressDay.count(year: first.year, month: first.month) else { throw Missing("\(n) days for \(id)") }
            let days = digits.compactMap { c in c.wholeNumberValue.flatMap { c.isASCII && $0 <= 7 ? ProgressKinds(rawValue: $0) : nil } }
            guard days.count == n else { throw Missing("days are not digits 0 to 7") }
            return Month(id: id, name: try need(m, "name"), year: m["year"]?.string ?? "", first: first, days: days, big: try need(m, "big"),
                         words: m["words"]?.string ?? "", facts: (m["facts"]?.array ?? []).prefix(3).map { ProgressFact(json: $0) }, share: out.tap(m["share"]))
        }
        guard !months.isEmpty else { throw Missing("no months") }
        legend = out.list(json["legend"], "legend") { l, _ in
            guard let kind = ProgressKinds.one(l[0]), let words = progressText(l[1]) else { throw Missing("no kind or no words") }
            return Legend(kind: kind, words: words)
        }
        empty = json["empty"]?.string ?? ""
        if let c = json["compare"], !c.isNull {
            if let title = progressText(c["title"]), let first = progressText(c["first"]), let second = progressText(c["second"]), let cancel = progressText(c["cancel"]) {
                compare = Compare(title: title, first: first, second: second, cancel: cancel)
            } else {
                compare = nil
                out.add("compare lacks a word")
            }
        } else {
            compare = nil
        }
        shareTitle = json["shareTitle"]?.string ?? ""
    }
}

/// `tiles`: one to three figures side by side.
public struct ProgressTiles: Equatable, Sendable {
    public let id: String
    /// On the ground, without a card.
    public let bare: Bool
    public let tiles: [Tile]

    public struct Tile: Equatable, Sendable {
        public let big: String
        public let words: String
        /// Monday to Sunday.
        public let dots: [Dot]?
        public let note: String?
        public let id: String?
        public let tap: ProgressTap?
    }

    public enum Dot: Equatable, Sendable {
        case none
        /// Planned and still to come.
        case planned
        case done(ProgressKinds)
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        bare = json["bare"]?.bool ?? false
        tiles = out.list(json["tiles"], "tiles") { t, out in
            let big = try need(try object(t), "big", "no figure")
            var dots: [Dot]?
            if let s = progressText(t["dots"]) {
                let read = s.compactMap { c -> Dot? in
                    guard c.isASCII, let n = c.wholeNumberValue else { return nil }
                    switch n {
                    case 0: return Dot.none
                    case 8: return .planned
                    case 1...7: return ProgressKinds(rawValue: n).each.first.map { .done($0) }
                    default: return nil
                    }
                }
                if read.count == 7, s.count == 7 { dots = read } else { out.add("dots are not seven") }
            }
            return Tile(big: big, words: t["words"]?.string ?? "", dots: dots, note: progressText(t["note"]), id: progressText(t["id"]), tap: out.tap(t["tap"]))
        }
        guard !tiles.isEmpty else { throw Missing("no tiles") }
    }
}

/// `rows`: a card of rows, with a head and a foot of their own.
public struct ProgressRows: Equatable, Sendable {
    public let id: String
    public let head: String?
    public let sub: String?
    public let rows: [ProgressRow]
    public let foot: String?
    /// On the ground, without a card: hairlines between.
    public let bare: Bool
    /// The large rows of a free day.
    public let large: Bool

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        head = progressText(json["head"])
        sub = progressText(json["sub"])
        foot = progressText(json["foot"])
        bare = json["bare"]?.bool ?? false
        large = json["large"]?.bool ?? false
        rows = out.list(json["rows"], "rows") { r, out in try ProgressRow(json: try object(r), out: &out) }
        guard !rows.isEmpty else { throw Missing("no rows") }
    }
}

public enum ProgressRow: Equatable, Sendable {
    case plain(Plain)
    case lift(Lift)
    case goal(Goal)

    public var id: String {
        switch self {
        case .plain(let r): return r.id
        case .lift(let r): return r.id
        case .goal(let r): return r.id
        }
    }

    public struct Plain: Equatable, Sendable {
        public let id: String
        public let title: String
        public let sub: String?
        public let value: String?
        /// An SF Symbol's name.
        public let icon: String?
        /// Earned: the tile with the earned colour.
        public let won: Bool
        public let tap: ProgressTap?
        /// Done.
        public let tick: Bool
        /// A quiet word after its name.
        public let tag: String?
        /// A second, quiet line under its value.
        public let under: String?
        /// A small button at its right.
        public let button: ProgressPill?
        /// What deleting it asks for (`act`): it asks nothing first, the toast has Undo.
        public let remove: String?
    }

    /// A lift: its name, a small curve and what it stands at.
    public struct Lift: Equatable, Sendable {
        public let id: String
        public let title: String
        public let sub: String?
        /// The last ten figures at most, two at least.
        public let spark: [Double]?
        public let num: String
        public let unit: String
        public let change: String?
        public let tap: ProgressTap?
    }

    /// A goal with its field.
    public struct Goal: Equatable, Sendable {
        public enum Keys: String, Equatable, Sendable { case decimal, clock }

        public let id: String
        public let title: String
        public let sub: String?
        public let unit: String
        /// What is set, "" for none.
        public let value: String
        public let keys: Keys
        /// The field's name for VoiceOver.
        public let spoken: String
        /// "Set a goal": the button while none is set.
        public let set: String
        /// How far, 0 to 1: the bar (nil: no bar).
        public let part: Double?
        /// What the text is sent to.
        public let act: String
    }

    init(json: JSONValue, out: inout Skips) throws {
        let id = try need(json, "id"), title = try need(json, "title"), sub = progressText(json["sub"])
        switch json["kind"]?.string {
        case nil:
            self = .plain(Plain(id: id, title: title, sub: sub, value: progressText(json["value"]), icon: progressText(json["icon"]),
                                won: json["won"]?.bool ?? false, tap: out.tap(json["tap"]), tick: json["tick"]?.bool ?? false,
                                tag: progressText(json["tag"]), under: progressText(json["under"]), button: out.pill(json["button"], "button"),
                                remove: progressText(json["remove"]?["act"])))
            if let r = json["remove"], !r.isNull, progressText(r["act"]) == nil { out.add("remove has no act") }
        case "lift":
            let num = try need(json, "num")
            var spark: [Double]?
            if let raw = json["spark"]?.array {
                let v = raw.compactMap(\.double)
                // a figure left out would draw a line that was never there
                if v.count != raw.count { out.add("spark is not all numbers") } else if v.count >= 2 { spark = Array(v.suffix(10)) }
            }
            self = .lift(Lift(id: id, title: title, sub: sub, spark: spark, num: num, unit: json["unit"]?.string ?? "", change: progressText(json["change"]), tap: out.tap(json["tap"])))
        case "goal":
            let act = try need(json, "act")
            if let v = json["value"], !v.isNull, v.string == nil { out.add("value is no text") }
            self = .goal(Goal(id: id, title: title, sub: sub, unit: json["unit"]?.string ?? "", value: json["value"]?.string ?? "",
                              keys: json["keys"]?.string.flatMap(Goal.Keys.init(rawValue:)) ?? .decimal, spoken: progressText(json["spoken"]) ?? title,
                              set: progressText(json["set"]) ?? "Set a goal", part: part(json["part"]), act: act))
        case let kind?:
            throw Missing("unknown kind \(kind.prefix(24))")
        }
    }
}

/// `bars`: a bar a week, a switch between two kinds of them.
public struct ProgressBars: Equatable, Sendable {
    public let id: String
    public let head: String?
    public let tabs: [Tab]

    public struct Tab: Equatable, Sendable {
        public let id: String
        public let title: String
        public let unit: String
        public let foot: String?
        /// Oldest first; the last is this week.
        public let bars: [Bar]
        /// The words under the first and the last bar.
        public let ends: Ends?
    }

    public struct Bar: Equatable, Sendable {
        public let v: Double
        public let text: String
        public let words: String
        /// A week with a record.
        public let mark: Bool
    }

    public struct Ends: Equatable, Sendable {
        public let first: String
        public let last: String
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        head = progressText(json["head"])
        tabs = out.list(json["tabs"], "tabs") { t, out in
            let id = try need(try object(t), "id")
            let bars = out.list(t["bars"], "bars") { b, _ in
                guard let v = b["v"]?.double else { throw Missing("no value") }
                return Bar(v: max(0, v), text: b["text"]?.string ?? "", words: b["words"]?.string ?? "", mark: b["mark"]?.bool ?? false)
            }
            guard !bars.isEmpty else { throw Missing("no bars") }
            let ends = (t["ends"]?.array ?? []).compactMap(\.string)
            return Tab(id: id, title: t["title"]?.string ?? "", unit: t["unit"]?.string ?? "", foot: progressText(t["foot"]), bars: bars,
                       ends: ends.count == 2 ? Ends(first: ends[0], last: ends[1]) : nil)
        }
        guard !tabs.isEmpty else { throw Missing("no tabs") }
    }
}

/// `curve`: the giant number and its chart.
public struct ProgressCurve: Equatable, Sendable {
    public let id: String
    public let num: String
    public let unit: String
    public let words: String
    /// By day, two at least.
    public let pts: [Point]
    /// The smallest span of the scale.
    public let least: Double
    /// Smaller is higher (pace).
    public let flip: Bool
    /// Said in the chart's corner: "Faster is higher".
    public let tip: String?
    /// What a mark is: "Record".
    public let mark: String?
    public let goal: Goal?
    /// Each holds two points at least; none: no control, all of the curve.
    public let ranges: [Range]
    /// The one it opens on.
    public let range: String?

    public struct Point: Equatable, Sendable {
        public let day: ProgressDay
        public let v: Double
        public let text: String
        /// Under a finger: "Monday, October 5".
        public let words: String
        public let record: Bool
        public init(day: ProgressDay, v: Double, text: String, words: String, record: Bool) {
            self.day = day; self.v = v; self.text = text; self.words = words; self.record = record
        }
    }

    public struct Goal: Equatable, Sendable {
        public let v: Double
        public let text: String
        public init(v: Double, text: String) { self.v = v; self.text = text }
    }

    public struct Range: Equatable, Sendable {
        public let id: String
        public let title: String
        /// The first day in it.
        public let from: ProgressDay
        /// Said under the number while it is on.
        public let words: String?
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        num = try need(json, "num")
        unit = json["unit"]?.string ?? ""
        words = json["words"]?.string ?? ""
        let read = out.list(json["pts"], "pts") { p, _ -> Point in
            guard let day = p[0]?.string.flatMap(ProgressDay.init(_:)) else { throw Missing("no day") }
            guard let v = p[1]?.double else { throw Missing("no value") }
            return Point(day: day, v: v, text: p[2]?.string ?? "", words: p[3]?.string ?? "", record: p[4]?.int == 1)
        }
        guard read.count >= 2 else { throw Missing("fewer than two points") }
        // by day; two of one day stay in the order they came
        let pts = read.enumerated().sorted { ($0.element.day, $0.offset) < ($1.element.day, $1.offset) }.map(\.element)
        self.pts = pts
        least = max(0, json["least"]?.double ?? 0)
        flip = json["flip"]?.bool ?? false
        tip = progressText(json["tip"])
        mark = progressText(json["mark"])
        goal = json["goal"].flatMap { g in g["v"]?.double.map { Goal(v: $0, text: g["text"]?.string ?? "") } }
        ranges = out.list(json["ranges"], "ranges") { r, _ in
            let id = try need(try object(r), "id")
            guard let from = r["from"]?.string.flatMap(ProgressDay.init(_:)) else { throw Missing("no day") }
            guard pts.filter({ $0.day >= from }).count >= 2 else { throw Missing("fewer than two points") }
            return Range(id: id, title: r["title"]?.string ?? "", from: from, words: progressText(r["words"]))
        }
        let asked = json["range"]?.string
        range = ranges.contains { $0.id == asked } ? asked : ranges.last?.id
    }
}

/// `big`: the giant number without a chart.
public struct ProgressBig: Equatable, Sendable {
    public let id: String
    public let num: String
    public let unit: String
    public let words: String?
    /// The same as lines of their own, the first the plainer to read (then `words` is nil).
    public let lines: [String]
    public let part: Double?
    /// Done: a tick across from the figure.
    public let tick: Bool

    init(id: String, json: JSONValue) throws {
        self.id = id
        num = try need(json, "num")
        unit = json["unit"]?.string ?? ""
        words = progressText(json["words"])
        lines = (json["words"]?.array ?? []).compactMap(progressText)
        part = FPCore.part(json["part"])
        tick = json["tick"]?.bool ?? false
    }
}

/// `log`: one workout, run or activity on the day's card.
public struct ProgressLog: Equatable, Sendable {
    public let id: String
    public let mark: ProgressKinds
    public let title: String
    public let sub: String?
    public let lines: [Line]
    public let facts: [ProgressFact]
    public let note: String?
    public let share: ProgressTap?
    public let edit: ProgressTap?
    public let move: Move?
    public let remove: Remove?

    /// A lift of the workout: its best set, and every set behind it.
    public struct Line: Equatable, Sendable {
        public let title: String
        public let tag: String?
        public let sub: String?
        public let value: String?
        public let sets: [String]
        public let note: String?
        /// There is something to fold open.
        public var folds: Bool { !sets.isEmpty || note != nil }
    }

    public struct Move: Equatable, Sendable {
        public let act: String
        public let day: ProgressDay
        /// The last day it may go to.
        public let max: ProgressDay
    }

    public struct Remove: Equatable, Sendable {
        public let act: String
        public let title: String
        public let ask: String
        public let text: String
        public let yes: String
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        guard let mark = ProgressKinds.one(json["mark"]) else { throw Missing("no mark") }
        self.mark = mark
        title = try need(json, "title")
        sub = progressText(json["sub"])
        lines = out.list(json["lines"], "lines") { l, _ in
            Line(title: try need(try object(l), "title"), tag: progressText(l["tag"]), sub: progressText(l["sub"]), value: progressText(l["value"]),
                 sets: (l["sets"]?.array ?? []).compactMap(\.string), note: progressText(l["note"]))
        }
        facts = out.facts(json["facts"])
        note = progressText(json["note"])
        share = out.tap(json["share"])
        edit = out.tap(json["edit"])
        var move: Move?, remove: Remove?
        if let m = json["move"], !m.isNull {
            if let act = progressText(m["act"]), let day = m["day"]?.string.flatMap(ProgressDay.init(_:)), let last = m["max"]?.string.flatMap(ProgressDay.init(_:)) {
                move = Move(act: act, day: day, max: last)
            } else {
                out.add(progressText(m["act"]) == nil ? "move has no act" : "move has no day")
            }
        }
        if let r = json["remove"], !r.isNull {
            if let act = progressText(r["act"]) {
                let title = progressText(r["title"]) ?? "Delete"
                remove = Remove(act: act, title: title, ask: progressText(r["ask"]) ?? title, text: r["text"]?.string ?? "", yes: progressText(r["yes"]) ?? title)
            } else {
                out.add("remove has no act")
            }
        }
        self.move = move
        self.remove = remove
    }
}

/// `stepper`: a figure with a step back and a step on.
public struct ProgressStepper: Equatable, Sendable {
    public let id: String
    public let big: String
    public let words: String
    /// Nil: drawn dimmed.
    public let down: Side?
    public let up: Side?
    public let foot: String?

    public struct Side: Equatable, Sendable {
        public let tap: ProgressTap
        public let spoken: String
        public init(tap: ProgressTap, spoken: String) { self.tap = tap; self.spoken = spoken }
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        big = try need(json, "big", "no figure")
        words = json["words"]?.string ?? ""
        foot = progressText(json["foot"])
        func side(_ key: String, _ out: inout Skips) -> Side? {
            guard let j = json[key], !j.isNull else { return nil }
            guard let tap = ProgressTap(json: j) else { out.add("\(key) unknown tap"); return nil }
            return Side(tap: tap, spoken: j["spoken"]?.string ?? "")
        }
        down = side("down", &out)
        up = side("up", &out)
    }
}

/// `note`: words on the ground.
public struct ProgressNote: Equatable, Sendable {
    public let id: String
    public let text: String
    public let centred: Bool

    init(id: String, json: JSONValue) throws {
        self.id = id
        text = try need(json, "text")
        centred = json["centred"]?.bool ?? false
    }
}

/// `empty`: nothing here yet, and the way to the first of it.
public struct ProgressEmpty: Equatable, Sendable {
    public let id: String
    public let title: String
    public let text: String
    public let button: ProgressPill?

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        title = json["title"]?.string ?? ""
        text = json["text"]?.string ?? ""
        guard !(title.isEmpty && text.isEmpty) else { throw Missing("no words") }
        button = out.pill(json["button"], "button")
    }
}

// MARK: - The kinds that joined with the native Log (build 67)

/// `exercises`: a day's lifts, each with its load large.
public struct ProgressExercises: Equatable, Sendable {
    public let id: String
    public let rows: [Row]

    public struct Row: Equatable, Sendable {
        public let id: String
        public let title: String
        /// "Main lift".
        public let tag: String?
        public let figure: Figure?
        /// "4 sets of 4", under the figure.
        public let sets: String?
        public let sub: String?
        /// Said after `sub`: "up 10 lb".
        public let up: String?
        /// `up` is a gain.
        public let gain: Bool
        public let state: State?
        /// "Record".
        public let mark: String?
        /// The second half of a superset.
        public let joined: Bool
        /// Its sets as they were done.
        public let lines: [String]
        public let note: String?
        /// The last thing in the fold: "All of Bench Press".
        public let more: ProgressPill?
        public let tap: ProgressTap?
        /// It folds open; any other opens its `tap`.
        public var folds: Bool { !lines.isEmpty }
    }

    public enum Figure: Equatable, Sendable {
        case number(String, unit: String)
        /// "Body weight".
        case word(String)
    }

    /// Of a workout that is under way.
    public enum State: String, Equatable, Sendable { case next, done }

    /// The first half of a superset: the next row is joined to it.
    public func leads(_ i: Int) -> Bool { !rows[i].joined && i + 1 < rows.count && rows[i + 1].joined }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        var before = false
        rows = out.list(json["rows"], "rows") { r, out in
            let above = before
            before = false
            let row = try Row(json: r, above: above, out: &out)
            before = true
            return row
        }
        guard !rows.isEmpty else { throw Missing("no rows") }
    }
}

extension ProgressExercises.Row {
    /// above: a row stands above it, to which alone it can be joined.
    init(json r: JSONValue, above: Bool, out: inout Skips) throws {
        id = try need(try object(r), "id")
        title = try need(r, "title")
        tag = progressText(r["tag"])
        figure = progressText(r["num"]).map { .number($0, unit: r["unit"]?.string ?? "") } ?? progressText(r["word"]).map { .word($0) }
        sets = progressText(r["sets"])
        sub = progressText(r["sub"])
        up = progressText(r["up"])
        gain = r["gain"]?.bool ?? false
        let said = progressText(r["state"])
        state = said.flatMap(ProgressExercises.State.init(rawValue:))
        if said != nil, state == nil { out.add("unknown state") }
        mark = progressText(r["mark"])
        joined = above && r["joined"]?.bool ?? false
        lines = (r["lines"]?.array ?? []).compactMap(progressText)
        note = progressText(r["note"])
        more = out.pill(r["more"], "more")
        tap = out.tap(r["tap"])
    }
}

/// `facts`: two to four figures in a row, each with its word. A workout's summary has them `big`, with a line of words under
/// the last one (`note`: against the last time), which wears the colour of a gain when there is one (`up`).
public struct ProgressFacts: Equatable, Sendable {
    public let id: String
    public let facts: [ProgressFact]
    public let big: Bool
    public let note: String?
    public let up: Bool

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        let read = out.facts(json["facts"])
        guard !read.isEmpty else { throw Missing("no facts") }
        if read.count > 4 { out.add("more than four facts") }
        facts = Array(read.prefix(4))
        big = json["big"]?.bool ?? false
        note = progressText(json["note"])
        up = json["up"]?.bool ?? false
    }
}

/// `records`: what a workout beat, a band each: what it is ("Record, Bench Press"), the set, and what stood before it.
public struct ProgressRecords: Equatable, Sendable {
    public struct Record: Equatable, Sendable {
        public let title: String
        public let text: String
        public let note: String?
        public init(title: String, text: String, note: String?) { self.title = title; self.text = text; self.note = note }
    }

    public let id: String
    public let records: [Record]

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        records = out.list(json["records"], "records") { r, _ in Record(title: try need(r, "title"), text: try need(r, "text"), note: progressText(r["note"])) }
        guard !records.isEmpty else { throw Missing("no records") }
    }
}

/// `line`: one line of words, done with a tick, or with a small thing to press at its end.
public struct ProgressLine: Equatable, Sendable {
    public let id: String
    public let text: String
    public let tick: Bool
    public let action: ProgressButton?

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        text = try need(json, "text")
        tick = json["tick"]?.bool ?? false
        action = out.button(json["action"], "action")
    }
}

/// `ask`: a sentence set large, and what can be answered.
public struct ProgressAsk: Equatable, Sendable {
    public let id: String
    public let text: String
    public let note: String?
    /// The strong one, at the right.
    public let first: ProgressButton?
    public let quiet: ProgressButton?

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        text = try need(json, "text")
        note = progressText(json["note"])
        first = out.button(json["first"], "first")
        quiet = out.button(json["quiet"], "quiet")
    }
}

/// `coach`: what the Coach says today, and the way to ask.
public struct ProgressCoach: Equatable, Sendable {
    public let id: String
    public let head: String
    public let text: String?
    /// Its words are on their way.
    public let busy: Bool
    public let hide: ProgressTap?
    public let ask: ProgressPill?

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        head = json["head"]?.string ?? ""
        text = progressText(json["text"])
        busy = json["busy"]?.bool ?? false
        hide = out.tap(json["hide"])
        ask = out.pill(json["ask"], "ask")
        guard text != nil || busy || ask != nil else { throw Missing("no words") }
    }
}

/// `notice`: what the app has to say today; on a main screen the first of them, on their own page all.
public struct ProgressNotices: Equatable, Sendable {
    public let id: String
    public let notices: [Notice]
    /// "2 more for you".
    public let more: ProgressPill?

    public struct Notice: Equatable, Sendable {
        public let id: String
        public let title: String
        public let text: String?
        public let facts: [ProgressFact]
        public let first: ProgressButton?
        public let quiet: ProgressButton?
    }

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        notices = out.list(json["notices"], "notices") { n, out in
            Notice(id: try need(try object(n), "id"), title: try need(n, "title"), text: progressText(n["text"]), facts: out.facts(n["facts"]),
                   first: out.button(n["first"], "first"), quiet: out.button(n["quiet"], "quiet"))
        }
        more = out.pill(json["more"], "more")
        guard !notices.isEmpty else { throw Missing("no notices") }
    }
}

/// `buttons`: quiet ones, one under the other.
public struct ProgressButtonList: Equatable, Sendable {
    public let id: String
    public let buttons: [ProgressButton]

    init(id: String, json: JSONValue, out: inout Skips) throws {
        self.id = id
        buttons = out.list(json["buttons"], "buttons") { b, _ in try ProgressButton(json: b) }
        guard !buttons.isEmpty else { throw Missing("no buttons") }
    }
}
