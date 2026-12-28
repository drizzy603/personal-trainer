import Foundation

/// The native workout (build 68): the one the page keeps, as it stands now, all of it built by the page (`_wkModel`) at every
/// change. What is to be done next (`at`) and the rest (`rest`) are two things: the numbers of the next set can be changed
/// while the clock runs. The iPhone reckons the clock, the minutes and the line of plates; every other word is the page's.
///
/// Decoding is lenient like the Log's: an entry this build does not read is left out alone and named in `skipped`. Without its
/// id, its state, an exercise and its button (or, once it is done, its summary) there is nothing to stand on, and the page's
/// own workout screen has it. Nothing here ever carries the API key.
public struct WorkoutModel: Equatable, Sendable {
    public static let version = 1

    public let v: Int
    /// Rises with every model the page builds in one boot: an older rev never replaces a newer one.
    public let rev: Int
    /// The page's boot id. The numbers `show`, `say` and `at` carry count from 1 in each.
    public let boot: String
    public let room: Room
    public let paper: Bool
    public let dynTypeOn: Bool
    public let tokens: Tokens
    /// When it was begun, in ms. Another is another workout: what the glass kept of the last one goes.
    public let id: Int
    public let show: Show?
    /// The picture asked for with `workout.share`.
    public let picture: ProgressModel.Picture?
    /// "Push day".
    public let title: String
    public let started: Date
    public let state: State
    public let count: Count
    /// What can be done with the workout.
    public let menu: [Row]
    /// Every exercise in its order; none once it is done.
    public let lifts: [Lift]
    /// The set to be done next, while resting too; nil: nothing is left.
    public let at: At?
    /// "Next: Overhead Press": after this exercise.
    public let then: String?
    public let rest: Rest?
    /// How the effort of a set is asked, for the one just logged and for one that is put right.
    public let effort: Effort?
    public let ask: Ask?
    /// The set logged last is a record, for as long as it is the last thing that happened.
    public let record: Record?
    public let offer: Offer?
    /// The watch logs it: "Your watch is logging this workout."
    public let watch: String?
    /// The one big button, in every state.
    public let button: Button
    /// Said by VoiceOver, once.
    public let say: Say?
    /// The summary, once it is filed.
    public let end: End?
    /// The page's words in place of the few Swift says by itself, by name.
    public let words: [String: String]
    /// What was left out, each named once by its place and what was missing.
    public let skipped: [String]

    public var appearance: Appearance { paper ? .light : .dark }
    /// The exercise to be done next.
    public var lift: Lift? { at.flatMap { a in lifts.first { $0.key == a.lift } } }
    /// The exercise the rest under way follows: another than the next one after an exercise's last set, and in a pair.
    public var rested: Lift? {
        guard let rest else { return nil }
        return [rest.after, ask?.lift].compactMap { $0 }.compactMap { key in lifts.first { $0.key == key } }.first ?? lift
    }
    /// The button files the next set: its press is `workout.set`, with the numbers that were touched.
    public var logs: Bool { button.tap == .act("log", value: nil) }
    /// A word of Swift's own, or what the page says in its place.
    public func word(_ name: String, _ own: String) -> String { words[name] ?? own }

    /// Waiting: put down when the app was closed, until Resume.
    public enum State: String, Equatable, Sendable { case waiting, open, end }

    /// All of the screen, or the small bar over the tab bar.
    public enum Size: String, Equatable, Sendable { case full, small }

    /// A size the page asks for; each number is followed once.
    public struct Show: Equatable, Sendable {
        public let size: Size
        public let n: Int
        public init(size: Size, n: Int) { self.size = size; self.n = n }
    }

    /// Sets done of sets to do: 2 of 16, "2 of 16 sets".
    public struct Count: Equatable, Sendable {
        public let done: Int
        public let of: Int
        public let text: String
        public init(done: Int, of: Int, text: String) { self.done = done; self.of = of; self.text = text }
        /// How much of it is done, 0 to 1.
        public var part: Double { of > 0 ? min(1, max(0, Double(done) / Double(of))) : 0 }
    }

    public struct Row: Equatable, Sendable {
        public let id: String
        public let title: String
        public let tap: ProgressTap
        /// It throws something away.
        public let red: Bool
    }

