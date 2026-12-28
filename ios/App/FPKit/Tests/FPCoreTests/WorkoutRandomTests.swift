import Foundation
import XCTest
@testable import FPCore

/// An owner who presses anything at any moment, a page that answers at once, slowly, not at all or starts again, and what
/// holds whatever they do. Each run is played back by its number: `FP_WORKOUT_RUN=17 swift test --filter WorkoutRandomTests`.
///
/// - A set is filed only by a press of the big button, for the exercise and the set that stood on the glass, with the numbers
///   that stood there; an emptied field files nothing. (One case is let go: a number told to a page that is stuck, then
///   emptied and left, all before the page has heard it. The glass shows the plan's again, and the page files the told one.)
/// - A press files one set at most, and just one where the page answers.
/// - The big button takes nothing for 0.9 s after what it does has changed, or a sheet went.
/// - A correction, or a set taken out, is the one whose sheet was up.
/// - Left alone for a while nothing rests, no sheet waits, and the glass says what the page says.
final class WorkoutRandomTests: XCTestCase {
    func testAnOwnerAndAPage() throws {
        let env = ProcessInfo.processInfo.environment
        let runs = env["FP_WORKOUT_RUN"].flatMap(Int.init).map { [$0] } ?? Array(0..<(env["FP_WORKOUT_RUNS"].flatMap(Int.init) ?? 150))
        var broken: [String: [Int]] = [:], first: [String: String] = [:], filed = 0, refused = 0
        for n in runs {
            let run = WorkoutRun(n)
            try run.play()
            for (rule, how) in run.broken {
                broken[rule, default: []].append(n)
                if first[rule] == nil { first[rule] = "run \(n): \(how)" }
            }
            filed += run.page.filed.count
            refused += run.page.refused
        }
        for (rule, all) in broken.sorted(by: { $0.key < $1.key }) { XCTFail("\(rule): \(all.count) of \(runs.count) runs, \(first[rule] ?? "")") }
        guard runs.count > 100 else { return }
        XCTAssertGreaterThan(filed, runs.count * 4, "the owner gets somewhere")
        XCTAssertGreaterThan(refused, runs.count / 4, "and is told off now and then")
    }
}

/// The same throws for the same number.
private struct Dice: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// As much of the page as the presses ask for: three exercises, the last one to the limit.
private final class StandInPage {
    struct Done {
        var load: Double
        var count: Int
        let uid: Int
    }

    struct Lift {
        let name: String
        var load: Double
        /// 0: to the limit, and nobody has said how many yet.
        var count: Int
        var done: [Done] = []
        var todo: Int { max(0, 4 - done.count) }
    }

    private(set) var lifts = [Lift(name: "Row", load: 195, count: 4), Lift(name: "Curl", load: 102.5, count: 8), Lift(name: "Dip", load: 0, count: 0)]
    private(set) var filed: [(lift: String, set: Int, load: Double, count: Int, nonce: String)] = []
    /// The sets that were put right or taken out, by a number of their own.
    private(set) var touched: [Int] = []
    private(set) var refused = 0
    private var cur = 0, rest: (ends: Double, mark: String, after: String)?, ask: (lift: String, set: Int, said: Bool)?, heard: Set<String> = []
    private var boot = 1, rev = 0, n = 0, uid = 0, stands = ""

    var next: Int? { lifts[cur].todo > 0 ? cur : (1...lifts.count).map { (cur + $0) % lifts.count }.first { lifts[$0].todo > 0 } }

    /// Its document went, and another one has read the draft.
    func startAgain() { (boot, rev, n, stands, heard) = (boot + 1, 0, 0, "", []) }

    private func key(_ l: Lift) -> String { "\(l.name)|\(l.done.count)|\(l.load)|\(l.count)" }

