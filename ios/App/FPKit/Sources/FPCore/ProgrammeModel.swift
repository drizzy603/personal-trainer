import Foundation

// The programme as the iPhone reads it (build 69), each answer by its key and again after every change: every week of it
// (`ProgrammePlan`), one exercise and what it can be changed to (`ProgrammeLift`), what can take its place (`ProgrammeChoice`)
// and a workout that is filed, to be put right (`ProgrammeLog`). Every word and figure is the page's (`_pgPlan`, `_pgLift`,
// `_pgChoose`, `_pgLog`); nothing here is reckoned.
//
// Decoding is lenient like the Log's: an entry this build does not read is left out alone and named in `skipped`; without its
// head there is nothing to stand on, and the page's own screens have it.

/// Where a key leads that every native tab can hold as a page of its stack: the programme, at a day of it, or a filed workout.
public enum ProgrammePlace: Equatable, Hashable, Sendable {
    /// "pg:plan": this week, today's day in front. "pg:plan:5/Pull": that day of that week.
    case plan(week: Int?, day: String?)
    /// "pg:log:<id>:<date>".
    case log(String)

    /// nil: a page of the tab's own.
    public init?(key: String) {
        let parts = key.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard parts.count > 1, parts[0] == "pg" else { return nil }
        let rest = parts.count > 2 ? parts[2] : nil
        switch parts[1] {
        case "plan":
            guard let rest else { self = .plan(week: nil, day: nil); return }
            let at = rest.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard at.count == 2, let week = Int(at[0]), week > 0, !at[1].isEmpty else { return nil }
            self = .plan(week: week, day: at[1])
        case "log":
            guard let rest, !rest.isEmpty else { return nil }
            self = .log(rest)
        default: return nil
        }
    }

    public var key: String {
        switch self {
        case .plan(let week?, let day?): return "pg:plan:\(week)/\(day)"
        case .plan: return "pg:plan"
        case .log(let key): return "pg:log:\(key)"
        }
    }
}

/// What `_pgPlan` answers.
public struct ProgrammePlan: Equatable, Sendable {
    /// "Your programme".
    public let title: String
    /// "Week 3 of 12".
    public let lead: String
    /// "Built by your coach".
    public let by: String
    /// The week it is, from 1: always one of `weeks`' own.
    public let now: Int
    /// What that week is there: "This week"; "Starts Monday" before it has begun, "Finished" once its last is over.
    public let here: String
    /// The day in front, by its id: today's, else the next one to come.
    public let day: String
    /// The day whose day it is; nil: none of them.
    public let today: String?
    /// "lb", "kg".
    public let unit: String
    /// "Today's workout keeps the plan it started with."
    public let note: String?
    /// "This programme has no lifting days."; nil: it has.
    public let none: String?
    /// How heavy each day is in each week beside its first week, by the day's id, one entry a week; nil: a lighter week.
    public let heavy: [String: [Double?]]
    /// "Your next 12 weeks".
    public let round: Link?
    public let weeks: [Week]
    /// The days with nothing on them, by their id, and what each could start with.
    public let empty: [String: Start]
    /// What was left out, each named once by its place and what was missing.
    public let skipped: [String]

    static let thisWeek = "This week"

    /// The way back to it from another one.
    public var back: String { here == Self.thisWeek ? "Back to this week" : "Back to week \(now)" }

    /// The week of that number; nil: there is none, or it could not be read.
    public func week(_ n: Int) -> Week? { weeks.first { $0.n == n } }

    /// "Week 7 of 12".
    public func name(_ n: Int) -> String { "\(week(n)?.name ?? "Week \(n)") of \(weeks.count)" }

    /// How high each week's bar stands for a day: a lighter week's low, the others between the least and the most by how heavy
    /// they are beside each other. What is nearly the same is drawn nearly the same, in the middle.
    public func bars(_ day: String, light: Double, least: Double, most: Double) -> [Double] {
        let all = heavy[day] ?? [], own = weeks.map { w in !w.light && all.indices.contains(w.n - 1) ? all[w.n - 1] : nil }
        let there = own.compactMap { $0 }, lo = there.min() ?? 0, hi = there.max() ?? 0, span = max(hi - lo, 0.04)
        return zip(weeks, own).map { w, x in w.light ? light : least + (most - least) * ((x ?? (lo + hi) / 2) - lo + (span - hi + lo) / 2) / span }
    }