    public struct Lift: Equatable, Sendable {
        public enum State: String, Equatable, Sendable { case todo, now, done, out }
        /// Its name, by which every press names it.
        public let key: String
        public let name: String
        public let state: State
        /// "Main lift".
        public let tag: String?
        /// "Last time 185 lb × 5", "First time".
        public let last: String?
        /// "4 sets of 4, 195 lb".
        public let plan: String
        /// The same of what was done, once it is done or left out.
        public let did: String?
        public let pair: Pair?
        public let sets: [Set]
        /// How the numbers of a set that is done move and what they are called; without texts. nil: none is done, or the
        /// workout waits.
        public let by: Numbers?
        /// "45 lb × 10", before the main lift's first set.
        public let warm: [String]
        /// What can be done with it; nil while the workout waits.
        public let menu: [Row]?
        /// As one of the Log's rows, for the list of all of them.
        public let row: ProgressExercises.Row

        public var done: Int { sets.count { $0.state == .done } }

        /// The one thing to do with an exercise that has no set to come: one more, or to take it up again.
        public var again: Row? {
            menu?.first { r in
                guard case .act(let id, _) = r.tap else { return false }
                return id.hasPrefix("more:") || id.hasPrefix("take:")
            }
        }

        /// The two numbers of the set at that place (from 0), to be put right; nil: it is not done.
        public func numbers(of set: Int) -> Numbers? {
            guard let by, sets.indices.contains(set), sets[set].state == .done else { return nil }
            return Numbers(load: by.load.reading(sets[set].load ?? "0"), count: by.count.reading(sets[set].count ?? ""))
        }
    }

    /// A load and how many, and how each of them moves.
    public struct Numbers: Equatable, Sendable {
        public let load: Load
        public let count: Reps
        public init(load: Load, count: Reps) { self.load = load; self.count = count }
    }

    /// Two exercises done by turns.
    public struct Pair: Equatable, Sendable {
        public let with: String
        /// "Superset with Cable Fly".
        public let text: String
        /// The half that is done first.
        public let first: Bool
        public init(with: String, text: String, first: Bool) { self.with = with; self.text = text; self.first = first }
    }

    public struct Set: Equatable, Sendable {
        public enum State: String, Equatable, Sendable { case todo, now, done }
        /// From 1.
        public let n: Int
        public let state: State
        /// "195 lb × 4", "60 lb × 8 to 10", "45 s".
        public let text: String
        /// The same in the two lines of its field: "195 lb", "4 reps"; one where there is nothing to load.
        public let lines: [String]
        /// What a correction starts from, in the unit on screen; only of one that is done.
        public let load: String?
        public let count: String?
        /// Its effort as one of the answers' values; nil: not done, or a hold, of which nobody asks.
        public let effort: String?
        /// "Record".
        public let mark: String?
        /// "From your watch".
        public let wrist: String?
        /// One more than planned.
        public let extra: Bool
        /// All of it for VoiceOver.
        public let spoken: String
    }

    /// The set to be done next and its two numbers.
    public struct At: Equatable, Sendable {
        public let lift: String
        /// From 0: how many of this exercise are done.
        public let set: Int
        /// "Set 3 of 4".
        public let title: String
        public let load: Load
        public let count: Reps
        /// Rises when the page has put other numbers there: until then what was typed or stepped on the glass stands.
        public let n: Int
        public let hint: Hint?

        public var numbers: Numbers { Numbers(load: load, count: count) }
    }

    public struct Load: Equatable, Sendable {
        /// In the unit on screen.
        public let text: String
        /// "lb", "kg".
        public let unit: String
        /// What − and + move it by.
        public let step: Double
        public let least: Double
        public let most: Double
        /// What stands for a 0: "Body weight", "Your load".
        public let word: String?
        /// Added to the body's own: "+10 lb".
        public let plus: Bool
        /// A barbell's.
        public let plates: PlateLine?
        /// "in each hand".
        public let each: String?

        /// The words in place of a 0 that stands in the field.
        public func stands(for text: String) -> String? { WorkoutFields.number(text) == 0 ? word : nil }

        /// The line under it, for what stands in the field: the plates, or what the weight is. Nothing under a 0.
        public func under(_ text: String) -> String? {
            guard let v = WorkoutFields.number(text), v > 0 else { return nil }
            if let plates { return plates.words(v, unit: unit) }
            if let each { return each.prefix(1).uppercased() + each.dropFirst() }
            return plus ? "On top of your body weight" : nil
        }

