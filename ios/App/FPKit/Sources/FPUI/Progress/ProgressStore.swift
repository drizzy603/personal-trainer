#if os(iOS)
import Foundation
import os.log
import FPCore

// The store of a tab drawn from blocks (Progress, build 66; the Log, build 67): the seam between the shell, which hosts and
// hands over the page's models, and the screens, which draw them and send what the owner pressed. As SettingsStore's: nothing here sees PageLink (only the
// outcome its hooks hand back), ShellBridge, the root or the web view, and nothing here works out a figure.

/// The page's newest model of the tab it is for, the pages open over it and what only the glass knows of each screen. One per web view
/// binding.
///
/// - **Models in order** (SettingsStore's rule): within a document only a newer rev replaces the model drawn; a model of
///   another document replaces it whatever its rev.
/// - **What the owner has in front of them stays** (`ProgressKept`, one a screen): the month, a switch's side, a range,
///   the folds, the picks. A new model changes none of it but what it no longer has.
/// - **A page behind the screen is read when it is opened** (the tab's `read`), and comes up with its answer; with none in
///   `pushSeconds` it comes up with what its row is called and fills in. One that cannot be had does not come up, or goes
///   again, with a toast.
/// - **Every page open is read again at a new model**, one read a page at a time: an answer that is no longer the one
///   waited for changes nothing. A page the owner's data no longer has goes; one that cannot be had now stays as it was.
/// - **The place the page asks for** (`route`) is followed once per document and number, while the tab is native.
/// - **The Log's main screen is several**, its places and their days: `glass` says which one is on it. The page hears of
///   every move, and so that a route has been followed (`tellWhere`).
/// - **The Log's forms** (`Log/LogForms.swift`): the one on the glass is `form`, and what is typed into it is the glass' too
///   (`LogKept.drafts`), until it is saved or cancelled.
/// - A key holds the owner's own words after its first colon ("lift:Bench Press"), and so do titles and typed goals: no
///   event, outcome, toast or `describe()` holds more of it than its kind (`word`).
@MainActor
final class ProgressStore: ObservableObject {
    let tab: BlockTab
    private let log: Logger

    /// What the store asks of its host.
    struct Hooks {
        /// An intent for the page, and how it ended (unwired: nothing is linked).
        var ask: (Intent, @escaping (PageLink.Outcome) -> Void) -> Void = { _, done in done(.notLinked) }
        /// A toast of the store's own, shown where the page's forwarded ones are.
        var toast: (ToastRequest) -> Void = { _ in }
        /// The card came up, or went.
        var raised: (Bool) -> Void = { _ in }
        /// A picture for the iPhone's share sheet, and its file's name.
        var share: (Data, String) -> Void = { _, _ in }
        /// Another tab is wanted.
        var tab: (String) -> Void = { _ in }
        /// The Coach's chat is wanted.
        var chat: () -> Void = {}
        /// The button over the tab bar came, went or changed its height (`over`).
        var floated: () -> Void = {}
        /// An intent whose refusal comes with words of the page's: the outcome, and the page's whole answer where it gave one.
        var said: (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void = { _, done in done(.notLinked, nil) }
        /// The Log's form came up, became another or went (`form`). True: it went by the owner's own hand, and what it
        /// covered is under the finger again.
        var formed: (Bool) -> Void = { _ in }
    }

    /// A page that is open.
    struct Opened: Equatable {
        /// What it is read by.
        let key: String
        /// The page's own, or until its answer what the row that opened it is called.
        var title: String
        /// nil until its answer.
        var page: ProgressPage?
        var kept = ProgressKept()
    }

    /// Where a screen is to scroll: `at` nil is its top, else a block's id.
    struct Place: Equatable {
        let seq: Int
        let page: String?
        let at: String?
        let animated: Bool
        /// Only as far as it takes to have its top in sight.
        var near = false
    }

    /// The page's newest model (nil before the first).
    @Published private(set) var model: (any BlockTabModel)?
    /// The pages pushed over the main screen, outermost first.
    @Published private(set) var pages: [Opened] = []
    /// The page that lies over the screen on top as a card (a day).
    @Published private(set) var card: Opened?
    /// Counts the cards that came up over the screen: each is drawn anew, its height and its place, whatever is left of the
    /// one before.
    private(set) var cards = 0
    /// What only the glass knows of the main screen.
    @Published private(set) var kept = ProgressKept()
    /// The same of the Log, which has a main screen for each of its places and days, and which of them is on the glass.
    @Published var glass = LogKept()
    /// The Log's form on the glass, and what the store keeps for its forms beside it.
    @Published var form: LogFormUp?
    var forms = LogFormsKept()
    @Published private(set) var place: Place?
    /// The programme's pages among those that are pushed (build 69): each is read by a store of its own.
    let programme = ProgrammeShelf()
    /// The tab is in front.
    private var front = false
    var hooks = Hooks()
    weak var stage: (any TabStage)?

    /// How long a press waits for the page's answer before the screen comes up without it.
    var pushSeconds: TimeInterval = 0.15