    /// An exercise's own key: its week, its day and its name.
    public static func key(_ week: Int, _ row: Row) -> String { "\(week)/\(row.exercise.id)" }

    /// A line that leads somewhere.
    public struct Link: Equatable, Sendable {
        public let title: String
        public let sub: String?
        public let tap: ProgressTap
    }

    public struct Week: Equatable, Sendable {
        /// From 1.
        public let n: Int
        /// "Week 3".
        public let name: String
        /// What its block is called: "Base block", "A lighter week".
        public let say: String?
        /// The coach's words for it: "Leave two in the tank on every set."
        public let note: String?
        public let light: Bool
        /// Gone by: it can be read, not changed.
        public let gone: Bool
        public let days: [Day]
    }

    public struct Day: Equatable, Sendable {
        /// Its slot: "Push".
        public let id: String
        /// What the owner calls it.
        public let name: String
        /// "Monday and Thursday", "Whenever you like".
        public let when: String
        public internal(set) var rows: [Row]
        /// What was changed about the day, and the way back.
        public let foot: [Foot]
        /// Its last workout, and the way to it: in the week it is.
        public let last: Link?
    }

    public struct Row: Equatable, Sendable {
        /// As one of the Log's rows. Its id is the day and its name: "Push/Bench Press".
        public let exercise: ProgressExercises.Row
        /// Its heaviest set in the unit on screen; nil: nothing is loaded.
        public let load: Double?
        /// "Changed by you", "Added by you"; nil: it stands as the coach wrote it.
        public let yours: String?
    }

    public struct Foot: Equatable, Sendable {
        /// "Barbell Curl was taken off by you."
        public let say: String?
        /// "Put it back".
        public let word: String
        public let tap: ProgressTap
    }

    /// A day with nothing on it yet.
    public struct Start: Equatable, Sendable {
        /// "Nothing on Arms yet."
        public let say: String
        /// What it could start with, each id "ex:<name>".
        public let rows: [ProgressExercises.Row]
        /// "Ask the Coach to build it"; nil: no key is connected.
        public let coach: Link?
    }

    public init(json: JSONValue) throws {
        var out: [String] = []
        title = try need(try object(json), "title")
        lead = json["lead"]?.string ?? ""
        by = json["by"]?.string ?? ""
        here = progressText(json["here"]) ?? Self.thisWeek
        day = json["day"]?.string ?? ""
        today = progressText(json["today"])
        unit = json["unit"]?.string ?? "lb"
        note = progressText(json["note"])
        none = progressText(json["none"])
        heavy = (json["heavy"]?.object ?? [:]).mapValues { ($0.array ?? []).map(\.double) }
        weeks = listed(json["weeks"], "weeks", &out) { w, skips in
            guard let n = w["n"]?.int, n > 0 else { throw Missing("no n") }
            return Week(n: n, name: progressText(w["name"]) ?? "Week \(n)", say: progressText(w["say"]), note: progressText(w["note"]), light: w["light"]?.bool ?? false, gone: w["gone"]?.bool ?? false,
                        days: skips.list(w["days"], "days") { d, skips in try Day(json: d, out: &skips) })
        }
        guard let last = weeks.last, let now = json["now"]?.int else { throw Missing(weeks.isEmpty ? "no weeks" : "no now") }
        self.now = min(last.n, max(weeks[0].n, now))
        round = single(json["round"], "round", &out) { try Link(json: $0) }
        var empty: [String: Start] = [:]
        for (id, raw) in (json["empty"]?.object ?? [:]).sorted(by: { $0.key < $1.key }) {
            empty[id] = single(raw, "empty.\(id)", &out) { try Start(json: $0) }
        }
        self.empty = empty
        skipped = out
    }
}

extension ProgrammePlan.Link {
    init(json: JSONValue) throws {
        title = try need(json, "title")
        sub = progressText(json["sub"])
        guard let tap = ProgressTap(json: json["tap"]) else { throw Missing("unknown tap") }
        self.tap = tap
    }
}

