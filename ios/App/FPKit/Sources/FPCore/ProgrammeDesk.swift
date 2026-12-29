import Foundation

/// The programme while its page stands on a tab's stack (build 69): what was read for it, what is typed, which press counts,
/// what each asks of the page, and what the answer means. Whoever holds the views hands it the moment, carries out what comes
/// back and brings the answers. Nothing here waits, draws or asks by itself.
///
/// The page decides everything that is said and written; the glass knows only which week and day stand on it, which exercise
/// is open, and what somebody typed and has not saved.
/// - **One read of a kind at a time.** What is typed meanwhile asks again once its answer is there; an answer to a question
///   that is no longer open changes nothing.
/// - **One press at work at a time.** One nobody answered is the same press when it is made again, so it can never be done twice.
/// - **Two quick taps are one press.** What a press put under the finger takes nothing for 0.35 s, and for 0.9 s after one that
///   took something away or put it elsewhere, counted from the change it made.
public struct ProgrammeDesk: Sendable {
    /// A number of an exercise that can be typed or stepped.
    public enum Field: String, CaseIterable, Sendable { case load, sets, count }

    public enum Press: Equatable, Sendable {
        /// Another week or day on the glass: nothing is asked of the page.
        case week(Int), day(String)
        /// An exercise, by its key: its numbers come up; the one that is open goes.
        case lift(String)
        /// A set of a filed workout, by the places of its exercise and of itself, both from 0; the one after the last: one more.
        case set(lift: Int, set: Int)
        /// A row of a menu, the foot of a day, a button beside the coach's words.
        case tap(ProgressTap)
        /// An exercise of the list, by its id.
        case pick(String)
        /// One of what an empty day could start with, by its name, on or off; and all that are on.
        case tick(day: String, name: String), build(day: String)
        case save
        /// An exercise of the day on the glass, let go at another place than its own: both from 0, a superset one place.
        case place(from: Int, to: Int)
        /// Takes the set out that is put right.
        case less
        /// What lies on top goes, and what was typed on it with it: the list, the set, the exercise.
        case close
        /// A finger pulled the sheet away: all of it goes. That is no Cancel, so what was typed for the exercise is kept.
        case dragged
    }

    public enum Reading: String, CaseIterable, Sendable { case plan, lift, choose, log, first }

    /// Who asked, so that an answer finds its question.
    public enum Source: Equatable, Sendable {
        case read(Reading, Int), act(Int)
        /// One of the page's own screens, on a press.
        case screen
        /// Nobody waits for it.
        case quiet
    }

    public enum Order: Equatable, Sendable {
        case ask(Intent, Source)
        /// It didn't go through, and nothing is known to have changed: a toast says so.
        case failed
        /// What was pressed is not there any more: a toast says so.
        case gone
        /// The page's words, as a toast.
        case say(String)
        /// The screen goes from its stack.
        case leave
        /// Another page of the programme, by its key, comes over this one.
        case push(String)
    }

    public enum Answer: Equatable, Sendable {
        /// The page's whole reply.
        case ok(JSONValue)
        /// Its code, and with `invalid` the field and the words.
        case refused(String, field: String?, words: String?)
        /// None in time, or nobody there to give one.
        case failed
    }

    /// The exercise that is open.
    public struct Lift: Equatable, Sendable {
        public let key: String
        /// What the page said of it last; nil: its answer is on the way.
        public fileprivate(set) var read: ProgrammeLift?
        /// What was typed and chosen, by the page's names.
        public fileprivate(set) var fields: [String: String] = [:]
        /// The fields `read` answers.
        fileprivate var asked: [String: String] = [:]
        /// What the page said against a Save.
        fileprivate var refused: ProgrammeLift.Bad?

        /// `read` is about what stands there now; else its sentence is a moment behind, and the next one is on its way.
        public var current: Bool { read != nil && asked == fields }
        /// Its numbers are those of the exercise that is to stand there: one picked a moment ago has none yet.
        public var settled: Bool { read != nil && asked["swap"] == fields["swap"] }
        public var bad: ProgrammeLift.Bad? { refused ?? (current ? read?.bad : nil) }
        /// There is something to save. What was typed a moment ago counts before the page has said a word about it.
        public var can: Bool { read?.edit != nil && settled && (current ? read?.can ?? false : !fields.isEmpty) }