    /// Pages asked for that are not open yet: a press, or a route.
    private struct Opening {
        let seq: Int
        /// Every page that is to be open then, outermost first.
        var path: [String]
        let at: String?
        /// The owner pressed for it: it slides in, and says so when it cannot be had.
        let pressed: Bool
        /// The Log's: the place and the day the page asks for under them.
        let route: LogModel.Route?
        /// Those that were not open: what is known of each, and which of them have no answer yet.
        var new: [String: Opened]
        var waits: Set<String>
    }
    private var opening: Opening?

    /// The reads that are out, by key. `again`: a newer model came meanwhile.
    private struct Read {
        let seq: Int
        var again = false
    }
    private var reads: [String: Read] = [:]

    /// What was sent for a press and is not settled, by the act's id; one of the page's screens or a picture by its own
    /// word. Until then the same press again is nothing: the page's word is the next model, or `settleSeconds`.
    private struct Out {
        let seq: Int
        var answered = false
    }
    private var out: [String: Out] = [:]
    static let screen = "a screen"
    private static let picture = "a picture"
    /// A screen of the page's was asked for and has not come yet.
    var screenOut: Bool { out[Self.screen] != nil }
    var settleSeconds: TimeInterval = 1.5
    /// A goal typed again while its last text was on its way.
    private var again: [String: String] = [:]
    /// The picture asked for, from the page's word that it draws it until the share sheet has it.
    private struct Wanted {
        let picture: ProgressModel.Picture
        /// Its number: a timer or a read begun for an earlier one is ignored.
        let seq: Int
        /// One of the page's screens was up since it was asked for, and its log may have been corrected there: it is asked
        /// for anew, however far it was.
        var old = false
        /// It was ready, and is read: once.
        var read = false
        /// It came while the owner was elsewhere, with its file's name.
        var held: (png: Data, name: String)?
    }
    private var wanted: Wanted?
    /// The page gives a picture up after ten seconds on screen, and says so itself.
    var drawSeconds: TimeInterval = 15
    /// How long after a `busy` the picture is asked for once more: the page's own rest after a drawing is 0.9 s.
    var againSeconds: TimeInterval = 1
    /// The app is in the background, or not yet in use again.
    private var away = false
    /// One of the page's sheets is over the tab, or the app was left: the share sheet waits for the end of it, and the time
    /// a picture has stands still.
    private var covered: Bool { visiting || away }
    /// The two days picked are on the page's screen now.
    private var comparing = false
    /// Where the page last heard the glass is, by document; and that a route waits to hear it has been followed.
    private var heard: (boot: String, at: Intent)?
    private var owesPlace = false
    /// The last press on what a screen of the Log draws, and when that press, or what came of it, last changed what can be
    /// pressed. For `restSeconds` nothing else is pressed: the second of two quick taps would hit what came under it.
    private var pressed: (tap: ProgressTap, at: Date)?
    private var changedAt: Date?
    /// The notice whose button was pressed last has other words now (two of one kind share an id): the same press again would
    /// be for the one that came.
    private var renewed = false
    var restSeconds: TimeInterval = 0.35
    /// How far the button over the tab bar reaches above it, on the screens that have one (nil: the main one).
    private var floats: [String?: CGFloat] = [:]
    /// The tab is native: until then the page answers no read.
    private(set) var up = false

    /// A page that went, as it last was: it is drawn so until it has slid away.
    private var gone: [String: Opened] = [:]
    /// The last place followed, by document.
    var followed: (boot: String, n: Int)?
    /// One of the page's own sheets is up over the tab (`visit`).
    private(set) var visiting = false
    private var seq = 0
    /// Bumped by `tearDown`: an answer to an intent sent before it is ignored.
    private var era = 0
    /// What was left out of the models and pages so far, each said once.
    private var saidOut: Set<String> = []

    /// What happened, for the log and the probe (the last 80 lines).
    private(set) var events: [String] = []
    /// The last outcome of each intent sent, by intent name.
    private(set) var outcomes: [String: String] = [:]
    /// The toasts the store asked for, the last 20.
    private(set) var toasts: [String] = []

    init(tab: BlockTab = .progress) {
        self.tab = tab
        log = Logger(subsystem: "app.kt.trainer", category: tab.id)
        programme.ask = { [weak self] intent, done in self?.hooks.said(intent, done) ?? done(.notLinked, nil) }
        programme.toast = { [weak self] t in self?.hooks.toast(t) }
        programme.leave = { [weak self] key in self?.close(key) }
        programme.push = { [weak self] key, from in self?.open(key, on: from) }
        programme.titled = { [weak self] in self?.stage?.modelChanged() }
        programme.look = { [weak self] in self?.model }
        programme.floated = { [weak self] in self?.hooks.floated() }
    }

    // MARK: Models

    /// A model the link accepted. Within a document only a newer rev replaces the one drawn (false: stale, ignored); a
    /// model of another document replaces it whatever its rev.
    @discardableResult
    func apply(_ m: any BlockTabModel) -> Bool {
        if let cur = model, cur.boot == m.boot, m.rev <= cur.rev {
            note("model rev \(m.rev) ignored: not newer than rev \(cur.rev)")
            return false
        }
        let was = blocks
        model = m
        if let m = m as? LogModel { glass.settle(m) } else { kept.settle(m.blocks) }
        if blocks != was { changed(from: was, to: blocks) }
        note("model rev \(m.rev)")
        said(m.skipped)
        for (id, o) in out where o.answered && id != Self.screen { out[id] = nil }
        stage?.modelChanged()
        programme.model(boot: m.boot, logs: m.logs)
        if let p = m.picture, isWaitedFor(p) {
            if !p.ready { wanted = nil } else { stepPicture() }
        }
        if up { catchUp(m) }
        return true
    }

