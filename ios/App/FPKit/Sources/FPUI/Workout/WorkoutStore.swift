#if os(iOS)
import Foundation
import os.log
import FPCore

/// The native workout between the shell and its views (build 68): one per web view binding. `WorkoutDesk` decides which
/// presses count, what each asks and what an answer means, and here its orders are carried out: an intent goes to the page
/// and its answer back to the desk, a size to the root, a buzz to the hand, words to VoiceOver. Nothing here works out a
/// number or a word, and nothing here sees PageLink, the bridge, the root or the web view.
///
/// - **It is still while the workout is the page's own** (`size` nil): the page's models are kept, and nobody hears of them.
/// - **The page's wish for a size** (`show`) that comes before the workout stands there is followed as it is presented.
/// - **The end of a rest** is told by a clock of the store's own, whatever is drawn: small, or on another tab, it counts too.
/// - **The picture of a finished workout** is read once it is ready, and the share sheet waits until the owner is there.
/// - An exercise's name and every number are the owner's: no event, outcome or `describe()` holds one.
@MainActor
final class WorkoutStore: ObservableObject {
    /// What the store asks of its host.
    struct Hooks {
        /// An intent for the page, how it ended and the page's whole answer where it gave one (unwired: nothing is linked).
        var ask: (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void = { _, done in done(.notLinked, nil) }
        /// A toast of the store's own, shown where the page's forwarded ones are.
        var toast: (ToastRequest) -> Void = { _ in }
        /// The workout is to go to this size; true: by the owner's own press.
        var size: (WorkoutModel.Size, Bool) -> Void = { _, _ in }
        /// A press that is not the page's to answer: another tab, the Coach's chat, a page of the Log.
        var go: (ProgressTap) -> Void = { _ in }
        /// A row of a menu was chosen: what lay under it takes no touch for a moment.
        var chosen: () -> Void = {}
        var feel: (WorkoutDesk.Feel) -> Void = { _ in }
        /// For VoiceOver.
        var say: (String) -> Void = { _ in }
        /// A picture for the iPhone's share sheet, and its file's name.
        var share: (Data, String) -> Void = { _, _ in }
        /// The iPhone's screen is to stay on, or is as ever.
        var awake: (Bool) -> Void = { _ in }
        /// Another sheet is to lie over the workout, or none any more: it follows.
        var sheet: () -> Void = {}
        /// What stands at the bottom of the full one reaches up further, or less: a toast that is up moves with it.
        var floated: () -> Void = {}
    }

    /// Which presses count and what stands in the fields. The views read it, and change it only through this store.
    @Published private(set) var desk = WorkoutDesk() {
        didSet { if oldValue.sheet != desk.sheet { hooks.sheet() } }
    }
    /// Where the workout stands; nil: it is the page's own.
    @Published private(set) var size: WorkoutModel.Size?
    /// The model a rest ended with less than a second ago: "Go" stands where its clock stood, and the page's next model has
    /// no rest any more.
    @Published private(set) var ended: WorkoutModel?
    var over: Bool { ended != nil }
    var hooks = Hooks()
    /// The − and + that are held down.
    let steps = StepHold()

    var clock: () -> Date = Date.init
    /// `run` after so many seconds of the wall clock: a rest goes on while the iPhone sleeps.
    var wait: (TimeInterval, @escaping @MainActor () -> Void) -> Void = { s, run in
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + s) { MainActor.assumeIsolated(run) }
    }
    var nonce: () -> String = { UUID().uuidString }
    /// How long the correction's sheet takes no touch once it stands (0 in a test's).
    var sheetRest = WorkoutDesk.rest

    private let log = Logger(subsystem: "app.kt.trainer", category: "workout")
    /// The size the page asked for before the workout stood there.
    private var wish: WorkoutModel.Size?
    /// The end of the rest the store's clock runs for.
    private var ends: Date?
    private var active = true
    private(set) var visiting = false
    /// The owner is not in front of the workout: the share sheet waits.
    private var covered: Bool { visiting || !active }
    /// A picture that was asked for.
    private struct Wanted {
        let key: String
        let seq: Int
        /// It was ready, and is being read.
        var read = false
        /// It came while the owner was elsewhere.
        var held: (png: Data, name: String)?
    }
    private var wanted: Wanted?
    private var seq = 0
    /// The page gives a picture up after ten seconds on screen, and says so itself.
    static let drawSeconds: TimeInterval = 15
    /// Bumped by `tearDown`: whatever was sent or waited for before it is ignored.
    private var era = 0