        public func text(_ f: Field) -> String { fields[f.rawValue] ?? own(f) ?? "" }
        /// The answer to a question: "for", "same", "climb", or "effort".
        public func answer(_ id: String) -> String? { fields[id] ?? (id == "effort" ? read?.edit?.effort?.value : read?.asks.first { $0.id == id }?.value) }

        fileprivate func own(_ f: Field) -> String? {
            guard let e = read?.edit else { return nil }
            switch f {
            case .load: return e.load.text
            case .sets: return e.many.text
            case .count: return e.count.text
            }
        }
    }

    /// The list to choose from.
    public struct List: Equatable, Sendable {
        /// "swap:3/Push/Overhead Press", "add:3/Push", "log:<id>:<date>", "log:<id>:<date>/2".
        public let key: String
        public fileprivate(set) var text = ""
        public fileprivate(set) var read: ProgrammeChoice?
        fileprivate var asked = ""
        /// The exercise of a filed workout that another one is looked for, as it was called when its menu was pressed.
        fileprivate var was: String?
        /// `read` answers what stands in its field.
        public var current: Bool { read != nil && asked == text }
    }

    /// A set of a filed workout that is put right, or the first one of an exercise that was left out.
    public struct Set: Equatable, Sendable {
        /// "Bench Press".
        public let name: String
        /// Its places, both from 0; nil: the exercise was left out.
        public let at: Place?
        /// It is not filed yet: one more of an exercise that is there, or the first of one that was left out.
        public let isNew: Bool
        /// nil: the answer is on the way.
        public fileprivate(set) var numbers: WorkoutModel.Numbers?
        /// How its effort is asked; nil: it is not.
        public fileprivate(set) var ask: WorkoutModel.Effort?
        public fileprivate(set) var fields: [String: String] = [:]
        public fileprivate(set) var bad: ProgrammeLift.Bad?
        fileprivate var was: ProgrammeLog.Set?

        public struct Place: Equatable, Sendable {
            public let lift: Int
            public let set: Int
        }

        public func text(_ f: Field) -> String { fields[f.rawValue] ?? (f == .load ? numbers?.load.text : f == .count ? numbers?.count.text : nil) ?? "" }
        public var effort: String? { ask == nil ? nil : fields["effort"] ?? was?.effort }
        /// Something was changed, or there is a set to be filed.
        public var can: Bool { numbers != nil && (isNew || !changed.isEmpty) }
        /// What is another number than the one on file.
        fileprivate var changed: [String: String] {
            guard let was else { return fields }
            let own = ["load": was.load, "count": was.count, "effort": was.effort ?? ""]
            return fields.filter { own[$0.key] != $0.value }
        }
        /// The words it stood on the glass with, for one more those of the one it follows: they go along with every press on it. The page
        /// may have moved on, by an answer that was lost or an Undo, and what stands at this place now is not what was meant.
        fileprivate var seen: [String: String] { was.map { ["was": $0.spoken] } ?? [:] }
    }

    public static let rest = 0.35, longRest = 0.9

    public let place: ProgrammePlace
    public private(set) var plan: ProgrammePlan?
    public private(set) var log: ProgrammeLog?
    /// The first read of all came to nothing: there is nothing to show, and it can be tried again.
    public private(set) var missing = false
    /// The week on the glass, from 1; 0 until the programme is read.
    public private(set) var week = 0
    /// The day on the glass, or the one to be in front.
    public private(set) var day = ""
    public private(set) var lift: Lift?
    public private(set) var list: List?
    public private(set) var set: Set?
    /// What was typed for an exercise and neither saved nor cancelled, by its key: it stands there when that one is opened again.
    private var kept: [String: [String: String]] = [:]
    /// What is on of an empty day's suggestions; nil: all of them, as they came.
    private var ticked: [String: Swift.Set<String>] = [:]
    /// What the owner found for an empty day beside them: the page words its rows, at every read until the day is built.
    private var found: [String: [String]] = [:]
    /// The day that is on the glass: the one that was chosen, where the week has it.
    public var shownDay: ProgrammePlan.Day? {
        let days = plan?.week(week)?.days ?? [], d = days.first { $0.id == day } ?? days.first
        return moving.flatMap { m in m.week == week && m.day == d?.id ? d?.moved(m.from, to: m.to) : nil } ?? d
    }
    /// An exercise that was let go at another place: it stands there until the page's own order comes, or nothing came of it.
    private struct Move: Equatable, Sendable { let week: Int, day: String, from: Int, to: Int }
    private var moving: Move?
    /// The day's exercises can be taken to other places: one after the other, and none of a week that is over.
    public var movable: Bool { act == nil && lift == nil && list == nil && plan?.week(week)?.gone == false && (shownDay?.places.count ?? 0) > 1 }
    /// The exercise that is open stands on the sheet, as the list and a set do; else in its row's place.
    public static let liftOnSheet = true
    /// Something is to stand on the sheet over the page, its answer there or not.
    public var over: Bool { list != nil || set != nil || Self.liftOnSheet && lift != nil }

