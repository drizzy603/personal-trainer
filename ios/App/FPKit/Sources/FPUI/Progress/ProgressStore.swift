#if os(iOS)
import Foundation
import os.log
import FPCore

// The native Progress' store (build 66): the seam between the shell, which hosts and hands over the page's models, and the
// screens, which draw them and send what the owner pressed. As SettingsStore's: nothing here sees PageLink (only the
// outcome its hooks hand back), ShellBridge, the root or the web view, and nothing here works out a figure.

/// The page's newest ProgressModel, the pages open over it and what only the glass knows of each screen. One per web view
/// binding.
///
/// - **Models in order** (SettingsStore's rule): within a document only a newer rev replaces the model drawn; a model of
///   another document replaces it whatever its rev.
/// - **What the owner has in front of them stays** (`ProgressKept`, one a screen): the month, a switch's side, a range,
///   the folds, the picks. A new model changes none of it but what it no longer has.
/// - **A page behind the screen is read when it is opened** (`progress.read`), and comes up with its answer; with none in
///   `pushSeconds` it comes up with what its row is called and fills in. One that cannot be had does not come up, or goes
///   again, with a toast.
/// - **Every page open is read again at a new model**, one read a page at a time: an answer that is no longer the one
///   waited for changes nothing. A page the owner's data no longer has goes; one that cannot be had now stays as it was.
/// - **The place the page asks for** (`route`) is followed once per document and number, while Progress is native.
/// - A key holds the owner's own words after its first colon ("lift:Bench Press"), and so do titles and typed goals: no
///   event, outcome, toast or `describe()` holds more of it than its kind (`word`).
@MainActor
final class ProgressStore: ObservableObject {
    static let log = Logger(subsystem: "app.kt.trainer", category: "progress")

    /// What the store asks of its host.
    struct Hooks {
        /// An intent for the page, and how it ended (unwired: nothing is linked).
        var ask: (Intent, @escaping (PageLink.Outcome) -> Void) -> Void = { _, done in done(.notLinked) }
        /// A toast of the store's own, shown where the page's forwarded ones are.
        var toast: (ToastRequest) -> Void = { _ in }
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
    }

    /// The page's newest model (nil before the first).
    @Published private(set) var model: ProgressModel?
    /// The pages pushed over the main screen, outermost first.
    @Published private(set) var pages: [Opened] = []
    /// The page that lies over the screen on top as a card (a day).
    @Published private(set) var card: Opened?
    /// What only the glass knows of the main screen.
    @Published private(set) var kept = ProgressKept()
    @Published private(set) var place: Place?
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
    /// Progress is native: until then the page answers no read.
    private var up = false

    /// A page that went, as it last was: it is drawn so until it has slid away.
    private var gone: [String: Opened] = [:]
    /// The last place followed, by document.
    private var followed: (boot: String, n: Int)?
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

    // MARK: Models

    /// A model the link accepted. Within a document only a newer rev replaces the one drawn (false: stale, ignored); a
    /// model of another document replaces it whatever its rev.
    @discardableResult
    func apply(_ m: ProgressModel) -> Bool {
        if let cur = model, cur.boot == m.boot, m.rev <= cur.rev {
            note("model rev \(m.rev) ignored: not newer than rev \(cur.rev)")
            return false
        }
        model = m
        kept.settle(m.blocks)
        note("model rev \(m.rev)")
        said(m.skipped)
        stage?.modelChanged()
        if up { catchUp(m) }
        return true
    }

    /// Progress turned native, or is the page's own again. The pages open stay for the next time and are read anew then.
    func native(_ on: Bool) {
        guard on != up else { return }
        up = on
        if on, let model { catchUp(model) } else { forgetReads() }
    }

    /// The place a model asks for, and every page that is or stays open read again. One that a route has just asked for is
    /// on its way, and one the route closes is not asked for any more.
    private func catchUp(_ m: ProgressModel) {
        let out = Set(reads.keys)
        follow(m)
        for key in opening?.path ?? path where now(key) != nil || out.contains(key) { read(key) }
    }

    /// The place the page asks for, once per document and number.
    private func follow(_ m: ProgressModel) {
        guard let r = m.route else { return }
        if let f = followed, f.boot == m.boot, r.n <= f.n { return }
        followed = (m.boot, r.n)
        note("route \(r.n): \(Self.word(r.path))\(r.at.map { " at " + $0 } ?? "")")
        // a day alone while a card is up is the card's next one (its log was moved there): the pages under it stay
        let next = card != nil && r.path.count == 1 && Self.isDay(r.path[0]) ? pages.map(\.key) + r.path : r.path
        start(next, at: r.at, pressed: false)
    }