    /// The tab turned native, or is the page's own again. The pages open stay for the next time and are read anew then.
    func native(_ on: Bool) {
        guard on != up else { return }
        up = on
        if !on {
            dropPicture()
            putFormAway()
        }
        heard = nil
        if on, let model { catchUp(model) } else { forgetReads() }
        programme.stands(path, glass: up && front)
    }

    /// The tab came in front, or another one did.
    func inFront(_ on: Bool) {
        front = on
        programme.stands(path, glass: up && front)
    }

    /// The programme is the page's own again: none of its pages stays on the stack.
    func programmeOff() { set(pages.prefix { !ProgrammeShelf.holds($0.key) } + [card].compactMap { $0 }, animated: true) }

    /// The place a model asks for, and every page that is or stays open read again. One that a route has just asked for is
    /// on its way, and one the route closes is not asked for any more.
    private func catchUp(_ m: any BlockTabModel) {
        let out = Set(reads.keys)
        follow(m)
        for key in opening?.path ?? open where now(key) != nil || out.contains(key) { read(key) }
        if opening == nil { tellWhere() }
    }

    /// The place the page asks for, once per document and number.
    private func follow(_ m: any BlockTabModel) {
        guard let r = m.pageRoute else { return }
        if let f = followed, f.boot == m.boot, r.n <= f.n { return }
        followed = (m.boot, r.n)
        owesPlace = true
        note("route \(r.n): \(Self.word(r.path))\(r.at.map { " at " + $0 } ?? "")")
        // a day alone while a card is up is the card's next one (its log was moved there): the pages under it stay
        let next = card != nil && r.path.count == 1 && Self.isDay(r.path[0]) ? pages.map(\.key) + r.path : r.path
        start(next, at: r.at, pressed: false, route: (m as? LogModel)?.route)
    }

    /// The page's document went (a reload, a WebContent restart). `keep` (the tab is native): the model and the pages open
    /// stay drawn until the next document's, whose first model reads the pages again.
    func documentGone(keep: Bool) {
        if opening?.pressed == true { toast(Self.notOpened) }
        forgetReads()
        wanted = nil
        note(keep ? "the page's document went: its model stays drawn" : "the page's document went: its model goes with it")
        if !keep { clear() }
    }

    /// The next document took the tab over.
    func linked() {}

    /// The binding is going: the model and the open pages go with it, and an answer still on its way is ignored.
    func tearDown() {
        era += 1
        forgetReads()
        wanted = nil
        (out, again) = ([:], [:])
        clear()
        glass = LogKept()
        forms = LogFormsKept()
        note("torn down")
    }

    private func clear() {
        putFormAway()
        kept = ProgressKept()
        place = nil
        model = nil
        set([], animated: false)
        gone = [:]
        stage?.modelChanged()
    }

    // MARK: What a screen draws

    /// The main screen's blocks and title: the Log's by the place and the day on the glass.
    var blocks: [ProgressBlock] { (model as? LogModel).map { glass.page(in: $0).blocks } ?? model?.blocks ?? [] }
    var title: String? { (model as? LogModel).map { glass.page(in: $0).title } ?? model?.title }

    /// A page to draw: the open one, or, while it slides away, the one that went.
    func opened(_ key: String) -> Opened? { now(key) ?? gone[key] }

    /// The page of this key, if it is open.
    private func now(_ key: String) -> Opened? { card?.key == key ? card : pages.first { $0.key == key } }

    private func change(_ key: String, _ body: (inout Opened) -> Void) {
        if let i = pages.firstIndex(where: { $0.key == key }) { body(&pages[i]) } else if card?.key == key { body(&card!) }
    }

    /// What only the glass knows of a screen (nil: the main one).
    func kept(on page: String?) -> ProgressKept {
        guard let page else { return (model as? LogModel).map { glass.pages[glass.name(in: $0)] ?? ProgressKept() } ?? kept }
        return opened(page)?.kept ?? ProgressKept()
    }

    func keep(_ k: ProgressKept, on page: String?) {
        guard let page else {
            if let m = model as? LogModel { return glass.pages[glass.name(in: m)] = k }
            let picking = kept.picks == nil && k.picks != nil
            kept = k
            // the days to pick from, and the words that ask for them, may be above what is on screen
            if picking, let month = model?.blocks.first(where: { if case .month = $0 { return true } else { return false } }) {
                go(to: month.id, on: nil, animated: true, near: true)
            }
            return
        }
        change(page) { $0.kept = k }
    }

    /// The Log's screen folded something, or came to rest.
    func keep(_ k: LogKept) { glass = k }

    /// A screen's button over the tab bar is this high above it (0: it has none).
    func floated(_ height: CGFloat, on page: String?) {
        guard floats[page] ?? 0 != height else { return }
        floats[page] = height > 0 ? height : nil
        hooks.floated()
    }

    /// What of the screen on top stands over the tab bar.
    var over: CGFloat { card == nil ? floats[pages.last?.key] ?? 0 : 0 }

