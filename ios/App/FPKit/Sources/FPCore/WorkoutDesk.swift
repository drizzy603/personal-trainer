import Foundation

/// The presses of the open workout (build 68): which of them count, what each asks of the page, and what its answer means.
/// Whoever holds the views hands it the moment and a number for a press, carries out what comes back, and brings the
/// answers and the models. Nothing here waits, draws or asks by itself.
///
/// Two quick taps are one press. Whatever a press may have put under the finger takes nothing for 0.35 s, and for 0.9 s
/// after one that takes something away or answers a question, counted from the change it made. The big button does another
/// thing after each press, so it rests 0.9 s whenever what it does has changed, by itself too, and whenever a sheet that lay
/// over it goes.
public struct WorkoutDesk: Sendable {
    public typealias Field = WorkoutFields.Field

    /// The numbers of the next set, or of the one on the correction's sheet.
    public enum Which: Equatable, Sendable { case next, fix }

    public enum Press: Equatable, Sendable {
        /// The one big button, on either size.
        case button
        /// A row, a hint, a step of the rest, an offer, a button of the summary.
        case tap(ProgressTap)
        /// A row of a "…" menu: a press as any, and what lay under the menu is back under the finger.
        case menu(ProgressTap)
        /// Looks at an exercise; nil: back to the one that is next.
        case look(String?)
        /// An exercise of the list, or the one beside this one: with sets to do it is next from now on, by the page; done or
        /// left out it is looked at; the next one itself is where it leads back to.
        case pick(String)
        /// The sheet with all the exercises, and the one with the next set's two numbers.
        case list, numbers
        /// An answer to the question after a set, by its value.
        case effort(String)
        /// The folded answer: its question is open again.
        case unfold
        /// A set that is done (from 0): the sheet to put it right comes up.
        case open(lift: String, set: Int)
        /// The effort on that sheet.
        case chosen(String)
        case save, remove, close
    }

    /// What the hand feels.
    public enum Feel: String, Sendable {
        /// Light: a set is on its way.
        case set
        /// Heavy: it is a record.
        case record
        /// The rest is over, or the workout is filed.
        case done
    }

    /// Who asked, so that an answer finds its press: the big button's have a number each.
    public enum Source: Equatable, Sendable {
        case button(Int), numbers, fix, other
        /// Nobody pressed anything.
        case quiet
    }

    /// Something to come back for after a while.
    public enum Token: Equatable, Sendable { case numbers(Int), late(Int) }

    public enum Order: Equatable, Sendable {
        case ask(Intent, Source)
        /// Not the page's: a tab, a page of the Log.
        case go(ProgressTap)
        case feel(Feel)
        /// For VoiceOver.
        case say(String)
        case size(WorkoutModel.Size)
        case later(Double, Token)
        /// It didn't go through: a toast says so.
        case failed

        /// For the log: what was asked, without a word or a number of the owner's.
        public var word: String {
            switch self {
            case .ask(let i, _):
                guard case .workoutAct(let id, _) = i else { return "ask " + i.name }
                return "ask workout.act " + (id.split(separator: ":").first ?? "")
            case .go: return "go"
            case .feel(let f): return "feel " + f.rawValue
            case .say: return "say"
            case .size(let s): return "size " + s.rawValue
            case .later: return "later"
            case .failed: return "failed"
            }
        }
    }

    public enum Answer: Equatable, Sendable {
        case ok
        /// A number is wrong: its words stand under its field.
        case invalid(field: String, words: String)
        /// Stale, busy or off: the page has said why, or sends the model as it is now.
        case refused
        /// No answer, or none that says why.
        case failed
    }

    /// How long the glass takes nothing after a press.
    public static let rest = 0.35, longRest = 0.9
    /// A press without its answer is given up after this.
    static let patience = 2.0

    public private(set) var model: WorkoutModel?
    public private(set) var kept = WorkoutKept()
    /// The set on the correction's sheet; nil: it is not up.
    public private(set) var fix: WorkoutFix? { didSet { if fix != nil { over = nil } } }