    /// The page's document went (a reload, a WebContent restart). `keep` (Progress is native): the model and the pages open
    /// stay drawn until the next document's, whose first model reads the pages again.
    func documentGone(keep: Bool) {
        if opening?.pressed == true { toast(Self.notOpened) }
        forgetReads()
        note(keep ? "the page's document went: its model stays drawn" : "the page's document went: its model goes with it")
        if !keep { clear() }
    }

    /// The next document took Progress over.
    func linked() {}

    /// The binding is going: the model and the open pages go with it, and an answer still on its way is ignored.
    func tearDown() {
        era += 1
        forgetReads()
        clear()
        note("torn down")
    }

    private func clear() {
        gone = [:]
        kept = ProgressKept()
        place = nil
        model = nil
        if !path.isEmpty {
            (pages, card) = ([], nil)
            stage?.pathChanged(animated: false)
        }
        stage?.modelChanged()
    }

    // MARK: What a screen draws

    /// A page to draw: the open one, or, while it slides away, the one that went.
    func opened(_ key: String) -> Opened? { now(key) ?? gone[key] }

    /// The page of this key, if it is open.
    private func now(_ key: String) -> Opened? { card?.key == key ? card : pages.first { $0.key == key } }

    private func change(_ key: String, _ body: (inout Opened) -> Void) {
        if let i = pages.firstIndex(where: { $0.key == key }) { body(&pages[i]) } else if card?.key == key { body(&card!) }
    }

    /// What only the glass knows of a screen (nil: the main one).
    func kept(on page: String?) -> ProgressKept {
        guard let page else { return kept }
        return opened(page)?.kept ?? ProgressKept()
    }

    func keep(_ k: ProgressKept, on page: String?) {
        guard let page else { return kept = k }
        change(page) { $0.kept = k }
    }

    // MARK: Presses

    /// What the views of a screen tell.
    func actions(on page: String?) -> ProgressActions {
        var a = ProgressActions()
        a.press = { [weak self] tap in self?.press(tap, on: page) }
        a.say = { [weak self] text in self?.hooks.toast(ToastRequest(text: text, style: nil, undo: nil)) }
        return a
    }

    /// Something was pressed on a screen (nil: the main one).
    func press(_ tap: ProgressTap, on page: String?) {
        guard !visiting else { return note("press: one of the page's screens is up") }
        switch tap {
        case .page(let key): open(key, on: page)
        case .act, .open, .share, .tab: note("press: nothing answers this yet")
        }
    }

    // MARK: Pages

    /// Opens a page from the screen `page`: over it, or, when it is open under it, back to it.
    private func open(_ key: String, on page: String?) {
        // the screen it was pressed on may be on its way out, or another page on its way in
        guard opening == nil, page == path.last else { return note("press \(Self.word(key)): another move is under way") }
        var next = pages.map(\.key)
        if let i = path.firstIndex(of: key) { next = Array(path[...i]) } else { next.append(key) }
        start(next, at: nil, pressed: true)
    }

    /// Reads what is not open yet of `path` and goes there: with the answers, or after `pushSeconds` without them.
    private func start(_ path: [String], at: String?, pressed: Bool) {
        seq += 1
        let n = seq
        var new: [String: Opened] = [:]
        for key in path where now(key) == nil { new[key] = Opened(key: key, title: title(for: key)) }
        opening = Opening(seq: n, path: path, at: at, pressed: pressed, new: new, waits: Set(new.keys))
        guard !new.isEmpty else { return land() }
        for key in path where new[key] != nil && opening?.seq == n && reads[key] == nil { read(key) }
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
        set(o.path.compactMap { now($0) ?? o.new[$0] }, animated: o.pressed)
        if !o.pressed { go(to: o.at, on: path.last, animated: false) }
    }

