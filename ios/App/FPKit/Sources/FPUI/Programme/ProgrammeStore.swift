#if os(iOS)
import Foundation
import UIKit
import os.log
import FPCore

// The native programme (build 69) is no tab and no layer: a page that every native tab can hold (`ShellTabs.pages`), pushed on
// the stack of the tab it was asked from and read by its key. `ProgrammeStore` is one such page, `ProgrammeShelf` those that
// stand on one tab's stack. What a press asks and what an answer means is FPCore's (`ProgrammeDesk`); here are the clock, the
// way to the page, the toasts, and a screen's coming and going.

/// One page of the programme.
///
/// Every exercise's name and number is the owner's: no event and no `describe()` holds one.
@MainActor
final class ProgrammeStore: ObservableObject {
    struct Hooks {
        /// An intent for the page, how it ended and the page's whole answer where it gave one (unwired: nothing is linked).
        var ask: (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void = { _, done in done(.notLinked, nil) }
        var toast: (ToastRequest) -> Void = { _ in }
        /// This page goes from its stack.
        var leave: () -> Void = {}
        /// Another one, by its key, comes over it.
        var push: (_ key: String) -> Void = { _ in }
        /// Its title has other words.
        var titled: () -> Void = {}
        /// What stands on it, or on the sheet over it, may be another thing.
        var changed: () -> Void = {}
        /// Its button over the tab bar came, went or grew.
        var floated: () -> Void = {}
    }

    let key: String
    /// What was read, what is open and what is typed. The views read it, and change it only through this store.
    @Published private(set) var desk: ProgrammeDesk
    var hooks = Hooks()
    /// Seconds that only ever go on, whatever the iPhone's clock is set to.
    var clock: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }

    var now: Date { Date(timeIntervalSinceReferenceDate: clock()) }

    private let log = Logger(subsystem: "app.kt.trainer", category: "programme")
    /// What happened, for the log and the probe (the last 40 lines), and the last outcome of each intent by its name.
    private(set) var events: [String] = []
    private(set) var outcomes: [String: String] = [:]

    static let notThere = "That isn\u{2019}t there any more."

    /// nil: the key names no page of the programme. logs: where the model of its tab stands.
    init?(key: String, logs: Int?) {
        guard let place = ProgrammePlace(key: key) else { return nil }
        self.key = key
        desk = ProgrammeDesk(place: place, seed: UUID().uuidString, logs: logs)
    }

    /// What stands in the bar over it; nil until the first answer.
    struct Head: Equatable {
        let title: String
        var under: TabUnder?
    }

    /// The week on the glass, what its block is, and the way back from another one; a filed workout has its own title.
    var head: Head? {
        guard let p = desk.plan else { return desk.log.map { Head(title: $0.title) } }
        let say = p.week(desk.week)?.say, title = p.name(desk.week)
        if desk.week != p.now { return Head(title: title, under: TabUnder(quiet: say, word: p.back)) }
        return Head(title: title, under: TabUnder(quiet: p.here + (say.map { ", " + ProgressWords.small($0) } ?? ""), short: p.here))
    }

    /// What its button over the tab bar takes up there; 0: it has none.
    private(set) var over: CGFloat = 0
    func floated(_ height: CGFloat) {
        guard height != over else { return }
        over = height
        hooks.floated()
    }

    // MARK: The owner

    func press(_ p: ProgrammeDesk.Press) { change { $0.press(p, now: $1) } }
    func step(_ f: ProgrammeDesk.Field, _ way: Int) { change { $0.step(f, way, now: $1) } }
    func type(_ text: String, _ f: ProgrammeDesk.Field) { change { d, _ in d.type(text, f) } }
    func answer(_ value: String, _ id: String) { change { $0.answer(value, id, now: $1) } }
    func look(_ text: String) { change { d, _ in d.look(text) } }
    /// The first read came to nothing: once more.
    func again() { change { d, _ in d.again() } }

    // MARK: Its place

    func shown() { change { d, _ in d.shown() } }
    func away() { change { d, _ in d.away(); return [] } }
    func gone() { change { d, _ in d.gone() } }
    func moved(logs: Int?) { change { d, _ in d.moved(logs: logs) } }

    // MARK: Orders