extension ProgrammePlan.Day {
    init(json: JSONValue, out: inout Skips) throws {
        id = try need(try object(json), "id")
        name = progressText(json["name"]) ?? id
        when = json["when"]?.string ?? ""
        var above = false
        rows = out.list(json["rows"], "rows") { r, skips in
            let under = above
            above = false
            let row = try ProgressExercises.Row(json: r, above: under, out: &skips)
            above = true
            return ProgrammePlan.Row(exercise: row, load: r["n"]?.double, yours: progressText(r["yours"]))
        }
        foot = out.list(json["foot"], "foot") { f, _ in
            let word = try need(try object(f), "word")
            guard let tap = ProgressTap(json: f["tap"]) else { throw Missing("unknown tap") }
            return ProgrammePlan.Foot(say: progressText(f["say"]), word: word, tap: tap)
        }
        last = json["last"].flatMap { try? ProgrammePlan.Link(json: $0) }
    }
}

extension ProgrammePlan.Start {
    init(json: JSONValue) throws {
        var skips = Skips(at: "")
        say = json["say"]?.string ?? ""
        rows = try ProgressExercises(id: "", json: json, out: &skips).rows
        coach = json["coach"].flatMap { try? ProgrammePlan.Link(json: $0) }
    }
}

/// What `_pgLift` answers: one exercise in one week, with what stands typed in its fields.
public struct ProgrammeLift: Equatable, Sendable {
    /// "3/Push/Bench Press": the exercise as the programme has it, whatever is to take its place.
    public let key: String
    /// Its name, or that of the one to take its place.
    public let title: String
    /// "Push, week 3".
    public let sub: String
    /// "4 sets of 6", as it stands typed.
    public let sets: String
    /// Its heaviest set in each week of the programme, in the unit on screen; nil: nothing is loaded.
    public let was: [Double?]
    /// The same with what is typed; nil: nothing is changed yet, or it cannot be.
    public let next: [Double?]?
    /// What each week says under a finger, with what is typed: "Week 7, 200 lb, 4 sets of 6".
    public let reads: [String]
    /// Over the picture of its weeks: "185 lb in week 3" and "225 lb by week 11", or the one thing there is to say.
    public let ends: [String]
    /// Under it: "Weeks 4, 8 and 12 are lighter."
    public let foot: String?
    /// In its place: "You choose the weight as you train."
    public let none: String?
    /// Its numbers; nil: a week gone by, which is only read.
    public let edit: Edit?
    /// Of a week gone by: "Week 2 is over. A change starts in week 3.", and the way there.
    public let over: Over?
    /// What has to be known besides, asked only when it matters.
    public let asks: [Ask]
    /// What the coach had, and the way back to it.
    public let coach: Coach?
    public let bad: Bad?
    /// What the change will do: "195 lb from week 3 on, up to 230 lb by week 11."
    public let say: String?
    /// In its place while nothing is typed: "Your coach set these reps. Ask the Coach to change them."
    public let hint: String?
    /// There is something to save.
    public let can: Bool
    /// What else can be done with it, each by its title.
    public let menu: [WorkoutModel.Row]
    public let skipped: [String]

    /// There is a weight to draw: an exercise of the body alone has none, and nothing is said of it either.
    public var climbs: Bool { (was + (next ?? [])).contains { $0 != nil } }

    /// The week it is about, from 1.
    public var week: Int { Int(key.prefix { $0 != "/" }) ?? 1 }

    public struct Over: Equatable, Sendable {
        public let text: String
        /// nil: it is not there any more.
        public let button: ProgressButton?
    }

    public struct Edit: Equatable, Sendable {
        public let load: WorkoutModel.Load
        /// How many sets.
        public let many: Many
        /// How many in each.
        public let count: WorkoutModel.Reps
        /// `count` is a span or a list ("12 to 15"): it is read, and nothing is typed in its place.
        public let fixed: Bool
        /// nil: a hold or a carry, of which nobody asks.
        public let effort: Effort?
    }

    public struct Many: Equatable, Sendable {
        public let text: String
        public let step: Double
        public let least: Double
        public let most: Double
        /// "sets".
        public let word: String
        /// "set".
        public let one: String