        func reading(_ text: String) -> Load { Load(text: text, unit: unit, step: step, least: least, most: most, word: word, plus: plus, plates: plates, each: each) }
    }

    public struct Reps: Equatable, Sendable {
        /// Empty: to the limit, and somebody has to say how many.
        public let text: String
        public let step: Double
        public let least: Double
        /// "reps", "seconds"; nil of a carry: nobody says whether it is metres or steps.
        public let word: String?
        /// The word for 1.
        public let one: String?
        /// Where the plan is no one number: "8 to 10", "to the limit".
        public let goal: String?

        /// The word after it, for what stands in the field.
        public func unit(_ text: String) -> String { (WorkoutFields.number(text) == 1 ? one : nil) ?? word ?? "" }

        /// What the field is called.
        public var named: String { word.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? "How many" }

        func reading(_ text: String) -> Reps { Reps(text: text, step: step, least: least, word: word, one: one, goal: goal) }
    }

    /// "Last time this felt easy." and "Try 200 lb".
    public struct Hint: Equatable, Sendable {
        public let text: String
        public let button: ProgressButton
    }

    public struct Rest: Equatable, Sendable {
        public let ends: Date
        /// Its length in seconds, what was added or taken off counted.
        public let total: Double
        /// The exercise of the set it follows.
        public let after: String?
        /// "Next: Bench Press, set 3 of 4".
        public let head: String
        /// "195 lb × 4".
        public let text: String
        public let spoken: String
        public let less: Step
        public let more: Step
        /// Which rest it is: what every press about it carries, so that a late one changes no other.
        public var mark: String {
            if case .act(_, let value?) = less.tap { return value }
            return ""
        }
    }

    public struct Record: Equatable, Sendable {
        /// "Record", with the exercise's name where another one stands beside it.
        public let title: String
        /// "195 lb × 4. Your best was 190 lb."
        public let text: String
        public init(title: String, text: String) { self.title = title; self.text = text }
    }

    /// "− 15 s", "+ 30 s".
    public struct Step: Equatable, Sendable {
        public let title: String
        public let spoken: String
        public let tap: ProgressTap
    }

    /// "How many more could you have done?" and its answers.
    public struct Effort: Equatable, Sendable {
        public let text: String
        public let options: [Option]

        public struct Option: Equatable, Sendable {
            public let value: String
            /// "0" to "4+".
            public let title: String
            public let spoken: String
        }
    }

    /// Which set is asked about. An answer is `workout.set {id: 'effort'}` with the `value` of one of `effort`'s.
    public struct Ask: Equatable, Sendable {
        public let lift: String
        public let set: Int
        /// The question, with the exercise's name before it where more than one is asked about.
        public let text: String
        /// The value that is on file until it is answered.
        public let chosen: String?
        /// Answered: "You had 2 left"; a press opens it again.
        public let said: String?
    }

    /// Asked once ever, at the first rest: may the iPhone buzz when a rest is over?
    public struct Offer: Equatable, Sendable {
        public let text: String
        public let yes: ProgressButton
        public let no: ProgressButton
    }

    public struct Button: Equatable, Sendable {
        /// "Log set 3".
        public let title: String
        /// On the small bar: "Log set".
        public let short: String
        public let tap: ProgressTap
    }

    public struct Say: Equatable, Sendable {
        public let text: String
        public let n: Int
    }

    public struct End: Equatable, Sendable {
        /// The Log's blocks, with Done over them.
        public let page: ProgressPage
        public let share: ProgressButton?
    }

    public enum DecodeError: Error, Equatable, CustomStringConvertible {
        case notAnObject
        case version(Int?)
        case state(String?)
        /// Without this there is nothing to stand on.
        case lacks(String)

        public var description: String {
            switch self {
            case .notAnObject: return "the workout model is not a JSON object"
            case .version(let v): return "workout model v\(v.map(String.init) ?? "?") (this build reads v\(WorkoutModel.version))"
            case .state: return "the workout model has a state this build does not know"
            case .lacks(let what): return "the workout model holds no \(what) that can be read"
            }
        }
    }