    private func change(_ body: (inout ProgrammeDesk, Date) -> [ProgrammeDesk.Order]) {
        let was = head
        var d = desk
        let orders = body(&d, now)
        desk = d
        if head != was { hooks.titled() }
        hooks.changed()
        for order in orders { carry(order) }
    }

    private func carry(_ order: ProgrammeDesk.Order) {
        switch order {
        case .ask(let intent, let source):
            note("\(intent.name) \(Self.word(intent)) sent")
            // the answer to a press still counts once this page has gone: that it came to nothing is said
            hooks.ask(intent) { [self] outcome, reply in
                outcomes[intent.name] = outcome.word
                note("\(intent.name) \(Self.word(intent)): \(outcome.word)")
                change { $0.answered(source, Self.answer(outcome, reply), now: $1) }
            }
        case .failed: toast(WorkoutStore.notThrough)
        case .gone: toast(Self.notThere)
        case .say(let words): toast(words)
        case .leave:
            note("leaves its stack")
            hooks.leave()
        case .push(let key): hooks.push(key)
        }
    }

    static func answer(_ outcome: PageLink.Outcome, _ reply: IntentReply?) -> ProgrammeDesk.Answer {
        switch outcome {
        case .answered(.done(let r)): return .ok(r.value)
        case .answered(.refused(let why)): return .refused(why, field: reply?.value["field"]?.string, words: reply?.value["text"]?.string)
        default: return .failed
        }
    }

    private func toast(_ text: String) { hooks.toast(ToastRequest(text: text, style: "err", undo: nil)) }

    // MARK: The report

    /// What an intent is about, by its kind alone.
    private static func word(_ i: Intent) -> String {
        switch i {
        case .programmeRead(let what, _, _, _): return what
        case .programmeAct(let id, _, _, _), .programmeOpen(let id): return id.prefix { $0 != ":" }.prefix(24).description
        case .programmeAt(let key): return key.isEmpty ? "gone" : "there"
        default: return ""
        }
    }

    private func note(_ line: String) {
        events.append(line)
        if events.count > 40 { events.removeFirst(events.count - 40) }
        log.info("programme: \(line, privacy: .public)")
    }

    /// For the state report: kinds, counts and states.
    func describe() -> [String: Any] {
        let kind: String = { if case .log = desk.place { return "log" } else { return "plan" } }()
        return [
            "kind": kind, "read": desk.plan != nil || desk.log != nil, "missing": desk.missing, "week": desk.week,
            "now": desk.plan?.now ?? NSNull(), "rows": desk.shownDay?.rows.count ?? desk.log?.lifts.count ?? 0,
            "lift": desk.lift.map { $0.read == nil ? "waits" : $0.fields.isEmpty ? "open" : "typed" } ?? NSNull(),
            "list": desk.list.map { $0.read?.lists.reduce(0) { $0 + $1.rows.count } ?? -1 } ?? NSNull(), "set": desk.set != nil,
            "working": desk.working?.prefix { $0 != ":" }.description ?? NSNull(), "outcomes": outcomes, "events": events,
        ]
    }
}