        /// The word after it, for what stands in the field.
        public func unit(_ text: String) -> String { WorkoutFields.number(text) == 1 ? one : word }
    }

    public struct Effort: Equatable, Sendable {
        /// "How many more reps should you have left?"
        public let text: String
        /// "Stop with 2 more possible": the answer as it stands.
        public let line: String
        public let value: String?
        public let options: [WorkoutModel.Effort.Option]
        /// The question and its answers, as the workout asks its own.
        public var asked: WorkoutModel.Effort { WorkoutModel.Effort(text: text, options: options) }
    }

    public struct Ask: Equatable, Sendable {
        /// The field its answer goes into: "for", "same", "climb".
        public let id: String
        /// "For how long".
        public let text: String
        public let value: String?
        public let options: [Option]

        public struct Option: Equatable, Sendable {
            public let value: String
            /// "From week 3 on".
            public let title: String
            /// The same in fewer words, for a place too narrow for `title`: "Those like this one"; nil where there are none.
            public let short: String?
        }
    }

    public struct Coach: Equatable, Sendable {
        /// "The coach had 3 sets of 10, 95 lb."
        public let text: String
        public let button: ProgressButton
    }

    /// What cannot be: the field it stands in, and why.
    public struct Bad: Equatable, Sendable {
        public let field: String
        public let text: String
    }

    public init(json: JSONValue) throws {
        var out: [String] = []
        key = try need(try object(json), "key")
        title = try need(json, "title")
        sub = json["sub"]?.string ?? ""
        sets = json["sets"]?.string ?? ""
        let loads = { (v: JSONValue?) in v?.array.map { $0.map(\.double) } }
        was = loads(json["was"]) ?? []
        next = loads(json["next"])
        reads = (json["reads"]?.array ?? []).map { $0.string ?? "" }
        ends = (json["ends"]?.array ?? []).compactMap(progressText)
        foot = progressText(json["foot"])
        none = progressText(json["none"])
        say = progressText(json["say"])
        hint = progressText(json["hint"])
        let effort = single(json["effort"], "effort", &out) { e in Effort(text: try need(e, "text"), line: try need(e, "line"), value: progressText(e["value"]), options: try answers(e)) }
        let gone = ["load", "many", "count"].allSatisfy { json[$0] == nil }
        edit = gone ? nil : single(json, "edit", &out) { try Edit(json: $0, effort: effort) }
        over = single(json["over"], "over", &out) { o in Over(text: try need(o, "text"), button: try o["button"].map { try ProgressButton(json: $0) }) }
        can = edit != nil && json["can"]?.bool ?? false
        asks = listed(json["asks"], "asks", &out) { a, skips in
            let text = try need(try object(a), "text"), id = try need(a, "id")
            let options = skips.list(a["options"], "options") { o, _ in Ask.Option(value: try need(try object(o), "value"), title: try need(o, "title"), short: progressText(o["short"])) }
            guard !options.isEmpty else { throw Missing("no options") }
            return Ask(id: id, text: text, value: progressText(a["value"]), options: options)
        }
        coach = single(json["coach"], "coach", &out) { c in Coach(text: try need(c, "text"), button: try ProgressButton(json: c["button"] ?? .null)) }
        bad = single(json["bad"], "bad", &out) { b in Bad(field: b["field"]?.string ?? "", text: try need(b, "text")) }
        menu = listed(json["menu"], "menu", &out) { r, _ in try menuRow(r) }
        skipped = out
    }
}

extension ProgrammeLift.Edit {
    init(json: JSONValue, effort: ProgrammeLift.Effort?) throws {
        for part in ["load", "many", "count"] where json[part]?.object == nil { throw Missing("no \(part)") }
        var skips = Skips(at: "")
        let numbers = try WorkoutModel.Numbers(json: json, out: &skips), m = json["many"] ?? .null
        load = numbers.load
        count = numbers.count
        fixed = json["count"]?["fixed"]?.bool ?? false
        many = ProgrammeLift.Many(text: m["text"]?.string ?? "", step: m["step"]?.double.flatMap { $0 > 0 ? $0 : nil } ?? 1, least: m["least"]?.double ?? 1, most: m["most"]?.double ?? 20,
                                  word: progressText(m["word"]) ?? "sets", one: progressText(m["one"]) ?? "set")
        self.effort = effort
    }
}