    func model(_ now: Double) -> JSONValue {
        rev += 1
        let i = next
        if let i {
            cur = i
            if key(lifts[i]) != stands { stands = key(lifts[i]); n += 1 }
        }
        func numbers(_ load: String, _ count: String) -> [String: JSONValue] {
            ["load": ["text": .string(load), "unit": "lb", "step": 5, "least": 0, "most": 5000, "word": "Your load"], "count": ["text": .string(count), "step": 1, "least": 1, "word": "reps", "one": "rep"]]
        }
        let list: [JSONValue] = lifts.enumerated().map { k, l in
            var sets: [JSONValue] = l.done.enumerated().map { j, d in
                ["n": .number(Double(j + 1)), "state": "done", "text": "x", "load": .string(WorkoutNumber.text(d.load)), "count": .string("\(d.count)"), "effort": "8", "mark": .string("\(d.uid)")]
            }
            while sets.count < 4 { sets.append(["n": .number(Double(sets.count + 1)), "state": .string(k == i && sets.count == l.done.count ? "now" : "todo"), "text": "x"]) }
            return ["key": .string(l.name), "name": .string(l.name), "state": .string(k == i ? "now" : l.todo > 0 ? "todo" : "done"), "sets": .array(sets), "by": l.done.isEmpty ? .null : .object(numbers("", ""))]
        }
        var m: [String: JSONValue] = ["v": 1, "id": 1, "rev": .number(Double(rev)), "boot": .string("b\(boot)"), "started": 1, "state": "open", "title": "Pull day", "lifts": .array(list),
                                      "effort": ["text": "How many more?", "options": [["value": "10", "title": "0"], ["value": "8", "title": "2"]]],
                                      "button": ["title": "Finish workout", "tap": ["act": "finish"]]]
        if let i {
            let l = lifts[i]
            m["at"] = .object(numbers(WorkoutNumber.text(l.load), l.count == 0 ? "" : "\(l.count)").merging(["lift": .string(l.name), "set": .number(Double(l.done.count)), "title": "Set", "n": .number(Double(n))]) { $1 })
            m["button"] = ["title": "Log set", "tap": ["act": "log"]]
            if let r = rest {
                func tap(_ id: String) -> JSONValue { ["title": .string(id), "tap": ["act": .string(id), "value": .string(r.mark)]] }
                m["rest"] = ["ends": .number(1e12 + r.ends * 1000), "total": 20, "after": .string(r.after), "head": "Next", "text": "x", "less": tap("rest.less"), "more": tap("rest.more")]
                m["button"] = tap("rest.skip")
            }
        }
        if let a = ask, rest != nil || i == nil { m["ask"] = ["lift": .string(a.lift), "set": .number(Double(a.set)), "text": "How many more?", "chosen": "8", "said": a.said ? "2 more" : .null] }
        return .object(m)
    }