    /// What a page is called before its answer: a day by its date, any other by the row that opens it.
    private func title(for key: String) -> String {
        if Self.isDay(key), let day = ProgressDay(String(key.dropFirst(4))) { return day.words(today: model?.today) }
        let screens = [path.last.flatMap { now($0)?.page?.blocks } ?? [], model?.blocks ?? []]
        for case .rows(let block) in screens.joined() {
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

    /// The pages open are these: the last one as the card when it is one. The stack follows, unless it went first.
    private func set(_ next: [Opened], animated: Bool, tell: Bool = true) {
        let was = path
        for p in pages + [card].compactMap({ $0 }) where !next.contains(where: { $0.key == p.key }) { gone[p.key] = p }
        if let last = next.last, last.page?.card ?? Self.isDay(last.key) {
            (pages, card) = (next.dropLast(), last)
        } else {
            (pages, card) = (next, nil)
        }
        if tell, path != was { stage?.pathChanged(animated: animated) }
    }

    /// A page goes, wherever it stands; those over it with it, but for the card, which lies over whatever is there.
    private func close(_ key: String) {
        note("\(Self.word(key)) closes")
        let left = pages.prefix { $0.key != key } + [card].compactMap { $0?.key == key ? nil : $0 }
        set(Array(left), animated: true)
    }

    /// Reads a page; while a read of it is out, once more after its answer.
    private func read(_ key: String) {
        guard reads[key] == nil else { return reads[key]!.again = true }
        seq += 1
        let n = seq
        reads[key] = Read(seq: n)
        ask(.progressRead(what: "page", key: key), of: key) { [weak self] outcome in self?.answered(key, n, outcome) }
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
            change(key, fill)
            // the answer says whether it is a card
            if path.last == key { set(pages + [card].compactMap { $0 }, animated: false) }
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

    private func ask(_ intent: Intent, of key: String, then: @escaping (PageLink.Outcome) -> Void) {
        let name = intent.name, era = self.era
        note("\(name) \(Self.word(key)) sent")
        hooks.ask(intent) { [weak self] outcome in
            guard let self else { return }
            guard era == self.era else { return self.note("\(name): answered after the store was torn down, ignored") }
            self.outcomes[name] = outcome.word
            then(outcome)
        }
    }

    static let notOpened = "Could not open it"

    // MARK: Moving

    /// The Progress tab was tapped while it was already selected: the card closes, else back to the main screen, else to its
    /// top.
    func retap() {
        opening = nil
        if card != nil { set(pages, animated: true) } else if !pages.isEmpty { set([], animated: true) } else { go(to: nil, on: nil, animated: true) }
    }

    private func go(to at: String?, on page: String?, animated: Bool) {
        seq += 1
        place = Place(seq: seq, page: page, at: at, animated: animated)
    }

    /// A screen has scrolled where it was asked to.
    func placed(_ p: Place) {
        if place == p { place = nil }
    }

    // MARK: Leaving

    /// The tab, the app or native Progress was left: a page that was on its way in does not come up behind the owner's back.
    func left() {
        opening = nil
        stage?.endEditing()
    }

    /// A visit to one of the page's own sheets began (the page is on screen: no field keeps the keys) or ended.
    func visit(_ on: Bool) {
        visiting = on
        guard on else { return }
        opening = nil
        stage?.endEditing()
    }

    // MARK: Helpers

    /// A key's kind, or a path's: what may be logged of it.
    static func word(_ key: String) -> String { key.prefix { $0 != ":" }.prefix(24).description }
    static func word(_ path: [String]) -> String { path.isEmpty ? "the main screen" : path.map(word).joined(separator: " > ") }

    private func said(_ out: [String]) {
        for line in out where saidOut.count < 200 && saidOut.insert(line).inserted { note("left out: \(line)") }
    }

    private func toast(_ text: String) {
        toasts.append(text)
        if toasts.count > 20 { toasts.removeFirst(toasts.count - 20) }
        hooks.toast(ToastRequest(text: text, style: "err", undo: nil))
    }

    private func note(_ line: String) {
        events.append(line)
        if events.count > 80 { events.removeFirst(events.count - 80) }
        Self.log.info("progress: \(line, privacy: .public)")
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
            "rev": model?.rev ?? NSNull(), "boot": model?.boot ?? NSNull(), "main": screen(model?.blocks ?? [], kept), "pages": pages.map(page),
            "card": card.map(page) ?? NSNull(), "opening": opening.map { $0.path.map(Self.word) } ?? NSNull(), "reads": reads.count, "visiting": visiting,
            "outcomes": outcomes, "toasts": toasts, "events": Array(events.suffix(40)),
        ]
    }
}

extension ProgressStore: TabPages {
    var look: (any NativeTabModel)? { model }
    /// The pages pushed, and the card over them: a screen of the stack like any other until it has a view of its own.
    var path: [String] { pages.map(\.key) + [card].compactMap { $0?.key } }

    func stackIs(_ now: [String]) {
        guard now != path else { return }
        opening = nil
        note("back to \(Self.word(now))")
        set((pages + [card].compactMap { $0 }).filter { now.contains($0.key) }, animated: false, tell: false)
    }

    func landed() { gone = [:] }
}

private extension PageLink.Outcome {
    /// The page's word for something its data no longer has.
    var isStale: Bool {
        if case .answered(.refused("stale")) = self { return true }
        return false
    }
}
#endif