    /// From the JSON text the page sends (mended before decoding).
    public static func decode(json text: String) throws -> WorkoutModel { try WorkoutModel(json: JSONText.parse(text)) }

    /// From UTF-8 bytes (a fixture, a file).
    public static func decode(utf8 data: Data) throws -> WorkoutModel { try WorkoutModel(json: JSONText.parse(utf8: data)) }

    public init(json: JSONValue) throws {
        guard json.object != nil else { throw DecodeError.notAnObject }
        guard let v = json["v"]?.int, v == WorkoutModel.version else { throw DecodeError.version(json["v"]?.int) }
        guard let state = json["state"]?.string.flatMap(State.init(rawValue:)) else { throw DecodeError.state(json["state"]?.string) }
        guard let id = json["id"]?.int else { throw DecodeError.lacks("id") }
        self.v = v
        self.state = state
        self.id = id
        rev = json["rev"]?.int ?? 0
        boot = json["boot"]?.string ?? ""
        room = Room(id: json["room"]?.string ?? "heavyweight")
        paper = json["paper"]?.bool ?? room.isPaper ?? true
        dynTypeOn = json["dynTypeOn"]?.bool ?? true
        tokens = Tokens(room: room, paper: paper, overrides: json["tokens"])
        picture = json["picture"].flatMap(ProgressModel.Picture.init(json:))
        title = json["title"]?.string ?? ""
        started = Self.date(json["started"]) ?? Self.date(json["id"]) ?? Date(timeIntervalSince1970: 0)
        let c = json["count"]
        count = Count(done: c?["done"]?.int ?? 0, of: c?["of"]?.int ?? 0, text: c?["text"]?.string ?? "")
        then = progressText(json["then"])
        watch = progressText(json["watch"]?["text"])

        var out: [String] = []
        /// A part of the model that is there or not: one that cannot be read is left out and named.
        func part<T>(_ key: String, _ make: (JSONValue, inout Skips) throws -> T) -> T? {
            guard let raw = json[key], !raw.isNull else { return nil }
            var skips = Skips(at: key), made: T?
            do { made = try make(object(raw), &skips) } catch { skips.add((error as? Missing)?.what ?? "\(error)") }
            out += skips.lines
            return made
        }
        show = part("show") { s, _ in
            guard let size = s["size"]?.string.flatMap(Size.init(rawValue:)) else { throw Missing("unknown size") }
            return Show(size: size, n: s["n"]?.int ?? 0)
        }
        var lifts: [Lift] = []
        for (i, raw) in (json["lifts"]?.array ?? []).enumerated() {
            var skips = Skips(at: "lifts[\(i)]")
            do {
                let l = try Lift(json: raw, above: lifts.last?.key, out: &skips)
                guard !lifts.contains(where: { $0.key == l.key }) else { throw Missing("a lift twice") }
                lifts.append(l)
            } catch {
                skips.add((error as? Missing)?.what ?? "\(error)")
            }
            out += skips.lines
        }
        self.lifts = lifts
        menu = Row.list(json["menu"], "menu", out: &out)
        let at = part("at") { a, skips in
            let at = try At(json: a, out: &skips)
            guard lifts.contains(where: { $0.key == at.lift }) else { throw Missing("no such lift") }
            return at
        }
        self.at = at
        rest = part("rest") { r, _ in
            let rest = try Rest(json: r)
            guard at != nil else { throw Missing("no set to lead to") }
            return rest
        }
        let effort = part("effort") { e, skips in try Effort(json: e, out: &skips) }
        self.effort = effort
        ask = part("ask") { a, _ in
            let ask = try Ask(json: a)
            guard effort != nil else { throw Missing("no answers") }
            return ask
        }
        record = part("record") { r, _ in try Record(title: need(r, "title"), text: need(r, "text")) }
        words = (json["words"]?.object ?? [:]).compactMapValues { progressText($0) }
        offer = part("offer") { o, _ in try Offer(text: need(o, "text"), yes: Self.button(o, "yes"), no: Self.button(o, "no")) }
        say = part("say") { s, _ in try Say(text: need(s, "text"), n: s["n"]?.int ?? 0) }
        end = state != .end ? nil : part("end") { e, skips in
            guard let p = e["page"], p.object != nil else { throw Missing("no page") }
            // the page read by a name of its own: it is the only one, and the page gives it none
            let page = try ProgressPage(json: .object((p.object ?? [:]).merging(["key": "summary"]) { $1 }))
            page.skipped.forEach { skips.add($0) }
            return End(page: page, share: skips.button(p["share"]))
        }
        skipped = out
        if state == .end {
            guard let done = end?.page.float else { throw DecodeError.lacks("end") }
            button = Button(title: done.title, short: done.title, tap: done.tap)
        } else {
            guard !lifts.isEmpty else { throw DecodeError.lacks("lifts") }
            guard let b = json["button"], let title = progressText(b["title"]), let tap = ProgressTap(json: b["tap"]) else { throw DecodeError.lacks("button") }
            button = Button(title: title, short: progressText(b["short"]) ?? title, tap: tap)
            guard at != nil || !logs else { throw DecodeError.lacks("at") }   // nothing for the button to log
        }
    }