    /// What it answers, and whether a model comes of it.
    func hear(_ i: Intent, _ now: Double) -> (WorkoutDesk.Answer, Bool) {
        func number(_ s: String?) -> Double? { s.flatMap { WorkoutFields.number($0) } }
        func no(_ field: String, _ words: String) -> (WorkoutDesk.Answer, Bool) { refused += 1; return (.invalid(field: field, words: words), false) }
        switch i {
        case .workoutSet(let id, let lift, let set, let seen, let load, let count, _, let nonce):
            guard let k = lifts.firstIndex(where: { $0.name == lift }) else { return (.refused, true) }
            if id == "effort" {
                guard let a = ask, a.lift == lift, a.set == set else { return (.refused, true) }
                ask?.said = true
                return (.ok, true)
            }
            if let nonce, heard.contains(nonce) { return (.ok, false) }
            let next = id == "log" || id == "numbers"
            guard next ? k == self.next && set == lifts[k].done.count : seen == lifts[k].done.count && set < lifts[k].done.count else { return (.refused, true) }
            if load != nil, number(load) == nil { return no("load", "Type the load, or 0 for none.") }
            if count != nil ? (number(count) ?? 0) < 1 : id == "log" && lifts[k].count == 0 { return no("count", "Say how many reps you did.") }   // judged before any of it is kept
            if next {
                if let v = number(load) { lifts[k].load = v }
                if let v = number(count) { lifts[k].count = Int(v) }
                stands = key(lifts[k])
                guard id == "log" else { return (.ok, true) }
                heard.insert(nonce ?? "")
                uid += 1
                filed.append((lift, set, lifts[k].load, lifts[k].count, nonce ?? ""))
                lifts[k].done.append(Done(load: lifts[k].load, count: lifts[k].count, uid: uid))
                ask = (lift, set, false)
                rest = self.next == nil ? nil : (now + 20, "\(uid)", lift)
                return (.ok, true)
            }
            touched.append(lifts[k].done[set].uid)
            if id == "remove" {
                lifts[k].done.remove(at: set)
                if ask?.lift == lift { ask = nil }
                return (.ok, true)
            }
            if let v = number(load) { lifts[k].done[set].load = v }
            if let v = number(count) { lifts[k].done[set].count = Int(v) }
            return (.ok, true)
        case .workoutAct(let id, let value):
            if id.hasPrefix("rest.") {
                guard let r = rest, value == r.mark else { return (.refused, true) }
                switch id {
                case "rest.less": rest?.ends = max(now + 5, r.ends - 15)
                case "rest.more": rest?.ends = min(now + 600, r.ends + 30)
                case "rest.over": if r.ends - now < 1 { rest = nil }
                default: rest = nil
                }
                return (.ok, true)
            }
            guard id.hasPrefix("go:"), let k = lifts.firstIndex(where: { $0.name == id.dropFirst(3) }), lifts[k].todo > 0 else { return (id == "finish" ? .ok : .refused, id != "finish") }
            cur = k
            return (.ok, true)
        default: return (.refused, true)
        }
    }
}

/// One owner in front of one workout for a minute.
private final class WorkoutRun {
    let page = StandInPage()
    private(set) var broken: [(String, String)] = []
    private var desk = WorkoutDesk(), dice: Dice, now = 0.0, order = 0, trail: [String] = []
    private var queue: [(t: Double, k: Int, run: () throws -> Void)] = []
    /// A page that answers slowly now and then, or one whose document goes.
    private let slow: Bool, starts: Bool
    private var era = 0, down = false, busy = 0.0, modelAt = 0.0
    /// When the big button became another one, or a sheet went.
    private var changed = -9.0
    private var pressed: [String: (place: String, load: String?, count: String?)] = [:]
    /// Numbers told to the page that it has not heard yet.
    private var underWay = 0
    /// The set the sheet was opened on, and those a correction was asked of, in the order they were.
    private var opened: Int?, meant: [Int] = []
    private var small = false

    init(_ n: Int) {
        dice = Dice(s: UInt64(n) &* 7919 &+ 13)
        (slow, starts) = (n % 3 == 1, n % 3 == 2)
    }

    private var date: Date { Date(timeIntervalSince1970: 1e9 + now) }
    private func say(_ s: String) { trail.append(String(format: "%.2f ", now) + s) }
    private func fail(_ rule: String, _ why: String) { broken.append((rule, why + "\n" + trail.suffix(14).joined(separator: "\n"))) }
    private func after(_ s: Double, _ run: @escaping () throws -> Void) { order += 1; queue.append((now + s, order, run)) }
    private func roll(_ r: ClosedRange<Double>) -> Double { Double.random(in: r, using: &dice) }
    private func pick<T>(_ a: [T]) -> T { a[Int.random(in: 0..<a.count, using: &dice)] }