    // MARK: Presses

    /// What the views of a screen tell.
    func actions(on page: String?) -> ProgressActions {
        var a = ProgressActions()
        a.press = { [weak self] tap in self?.press(tap, on: page) }
        a.goal = { [weak self] act, text in self?.goal(act, text) }
        a.move = { [weak self] act, day in self?.press(.act(act, value: day.iso), on: page) }
        a.remove = { [weak self] act in self?.press(.act(act, value: nil), on: page) }
        a.compare = { [weak self] x, y in self?.press(.open(Self.compare, args: .object(["a": .string(x.iso), "b": .string(y.iso)])), on: page) }
        a.say = { [weak self] text in self?.hooks.toast(ToastRequest(text: text, style: nil, undo: nil)) }
        return a
    }

    private static let compare = "compare"

    /// Something was pressed on a screen (nil: the main one).
    func press(_ tap: ProgressTap, on page: String?) {
        // a finger that was on the list when the page's sheet came up lifts on its row all the same
        guard !visiting, out[Self.screen] == nil else { return note("press: one of the page's screens is up, or on its way") }
        if tab.at != nil {
            if let changedAt, let pressed, tap != pressed.tap || renewed, Date().timeIntervalSince(changedAt) < restSeconds {
                return note("press: what was under the finger has just changed")
            }
            (pressed, changedAt, renewed) = ((tap, Date()), nil, false)
        }
        perform(tap, on: page)
    }

    /// What a press does, once it counts.
    func perform(_ tap: ProgressTap, on page: String?) {
        switch tap {
        case .page(let key): open(key, on: page)
        case .act(let id, let value): send(tab.act(id, value), as: id)
        case .open(let id, let args):
            comparing = id == Self.compare
            send(tab.open(id, args?.object?.compactMapValues(\.string)), as: Self.screen, of: id) { [weak self] outcome in
                guard let self else { return }
                if !outcome.isDone { self.comparing = false }
                // anything else the page has said itself
                if outcome.isStale { self.toast(Self.notOpened) }
            }
        case .share(let what, let key):
            // the newest one is the one waited for; while the page draws another it refuses this one itself (`busy`)
            send(tab.share(what.rawValue, key), as: Self.picture, of: what.rawValue) { [weak self] outcome in
                guard let self else { return }
                if outcome.isDone { self.waitFor(ProgressModel.Picture(what: what, key: key, ready: false)) }
                if outcome.isStale { self.toast(Self.noPicture) }
            }
        case .tab(let id): hooks.tab(id)
        case .chat: hooks.chat()
        case .day, .place: move(tap, on: page)
        case .form(let key): openForm(key, pressed: true)
        }
    }

    /// A day or a place was pressed above the main screen's blocks, where quick taps on one after the other each count.
    func head(_ tap: ProgressTap) {
        guard !visiting, out[Self.screen] == nil else { return note("press: one of the page's screens is up, or on its way") }
        move(tap, on: nil)
    }

    /// To a day or a place of the Log's main screen, from there or from a page over it, which closes.
    private func move(_ tap: ProgressTap, on page: String?) {
        guard let m = model as? LogModel, opening == nil, page == open.last else { return note("press: no way to it from here") }
        var next = glass
        switch tap {
        case .place(let id): next.go(id, in: m)
        case .day(let id):
            if !next.turn(id, in: m), let p = m.places.first(where: { $0.page(id) != nil }) {
                next.go(p.id, in: m)
                next.turn(id, in: m)
            }
        default: return
        }
        glass = next
        if !open.isEmpty { set([], animated: true) }
        moved()
    }

    /// Another page of the Log's main screen is on the glass.
    private func moved() {
        changed()
        stage?.modelChanged()
        tellWhere()
    }

    func changed() { if let pressed, Date().timeIntervalSince(pressed.at) < restSeconds { changedAt = Date() } }

    /// The blocks of a screen are others now. A notice that stands where the one just pressed stood, under its id, is
    /// something new under the finger too.
    private func changed(from was: [ProgressBlock], to now: [ProgressBlock]) {
        changed()
        guard changedAt != nil, case .act(let act, _) = pressed?.tap, act.hasPrefix("notice:") else { return }
        let id = String(act.dropFirst(7).prefix { $0 != "." })
        func notice(_ blocks: [ProgressBlock]) -> ProgressNotices.Notice? {
            for case .notice(let b) in blocks { if let n = b.notices.first(where: { $0.id == id }) { return n } }
            return nil
        }
        if let next = notice(now), next != notice(was) { renewed = true }
    }

    /// Tells the page where the glass is: the place, the day, the pages over it. Once for each move and each document, and
    /// after a route in any case: until then it goes with every model.
    func tellWhere() {
        guard up, let at = tab.at, let m = model as? LogModel else { return }
        let page = glass.page(in: m).key
        let intent = at(glass.place(in: m).id, ProgressDay(page) == nil ? nil : page, open.isEmpty ? nil : open, form?.key)
        guard owesPlace || heard?.boot != m.boot || heard?.at != intent else { return }
        owesPlace = false
        heard = (m.boot, intent)
        ask(intent, of: glass.place(in: m).id) { [weak self] outcome in
            // it may not have heard: it is told again at the next move or model
            if let self, !outcome.isDone, self.heard?.at == intent { self.heard = nil }
        }
    }