    /// The press at work, by its id: what it stands on shows it.
    public var working: String? { act?.id }

    private struct Read {
        let n: Int
        /// What it was asked with: its answer is about that, whatever stands there when it comes.
        var fields: [String: String] = [:], text = ""
        var again = false
    }
    private var reads: [Reading: Read] = [:]
    private struct Act: Equatable, Sendable {
        var n = 0
        let id: String
        let value: String?
        let fields: [String: String]?
        var nonce = ""
        /// Something changed while it was out: the page may have done it, and somebody may have taken it back since.
        var stirred = false
        func same(as o: Act) -> Bool { id == o.id && value == o.value && fields == o.fields }
    }
    private var act: Act?
    /// The last press that nobody answered: made again it is the same one, until all of the page was read after a change. Then
    /// what stands there tells whether it was done, and the next one is meant as it is pressed.
    private var lost: Act?
    private var stirred = false
    private var count = 0
    private let seed: String
    private var until = Date.distantPast
    private var logs: Int?
    private var up = false

    /// seed: tells this screen's presses from every other's. logs: where the model of its tab stands (`moved`).
    public init(place: ProgrammePlace, seed: String, logs: Int?) {
        self.place = place
        self.seed = seed
        self.logs = logs
    }

    // MARK: Coming and going

    /// The screen is on the glass, for the first time or again.
    public mutating func shown() -> [Order] {
        up = true
        var orders = [.ask(.programmeAt(key: place.key), .quiet)] + again()
        // what lies on top and never had its answer
        if let l = list, !l.current { orders += read(.choose) }
        if let s = set, s.numbers == nil { orders += read(.first) }
        return orders
    }

    /// Another tab is in front: what is on its way is not waited for, and nothing is asked until it is back. The page answers
    /// `away` for a tab that is not in front, and that takes nothing away.
    public mutating func away() {
        up = false
        reads = [:]
    }

    /// It has left its stack.
    public mutating func gone() -> [Order] {
        away()
        return [.ask(.programmeAt(key: ""), .quiet)]
    }

    /// The tab it stands in has a newer model. logs: what rises whenever something the programme reads has changed; none once
    /// the page has the programme for itself, and then the answer says so.
    public mutating func moved(logs: Int?) -> [Order] {
        guard logs != self.logs else { return [] }
        self.logs = logs
        stirred = lost != nil
        act?.stirred = true
        return again()
    }

    /// Whatever stands there is read again.
    public mutating func again() -> [Order] { read(main) + (lift == nil ? [] : read(.lift)) }

    private var main: Reading { if case .log = place { return .log } else { return .plan } }

    // MARK: Presses

    /// Which of an empty day's suggestions are on.
    public func ticked(_ day: String) -> [String] {
        let rows = rows(day)
        guard let on = ticked[day] else { return rows }
        // one from the list is on too before the page has worded its row
        return rows.filter(on.contains) + (found[day] ?? []).filter { on.contains($0) && !rows.contains($0) }
    }
    private func rows(_ day: String) -> [String] { (plan?.empty[day]?.rows ?? []).map(\.title) }

    /// How many presses counted: one that came too early, or had nothing to do, is none (the tools' question).
    public private(set) var presses = 0
    /// An answer is on its way.
    public var waits: Bool { act != nil || !reads.isEmpty }
    /// What was just pressed lies still under the finger.
    public func rests(_ now: Date) -> Bool { now < until }

    public mutating func press(_ p: Press, now: Date) -> [Order] {
        let was = (until, week, day, ticked, over)
        let orders = take(p, now)
        if !orders.isEmpty || was != (until, week, day, ticked, over) { presses += 1 }
        return orders
    }