    /// What happened, for the log and the probe (the last 80 lines), and the last outcome of each intent by its name.
    private(set) var events: [String] = []
    /// How many presses counted (the probe's: a press that counted is one more).
    private(set) var presses = 0
    private(set) var outcomes: [String: String] = [:]
    private var saidOut: Set<String> = []

    static let notThrough = "That didn\u{2019}t go through. Try again."

    var model: WorkoutModel? { desk.model }

    // MARK: Models

    /// A model the link accepted. Within a document only a newer rev replaces the one drawn (false: stale, ignored).
    @discardableResult
    func apply(_ m: WorkoutModel) -> Bool {
        if let cur = desk.model, cur.boot == m.boot, m.rev <= cur.rev {
            note("model rev \(m.rev) ignored: not newer than rev \(cur.rev)")
            return false
        }
        let was = desk.model, orders = desk.take(m, now: clock())
        note("model rev \(m.rev): \(m.state.rawValue), \(m.count.done) of \(m.count.of)\(m.rest == nil ? "" : ", resting")")
        for line in m.skipped where saidOut.insert(line).inserted { log.notice("workout: left out \(line, privacy: .private(mask: .hash))") }
        run(orders)
        if m.rest == nil, let was, let r = was.rest, ends == r.ends, clock() >= r.ends { go(was, r.ends) }   // the page's own clock came to its end first
        arm()
        if let p = m.picture, let w = wanted, !w.read, p.key == w.key {
            if p.ready { stepPicture() } else { wanted = nil }
        }
        stayAwake()
        return true
    }

    /// The size to come up at: the page's wish, else small.
    func present() -> WorkoutModel.Size {
        defer { wish = nil }
        return wish ?? .small
    }

    /// The workout stands there now, at this size, or is the page's own again.
    func placed(_ s: WorkoutModel.Size?) {
        guard s != size else { return }
        size = s
        note("size \(s?.rawValue ?? "none")")
        if s != .full { sheetGone() }
        if let s { desk.moved(to: s, now: clock()) } else { wanted = nil }
        arm()
        if s == .full { touched() } else { stayAwake() }
    }

    /// The page's document went. keep: the workout stands there, still, until the next one has taken it over.
    func documentGone(keep: Bool) {
        note("document gone\(keep ? "" : ": the model goes")")
        wanted = nil
        wish = nil
        if keep { desk.away() } else { desk = WorkoutDesk() }
        arm()
    }

    func tearDown() {
        era += 1
        wanted = nil
        ends = nil
        if keptAwake { hooks.awake(false) }
        keptAwake = false
    }

    // MARK: The owner

    func press(_ p: WorkoutDesk.Press) {
        guard size != nil else { return }
        if case .menu = p { hooks.chosen() }
        let was = desk
        let orders = desk.press(p, now: clock(), nonce: nonce()), counted = !orders.isEmpty || desk.kept != was.kept || desk.fix != was.fix || desk.sheet != was.sheet
        if counted { presses += 1 }
        touched()
        note("press \(Self.word(p))\(counted ? "" : ": nothing")")
        run(orders)
    }

    /// One of − and +. They count as fast as they come.
    func step(_ f: WorkoutDesk.Field, _ way: Int, _ which: WorkoutDesk.Which = .next) {
        guard size != nil else { return }
        touched()
        run(desk.step(f, way, which, now: clock()))
    }

    func begin(_ f: WorkoutDesk.Field, _ which: WorkoutDesk.Which = .next) { desk.begin(f, which) }

    func type(_ text: String, into f: WorkoutDesk.Field, _ which: WorkoutDesk.Which = .next) {
        guard size != nil else { return }
        touched()
        desk.type(text, into: f, which)
    }

    /// What was typed there is told to the page now that the field is left.
    func leave(_ f: WorkoutDesk.Field, _ which: WorkoutDesk.Which = .next) { run(desk.leave(f, which)) }

    /// The arrow: small. A summary has no small size, and its arrow is Done.
    func smaller() {
        guard size == .full, !desk.rests(clock()) else { return }
        if desk.model?.state == .end { return press(.button) }
        presses += 1
        hooks.size(.small, true)
    }

    /// The small bar was pressed, its button aside.
    func larger() {
        guard size == .small, !desk.rests(clock()) else { return }
        presses += 1
        hooks.size(.full, true)
    }

    // MARK: Its sheets

    /// One is gone from the glass, by a finger or because the workout is not there any more: what stood on it is forgotten.
    func sheetGone() {
        guard desk.sheet != nil else { return }
        note("the sheet is gone")
        desk.sheetGone(now: clock())
    }