    /// What lies over the workout, one at a time.
    public enum Sheet: String, Equatable, Sendable { case list, next, fix }
    public var sheet: Sheet? { fix != nil ? .fix : over }
    /// One of the two that hold nothing of their own.
    private var over: Sheet?

    /// A page that can answer.
    private var up = false
    /// The size the workout stands at.
    private var size = WorkoutModel.Size.full
    /// The glass', the big button's, and the button's from its own last press: an answer that changed nothing ends that one.
    private var glassRest = Rest(), buttonRest = Rest(), pressRest = Rest()
    /// The last press' rest, to be counted anew from the change it makes.
    private var owed: (rest: Double, until: Date)?
    /// How often the big button has asked for something.
    private var presses = 0
    /// Its press that has no answer yet; seen: a model has shown that it came through.
    private var out: (n: Int, seen: Bool)?
    /// The press that logs a set, until it is known to be in: sent again with the same numbers it is the same one.
    private var logging: (place: Meaning, load: String?, count: String?, nonce: String, since: Int)?
    /// The set to be done next is on its way, with what stands in its fields.
    private var filing: Bool { out != nil && logging != nil }
    /// What the sheet has asked and not heard yet.
    private var asked: Asked?
    /// Answers still to come for sheets that have gone: they come in the order they were asked for.
    private var strays = 0
    private var count = 0, telling: Int?
    /// The rests whose end was felt and told, by when they ended.
    private var felt: Date?, told: Date?

    public init() {}

    private enum Asked: Equatable, Sendable { case save, remove }

    /// A moment that takes nothing. By the wall clock, and none is longer than the longest: one that seems to be is over, since
    /// the clock was set back.
    private struct Rest: Sendable {
        private var until = Date.distantPast
        func on(_ now: Date) -> Bool { now < until && until.timeIntervalSince(now) <= WorkoutDesk.longRest + 0.01 }
        mutating func ask(_ s: Double, _ now: Date) { until = on(now) ? max(until, now.addingTimeInterval(s)) : now.addingTimeInterval(s) }
        mutating func end() { until = .distantPast }
    }

    /// What the big button does: another one is another button.
    private struct Meaning: Equatable, Sendable {
        let tap: ProgressTap
        let lift: String?
        let set: Int?
        init(_ m: WorkoutModel) {
            tap = m.button.tap
            lift = m.logs ? m.at?.lift : nil
            set = m.logs ? m.at?.set : nil
        }
    }

    // MARK: What stands there

    public var lift: WorkoutModel.Lift? { model.flatMap { kept.lift(in: $0) } }

    /// Another exercise is looked at, and the big button leads back.
    public var leadsBack: Bool { kept.looked != nil }

    public func text(_ f: Field, _ which: Which = .next) -> String { which == .next ? kept.fields.text(f, model?.at?.numbers) : fix?.text(f) ?? "" }

    public func refusal(_ f: Field, _ which: Which = .next) -> String? { which == .next ? kept.fields.refusal(f) : fix?.fields.refusal(f) }

    /// The effort on the correction's sheet: nil where nobody is asked.
    public var effort: String? { fix?.effort }

    /// The correction is on its way to the page.
    public var asking: Bool { fix != nil && asked != nil }

    /// Nothing on the glass takes a press.
    public func rests(_ now: Date) -> Bool { !up || glassRest.on(now) }
    public func buttonRests(_ now: Date) -> Bool { rests(now) || out != nil || buttonRest.on(now) || pressRest.on(now) }

    private mutating func rest(_ s: Double, _ now: Date) { glassRest.ask(s, now) }

    // MARK: A model came