    private mutating func take(_ p: Press, _ now: Date) -> [Order] {
        // what only looks at something else never rests
        switch p {
        case .week(let n): if plan?.week(n) != nil { week = n }; return []
        case .day(let id): day = id; return []
        case .tick(let day, let name):
            var on = Swift.Set(ticked(day))
            if on.remove(name) == nil { on.insert(name) }
            ticked[day] = on
            return []
        case .dragged:
            hold(Self.rest, now)
            (list, set) = (nil, nil)
            for r in [Reading.choose, .first] { reads[r] = nil }
            if Self.liftOnSheet { shut(keep: true) }
            return []
        case .place(let from, let to):
            // no rest is asked of it either: the finger has held the very thing it moves
            guard movable, from != to, let d = shownDay, d.places.indices.contains(from), d.places.indices.contains(to) else { return [] }
            moving = Move(week: week, day: d.id, from: from, to: to)
            return send("place:\(ProgrammePlan.key(week, d.rows[d.places[from].lowerBound]))", value: "\(to)")
        default: break
        }
        guard now >= until else { return [] }
        switch p {
        case .week, .day, .tick, .dragged, .place: return []
        case .lift(let key):
            guard act == nil else { return [] }
            hold(Self.rest, now)
            let same = lift?.key == key
            shut(keep: true)
            guard !same else { return [] }
            lift = Lift(key: key)
            lift?.fields = kept[key] ?? [:]
            return read(.lift)
        case .set(let i, let n):
            guard act == nil, let l = log?.lifts.first(where: { $0.i == i }), let s = l.sets.first(where: { $0.n == n + 1 }) ?? (n == l.sets.count ? l.sets.last : nil) else { return [] }
            hold(Self.rest, now)
            set = Set(name: l.name, at: .init(lift: i, set: n), isNew: n == l.sets.count, numbers: l.numbers(s), ask: l.by.effort, was: s)
            return []
        case .tap(let tap): return follow(tap, now)
        case .pick(let id): return pick(id, now)
        case .build(let day):
            let names = ticked(day)
            guard !names.isEmpty, week > 0 else { return [] }
            return send("build:\(week)/\(day)", value: JSONValue.array(names.map { .string($0) }).jsonText)
        case .save: return save()
        case .less:
            guard let s = set, !s.isNew, let at = s.at, let key = log?.key else { return [] }
            return send("log.less:\(key)/\(at.lift)/\(at.set)", fields: s.seen)
        case .close:
            hold(Self.rest, now)
            if list != nil { list = nil; reads[.choose] = nil } else if set != nil { set = nil; reads[.first] = nil } else { shut(keep: false) }
            return []
        }
    }

    /// The exercise goes, what was typed for it with it or not.
    private mutating func shut(keep: Bool) {
        if let l = lift { kept[l.key] = keep && !l.fields.isEmpty ? l.fields : nil }
        lift = nil
        reads[.lift] = nil
    }

    private mutating func follow(_ tap: ProgressTap, _ now: Date) -> [Order] {
        guard act == nil else { return [] }
        switch tap {
        case .page(let key) where key.hasPrefix("lift:"):
            // the same exercise in another week
            let to = Lift(key: String(key.dropFirst(5)))
            hold(Self.rest, now)
            if let n = Int(to.key.prefix { $0 != "/" }), plan?.week(n) != nil { week = n }
            lift = to
            return fresh(.lift)
        case .page(let key) where ProgrammePlace(key: key) != nil:
            hold(Self.rest, now)
            return [.push(key)]
        case .page(let key):
            // a list to choose from: every other page is the tab's own
            guard ["swap:", "add:", "log:"].contains(where: key.hasPrefix) else { return [] }
            hold(Self.rest, now)
            list = List(key: key)
            if key.hasPrefix("log:"), let i = key.split(separator: "/").dropFirst().last.flatMap({ Int($0) }) { list?.was = log?.lifts.first { $0.i == i }?.name }
            return fresh(.choose)
        case .act(let id, let value): return send(id, value: value)
        case .open(let id, _):
            hold(Self.rest, now)
            return [.ask(.programmeOpen(id: id), .screen)]
        default: return []
        }
    }