    /// A goal's field was left with another text: it goes to the page whatever is on screen by then. What was typed stands in
    /// the row until the page has said what is saved now, in a model, or with none when that has not changed.
    private func goal(_ act: String, _ text: String) {
        if out[act]?.answered == false { return again[act] = text }
        out[act] = nil
        send(tab.act(act, text), as: act) { [weak self] outcome in
            guard let self else { return }
            if let next = self.again.removeValue(forKey: act) {
                self.out[act] = nil
                return self.goal(act, next)
            }
            guard outcome.isDone, let n = self.out[act]?.seq else { return self.untype(act) }
            DispatchQueue.main.asyncAfter(deadline: .now() + self.typedSeconds) { [weak self] in
                if let self, (self.out[act]?.seq ?? n) == n { self.untype(act) }
            }
        }
    }

    /// How long a goal that was taken stands as it was typed when no model follows: the next one is a task of the page's away.
    var typedSeconds: TimeInterval = 0.4

    private func untype(_ act: String) {
        func rows(_ blocks: [ProgressBlock]) -> [String] {
            blocks.flatMap { b -> [ProgressRow] in if case .rows(let r) = b { return r.rows } else { return [] } }
                .compactMap { if case .goal(let g) = $0, g.act == act { return g.id } else { return nil } }
        }
        for id in rows(model?.blocks ?? []) where kept.typed[id] != nil { kept.typed[id] = nil }
        for p in pages { for id in rows(p.page?.blocks ?? []) where p.kept.typed[id] != nil { change(p.key) { $0.kept.typed[id] = nil } } }
    }

    /// Sends what a press asks for, once until it is settled.
    func send(_ intent: Intent, as name: String, of key: String? = nil, then: @escaping (PageLink.Outcome) -> Void = { _ in }) {
        guard out[name] == nil else { return note("\(intent.name) \(Self.word(key ?? name)): one is out") }
        seq += 1
        let n = seq
        out[name] = Out(seq: n)
        ask(intent, of: key ?? name) { [weak self] outcome in
            guard let self, self.out[name]?.seq == n else { return }
            if outcome.isDone {
                self.out[name]?.answered = true
                DispatchQueue.main.asyncAfter(deadline: .now() + self.settleSeconds) { [weak self] in
                    if self?.out[name]?.seq == n { self?.out[name] = nil }
                }
            } else {
                // refused: the page has said why itself, where there was something to say
                self.out[name] = nil
                if !outcome.isRefusal { self.toast(SettingsStore.notThrough) }
            }
            then(outcome)
        }
    }

    // MARK: The picture

    static let noPicture = "Could not make the picture"

    /// The page has not answered the last Share yet.
    private var asking: Bool { out[Self.picture]?.answered == false }

    /// No picture is waited for any more, nor the page's answer to a Share.
    private func dropPicture() {
        wanted = nil
        out[Self.picture] = nil
    }

    /// The page draws it: its models say when it is there.
    private func waitFor(_ p: ProgressModel.Picture, old: Bool = false) {
        seq += 1
        let n = seq
        wanted = Wanted(picture: p, seq: n, old: old)
        DispatchQueue.main.asyncAfter(deadline: .now() + drawSeconds) { [weak self] in
            // covered: it is waited for anew at the end of that
            guard let self, let w = self.wanted, w.seq == n, !w.read, !self.covered else { return }
            self.note("no picture came")
            self.wanted = nil
        }
    }

    private func isWaitedFor(_ p: ProgressModel.Picture) -> Bool {
        guard let w = wanted, !w.read else { return false }
        return p.what == w.picture.what && p.key == w.picture.key
    }

    /// On with the picture from where it stands, unless something is over the tab: that is waited for.
    private func stepPicture() {
        guard !covered, let w = wanted else { return }
        if w.old { return askAnew(w) }
        if let (png, name) = w.held {
            wanted = nil
            return hooks.share(png, name)
        }
        guard !w.read else { return }
        // with a Share on its way the page lets go of the one that is ready
        if let p = model?.picture, isWaitedFor(p), p.ready, !asking { fetch(w) } else { waitFor(w.picture) }
    }

    /// It is ready: read it, once, and hand it to the share sheet.
    private func fetch(_ w: Wanted) {
        wanted?.read = true
        let what = w.picture.what.rawValue
        ask(tab.read("picture", what + ":" + w.picture.key), of: what) { [weak self] outcome in
            guard let self, self.up, self.wanted?.seq == w.seq else { return }
            if case .answered(.done(let reply)) = outcome, let png = reply.value["png"]?.string.flatMap({ Data(base64Encoded: $0) }), !png.isEmpty {
                self.wanted?.held = (png, reply.value["name"]?.string ?? "\(self.tab.id).png")
                return self.stepPicture()
            }
            self.note("the picture: \(outcome.word)")
            // none is ready: the last model spoke of one that is gone, and the next will say when this one is there
            if outcome.isStale { return self.waitFor(w.picture, old: self.wanted?.old == true) }
            self.wanted = nil
            self.toast(Self.noPicture)
        }
    }