    public mutating func take(_ m: WorkoutModel, now: Date) -> [Order] {
        let was = model?.id == m.id ? model : nil
        if was == nil {
            let (size, presses) = (size, presses)
            self = WorkoutDesk()
            (self.size, self.presses) = (size, presses)   // no answer to the last one's button is taken for this one's
            buttonRest.ask(Self.longRest, now)
            rest(Self.rest, now)
        }
        let back = leadsBack, wish = kept.settle(m)
        if sheet != nil, !stands(m, model) { lower(now) }
        model = m
        up = true
        var orders: [Order] = []
        if let was {
            if Meaning(was) != Meaning(m) { out?.seen = true }
            if Meaning(was) != Meaning(m) || leadsBack != back { buttonRest.ask(Self.longRest, now) }
            if was.state != m.state || (was.rest == nil) != (m.rest == nil) { rest(Self.rest, now) }
            if let o = owed, now < o.until { rest(o.rest, now) }
            if m.rest == nil, let r = was.rest { orders += over(r, now) }   // the page's own clock can come to its end first
            if m.record != nil, m.count.done > was.count.done { orders.append(.feel(.record)) }
            if m.state == .end, was.state != .end { orders.append(.feel(.done)) }
        }
        owed = nil
        if let l = logging, l.place != Meaning(m) { logging = nil }
        if let size = wish.size { orders.append(.size(size)) }
        if let words = wish.say { orders.append(.say(words)) }
        if wish.tell { orders += tell() }
        return orders
    }

    /// The page is starting again: its last model stands there, and nothing on it can be pressed until the next one.
    public mutating func away() {
        up = false
        out = nil
        asked = nil
        strays = 0
        telling = nil
    }

    /// The sheet that is up has something to show in this model too.
    private mutating func stands(_ m: WorkoutModel, _ was: WorkoutModel?) -> Bool {
        switch sheet {
        case .fix?: return fix?.settle(m) == true
        case .list?: return m.state == .open
        case .next?: return m.state == .open && m.at != nil && m.at?.lift == was?.at?.lift && m.at?.set == was?.at?.set
        case nil: return true
        }
    }

    /// The glass went to the other size: another button may have come up right under the finger, and what was only looked at
    /// is forgotten.
    public mutating func moved(to s: WorkoutModel.Size, now: Date) {
        size = s
        if let m = model { kept.look(nil, in: m) }
        rest(Self.rest, now)
        buttonRest.ask(Self.longRest, now)
    }

    // MARK: Presses

    /// nonce: a new one for each press.
    public mutating func press(_ p: Press, now: Date, nonce: String) -> [Order] {
        // no page is asked to close a sheet
        guard let m = model, p == .close ? !glassRest.on(now) : !rests(now) else { return [] }
        switch p {
        case .button: return button(m, now, nonce)
        case .tap(let tap), .menu(let tap): return follow(tap, .other, now)
        case .look(let key):
            look(key, m, now)
            return []
        case .pick(let key): return pick(key, m, now)
        case .list, .numbers:
            guard m.state == .open, p == .list || m.at != nil else { return [] }
            letGo()
            fix = nil
            over = p == .list ? .list : .next
            rest(Self.longRest, now)   // it slides up under the finger
            return []
        case .effort(let value):
            guard kept.asks(m), let a = m.ask else { return [] }
            kept.answered()
            begin(Self.rest, now)
            return [.ask(.workoutSet(id: "effort", lift: a.lift, set: a.set, seen: nil, load: nil, count: nil, value: value, nonce: nil), .other)]
        case .unfold:
            kept.unfold(in: m)
            rest(Self.rest, now)
            return []
        case .open(let lift, let set):
            letGo()
            fix = WorkoutFix(lift: lift, set: set, in: m)
            rest(fix == nil ? Self.rest : Self.longRest, now)   // it slides up under the finger
            return []
        case .chosen(let value):
            fix?.choose(value)
            return []
        case .save:
            guard fix != nil, asked == nil else { return [] }
            fix?.fields.hold()
            begin(Self.rest, now)
            guard let i = fix?.saving else { lower(now); return [] }
            fix?.failed = false
            asked = .save
            return [.ask(i, .fix)]
        case .remove:
            guard let i = fix?.removing, asked == nil else { return [] }
            begin(Self.longRest, now)
            fix?.failed = false
            asked = .remove
            return [.ask(i, .fix)]
        case .close:
            lower(now)
            return []
        }
    }

    /// Where another exercise comes up the big button is another one too.
    private mutating func look(_ key: String?, _ m: WorkoutModel, _ now: Date) {
        guard kept.look(key, in: m) else { return }
        rest(Self.rest, now)
        buttonRest.ask(Self.longRest, now)
    }