    private mutating func pick(_ id: String, _ now: Date) -> [Order] {
        guard let l = list, id == l.read?.make?.id || l.read?.lists.contains(where: { $0.rows.contains { $0.id == id && $0.off == nil } }) == true else { return [] }
        let at = String(l.key.drop { $0 != ":" }.dropFirst())
        if l.key.hasPrefix("swap:") {
            // the new one starts from its own numbers; how long it is for stays as it was answered
            hold(Self.rest, now)
            list = nil
            reads[.choose] = nil
            var to = lift?.key == at ? lift ?? Lift(key: at) : Lift(key: at)
            to.fields = to.fields.filter { $0.key == "for" }
            to.fields["swap"] = id
            to.refused = nil
            // a question about another exercise is not waited for
            if lift?.key != at { reads[.lift] = nil }
            lift = to
            return read(.lift)
        }
        if l.key.hasPrefix("add:") {
            let parts = at.split(separator: "/", maxSplits: 1).map(String.init), day = parts.last ?? ""
            // nothing stands on that day yet: it joins what is ticked there
            guard plan?.empty[day] != nil, plan?.week(parts.first.flatMap { Int($0) } ?? 0)?.days.first(where: { $0.id == day })?.rows.isEmpty == true else { return send(l.key, value: id) }
            hold(Self.rest, now)
            list = nil
            reads[.choose] = nil
            ticked[day] = Swift.Set(ticked(day) + [id])
            if found[day]?.contains(id) != true { found[day, default: []].append(id) }
            return fresh(.plan)
        }
        // a filed workout: what an exercise really was, or one that was left out, with its first set to be typed
        if at.contains("/") { return send("log.name:\(at)", value: id, fields: l.was.map { ["was": $0] }) }
        hold(Self.rest, now)
        list = nil
        reads[.choose] = nil
        set = Set(name: id, at: nil, isNew: true)
        return fresh(.first)
    }

    private mutating func save() -> [Order] {
        if let s = set {
            guard s.numbers != nil, let key = log?.key else { return [] }
            guard let at = s.at else { return send("log.lift:\(key)", value: s.name, fields: s.fields) }
            guard s.isNew || !s.changed.isEmpty else { set = nil; return [] }
            return send("log.set:\(key)/\(at.lift)/\(at.set)", fields: s.changed.merging(s.seen) { $1 })
        }
        guard let l = lift, l.can else { return [] }
        return send("save:\(l.key)", fields: l.fields)
    }

    // MARK: Typing

    /// − or +; nothing at its end, nor under the second of two quick taps that brought it there.
    public mutating func step(_ f: Field, _ way: Int, now: Date) -> [Order] {
        guard !rests(now) else { return [] }
        let text: String, by: Double, least: Double, most: Double
        if let s = set {
            guard let n = s.numbers, f != .sets else { return [] }
            text = s.text(f)
            (by, least, most) = f == .load ? (n.load.step, n.load.least, n.load.most) : (n.count.step, n.count.least, WorkoutFields.most)
        } else {
            guard let l = lift, l.settled, let e = l.read?.edit else { return [] }
            text = l.text(f)
            switch f {
            case .load: (by, least, most) = (e.load.step, e.load.least, e.load.most)
            case .sets: (by, least, most) = (e.many.step, e.many.least, e.many.most)
            case .count: (by, least, most) = (e.count.step, e.count.least, WorkoutFields.most)
            }
        }
        let to: Double
        if let v = WorkoutFields.number(text) {
            guard way > 0 ? v < most : v > least else { return [] }
            to = way > 0 ? min(most, v + by) : max(least, v - by)
        } else {
            guard way > 0 else { return [] }
            to = max(least, by)
        }
        return type(WorkoutNumber.text(to), f)
    }

    public mutating func type(_ text: String, _ f: Field) -> [Order] { put(text, f.rawValue) }

    /// An answer to one of the questions, by its id and its value.
    public mutating func answer(_ value: String, _ id: String, now: Date) -> [Order] { rests(now) ? [] : put(value, id) }

    /// What is looked for in the list.
    public mutating func look(_ text: String) -> [Order] {
        guard let l = list, l.text != text else { return [] }
        list?.text = text
        return read(.choose)
    }