    /// A moment in ms.
    static func date(_ json: JSONValue?) -> Date? { json?.double.map { Date(timeIntervalSince1970: $0 / 1000) } }

    static func button(_ json: JSONValue, _ key: String) throws -> ProgressButton {
        guard let raw = json[key], let b = try? ProgressButton(json: raw) else { throw Missing("no \(key)") }
        return b
    }
}

extension WorkoutModel.Row {
    static func list(_ json: JSONValue?, _ name: String, out: inout [String]) -> [WorkoutModel.Row] {
        var rows: [WorkoutModel.Row] = []
        for (i, raw) in (json?.array ?? []).enumerated() {
            do { rows.append(try WorkoutModel.Row(json: raw)) } catch { out.append("\(name)[\(i)]: \((error as? Missing)?.what ?? "\(error)")") }
        }
        return rows
    }

    init(json: JSONValue) throws {
        id = try need(try object(json), "id")
        title = try need(json, "title")
        guard let tap = ProgressTap(json: json["tap"]) else { throw Missing("unknown tap") }
        self.tap = tap
        red = json["tone"]?.string == "red"
    }
}

extension WorkoutModel.Lift {
    /// above: the exercise before it.
    init(json: JSONValue, above: String?, out: inout Skips) throws {
        key = try need(try object(json), "key")
        name = try need(json, "name")
        let known = json["state"]?.string.flatMap(State.init(rawValue:))
        if known == nil { out.add("unknown state") }
        state = known ?? .todo
        tag = progressText(json["tag"])
        last = progressText(json["last"])
        plan = json["plan"]?.string ?? ""
        did = progressText(json["did"])
        pair = json["pair"].flatMap { p in
            guard let with = progressText(p["with"]), let text = progressText(p["text"]) else { return nil }
            return WorkoutModel.Pair(with: with, text: text, first: p["half"]?.string != "b")
        }
        // the page is told of a set by its place in the row: one that cannot be read keeps its own, as one to do
        sets = (json["sets"]?.array ?? []).enumerated().map { i, s in
            let state = s["state"]?.string.flatMap(WorkoutModel.Set.State.init(rawValue:)), text = s["text"]?.string ?? ""
            if state == nil { out.add("sets[\(i)] \(s.object == nil ? "not an object" : "unknown state")") }
            let lines = (s["lines"]?.array ?? []).compactMap(progressText)
            return WorkoutModel.Set(n: s["n"]?.int ?? i + 1, state: state ?? .todo, text: text, lines: lines.isEmpty ? [text] : lines, load: progressText(s["load"]), count: progressText(s["count"]), effort: progressText(s["effort"]), mark: progressText(s["mark"]),
                                    wrist: progressText(s["wrist"]), extra: s["extra"]?.bool ?? false, spoken: progressText(s["spoken"]) ?? text)
        }
        var by: WorkoutModel.Numbers?
        if let raw = json["by"], !raw.isNull {
            var skips = Skips(at: "by")
            do { by = try WorkoutModel.Numbers(json: raw, out: &skips) } catch { skips.add((error as? Missing)?.what ?? "\(error)") }
            skips.lines.forEach { out.add($0) }
        }
        self.by = by
        warm = (json["warm"]?.array ?? []).compactMap(\.string)
        menu = json["menu"]?.array == nil ? nil : out.list(json["menu"], "menu") { r, _ in try WorkoutModel.Row(json: r) }
        let r = json["row"]
        row = ProgressExercises.Row(id: key, title: name, tag: sets.contains { $0.state == .done } ? nil : tag,
                                    figure: progressText(r?["num"]).map { .number($0, unit: r?["unit"]?.string ?? "") } ?? progressText(r?["word"]).map { .word($0) },
                                    sets: progressText(r?["sets"]), sub: progressText(r?["sub"]) ?? (r == nil ? did ?? plan : nil), up: progressText(r?["up"]), gain: r?["gain"]?.bool ?? false,
                                    state: state == .now ? .next : state == .done ? .done : nil, mark: progressText(r?["mark"]), joined: pair.map { !$0.first && $0.with == above } ?? false,
                                    lines: [], note: nil, more: nil, tap: nil)
    }
}