/// What `_pgChoose` answers: exercises to take the place of one, or to stand beside those there are.
public struct ProgrammeChoice: Equatable, Sendable {
    /// "swap:3/Push/Overhead Press", "add:3/Push", "log:<id>:<date>".
    public let key: String
    /// "Instead of Overhead Press".
    public let title: String
    /// Words to look by: "Chest", "Back".
    public let by: [String]
    public let lists: [List]
    /// "Nothing called ...".
    public let none: String?
    public let make: Make?
    public let skipped: [String]

    public struct List: Equatable, Sendable {
        /// "Works the same muscles"; nil over what was looked for.
        public let title: String?
        public let rows: [Row]
    }

    public struct Row: Equatable, Sendable {
        public let id: String
        public let title: String
        /// "Shoulders, triceps".
        public let sub: String?
        /// "35 lb last time", "New for you".
        public let last: String
        /// What it was last done with, as a figure over its words; nil: `last` is all there is to say.
        public let fig: Figure?
        /// "On this day": it cannot be picked.
        public let off: String?
    }

    public struct Figure: Equatable, Sendable {
        /// "35"
        public let n: String
        /// "lb", "s", "reps"
        public let unit: String?
        /// "last time"
        public let under: String
    }

    /// Picked as a row is: a name nobody knows becomes the owner's own exercise.
    public struct Make: Equatable, Sendable {
        public let id: String
        public let title: String
    }

    public init(json: JSONValue) throws {
        var out: [String] = []
        key = try need(try object(json), "key")
        title = try need(json, "title")
        by = (json["by"]?.array ?? []).compactMap(progressText)
        none = progressText(json["none"])
        lists = listed(json["lists"], "lists", &out) { l, skips in
            List(title: progressText(l["title"]), rows: skips.list(l["rows"], "rows") { r, _ in
                Row(id: try need(try object(r), "id"), title: try need(r, "title"), sub: progressText(r["sub"]), last: r["last"]?.string ?? "",
                    fig: r["fig"].flatMap { f in progressText(f["n"]).map { Figure(n: $0, unit: progressText(f["unit"]), under: f["under"]?.string ?? "") } }, off: progressText(r["off"]))
            })
        }
        make = single(json["make"], "make", &out) { m in Make(id: try need(m, "id"), title: try need(m, "title")) }
        skipped = out
    }
}

/// What `_pgLog` answers: a workout that is filed, every set of it, or the first set of an exercise that was left out.
public struct ProgrammeLog: Equatable, Sendable {
    /// "<id>:<date>".
    public let key: String
    /// What the day was called; of one left out, its name.
    public let title: String
    /// "Tuesday, October 6, 52 minutes, 7 sets, 4,400 lb lifted".
    public let sub: String
    /// "Tap a set to put it right. Your records and your working weights follow."
    public let say: String?
    public let lifts: [Lift]
    /// To a list of what could have been left out.
    public let add: ProgressTap?
    /// Of an exercise that was left out: its first set, to be typed.
    public let first: First?
    public let skipped: [String]

    public struct Lift: Equatable, Sendable {
        /// Its place in the workout, from 0, by which a press names it.
        public let i: Int
        public let name: String
        public let by: By
        public let sets: [Set]
        /// What else can be done with it, each by its title.
        public let menu: [WorkoutModel.Row]

        /// The two numbers of a set, to be put right.
        public func numbers(_ set: Set) -> WorkoutModel.Numbers { by.numbers(set) }
    }

    /// How a set of an exercise is typed.
    public struct By: Equatable, Sendable {
        public let load: WorkoutModel.Load
        public let count: WorkoutModel.Reps
        /// nil: a hold or a carry, of which nobody asks.
        public let effort: WorkoutModel.Effort?

        func numbers(_ set: Set) -> WorkoutModel.Numbers { WorkoutModel.Numbers(load: load.reading(set.load), count: count.reading(set.count)) }
    }