    func play() throws {
        push()
        var t = 1.2
        while t < 60 {
            t += pick([0.08, 0.2, 0.3, 0.5, 1.0, 1.6])
            after(t) { [self] in owner() }
        }
        while let i = queue.indices.min(by: { (queue[$0].t, queue[$0].k) < (queue[$1].t, queue[$1].k) }) {
            let e = queue.remove(at: i)
            now = max(now, e.t)
            try e.run()
        }
        now += 3
        if desk.buttonRests(date) { fail("left alone nothing rests", "the button does") }
        if desk.asking { fail("left alone nothing rests", "a sheet waits for an answer") }
        let i = page.next, l = i.map { page.lifts[$0] }
        if desk.model?.at?.lift != l?.name || desk.model?.at.map(\.set) != l?.done.count { fail("the glass says what the page says", "another set") }
        if let l, desk.kept.fields.typing == nil, WorkoutFields.number(desk.text(.load)) != l.load || (WorkoutFields.number(desk.text(.count)) ?? 0) != Double(l.count), desk.refusal(.load) == nil, desk.refusal(.count) == nil,
           !WorkoutDesk.Field.allCases.contains(where: { desk.text($0).isEmpty }) {
            fail("the glass says what the page says", "\(desk.text(.load)) x \(desk.text(.count)), the page \(l.load) x \(l.count)")
        }
    }

    // MARK: Between the two

    private func push() {
        let json = page.model(now), e = era
        modelAt = max(modelAt, now + roll(0.005...0.05))
        after(modelAt - now) { [self] in
            guard e == era else { return }
            let m = try WorkoutModel(json: json)
            if !m.skipped.isEmpty { fail("a model is read whole", "\(m.skipped)") }
            if let c = desk.model, c.boot == m.boot, m.rev <= c.rev { return }
            let was = desk.model, sheet = desk.sheet
            say("model \(m.rev): \(m.at.map { "\($0.lift) \($0.set) n\($0.n) \($0.load.text) x \($0.count.text)" } ?? "done")\(m.rest == nil ? "" : ", resting")")
            carry(desk.take(m, now: date))
            func big(_ m: WorkoutModel?) -> String { m.map { "\($0.button.tap) \($0.logs ? "\($0.at?.lift ?? "") \($0.at?.set ?? 0)" : "")" } ?? "" }
            if big(was) != big(m) || sheet != nil && desk.sheet == nil { changed = now }
            // another set's fields are other fields: the old ones lose the keys
            if was?.at?.lift != m.at?.lift || was?.at?.set != m.at?.set { left(.next) }
            if let r = m.rest { after(max(0, r.ends.timeIntervalSince1970 - 1e9 - now)) { [self] in carry(desk.tick(now: date)) } }
        }
    }

    private func left(_ w: WorkoutDesk.Which) { for f in WorkoutDesk.Field.allCases { carry(desk.leave(f, w)) } }

    private func carry(_ orders: [WorkoutDesk.Order]) {
        for o in orders {
            switch o {
            case .ask(let i, let s): ask(i, s)
            case .later(let s, let t): after(s) { [self] in carry(desk.due(t, now: date)) }
            case .size(let s): desk.moved(to: s, now: date); small = s == .small; changed = now
            case .failed: say("it didn't go through")
            default: break
            }
        }
    }

    private func ask(_ i: Intent, _ s: WorkoutDesk.Source) {
        let e = era
        guard !down else { return carry(desk.answered(s, .refused, now: date)) }
        let numbers = s == .numbers
        if numbers { underWay += 1 }
        busy = max(busy, now) + (slow && Int.random(in: 0..<12, using: &dice) == 0 ? roll(1.5...7) : roll(0.01...0.08))
        let late = busy - now > 5
        if late { after(5) { [self] in if e == era { carry(desk.answered(s, .failed, now: date)) } } }
        after(busy - now) { [self] in
            guard e == era else { return }
            if numbers { underWay -= 1 }
            let filed = page.filed.count, touched = page.touched.count, (answer, sends) = page.hear(i, now)
            say("the page hears \(i): \(answer)")
            if page.filed.count > filed, let f = page.filed.last {
                if let p = pressed[f.nonce] {
                    if p.place != "\(f.lift) \(f.set)" { fail("a set is filed where it stood", "\(p) as \(f)") }
                    if let l = p.load, WorkoutFields.number(l) != f.load { fail("a set is filed as it stood", "\(p) as \(f)") }
                    if let c = p.count, WorkoutFields.number(c) != Double(f.count) { fail("a set is filed as it stood", "\(p) as \(f)") }
                } else {
                    fail("nobody's set is filed", "\(f)")
                }
                if page.filed.dropLast().contains(where: { $0.nonce == f.nonce }) { fail("a press files one set", "\(f)") }
            }
            if case .workoutSet(let id, _, _, _, _, _, _, _) = i, id == "fix" || id == "remove", !meant.isEmpty {
                let to = meant.removeFirst()
                if page.touched.count > touched, page.touched.last != to { fail("a correction reaches its set", "meant \(to), reached \(page.touched.last ?? 0)") }
            }
            if sends { push() }
            if !late { carry(desk.answered(s, answer, now: date)) }
        }
    }