    /// What the presses on one of them do.
    func sheetActions(_ which: WorkoutDesk.Which, _ tall: @escaping (CGFloat) -> Void) -> WorkoutSheetActions {
        WorkoutSheetActions(step: { [weak self] in self?.step($0, $1, which) }, begin: { [weak self] in self?.begin($0, which) }, type: { [weak self] in self?.type($0, into: $1, which) },
                            leave: { [weak self] in self?.leave($0, which) }, choose: { [weak self] in self?.press(.chosen($0)) }, pick: { [weak self] in self?.press(.pick($0)) },
                            save: { [weak self] in self?.press(.save) }, close: { [weak self] in self?.press(.close) }, remove: { [weak self] in self?.press(.remove) }, tall: tall)
    }

    // MARK: Moments

    /// A sheet of the page's came up over the workout, or went. The iPhone's own would lie over it.
    func visit(_ on: Bool) {
        visiting = on
        if on { sheetGone() } else { stepPicture() }
    }

    /// The app is in use, or is not.
    func active(_ on: Bool) {
        active = on
        guard on else { return stayAwake() }
        arm()
        touched()
        stepPicture()
    }

    // MARK: The screen stays on

    /// How long after the last touch it still does.
    static let awakeSeconds: TimeInterval = 15 * 60
    private var touchedAt = Date.distantPast, keptAwake = false, checks = false

    /// A finger on the workout, wherever it came down, and whatever is pressed without one.
    func touched() {
        touchedAt = clock()
        stayAwake()
    }

    /// While the workout fills the screen, the app is in use and somebody was there a while ago. Once it is filed the iPhone
    /// locks as over any screen.
    private func stayAwake() {
        let left = touchedAt.addingTimeInterval(Self.awakeSeconds).timeIntervalSince(clock())
        let on = size == .full && active && left > 0 && desk.model.map { $0.state != .end } == true
        if on != keptAwake {
            keptAwake = on
            hooks.awake(on)
        }
        guard on, !checks else { return }
        checks = true
        let era = era
        wait(left) { [weak self] in
            guard let self, self.era == era else { return }
            self.checks = false
            self.stayAwake()
        }
    }

    // MARK: Orders

    private func run(_ orders: [WorkoutDesk.Order]) {
        for o in orders { carry(o) }
    }

    private func carry(_ o: WorkoutDesk.Order) {
        guard size != nil else {
            // the page's own screen is there, and tells of itself; a size waits for the present
            if case .size(let s) = o { wish = s }
            return
        }
        note(o.word)
        switch o {
        case .ask(let intent, let from): ask(intent, from)
        case .go(let tap): hooks.go(tap)
        case .feel(let f): hooks.feel(f)
        case .say(let words): hooks.say(words)
        case .size(let s): hooks.size(s, false)
        case .later(let s, let token):
            let era = era
            wait(s) { [weak self] in
                guard let self, self.era == era else { return }
                self.run(self.desk.due(token, now: self.clock()))
            }
        case .failed:
            // a toast would lie under the sheet, which has the words over its button
            if desk.fix?.failed == true { return hooks.say(Self.notThrough) }
            hooks.toast(ToastRequest(text: Self.notThrough, style: "err", undo: nil))
        }
    }

    private func ask(_ intent: Intent, _ from: WorkoutDesk.Source) {
        let era = era
        hooks.ask(intent) { [weak self] outcome, said in
            guard let self, self.era == era else { return }
            self.outcomes[intent.name] = outcome.word
            if !outcome.isDone { self.note("\(intent.name): \(outcome.word)") }
            if case .workoutShare(_, let key) = intent, outcome.isDone { self.waitForPicture(key) }
            self.run(self.desk.answered(from, Self.answer(outcome, said), now: self.clock()))
        }
    }

    /// What the desk is told of an answer.
    static func answer(_ o: PageLink.Outcome, _ said: IntentReply?) -> WorkoutDesk.Answer {
        switch o {
        case .answered(.done): return .ok
        case .answered(.refused("invalid")):
            guard let field = said?.value["field"]?.string, let words = said?.value["text"]?.string else { return .failed }
            return .invalid(field: field, words: words)
        case .answered(.refused), .documentGone: return .refused
        case .answered(.failed), .notLinked: return .failed
        }
    }

    // MARK: The clock of the rest