/// The programme's pages on one tab's stack: a store for each, made as its key comes into the path and let go as it leaves.
/// One of them at most is on the glass (`front`): the one on top while its tab is in front and native.
@MainActor
final class ProgrammeShelf {
    /// The tab's: each page's way out names it.
    var ask: (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void = { _, done in done(.notLinked, nil) }
    var toast: (ToastRequest) -> Void = { _ in }
    var leave: (_ key: String) -> Void = { _ in }
    var push: (_ key: String, _ from: String) -> Void = { _, _ in }
    var titled: () -> Void = {}
    /// Another one is on the glass, or none any more: whose crash mark stands is for the tab's host to say.
    var turned: () -> Void = {}
    /// The newest model of its tab: the room and the text size.
    var look: () -> (any NativeTabModel)? = { nil }
    /// The sheet, or the page's button over the tab bar, reaches as far up as it did not before: the shell's messages stand over it.
    var floated: () -> Void = {}
    /// The sheet goes and nothing takes its place, nor the page's: what it covered is under the finger that pressed its button.
    var closed: () -> Void = {}
    /// How long the sheet takes no touch once it stands.
    var sheetRest = ProgrammeDesk.rest
    /// Last in this turn: the page hears that its tab is another one first, or it would answer for the one before.
    var soon: (@escaping @MainActor () -> Void) -> Void = { run in DispatchQueue.main.async { MainActor.assumeIsolated(run) } }

    private(set) var stores: [String: ProgrammeStore] = [:]
    private(set) var front: String?
    /// The one sheet over the page on the glass, on the tab's own controller.
    private(set) var sheets: SheetSlot<ProgrammeSheet>?
    var reach: CGFloat { sheets?.reach ?? 0 }
    /// What of the page on the glass stands over the tab bar.
    var over: CGFloat { front.flatMap { stores[$0]?.over } ?? 0 }
    private var logs: Int?
    private var boot: String?

    static func holds(_ key: String) -> Bool { ProgrammePlace(key: key) != nil }

    /// The tab's stack is there: over this controller the sheet comes up.
    func stand(over c: UIViewController) {
        sheets = SheetSlot(over: c, wanted: { [weak self] in self?.wanted }, make: { [weak self] key, gone in
            // it is made for a page that is on the glass
            ProgrammeSheet(store: self!.stores[key]!, look: self!.look, rest: self!.sheetRest) {
                gone()
                self?.stores[key]?.press(.dragged)
                self?.closed()
            }
        }, refused: { [weak self] in self?.putAway() }, moved: { [weak self] in self?.floated() })
        sheets?.patience = 1
    }

    /// The key of the page the sheet belongs to. It comes with something to draw, and stays while the next thing's answer is on
    /// its way.
    private var wanted: String? {
        guard let front, let desk = stores[front]?.desk, desk.over, sheets?.sheet != nil || ProgrammeSheetHolder.Drawn(desk) != nil else { return nil }
        return front
    }

    /// Whatever lies over the page goes with the sheet, because something else comes; what was typed for an exercise is kept.
    private func putAway() {
        guard let store = front.flatMap({ stores[$0] }), store.desk.over else { return }
        aside = true
        defer { aside = false }
        store.press(.dragged)
    }
    private var aside = false

    private func follow() {
        guard let sheets else { return }
        let was = sheets.sheet
        sheets.follow()
        if was != nil, sheets.sheet == nil, !aside, wanted == nil { closed() }
    }

    /// The pages open on the stack, outermost first; `glass`: the tab is in front, and native.
    func stands(_ path: [String], glass: Bool) {
        for key in path where stores[key] == nil {
            guard let store = ProgrammeStore(key: key, logs: logs) else { continue }
            store.hooks.ask = { [weak self] intent, done in self?.ask(intent, done) ?? done(.notLinked, nil) }
            store.hooks.toast = { [weak self] t in self?.toast(t) }
            store.hooks.leave = { [weak self] in self?.leave(key) }
            store.hooks.push = { [weak self] to in self?.push(to, key) }
            store.hooks.titled = { [weak self] in self?.titled() }
            store.hooks.changed = { [weak self] in self?.follow() }
            store.hooks.floated = { [weak self] in self?.floated() }
            stores[key] = store
        }
        let top = glass ? path.last.flatMap { stores[$0] == nil ? nil : $0 } : nil, was = front, stood = over
        if top != was { putAway() }
        front = top
        // the one that went is said before the one that came
        for (key, store) in stores where !path.contains(key) {
            stores[key] = nil
            store.gone()
        }
        guard top != was else { return }
        if let was { stores[was]?.away() }
        if let top { soon { [weak self] in if self?.front == top { self?.stores[top]?.shown() } } }
        turned()
        if over != stood { floated() }
    }

    /// The tab has a newer model. Another document knows nothing of what stands here, and what it counts starts anew.
    func model(boot: String, logs: Int?) {
        let anew = self.boot != nil && self.boot != boot
        (self.boot, self.logs) = (boot, logs)
        for (key, store) in stores {
            if anew { store.away() }
            store.moved(logs: logs)
            if anew, key == front { store.shown() }
        }
    }

    /// One of the page's own sheets came up over the tab: this one would lie over it. It has gone: what it changed is read
    /// whether or not a model comes.
    func visit(_ on: Bool) { if on { putAway() } else { front.flatMap { stores[$0] }?.again() } }

    func describe() -> [String: Any] { ["front": front != nil, "pages": stores.keys.sorted().compactMap { stores[$0]?.describe() }] }
}
#endif