    // MARK: The owner

    private func owner() {
        let r = Int.random(in: 0..<100, using: &dice), f = pick(WorkoutDesk.Field.allCases)
        if starts, r == 0, !down { return pageGoes() }
        switch r {
        case ..<35: button()
        case ..<50: carry(desk.step(f, pick([1, -1]), now: date))
        case ..<58:
            guard !small, desk.sheet == nil else { return }
            desk.begin(f)
            let t = pick(["200", "19", "7", "", "12"] + (f == .load ? ["5,5", "22.25"] : []))
            say("types \(f) '\(t)'")
            desk.type(t, into: f)
        case ..<66: left(.next)
        case ..<71: carry(desk.press(.pick(pick(page.lifts).name), now: date, nonce: ""))
        case ..<78: open()
        case ..<85: if desk.fix != nil { carry(desk.step(f, 1, .fix, now: date)) }
        case ..<91: correct(r < 89 ? .save : .remove)
        case ..<94: gone { carry(desk.press(.close, now: date, nonce: "")) }
        case ..<96: if let tap = desk.model?.rest?.more.tap { carry(desk.press(.tap(tap), now: date, nonce: "")) }
        case ..<97: carry(desk.press(.effort("10"), now: date, nonce: ""))
        case ..<98: left(.next); carry(desk.press(.list, now: date, nonce: ""))
        default:
            guard desk.sheet == nil, !desk.rests(date) else { return }
            left(.next)
            carry([.size(small ? .full : .small)])
        }
    }

    private func pageGoes() {
        (down, meant, underWay) = (true, [], 0)
        era += 1
        desk.away()
        say("the page is gone")
        after(1.5) { [self] in
            page.startAgain()
            (down, modelAt, busy) = (false, now, now)
            push()
        }
    }

    private func button() {
        guard desk.sheet == nil else { return }
        let was = desk, orders = desk.press(.button, now: date, nonce: "\(order) \(now)")
        guard !orders.isEmpty else { return }
        say("the button: \(orders.map(\.word)) with \(was.text(.load)) x \(was.text(.count))")
        if now - changed < 0.9 - 1e-6 { fail("the button rests", "pressed \(now - changed) s after it changed") }
        for case .ask(.workoutSet("log", let lift, let set, _, let load, let count, _, let nonce?), _) in orders {
            pressed[nonce] = ("\(lift) \(set)", load == nil && underWay > 0 ? nil : was.text(.load), count == nil && underWay > 0 ? nil : was.text(.count))
        }
        carry(orders)
    }

    private func open() {
        let l = pick(page.lifts), set = Int.random(in: 0..<4, using: &dice), had = desk.fix
        left(.next)
        carry(desk.press(.open(lift: l.name, set: set), now: date, nonce: ""))
        guard desk.fix != nil, desk.fix != had else { return }
        opened = desk.model?.lifts.first { $0.key == l.name }?.sets[set].mark.flatMap(Int.init)
        say("opens \(l.name) \(set), \(opened ?? 0)")
    }

    private func correct(_ p: WorkoutDesk.Press) {
        guard desk.fix != nil else { return }
        gone {
            let orders = desk.press(p, now: date, nonce: "")
            if case .ask? = orders.first { meant.append(opened ?? -1); say("\(p) of \(opened ?? -1)") }
            carry(orders)
        }
    }

    private func gone(_ press: () -> Void) {
        let had = desk.sheet
        press()
        if had != nil, desk.sheet == nil { changed = now }
    }
}