    /// The same picture again, of its log as it stands now. `onceMore`: a page that was busy may have been resting after the
    /// last one, with none under way that a model would tell of.
    private func askAnew(_ w: Wanted, onceMore: Bool = true) {
        guard !asking else { return }
        out[Self.picture] = nil
        let p = w.picture
        note("the picture: asked for anew")
        send(tab.share(p.what.rawValue, p.key), as: Self.picture, of: p.what.rawValue) { [weak self] outcome in
            guard let self, self.wanted?.seq == w.seq else { return }
            if outcome.isDone { return self.waitFor(p) }
            guard outcome.isBusy else { return self.wanted = nil }
            // the page is still at the one from before, and is asked again after it
            self.waitFor(p, old: true)
            guard onceMore else { return }
            let n = self.seq
            DispatchQueue.main.asyncAfter(deadline: .now() + self.againSeconds) { [weak self] in
                guard let self, !self.covered, let w = self.wanted, w.seq == n else { return }
                self.askAnew(w, onceMore: false)
            }
        }
    }

    // MARK: Pages

    /// Everything open, the card last.
    private var open: [String] { pages.map(\.key) + [card].compactMap { $0?.key } }

    /// Opens a page from the screen `page`: over it, or, when it is open under it, back to it.
    private func open(_ key: String, on page: String?) {
        // the screen it was pressed on may be on its way out, or another page on its way in
        guard opening == nil, page == open.last else { return note("press \(Self.word(key)): another move is under way") }
        // over the card nothing is opened: a neighbour or a page takes its place
        let under = pages.map(\.key)
        start(under.firstIndex(of: key).map { Array(under[...$0]) } ?? under + [key], at: nil, pressed: true)
    }

    /// Reads what is not open yet of `path` and goes there: with the answers, or after `pushSeconds` without them.
    private func start(_ path: [String], at: String?, pressed: Bool, route: LogModel.Route? = nil) {
        seq += 1
        let n = seq
        var new: [String: Opened] = [:]
        for key in path where now(key) == nil { new[key] = Opened(key: key, title: title(for: key)) }
        // a page of the programme's comes up at once and is read by its own store
        let waits = Set(new.keys.filter { !ProgrammeShelf.holds($0) })
        opening = Opening(seq: n, path: path, at: at, pressed: pressed, route: route, new: new, waits: waits)
        guard !waits.isEmpty else { return land() }
        for key in path where waits.contains(key) && opening?.seq == n && reads[key] == nil { read(key) }
        guard opening?.seq == n else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + pushSeconds) { [weak self] in
            guard let self, self.opening?.seq == n else { return }
            self.note("no answer in time: \(Self.word(self.opening?.path ?? [])) without it")
            self.land()
        }
    }

    /// The pages asked for come up.
    private func land() {
        guard let o = opening else { return }
        opening = nil
        if let r = o.route, let id = r.place, let m = model as? LogModel {
            var next = glass
            next.go(id, in: m)
            // a day the week no longer has is today
            if r.day.map({ next.turn($0, in: m) }) != true { next.turn(next.place(in: m).first, in: m) }
            glass = next
            stage?.modelChanged()
        }
        set(o.path.compactMap { now($0) ?? o.new[$0] }, animated: o.pressed)
        if !o.pressed, card == nil { go(to: o.at, on: path.last, animated: false) }
        if let key = o.route?.form { openForm(key, pressed: false) }
        tellWhere()
    }

    /// What a page is called before its answer: a day by its date, any other by the row that opens it.
    private func title(for key: String) -> String {
        if let day = Self.day(key) { return day.words(today: model?.today) }
        let screens = [open.last.flatMap { now($0)?.page?.blocks } ?? [], blocks]
        for block in screens.joined() {
            if case .exercises(let b) = block, let r = b.rows.first(where: { $0.tap == .page(key) }) { return r.title }
            guard case .rows(let block) = block else { continue }
            for row in block.rows {
                switch row {
                case .plain(let r) where r.tap == .page(key): return r.title
                case .lift(let r) where r.tap == .page(key): return r.title
                default: break
                }
            }
        }
        return ""
    }

    private static func isDay(_ key: String) -> Bool { key.hasPrefix("day:") }
    /// The pages that are cards, before their answer says so.
    private static func isCard(_ key: String) -> Bool { isDay(key) || key.hasPrefix("move:") }
    private static func day(_ key: String) -> ProgressDay? { isDay(key) ? ProgressDay(String(key.dropFirst(4))) : nil }

    /// The pages open are these: the last one as the card when it is one. The stack follows, unless it went first.
    private func set(_ next: [Opened], animated: Bool, tell: Bool = true) {
        let was = path, day = card?.key, all = open
        for p in pages where !next.contains(where: { $0.key == p.key }) { gone[p.key] = p }
        if let last = next.last, last.page?.card ?? Self.isCard(last.key) {
            (pages, card) = (next.dropLast(), last)
        } else {
            (pages, card) = (next, nil)
        }
        if day == nil, card != nil { cards += 1 }
        programme.stands(path, glass: up && front)
        if tell, path != was { stage?.pathChanged(animated: animated) }
        if pages.isEmpty, let key = card?.key, key != day, let iso = Self.day(key) { kept.show(iso, in: model?.blocks ?? []) }
        if (day == nil) != (card == nil) { hooks.raised(card != nil) }
        guard tab.at != nil, open != all else { return }
        changed()
        hooks.floated()
        tellWhere()
    }