    private mutating func pick(_ key: String, _ m: WorkoutModel, _ now: Date) -> [Order] {
        guard m.state == .open, let l = m.lifts.first(where: { $0.key == key }) else { return [] }
        if sheet != nil { lower(now) }
        guard key != m.at?.lift, l.state == .todo || l.state == .now else {
            look(key, m, now)
            return []
        }
        return follow(.act("go:" + key, value: nil), .other, now)
    }

    /// The sheet is gone, by a finger that dragged it away or because the workout is not on the glass any more: that is no
    /// press, and it counts whatever rests.
    public mutating func sheetGone(now: Date) {
        guard sheet != nil else { return }
        lower(now)
    }

    /// The sheet goes, and what it stood over is under the finger again: the big button where Save was.
    private mutating func lower(_ now: Date, _ s: Double = Self.rest) {
        letGo()
        fix = nil
        over = nil
        rest(s, now)
        buttonRest.ask(Self.longRest, now)
    }

    /// Whatever the sheet has asked is no concern of the next one.
    private mutating func letGo() {
        if asked != nil { strays += 1 }
        asked = nil
    }

    /// The glass rests from this press on, and again from the change it makes.
    private mutating func begin(_ s: Double, _ now: Date) {
        rest(s, now)
        owed = (s, now.addingTimeInterval(Self.patience))
    }

    private mutating func button(_ m: WorkoutModel, _ now: Date, _ nonce: String) -> [Order] {
        guard !buttonRests(now) else { return [] }
        if leadsBack {
            look(nil, m, now)
            return []
        }
        pressRest.ask(Self.longRest, now)
        guard m.logs, let at = m.at else {
            let orders = follow(m.button.tap, .button(presses + 1), nil)
            guard case .ask? = orders.last else { return orders }
            return orders + [sent()]
        }
        kept.fields.hold()
        let missing = Field.allCases.contains { WorkoutFields.blank(kept.fields.text($0, at.numbers)) }
        if missing, size == .small { return [.size(.full)] }   // where it can be put
        telling = nil   // they go with the set
        let load = kept.fields.sent(.load), reps = kept.fields.sent(.count), later = sent()
        if logging?.load != load || logging?.count != reps { logging = nil }
        let mine = logging ?? (Meaning(m), load, reps, nonce, presses)
        logging = mine
        return (missing ? [] : [.feel(.set)])
            + [.ask(.workoutSet(id: "log", lift: at.lift, set: at.set, seen: nil, load: load, count: reps, value: nil, nonce: mine.nonce), .button(presses)), later]
    }

    /// The big button has asked for something: how long it waits for an answer.
    private mutating func sent() -> Order {
        presses += 1
        out = (presses, false)
        return .later(Self.patience, .late(presses))
    }

    /// What takes something away or answers a question.
    private static let long: Set<String> = ["skip", "all", "finish", "discard", "done", "alerts", "nudge", "carry"]

    /// Where a tap leads. now: nil for the big button, which rests by itself.
    private mutating func follow(_ tap: ProgressTap, _ from: Source, _ now: Date?) -> [Order] {
        switch tap {
        case .act(let id, let value):
            if let now, id != "rest.less", id != "rest.more" { begin(Self.long.contains(String(id.prefix { $0 != ":" })) ? Self.longRest : Self.rest, now) }
            return flush() + [.ask(.workoutAct(id: id, value: value), from)]
        case .open(let id, let args):
            if let now { rest(Self.rest, now) }
            return flush() + [.ask(.workoutOpen(id: id, args: args?.object?.compactMapValues(\.string)), from)]
        case .share(let what, let key):
            if let now { rest(Self.rest, now) }
            return [.ask(.workoutShare(what: what.rawValue, key: key), from)]
        case .page, .tab, .chat, .day, .place, .form:
            if let now { rest(Self.rest, now) }
            return [.go(tap)]
        }
    }

    // MARK: The numbers

    /// − or +: every tap counts, and one at its end does nothing.
    public mutating func step(_ f: Field, _ way: Int, _ which: Which = .next, now: Date) -> [Order] {
        guard !rests(now) else { return [] }
        if which == .fix {
            fix?.step(f, way)
            return []
        }
        return kept.fields.step(f, way, model?.at?.numbers) ? tell() : []
    }