    /// Runs the clock to the end of the rest there is, and tells the desk of it. An end that has passed is told at once.
    private func arm() {
        guard size != nil, let r = desk.model?.rest else {
            ends = nil
            return
        }
        let left = r.ends.timeIntervalSince(clock())
        guard left > 0 else {
            ends = nil
            desk.model.map { go($0, r.ends) }
            return run(desk.tick(now: clock()))
        }
        ended = nil
        guard ends != r.ends else { return }
        ends = r.ends
        let era = era
        wait(left) { [weak self] in
            guard let self, self.era == era, self.ends == r.ends else { return }
            self.ends = nil
            self.arm()
        }
    }

    /// "Go", for what is left of its second, on the model whose rest has ended.
    private func go(_ rested: WorkoutModel, _ end: Date) {
        let left = 1 - clock().timeIntervalSince(end)
        guard left > 0, ended?.rest?.ends != end else { return }
        ended = rested
        let era = era
        wait(left) { [weak self] in
            guard let self, self.era == era, self.ended?.rest?.ends == end else { return }
            self.ended = nil
        }
    }

    // MARK: The picture

    private func waitForPicture(_ key: String) {
        seq += 1
        let n = seq, era = era
        wanted = Wanted(key: key, seq: n)
        wait(Self.drawSeconds) { [weak self] in
            guard let self, self.era == era, let w = self.wanted, w.seq == n, !w.read, !self.covered else { return }
            self.note("no picture came")
            self.wanted = nil
        }
    }

    /// On with the picture from where it stands, unless the owner is elsewhere.
    private func stepPicture() {
        guard !covered, let w = wanted else { return }
        if let (png, name) = w.held {
            wanted = nil
            return hooks.share(png, name)
        }
        guard !w.read, let p = desk.model?.picture, p.key == w.key, p.ready else { return }
        wanted?.read = true
        let era = era
        note("ask workout.read")
        hooks.ask(.workoutRead(what: "picture", key: "workout:" + w.key)) { [weak self] outcome, _ in
            guard let self, self.era == era, self.wanted?.seq == w.seq else { return }
            self.outcomes["workout.read"] = outcome.word
            if case .answered(.done(let reply)) = outcome, let png = reply.value["png"]?.string.flatMap({ Data(base64Encoded: $0) }), !png.isEmpty {
                self.wanted?.held = (png, reply.value["name"]?.string ?? "workout.png")
                return self.stepPicture()
            }
            self.note("the picture: \(outcome.word)")
            // none is ready: the last model spoke of one that is gone
            if outcome.isStale { return self.waitForPicture(w.key) }
            self.wanted = nil
            self.hooks.toast(ToastRequest(text: ProgressStore.noPicture, style: "err", undo: nil))
        }
    }

    // MARK: The report

    private static func word(_ p: WorkoutDesk.Press) -> String {
        switch p {
        case .button: return "button"
        case .tap(let t), .menu(let t):
            if case .act(let id, _) = t { return "tap " + id.prefix { $0 != ":" } }
            return "tap"
        case .look: return "look"
        case .pick: return "pick"
        case .list: return "list"
        case .numbers: return "numbers"
        case .effort: return "effort"
        case .unfold: return "unfold"
        case .open: return "open"
        case .chosen: return "chosen"
        case .save: return "save"
        case .remove: return "remove"
        case .close: return "close"
        }
    }

    private func note(_ line: String) {
        events.append(line)
        if events.count > 80 { events.removeFirst(events.count - 80) }
        log.info("workout: \(line, privacy: .public)")
    }

    /// For the state report: ids, counts and states.
    func describe() -> [String: Any] {
        var o: [String: Any] = ["size": size?.rawValue ?? NSNull(), "visiting": visiting, "events": events, "outcomes": outcomes, "sheet": desk.sheet?.rawValue ?? NSNull(),
                                "rests": desk.rests(clock()), "buttonRests": desk.buttonRests(clock()), "picture": wanted != nil]
        if let m = desk.model {
            let done = m.lifts.count { $0.state == .done }
            func number(_ key: String?) -> Any { m.lifts.firstIndex { $0.key == key } ?? NSNull() }
            (o["at"], o["shown"], o["looked"]) = (m.at.map { [number($0.lift), $0.set] } ?? NSNull(), number(desk.lift?.key), desk.leadsBack)
            o["model"] = ["rev": m.rev, "boot": m.boot, "state": m.state.rawValue, "done": m.count.done, "of": m.count.of, "lifts": m.lifts.count, "liftsDone": done, "resting": m.rest != nil,
                          "asks": desk.kept.asks(m), "offer": m.offer != nil, "record": m.record != nil, "watch": m.watch != nil, "skipped": m.skipped.count] as [String: Any]
        }
        return o
    }
}
#endif