    /// The card goes: at its cross, by a drag, at the dimmed list, by VoiceOver's escape, or with the tab.
    func closeCard() {
        guard card != nil else { return }
        opening = nil
        set(pages, animated: true)
    }

    /// A page goes, wherever it stands; those over it with it, but for the card, which lies over whatever is there.
    private func close(_ key: String) {
        note("\(Self.word(key)) closes")
        let left = pages.prefix { $0.key != key } + [card].compactMap { $0?.key == key ? nil : $0 }
        set(Array(left), animated: true)
    }

    /// Reads a page; while a read of it is out, once more after its answer.
    private func read(_ key: String) {
        guard !ProgrammeShelf.holds(key) else { return }
        guard reads[key] == nil else { return reads[key]!.again = true }
        seq += 1
        let n = seq
        reads[key] = Read(seq: n)
        ask(tab.read("page", key), of: key) { [weak self] outcome in self?.answered(key, n, outcome) }
    }

    /// A read on its way, a page on its way in: neither is waited for any more.
    private func forgetReads() {
        reads = [:]
        opening = nil
    }

    private func answered(_ key: String, _ n: Int, _ outcome: PageLink.Outcome) {
        guard let r = reads[key], r.seq == n else { return note("\(Self.word(key)): an answer nobody waits for") }
        reads[key] = nil
        let waited = opening?.waits.contains(key) == true
        guard waited || now(key) != nil else { return }
        if case .answered(.done(let reply)) = outcome {
            do {
                filled(key, try ProgressPage(answer: reply.value), waited: waited)
            } catch {
                missed(key, "\(error)", gone: false, waited: waited)
            }
        } else if !r.again {
            missed(key, outcome.word, gone: outcome.isStale, waited: waited)
        }
        // what came is older than the newest model, or says nothing of it
        if r.again, opening?.waits.contains(key) == true || now(key) != nil { read(key) }
    }

    /// A page's answer.
    private func filled(_ key: String, _ p: ProgressPage, waited: Bool) {
        said(p.skipped)
        func fill(_ o: inout Opened) {
            if !p.title.isEmpty { o.title = p.title }
            o.page = p
            o.kept.settle(p.blocks)
        }
        if waited {
            fill(&opening!.new[key]!)
            opening!.waits.remove(key)
            if opening!.waits.isEmpty { land() }
        } else {
            let was = now(key)?.page?.blocks
            change(key, fill)
            if let was, was != p.blocks { changed(from: was, to: p.blocks) }
            // the answer says whether it is a card
            if open.last == key { set(pages + [card].compactMap { $0 }, animated: false) }
            stage?.modelChanged()
        }
    }

    /// A page that cannot be had. `gone`: the owner's data no longer has it.
    private func missed(_ key: String, _ why: String, gone: Bool, waited: Bool) {
        note("\(Self.word(key)): \(why)")
        if waited {
            guard let o = opening else { return }
            if o.pressed {
                opening = nil
                return toast(Self.notOpened)
            }
            // a route goes as far as there are pages
            opening!.path = Array(o.path.prefix { $0 != key })
            opening!.waits.formIntersection(opening!.path)
            if opening!.waits.isEmpty { land() }
        } else if now(key)?.page == nil {
            close(key)
            toast(Self.notOpened)
        } else if gone {
            close(key)
        }
    }

    func ask(_ intent: Intent, of key: String, then: @escaping (PageLink.Outcome) -> Void) {
        ask(intent, of: key, by: { [hooks] intent, done in hooks.ask(intent) { done($0, nil) } }) { outcome, _ in then(outcome) }
    }

    /// The same for an intent whose refusal comes with words of the page's (`Hooks.said`).
    func ask(_ intent: Intent, of key: String, words then: @escaping (PageLink.Outcome, IntentReply?) -> Void) {
        ask(intent, of: key, by: hooks.said, then)
    }