    /// The keys came up in a field.
    public mutating func begin(_ f: Field, _ which: Which = .next) {
        if which == .next { kept.fields.begin(f) } else { fix?.fields.begin(f) }
    }

    public mutating func type(_ text: String, into f: Field, _ which: Which = .next) {
        if which == .next { kept.fields.type(text, into: f) } else { fix?.fields.type(text, into: f) }
    }

    /// The field was left: what was typed there is a whole number now.
    public mutating func leave(_ f: Field, _ which: Which = .next) -> [Order] {
        let sent = which == .next ? filing : asked != nil
        guard which == .next else {
            fix?.fields.leave(f, sent: sent)
            return []
        }
        return kept.fields.leave(f, sent: sent) ? tell() : []
    }

    /// The page hears of the numbers once they have stood for a moment: for the watch, the Lock Screen and its draft.
    private mutating func tell() -> [Order] {
        count += 1
        telling = count
        return [.later(0.4, .numbers(count))]
    }

    private mutating func tellNow() -> [Order] {
        telling = nil
        let load = kept.fields.told(.load), reps = kept.fields.told(.count)
        guard up, let at = model?.at, load != nil || reps != nil else { return [] }
        return [.ask(.workoutSet(id: "numbers", lift: at.lift, set: at.set, seen: nil, load: load, count: reps, value: nil, nonce: nil), .numbers)]
    }

    /// Something is asked that can lead to another set: the numbers of this one go before it, those with the keys still up too.
    private mutating func flush() -> [Order] {
        guard !filing else { return [] }   // they go with their set
        let typed = Field.allCases.filter { kept.fields.leave($0) }
        return telling == nil && typed.isEmpty ? [] : tellNow()
    }

    // MARK: What comes later

    public mutating func due(_ t: Token, now: Date) -> [Order] {
        switch t {
        case .numbers(let n): return telling == n ? tellNow() : []
        case .late(let n):
            guard let o = out, o.n == n else { return [] }
            out = nil
            return o.seen ? [] : [.failed]
        }
    }

    public mutating func answered(_ s: Source, _ a: Answer, now: Date) -> [Order] {
        switch s {
        case .quiet, .numbers: return []
        case .other: return a == .failed ? [.failed] : []
        case .button(let n):
            if a == .ok, let l = logging, n >= l.since { logging = nil }
            guard let o = out, o.n == n else { return [] }
            out = nil
            guard a != .ok, !o.seen else { return [] }
            pressRest.end()
            return said(a, .next)
        case .fix:
            guard strays == 0 else {
                strays -= 1
                return a == .ok ? [] : [.failed]
            }
            let what = asked
            asked = nil
            switch a {
            case .ok:
                lower(now, what == .remove ? Self.longRest : Self.rest)
                return []
            case .refused:
                lower(now)
                return [.failed]
            default: return said(a, .fix)
            }
        }
    }

    private mutating func said(_ a: Answer, _ which: Which) -> [Order] {
        switch a {
        case .ok, .refused: return []
        case .failed:
            if which == .fix { fix?.failed = true }
            return [.failed]
        case .invalid(let field, let words):
            if let f = Field(rawValue: field) { if which == .next { kept.fields.refuse(f, words) } else { fix?.fields.refuse(f, words) } }
            return [.say(words)] + (size == .small ? [.size(.full)] : [])   // the small bar has no place for them
                + (which == .next ? tell() : [])   // none of the numbers went in
        }
    }

    /// The clock moved on.
    public mutating func tick(now: Date) -> [Order] {
        guard let r = model?.rest, now >= r.ends else { return [] }
        var orders = over(r, now)
        if up, told != r.ends {
            told = r.ends
            orders.append(.ask(.workoutAct(id: "rest.over", value: r.mark), .quiet))
        }
        return orders
    }

    /// The end of a rest is felt once, when it comes, not when somebody is back in the app long after it.
    private mutating func over(_ r: WorkoutModel.Rest, _ now: Date) -> [Order] {
        guard now >= r.ends, felt != r.ends else { return [] }
        felt = r.ends
        return now < r.ends.addingTimeInterval(1) ? [.feel(.done)] : []
    }
}