extension WorkoutModel.At {
    init(json: JSONValue, out: inout Skips) throws {
        lift = try need(json, "lift")
        guard let set = json["set"]?.int, set >= 0 else { throw Missing("no set") }
        self.set = set
        title = json["title"]?.string ?? ""
        n = json["n"]?.int ?? 0
        let numbers = try WorkoutModel.Numbers(json: json, out: &out)
        load = numbers.load
        count = numbers.count
        hint = json["hint"].flatMap { h in
            guard let text = progressText(h["text"]), let button = out.button(h["button"]) else { return nil }
            return WorkoutModel.Hint(text: text, button: button)
        }
    }
}

extension WorkoutModel.Numbers {
    init(json: JSONValue, out: inout Skips) throws {
        let l = json["load"] ?? .null, c = json["count"] ?? .null
        let unit = try need(l, "unit")
        guard c.object != nil else { throw Missing("no count") }
        func step(_ v: JSONValue?) -> Double { v?.double.flatMap { $0 > 0 ? $0 : nil } ?? 1 }
        var plates: PlateLine?
        if let p = l["plates"], !p.isNull {
            plates = PlateLine(json: p)
            if plates == nil { out.add("unknown plates") }
        }
        load = WorkoutModel.Load(text: l["text"]?.string ?? "0", unit: unit, step: step(l["step"]), least: l["least"]?.double ?? 0, most: l["most"]?.double ?? 9999, word: progressText(l["word"]),
                                 plus: l["plus"]?.bool ?? false, plates: plates, each: progressText(l["each"]))
        count = WorkoutModel.Reps(text: c["text"]?.string ?? "", step: step(c["step"]), least: c["least"]?.double ?? 0, word: progressText(c["word"]), one: progressText(c["one"]),
                                  goal: progressText(c["goal"]))
    }
}

extension WorkoutModel.Rest {
    init(json: JSONValue) throws {
        guard let ends = WorkoutModel.date(json["ends"]) else { throw Missing("no ends") }
        self.ends = ends
        total = json["total"]?.double ?? 0
        after = progressText(json["after"])
        head = json["head"]?.string ?? ""
        text = json["text"]?.string ?? ""
        spoken = progressText(json["spoken"]) ?? [head, text].filter { !$0.isEmpty }.joined(separator: ", ")
        func step(_ key: String) throws -> WorkoutModel.Step {
            guard let s = json[key], let title = progressText(s["title"]), let tap = ProgressTap(json: s["tap"]) else { throw Missing("no \(key)") }
            return WorkoutModel.Step(title: title, spoken: progressText(s["spoken"]) ?? title, tap: tap)
        }
        less = try step("less")
        more = try step("more")
    }
}

extension WorkoutModel.Effort {
    init(json: JSONValue, out: inout Skips) throws {
        text = try need(json, "text")
        options = out.list(json["options"], "options") { o, _ in
            let value = try need(try object(o), "value"), title = try need(o, "title")
            return Option(value: value, title: title, spoken: progressText(o["spoken"]) ?? title)
        }
        guard !options.isEmpty else { throw Missing("no options") }
    }
}

extension WorkoutModel.Ask {
    init(json: JSONValue) throws {
        lift = try need(json, "lift")
        guard let set = json["set"]?.int, set >= 0 else { throw Missing("no set") }
        self.set = set
        text = try need(json, "text")
        chosen = progressText(json["chosen"])
        said = progressText(json["said"])
    }
}