    private mutating func put(_ text: String, _ id: String) -> [Order] {
        if set != nil {
            guard set?.numbers != nil else { return [] }
            set?.fields[id] = text
            set?.bad = nil
            return []
        }
        guard let l = lift, l.settled, let e = l.read?.edit, !(id == Field.count.rawValue && e.fixed) else { return [] }
        // what stands there anyway is nothing typed
        if l.fields[id] == nil, Field(rawValue: id).flatMap({ l.own($0) }) ?? l.answer(id) == text { return [] }
        lift?.fields[id] = text
        lift?.refused = nil
        return read(.lift)
    }

    // MARK: Reading

    /// The first question about something that was just opened: the one before it is not waited for.
    private mutating func fresh(_ what: Reading) -> [Order] {
        reads[what] = nil
        return read(what)
    }

    private mutating func read(_ what: Reading) -> [Order] {
        guard up else { return [] }
        if reads[what] != nil {
            reads[what]?.again = true
            return []
        }
        let intent: Intent
        var r = Read(n: count + 1)
        switch what {
        case .plan: intent = .programmeRead(what: "plan", key: "", fields: found.isEmpty ? nil : found.mapValues { $0.joined(separator: "\n") }, text: nil)
        case .log:
            guard case .log(let key) = place else { return [] }
            intent = .programmeRead(what: "log", key: key, fields: nil, text: nil)
        case .lift:
            guard let l = lift else { return [] }
            r.fields = l.fields
            intent = .programmeRead(what: "lift", key: l.key, fields: l.fields.isEmpty ? nil : l.fields, text: nil)
        case .choose:
            guard let l = list else { return [] }
            r.text = l.text
            intent = .programmeRead(what: "choose", key: l.key, fields: nil, text: l.text.isEmpty ? nil : l.text)
        case .first:
            guard let s = set, case .log(let key) = place else { return [] }
            intent = .programmeRead(what: "log", key: key, fields: nil, text: s.name)
        }
        count = r.n
        reads[what] = r
        return [.ask(intent, .read(what, count))]
    }

    private mutating func send(_ id: String, value: String? = nil, fields: [String: String]? = nil) -> [Order] {
        guard act == nil else { return [] }
        var a = Act(id: id, value: value, fields: fields)
        count += 1
        a.n = count
        a.nonce = lost.flatMap { $0.same(as: a) ? $0.nonce : nil } ?? "\(seed)-\(count)"
        lost = nil
        act = a
        return [.ask(.programmeAct(id: a.id, value: a.value, fields: a.fields, nonce: a.nonce), .act(a.n))]
    }

    private mutating func hold(_ seconds: Double, _ now: Date) { until = max(until, now.addingTimeInterval(seconds)) }

    // MARK: Answers

    public mutating func answered(_ source: Source, _ answer: Answer, now: Date) -> [Order] {
        switch source {
        case .quiet, .screen:
            switch answer {
            case .refused("off", _, _): return off()
            case .refused("stale", _, _) where source == .screen: return [.gone] + again()
            case .failed where source == .screen: return [.failed]
            default: return []
            }
        case .read(let what, let n):
            guard let r = reads[what], r.n == n else { return [] }
            reads[what] = nil
            if case .refused("off", _, _) = answer { return off() }
            let out = take(what, answer, r)
            if r.again { return out + read(what) }
            if what == main, stirred, case .ok = answer { (lost, stirred) = (nil, false) }
            return out
        case .act(let n):
            guard let a = act, a.n == n else { return [] }
            act = nil
            return settle(a, answer, now)
        }
    }