    public struct Set: Equatable, Sendable {
        /// From 1.
        public let n: Int
        /// "185 lb x 6", with the page's own sign between the two.
        public let text: String
        /// The same in the two lines of its field: "185 lb", "6 reps"; one where nothing is loaded.
        public let lines: [String]
        public let load: String
        public let count: String
        /// As one of the answers' values.
        public let effort: String?
        /// "2 more possible".
        public let left: String?
        public let spoken: String
    }

    public struct First: Equatable, Sendable {
        public let by: By
        public let set: Set
        public var numbers: WorkoutModel.Numbers { by.numbers(set) }
    }

    /// How a press names a set: the workout, the exercise and the set, by their places from 0.
    public static func key(_ log: String, lift: Lift, set: Set) -> String { "\(log)/\(lift.i)/\(set.n - 1)" }

    public init(json: JSONValue) throws {
        var out: [String] = []
        key = try need(try object(json), "key")
        title = try need(json, "title")
        sub = json["sub"]?.string ?? ""
        say = progressText(json["say"])
        add = ProgressTap(json: json["add"])
        lifts = listed(json["lifts"], "lifts", &out) { l, skips in
            guard let i = l["i"]?.int, i >= 0 else { throw Missing("no i") }
            let sets = skips.list(l["sets"], "sets") { s, _ in try Set(json: s) }
            return Lift(i: i, name: try need(l, "name"), by: try By(json: l["by"] ?? .null), sets: sets, menu: skips.list(l["menu"], "menu") { r, _ in try menuRow(r) })
        }
        first = json["set"] == nil ? nil : First(by: try By(json: json["by"] ?? .null), set: try Set(json: json["set"] ?? .null))
        guard first != nil || !lifts.isEmpty else { throw Missing("no lifts") }
        skipped = out
    }
}

extension ProgrammeLog.By {
    init(json: JSONValue) throws {
        var skips = Skips(at: "")
        let numbers = try WorkoutModel.Numbers(json: json, out: &skips)
        load = numbers.load
        count = numbers.count
        effort = try json["effort"].flatMap { $0.isNull ? nil : $0 }.map { WorkoutModel.Effort(text: try need($0, "text"), options: try answers($0)) }
    }
}

extension ProgrammeLog.Set {
    init(json: JSONValue) throws {
        guard let n = try object(json)["n"]?.int, n > 0 else { throw Missing("no n") }
        self.n = n
        text = json["text"]?.string ?? ""
        lines = (json["lines"]?.array ?? []).compactMap(progressText)
        load = json["load"]?.string ?? "0"
        count = json["count"]?.string ?? ""
        effort = progressText(json["effort"])
        left = progressText(json["left"])
        spoken = progressText(json["spoken"]) ?? text
    }
}

// MARK: Reading

private func menuRow(_ r: JSONValue) throws -> WorkoutModel.Row {
    let title = try need(try object(r), "title")
    guard let tap = ProgressTap(json: r["tap"]) else { throw Missing("unknown tap") }
    return WorkoutModel.Row(id: title, title: title, tap: tap, red: r["red"]?.bool ?? false)
}

/// The entries of a list that can be read; each other one is named by its place.
private func listed<T>(_ json: JSONValue?, _ name: String, _ out: inout [String], _ make: (JSONValue, inout Skips) throws -> T) -> [T] {
    var made: [T] = []
    for (i, raw) in (json?.array ?? []).enumerated() {
        var skips = Skips(at: "\(name)[\(i)]")
        do { made.append(try make(object(raw), &skips)) } catch { skips.add((error as? Missing)?.what ?? "\(error)") }
        out += skips.lines
    }
    return made
}

/// A part that is there or not: one that cannot be read is left out and named.
private func single<T>(_ json: JSONValue?, _ name: String, _ out: inout [String], _ make: (JSONValue) throws -> T) -> T? {
    guard let json, !json.isNull else { return nil }
    do { return try make(object(json)) } catch { out.append("\(name): \((error as? Missing)?.what ?? "\(error)")"); return nil }
}

/// The answers of a question about the effort.
private func answers(_ json: JSONValue) throws -> [WorkoutModel.Effort.Option] {
    var skips = Skips(at: "")
    return try WorkoutModel.Effort(json: json, out: &skips).options
}