    private func ask(_ intent: Intent, of key: String, by way: (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void,
                     _ then: @escaping (PageLink.Outcome, IntentReply?) -> Void) {
        let name = intent.name, era = self.era
        note("\(name) \(Self.word(key)) sent")
        way(intent) { [weak self] outcome, said in
            guard let self else { return }
            guard era == self.era else { return self.note("\(name): answered after the store was torn down, ignored") }
            self.outcomes[name] = outcome.word
            then(outcome, said)
        }
    }

    static let notOpened = "Could not open it"

    // MARK: Moving

    /// The tab was tapped while it was already selected: the card closes, else back to the main screen, else to its
    /// top, the Log's to today's.
    func retap() {
        opening = nil
        if card != nil { return closeCard() }
        if !pages.isEmpty { return set([], animated: true) }
        if let m = model as? LogModel {
            glass.home(in: m)
            moved()
        }
        go(to: nil, on: nil, animated: true)
    }

    private func go(to at: String?, on page: String?, animated: Bool, near: Bool = false) {
        seq += 1
        place = Place(seq: seq, page: page, at: at, animated: animated, near: near)
    }

    /// A screen has scrolled where it was asked to.
    func placed(_ p: Place) {
        if place == p { place = nil }
    }

    // MARK: Leaving

    /// The tab, or its native half, was left: a page that was on its way in does not come up behind the owner's back.
    func left() {
        opening = nil
        // the page has let go of the picture with its tab
        dropPicture()
        putFormAway()
        stage?.endEditing()
    }

    /// The page has the tab again. The Log's next time begins on today's page of its place, at its top, with nothing over it.
    func takenBack() {
        guard let m = model as? LogModel else { return }
        opening = nil
        putFormAway()
        set([], animated: false)
        glass.turn(glass.place(in: m).first, in: m)
        stage?.modelChanged()
    }

    /// The app went to the background: as at a tab left, but the page still has the picture.
    func appLeft() {
        away = true
        opening = nil
        stage?.endEditing()
    }

    /// The app is in use again.
    func appBack() {
        guard away else { return }
        away = false
        stepPicture()
    }

    /// A visit to one of the page's own sheets began (the page is on screen: no field keeps the keys) or ended.
    func visit(_ on: Bool) {
        visiting = on
        out[Self.screen] = nil
        guard on else {
            if comparing { kept.picks = nil }
            comparing = false
            // what the sheet has changed is in the next model; what is open is read whether or not one comes
            if up { open.forEach(read) }
            programme.visit(false)
            wanted?.old = true
            formVisit(false)
            return stepPicture()
        }
        opening = nil
        programme.visit(true)
        formVisit(true)
        stage?.endEditing()
    }

    // MARK: Helpers

    /// A key's kind, or a path's: what may be logged of it.
    static func word(_ key: String) -> String { key.prefix { $0 != ":" }.prefix(24).description }
    static func word(_ path: [String]) -> String { path.isEmpty ? "the main screen" : path.map(word).joined(separator: " > ") }

    func said(_ out: [String]) {
        for line in out where saidOut.count < 200 && saidOut.insert(line).inserted { note("left out: \(line)") }
    }

    func toast(_ text: String) {
        toasts.append(text)
        if toasts.count > 20 { toasts.removeFirst(toasts.count - 20) }
        hooks.toast(ToastRequest(text: text, style: "err", undo: nil))
    }

    func note(_ line: String) {
        events.append(line)
        if events.count > 80 { events.removeFirst(events.count - 80) }
        log.info("\(self.tab.id, privacy: .public): \(line, privacy: .public)")
    }

    /// What the probe reports: kinds, counts and states, never a figure, a name or a word of the owner's.
    func describe() -> [String: Any] {
        func screen(_ blocks: [ProgressBlock], _ k: ProgressKept) -> [String: Any] {
            var o: [String: Any] = ["blocks": blocks.map(\.kind), "months": k.months, "tabs": k.tabs, "ranges": k.ranges, "folds": k.open.count, "typed": k.typed.count]
            if let picks = k.picks { o["picks"] = picks.count }
            if let ask = k.ask {
                if case .move = ask { o["ask"] = "move" } else { o["ask"] = "remove" }
            }
            return o
        }
        func page(_ p: Opened) -> [String: Any] {
            screen(p.page?.blocks ?? [], p.kept).merging(["kind": Self.word(p.key), "read": p.page != nil]) { a, _ in a }
        }
        return [
            "rev": model?.rev ?? NSNull(), "boot": model?.boot ?? NSNull(), "main": screen(blocks, kept(on: nil)).merging(describeGlass()) { a, _ in a },
            "pages": pages.map(page),
            "card": card.map(page) ?? NSNull(), "form": describeForm(), "opening": opening.map { $0.path.map(Self.word) } ?? NSNull(), "reads": reads.count, "visiting": visiting,
            "out": out.keys.map(Self.word).sorted(), "drawing": wanted?.picture.what.rawValue ?? NSNull(),
            "outcomes": outcomes, "toasts": toasts, "events": Array(events.suffix(40)), "programme": programme.describe(),
        ]
    }
}

extension ProgressStore {
    /// Which of the Log's main screens is on the glass, for a report: a sport of the owner's by its kind, a day only as today's
    /// or another. Nothing for any other tab.
    func describeGlass() -> [String: Any] {
        guard let m = model as? LogModel else { return [:] }
        let p = glass.place(in: m)
        return ["place": Self.word(p.id), "day": p.strip == nil ? "none" : glass.page(in: m).key == p.first ? "today" : "another"]
    }
}

extension ProgressStore: TabPages {
    var look: (any NativeTabModel)? { model }
    /// The pages pushed: the card is no screen of the stack, it lies over whatever is on top (`ProgressDeck`).
    var path: [String] { pages.map(\.key) }

    func stackIs(_ now: [String]) {
        guard now != path else { return }
        opening = nil
        note("back to \(Self.word(now))")
        set(pages.filter { now.contains($0.key) }, animated: false, tell: false)
    }

    func landed() { gone = [:] }
}

extension PageLink.Outcome {
    /// The page's word for something its data no longer has.
    var isStale: Bool {
        if case .answered(.refused("stale")) = self { return true }
        return false
    }
    var isBusy: Bool { if case .answered(.refused("busy")) = self { return true } else { return false } }
    var isRefusal: Bool { if case .answered(.refused) = self { return true } else { return false } }
    var isDone: Bool { if case .answered(.done) = self { return true } else { return false } }
}
#endif