    /// It stands there until the next one comes, with what it was asked with beside it (`current`).
    private mutating func take(_ what: Reading, _ answer: Answer, _ r: Read) -> [Order] {
        switch answer {
        case .ok(let reply):
            switch what {
            case .plan:
                guard let p = try? ProgrammePlan(json: reply["plan"] ?? .null) else { return nothing(what) }
                missing = false
                if act == nil { moving = nil }
                // the week it is moves on by itself; another one that is looked at stays
                if let plan { if week == plan.now || p.week(week) == nil { week = p.now } } else { start(p) }
                plan = p
            case .log:
                guard let l = try? ProgrammeLog(json: reply["log"] ?? .null) else { return nothing(what) }
                missing = false
                log = l
                // the set that is open is another one now, or gone; one more stays behind the last one it was to follow
                if let s = set, let at = s.at {
                    let sets = l.lifts.first { $0.i == at.lift && $0.name == s.name }?.sets ?? []
                    if s.isNew ? sets.count != at.set || sets.last != s.was : sets.first(where: { $0.n == at.set + 1 }) != s.was { set = nil }
                }
            case .lift:
                guard let read = try? ProgrammeLift(json: reply["lift"] ?? .null) else { return nothing(what) }
                lift?.read = read
                lift?.asked = r.fields
            case .choose:
                guard let read = try? ProgrammeChoice(json: reply["choose"] ?? .null) else { return nothing(what) }
                list?.read = read
                list?.asked = r.text
            case .first:
                guard let first = (try? ProgrammeLog(json: reply["log"] ?? .null))?.first else { return nothing(what) }
                set?.numbers = first.numbers
                set?.ask = first.by.effort
                set?.was = first.set
            }
            return []
        case .refused("stale", _, _):
            switch what {
            case .plan, .log: return [.leave]
            case .lift:
                // one that stood there with its numbers went by a change, and that has its own words and its Undo
                let had = lift?.read != nil
                shut(keep: false)
                if had { return [] }
            case .choose: list = nil
            case .first: set = nil
            }
            return [.gone]
        case .refused, .failed: return nothing(what)
        }
    }

    /// A read that came to nothing: what stands there stays; what has nothing to show goes, with a word.
    private mutating func nothing(_ what: Reading) -> [Order] {
        switch what {
        case .plan where plan == nil, .log where log == nil: missing = true
        // one chosen for an empty day has no row to show for it
        case .plan where found.contains { day, names in !Swift.Set(names).isSubset(of: rows(day)) }: return [.failed]
        case .lift where lift?.read == nil && lift != nil: shut(keep: true); return [.failed]
        // another one was to take its place, and has no numbers: the one that is there stays, as it was
        case .lift where lift?.settled == false:
            let was = lift?.asked ?? [:]
            lift?.fields = was
            return [.failed]
        case .choose where list?.read == nil && list != nil: list = nil; return [.failed]
        case .first where set != nil: set = nil; return [.failed]
        default: break
        }
        return []
    }

    /// The page has the programme for itself. An `off` that comes while another tab is in front waits like the rest.
    private func off() -> [Order] { up ? [.leave] : [] }

    /// The first look: this week with the day of today in front, or where the key says.
    private mutating func start(_ p: ProgrammePlan) {
        week = p.now
        day = p.day
        if case .plan(let w?, let d?) = place, p.week(w) != nil {
            week = w
            day = d
        }
    }

    private mutating func settle(_ a: Act, _ answer: Answer, _ now: Date) -> [Order] {
        let verb = String(a.id.prefix { $0 != ":" })
        if case .ok = answer {} else { moving = nil }
        switch answer {
        case .ok:
            // the list has moved under the finger, or a sheet has gone from over it
            hold(["save", "main", "place", "log.set", "log.name", "log.lift"].contains(verb) ? Self.rest : Self.longRest, now)
            switch verb {
            case "save", "off":
                shut(keep: false)
                // its sheet may be gone by now, with what was typed kept
                kept[String(a.id.dropFirst(verb.count + 1))] = nil
            case "add", "log.name": list = nil; reads[.choose] = nil
            case "build": (ticked, found) = ([:], [:])
            case "log.set", "log.less", "log.lift": set = nil
            case "coach": lift?.fields = [:]; lift?.refused = nil
            default: break
            }
            return again()
        case .refused("invalid", let field, let words):
            guard let words else { return [.failed] }
            let bad = ProgrammeLift.Bad(field: field ?? "", text: words)
            if verb == "save", lift != nil { lift?.refused = bad; return [] }
            if verb == "log.set" || verb == "log.lift", set != nil { set?.bad = bad; return [] }
            return [.say(words)]
        case .refused("stale", _, _):
            shut(keep: false)
            set = nil
            list = nil
            for r in [Reading.choose, .first] { reads[r] = nil }
            return [.gone] + again()
        case .refused("off", _, _): return off()
        // the page has said why (no room), or the same finger came twice
        case .refused("failed", _, _), .refused("busy", _, _): return []
        case .refused: return [.failed]
        case .failed:
            lost = a
            guard a.stirred else { return [.failed] }
            // what stands there was read while it was out; read once more, it tells whether it was done
            stirred = true
            return [.failed] + again()
        }
    }
}
