#if os(iOS)
import Foundation
import SwiftUI
import os.log
import FPCore

// The native Settings' store (build 65): the seam between the shell, which hosts and hands over the page's models, and
// the screens, which draw them and send what the owner pressed. As CoachHomeStore's: nothing here sees PageLink (only
// the outcome its hooks hand back), ShellBridge, the root or the web view, and nothing here decides a rule of the
// page's: the page says what stands in the list and what a row's value is, and does what a press asks.

/// What the store asks of the screens that draw it (SettingsNavigationController). Every call comes on the main thread,
/// after the store has changed.
@MainActor
protocol SettingsStage: TabStage {
    /// The row's file is to be picked: `picked(_:_:)` answers.
    func pickFile(for id: String)
    /// The file picker goes, if it is still up.
    func dropPicker()
}

/// The page's newest SettingsModel, the pages open over the list, and where the presses go. One per web view binding.
///
/// - **Models in order** (CoachHomeStore's rule): within a document only a newer rev replaces the model drawn; a model of
///   another document replaces it whatever its rev.
/// - **A press shows at once** (`press`): the wanted value stands in the row until the page refuses it, until it is lost,
///   or until the first model after the page's answer, which decides. While an intent is out for a row, that row sends
///   nothing more. One that never reached the page goes back, with one toast.
/// - **The pages open** (`path`) are the store's: a row pushes one, UIKit's own ways back report here (`stackIs`), a
///   model without the page takes it away, and a place the page asks for (`route`) is followed once. The page is told
///   each time.
/// - **A text saves once**, when its field is left whichever way, before anything else that is pressed at that moment,
///   and only when it changed.
/// - **The key** exists here only inside `press` and in the intent handed to `hooks.ask`; a half-typed one only in its
///   field, which goes (a new `keyField`) when the list is left or the app goes to the background. A typed text, the key
///   and the words of a file to import are in no event, outcome, toast or `describe()`.
@MainActor
public final class SettingsStore: ObservableObject {
    static let log = Logger(subsystem: "app.kt.trainer", category: "settings")

    /// What the store asks of its host.
    public struct Hooks {
        /// An intent for the page, and how it ended (unwired: nothing is linked).
        public var ask: (Intent, @escaping (PageLink.Outcome) -> Void) -> Void = { _, done in done(.notLinked) }
        /// A toast of the store's own, shown where the page's forwarded ones are.
        public var toast: (ToastRequest) -> Void = { _ in }
        /// An intent whose refusal comes with words of the page's: the outcome, and the page's whole answer where it gave one.
        public var said: (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void = { _, done in done(.notLinked, nil) }
        /// A sheet of its own reaches as far up as it did not before.
        var floated: () -> Void = {}
        public init() {}
    }

    /// The page's newest model (nil before the first).
    @Published public private(set) var model: SettingsModel?
    /// The ids of the pages open over the list, the top one last ([] on the list).
    @Published public private(set) var path: [String] = []
    public var hooks = Hooks()
    /// The programme's pages among those that are open (build 69): each is read by a store of its own.
    let programme = ProgrammeShelf()
    /// Settings is native, and in front.
    private var front = false

    /// An intent out for a row, or answered and waiting for the model that decides.
    struct Out: Equatable {
        let seq: Int
        /// The value the row shows meanwhile: "on"/"off", a choice's id, a text (nil: the model's).
        let shown: String?
        /// The row takes no other press until that model, as well as until the answer (a row that runs something).
        let holds: Bool
        /// A spinner stands in the row meanwhile (an import).
        let spins: Bool
        var answered = false
    }

    /// Where a screen is to scroll: `at` nil is its top.
    struct Place: Equatable {
        let seq: Int
        let page: String?
        let at: String?
        let animated: Bool
    }

    /// The row VoiceOver is to go to (`title`: the list's own title).
    struct Focus: Equatable {
        let seq: Int
        let id: String
    }

    @Published private(set) var out: [String: Out] = [:]
    /// The import rows whose file is being read.
    @Published private(set) var reading: Set<String> = []
    /// The key field's generation (its view's identity): a new one is a new, empty field.
    @Published private(set) var keyField = 0
    @Published private(set) var place: Place?
    @Published private(set) var focus: Focus?
    /// Whether the key field holds text, as the field reports it (never the text).
    private(set) var keyTyped = false
    /// The row VoiceOver goes back to once the stack is still.
    private var returning: String?
    /// The row whose file picker is up.
    private(set) var picking: String?

    weak var stage: SettingsStage?

    /// How long an answered press waits for the model that decides before the row goes back to the one it has (the page
    /// sends one after every act; this is for a page that does not).
    var settleSeconds: TimeInterval = 1.5
    /// How long after a question the row that asked may still go with the answer's work, VoiceOver on it.
    var returnSeconds: TimeInterval = 5
    /// How long after the keys came up a page is brought back to its field's place: later it is VoiceOver that scrolls, to
    /// what it reads.
    var raiseSeconds: TimeInterval = 1.5
    /// Reads a picked file, off the main thread (a test's own).
    var readFile: @Sendable (URL) -> SettingsImport.Read = SettingsImport.read

    /// What is typed in a `text` field and not yet handed over, and what the field held when it was entered, by row id.
    private var drafts: [String: String] = [:]
    private var bases: [String: String] = [:]
    /// The text handed over last while its field kept the keys (the app went away): refused, it is not sent again.
    private var handed: [String: String] = [:]
    private(set) var editing: String?
    /// Where the field being typed in went as it took the keys, and once they are up, until when its page is brought back
    /// there and where that page last came to rest (`rested`).
    private struct Raised {
        let place: Place
        var until: TimeInterval?
        var rest: CGFloat?
    }
    private var raised: Raised?
    /// A page that left the model while it was open, as it last was: it is drawn so until it has slid away.
    private var gonePages: [String: SettingsModel.Page] = [:]
    /// The last place followed, by document.
    private var followed: (boot: String, n: Int)?
    /// The row that opened the page's own sheet (`settings.open`).
    private var opener: String?
    /// The row pressed last on the screen on top, and, while a question of the shell's is open, the one that asked it.
    private struct Asker {
        let row: String
        let section: String
        let page: String?
    }
    private var asker: String?
    private var asking: Asker?
    /// The row VoiceOver went back to after a question, until when it is followed (`askerWent`).
    private var back: (Asker, TimeInterval)?
    /// One of the page's own sheets is up over the list (`visit`).
    private var visiting = false
    private var seq = 0
    /// Bumped by `tearDown`: an answer to an intent sent before it is ignored.
    private var era = 0
    private var lostSaid = false

    /// What happened, for the log and the probe (the last 80 lines).
    public private(set) var events: [String] = []
    /// The last outcome of each intent sent, by intent name.
    public private(set) var outcomes: [String: String] = [:]
    /// The toasts the store asked for, the last 20.
    public private(set) var toasts: [String] = []

    static let notThrough = "That didn\u{2019}t go through \u{2014} try again"

    public init() {
        programme.ask = { [weak self] intent, done in self?.hooks.said(intent, done) ?? done(.notLinked, nil) }
        programme.toast = { [weak self] t in self?.hooks.toast(t) }
        programme.leave = { [weak self] key in self.map { $0.go(Array($0.path.prefix { $0 != key }), animated: true) } }
        programme.push = { [weak self] key, from in
            guard let self, path.last == from, !path.contains(key) else { return }
            go(path + [key], animated: true)
        }
        programme.titled = { [weak self] in self?.stage?.modelChanged() }
        programme.look = { [weak self] in self?.model }
        programme.floated = { [weak self] in self?.hooks.floated() }
    }

    // MARK: Models

    /// A model the link accepted. Within a document only a newer rev replaces the one drawn (false: stale, ignored); a
    /// model of another document replaces it whatever its rev.
    @discardableResult
    public func apply(_ m: SettingsModel) -> Bool {
        if let cur = model, cur.boot == m.boot, m.rev <= cur.rev {
            note("model rev \(m.rev) ignored: not newer than rev \(cur.rev)")
            return false
        }
        // the first model after an answer decides what its row shows
        if out.contains(where: { $0.value.answered }) { out = out.filter { !$0.value.answered } }
        for id in path where !Self.has(id, m) {
            if let page = model?.page(id) { gonePages[id] = page }
        }
        let hadKeyField = model.map(Self.hasKeyField) ?? false
        model = m
        if hadKeyField, !Self.hasKeyField(m) { dropKey() }
        note("model rev \(m.rev)\(m.skipped > 0 ? ", \(m.skipped) entries left out" : "")")
        stage?.modelChanged()
        programme.model(boot: m.boot, logs: m.logs)
        follow(m)
        let there = Array(path.prefix { Self.has($0, m) })
        if there != path {
            note("a page left the model: \(Self.word(there))")
            go(there, animated: true)
        }
        askerWent()
        return true
    }

    /// The place the page asks for, once per document and number.
    private func follow(_ m: SettingsModel) {
        guard let r = m.route else { return }
        if let f = followed, f.boot == m.boot, r.n <= f.n { return }
        followed = (m.boot, r.n)
        let there = Array(r.path.prefix { Self.has($0, m) })
        note("route \(r.n): \(Self.word(there))\(r.at.map { " at " + $0 } ?? "")")
        if there != path { go(there, animated: false, tell: false) }
        raised = nil
        seq += 1
        place = Place(seq: seq, page: there.last, at: r.at, animated: false)
        tellPage()
    }

    /// The page's document went (a reload, a WebContent restart). `keep` (Settings is native): the model stays drawn
    /// until the next document's, every value waiting and every intent out dropped; an answer still on its way gives its
    /// toast and nothing else.
    public func documentGone(keep: Bool) {
        if !out.isEmpty { out = [:] }
        if !reading.isEmpty { reading = [] }
        opener = nil
        note(keep ? "the page's document went: its model stays drawn" : "the page's document went: its model goes with it")
        guard !keep else { return }
        clear()
    }

    /// The next document took Settings over: the page that is open is said again.
    public func linked() {
        if !path.isEmpty { tellPage() }
    }

    /// The binding is going: the model and the open pages go with it, and an answer still on its way is ignored.
    public func tearDown() {
        era += 1
        out = [:]
        reading = []
        opener = nil
        clear()
        note("torn down")
    }

    private func clear() {
        drafts = [:]
        bases = [:]
        handed = [:]
        editing = nil
        raised = nil
        gonePages = [:]
        picking = nil
        place = nil
        focus = nil
        returning = nil
        forgetAsker()
        dropKey()
        model = nil
        if !path.isEmpty {
            path = []
            programme.stands([], glass: false)
            stage?.pathChanged(animated: false)
        }
        stage?.modelChanged()
    }

    // MARK: Pages

    /// A page the model has: one of its own, or one of the programme's while the page hands the programme over.
    private static func has(_ id: String, _ m: SettingsModel) -> Bool { m.page(id) != nil || m.logs != nil && ProgrammeShelf.holds(id) }

    /// Settings came in front, native, or left it.
    func inFront(_ on: Bool) {
        front = on
        programme.stands(path, glass: on)
    }

    /// The programme is the page's own again: none of its pages stays on the stack.
    func programmeOff() { go(Array(path.prefix { !ProgrammeShelf.holds($0) }), animated: true) }

    /// A page to draw: the model's, or, while it slides away, the one that left it.
    func page(_ id: String) -> SettingsModel.Page? { model?.page(id) ?? gonePages[id] }

    /// UIKit's own way back (the back button, a swipe that finished, its long press menu) left these pages open.
    func stackIs(_ now: [String]) {
        guard now != path else { return }
        let opened = path
        set(now)
        note("back to \(Self.word(now))")
        tellPage()
        if now.count < opened.count { focusRow(opening: opened[now.count], under: now.last) }
    }

    /// Opens the pages of `next`, the stack following.
    private func go(_ next: [String], animated: Bool, tell: Bool = true) {
        guard next != path else { return }
        let was = path
        set(next)
        stage?.pathChanged(animated: animated)
        if tell { tellPage() }
        if next.count < was.count { focusRow(opening: was[next.count], under: next.last) } else { returning = nil }
    }

    /// Whatever was typed is saved first, and a half-typed key goes with the list.
    private func set(_ next: [String]) {
        saveTexts()
        if path.isEmpty { dropKey() }
        forgetAsker()
        path = next
        programme.stands(path, glass: front)
    }

    private func tellPage() { ask(.settingsPage(path: path)) }

    /// VoiceOver goes back to the row that opened `page`.
    private func focusRow(opening page: String, under: String?) {
        let sections = under.map { self.page($0)?.sections ?? [] } ?? model?.sections ?? []
        guard let row = sections.flatMap(\.rows).first(where: { $0.kind == .nav && $0.page == page }) else { return }
        focusOn(row.id)
        returning = row.id
    }

    /// A screen has come to rest: a move takes VoiceOver along to where UIKit likes it, so the row that opened the page
    /// that went is said again once the move is over.
    func landed() {
        guard let id = returning else { return }
        returning = nil
        focusOn(id)
    }

    /// The Settings tab was tapped while it was already selected: back to the list, else to its top.
    public func retap() {
        if path.isEmpty {
            seq += 1
            place = Place(seq: seq, page: nil, at: nil, animated: true)
        } else {
            go([], animated: true)
        }
    }

    /// A screen has scrolled where it was asked to.
    func placed(_ p: Place) {
        if place == p { place = nil }
    }

    // MARK: Leaving

    /// The tab, the app or native Settings was left: what was typed is saved, a half-typed key goes.
    public func left() {
        saveTexts()
        dropKey()
    }

    /// Something of the iPhone's covers the app (Control Centre, a call, Face ID for a saved password), or the app is on
    /// its way out: what was typed is saved. A half-typed key stays in its field until the app is really left.
    public func away() { saveTexts() }

    /// A visit to one of the page's own sheets began (the page is on screen: no field keeps the keys) or ended (VoiceOver
    /// goes back to the row that opened it).
    public func visit(_ on: Bool) {
        visiting = on
        let opened = out.keys.filter { model?.row($0)?.kind == .web }
        for id in opened { out[id] = nil }
        programme.visit(on)
        if on {
            forgetAsker()
            saveTexts()
            stage?.endEditing()
        } else if let id = opener {
            opener = nil
            focusOn(id)
        }
    }

    /// `Focus.id` of the list's title.
    static let title = ""

    /// The shell's question is open over the native Settings (again, when another takes its place), or gone, answered or
    /// not. VoiceOver then goes back to the row that asked, where the system would start the screen again; `here`: the
    /// native Settings is still what the owner has in front of them.
    func question(_ open: Bool, here: Bool = true) {
        if open {
            back = nil
            asking = asker.flatMap { id in
                shown.first { $0.rows.contains { $0.id == id } }.map { Asker(row: id, section: $0.id, page: path.last) }
            }
            return
        }
        guard let a = asking else { return }
        asking = nil
        guard here, a.page == path.last else { return }
        guard shown.contains(where: { $0.rows.contains { $0.id == a.row } }) else { return standIn(for: a) }
        focusOn(a.row)
        // the answer's work may take the row away yet
        back = (a, ProcessInfo.processInfo.systemUptime + returnSeconds)
    }

    /// A question is open whose end gives VoiceOver back to the row that asked, or to what stands in for it.
    var returnsFocus: Bool { asking.map { $0.page == path.last } ?? false }

    /// The row that asked is gone: the first of its section, or, with none left there, the screen's title.
    private func standIn(for a: Asker) {
        if let row = shown.first(where: { $0.id == a.section })?.rows.first(where: { $0.kind != .note }) { return focusOn(row.id) }
        if a.page == nil { focusOn(Self.title) } else { stage?.readTitle() }
    }

    /// A newer model came soon after a question: when it took the row that asked with it, VoiceOver goes on from there.
    private func askerWent() {
        guard let (a, until) = back else { return }
        guard a.page == path.last, ProcessInfo.processInfo.systemUptime < until else { return back = nil }
        guard !shown.contains(where: { $0.rows.contains { $0.id == a.row } }) else { return }
        back = nil
        standIn(for: a)
    }

    private func forgetAsker() {
        asker = nil
        asking = nil
        back = nil
    }

    /// The sections of the screen on top.
    private var shown: [SettingsModel.Section] { path.last.map { page($0)?.sections ?? [] } ?? model?.sections ?? [] }

    private func focusOn(_ id: String) {
        seq += 1
        focus = Focus(seq: seq, id: id)
    }

    // MARK: What a row shows

    /// A spinner stands in the row, and it takes no press.
    func isBusy(_ row: SettingsModel.Row) -> Bool {
        row.busy || reading.contains(row.id) || out[row.id]?.spins == true
    }

    func isOn(_ row: SettingsModel.Row) -> Bool { out[row.id]?.shown.map { $0 == "on" } ?? row.on }

    func chosen(_ row: SettingsModel.Row) -> String? { out[row.id]?.shown ?? row.chosen }

    /// A `text` row's text while it is not typed in.
    func text(_ row: SettingsModel.Row) -> String { out[row.id]?.shown ?? drafts[row.id] ?? row.value ?? "" }

    // MARK: Presses

    /// Exactly what the row's control does with `value` (the controls call this, and the probe): `nav` opens its page;
    /// `web` the page's own sheet; `action` runs, or picks its file first (`value`, when there is one, is the text of the
    /// file, which the probe hands over in the picker's place); `toggle` "on" or "off" (nil: the other one); `choice` its
    /// choice's id; `text` a text typed and left; `secret` the key typed and its button pressed.
    public func press(_ id: String, value: String?) {
        // what was typed goes first, whatever comes of the press
        saveTexts(but: id)
        // a finger that was on the list when the page's sheet came up lifts on its row all the same
        guard !visiting else { return note("press \(id): one of the page's screens is up") }
        guard let row = model?.row(id) else { return note("press \(id): no such row") }
        guard !isBusy(row), !row.disabled else { return note("press \(id): the row is \(row.disabled ? "disabled" : "busy")") }
        if let o = out[id], !o.answered || o.holds { return note("press \(id): one is out") }
        guard picking != id else { return note("press \(id): its picker is up") }
        asker = id
        back = nil
        switch row.kind {
        case .nav:
            open(row)
        case .web:
            // one of the page's screens at a time: two rows tapped almost at once opened one sheet on top of the other
            if let first = out.keys.first(where: { model?.row($0)?.kind == .web }) { return note("press \(id): \(first) is opening") }
            opener = id
            send(.settingsOpen(id: id), for: id, holds: true)
        case .action:
            // it may be what the field above it is to hold (a name's suggestion): the field shows it at once
            stage?.endEditing()
            guard row.picker != nil else {
                return send(.settingsAct(id: id, value: nil), for: id, holds: true)
            }
            if let value {
                send(.settingsRestore(text: value), for: id, holds: true, spins: true)
            } else {
                picking = id
                note("\(id): the file picker")
                stage?.pickFile(for: id)
            }
        case .toggle:
            let on = isOn(row)
            let wanted = value ?? (on ? "off" : "on")
            guard wanted == "on" || wanted == "off", (wanted == "on") != on else { return note("press \(id): nothing to change") }
            send(.settingsAct(id: id, value: wanted), for: id, shown: wanted)
        case .choice:
            guard let value, row.choices.contains(where: { $0.id == value }), value != chosen(row) else {
                return note("press \(id): nothing to change")
            }
            send(.settingsAct(id: id, value: value), for: id, shown: value)
        case .text:
            guard let value else { return }
            typed(id, value)
            saveText(id)
        case .secret:
            // the key goes into this intent and nowhere else
            send(.settingsSetKey(secret: value ?? ""), for: id, holds: true)
        case .info, .note, .log, .unknown:
            note("press \(id): nothing to press")
        }
    }

    /// The page `row` opens, over the screen the row stands on.
    private func open(_ row: SettingsModel.Row) {
        guard let model, let page = row.page, Self.has(page, model) else { return note("\(row.id): no page to open") }
        let under: [String]
        if model.sections.contains(where: { $0.rows.contains { $0.id == row.id } }) {
            under = []
        } else if let i = path.firstIndex(where: { id in model.page(id)?.sections.contains { $0.rows.contains { $0.id == row.id } } ?? false }) {
            under = Array(path.prefix(through: i))
        } else {
            return note("\(row.id): its page is not open")
        }
        go(under + [page], animated: true)
    }

    /// Sends a row's intent and shows its value until the page's word.
    private func send(_ intent: Intent, for id: String, shown: String? = nil, holds: Bool = false, spins: Bool = false) {
        seq += 1
        let n = seq
        out[id] = Out(seq: n, shown: shown, holds: holds, spins: spins)
        ask(intent, row: id) { [weak self] outcome in self?.answered(id, n, outcome) }
    }

    private func answered(_ id: String, _ n: Int, _ outcome: PageLink.Outcome) {
        let current = out[id]?.seq == n
        switch outcome {
        case .answered(.done):
            guard current else { return }
            out[id]?.answered = true
            DispatchQueue.main.asyncAfter(deadline: .now() + settleSeconds) { [weak self] in
                guard let self, self.out[id]?.seq == n else { return }
                self.note("\(id): no model after the answer")
                self.out[id] = nil
            }
        case .answered(.refused):
            // the page has said why itself, where there was something to say
            if current { out[id] = nil }
            if opener == id { opener = nil }
        case .answered(.failed), .documentGone, .notLinked:
            if current { out[id] = nil }
            if opener == id { opener = nil }
            handed[id] = nil
            lost()
        }
        guard editing != id else { return }
        // what was typed again while the first text was out
        if drafts[id] != nil { saveText(id) }
        handed[id] = nil
    }

    /// One toast for whatever was lost in this turn.
    private func lost() {
        guard !lostSaid else { return }
        lostSaid = true
        DispatchQueue.main.async { [weak self] in self?.lostSaid = false }
        toast(Self.notThrough)
    }

    private func ask(_ intent: Intent, row: String? = nil, then: ((PageLink.Outcome) -> Void)? = nil) {
        let name = intent.name, era = self.era
        note(name + (row.map { " " + $0 } ?? "") + " sent")
        hooks.ask(intent) { [weak self] outcome in
            guard let self else { return }
            guard era == self.era else { return self.note("\(name): answered after the store was torn down, ignored") }
            self.outcomes[name] = outcome.word
            self.note("\(name): \(outcome.word)")
            then?(outcome)
        }
    }

    // MARK: Texts

    /// A `text` row's field took the keys.
    func began(_ id: String) {
        editing = id
        handed[id] = nil
        bases[id] = model?.row(id).map(text) ?? ""
        raised = placeOverKeys(id).map { Raised(place: $0) }
        if let raised { place = raised.place }
    }

    /// Where a field with a row under it goes as it takes the keys: up under the title, its group's heading with it. The
    /// system brings the field alone above the keys, and a day's suggestion (`Use ...`) stood behind them.
    private func placeOverKeys(_ id: String) -> Place? {
        guard let s = shown.first(where: { $0.rows.contains { $0.id == id } }), s.rows.last?.id != id else { return nil }
        seq += 1
        return Place(seq: seq, page: path.last, at: s.head != nil && s.rows.first?.id == id ? s.id : id, animated: true)
    }

    /// The keyboard is up. Asked before it was, a short page ended before its field was as high as it goes with the keys'
    /// room under it: it is asked once more.
    func keysAreUp() {
        guard raised != nil, raised?.until == nil else { return }
        raised?.until = ProcessInfo.processInfo.systemUptime + raiseSeconds
        raise(animated: true)
    }

    /// The scroll of `page` came to rest at `y`. The text field scrolls the page too as the keys come up (UIKit's own, to
    /// where the field alone stands on them), and the scroll asked for in the same moment can be lost to it: the page is
    /// asked again, at once the second time, until it rests where it did before. Asked a moment later: this is told from
    /// within the scroll view's own update, and a finger that stops a scroll reads as a rest first. SwiftUI tells of a finger
    /// only as its drag begins: one that lies still for longer than this sees the page go on under it, that once.
    func rested(_ page: String?, at y: CGFloat) {
        guard let r = raised, let until = r.until, page == r.place.page else { return }
        if let last = r.rest, abs(last - y) < 1 { return raised = nil }
        guard ProcessInfo.processInfo.systemUptime < until else { return raised = nil }
        raised?.rest = y
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, let now = self.raised, now.place == r.place, now.rest == y else { return }
            self.raise(animated: r.rest == nil)
        }
    }

    /// A finger is on `page`: it stays where the owner puts it.
    func movedByHand(_ page: String?) {
        if raised?.place.page == page { raised = nil }
    }

    private func raise(animated: Bool) {
        guard let p = raised?.place, editing != nil, p.page == path.last else { return raised = nil }
        seq += 1
        place = Place(seq: seq, page: p.page, at: p.at, animated: animated)
    }

    /// What the field holds now.
    func typed(_ id: String, _ text: String) {
        if bases[id] == nil { bases[id] = model?.row(id).map(self.text) ?? "" }
        drafts[id] = text
    }

    /// The field was left: it shows what its row shows again, whatever it was left with (words the page did not take, a
    /// name whose suggestion was taken meanwhile).
    func ended(_ id: String) {
        if editing == id {
            editing = nil
            raised = nil
        }
        saveText(id)
        // a text still out has its answer first (`answered`)
        if drafts[id] == nil { handed[id] = nil }
        objectWillChange.send()
    }

    /// Every text typed and not yet handed over, but the one `press` is about to hand over itself.
    private func saveTexts(but id: String? = nil) {
        for typed in drafts.keys.sorted() where typed != id { saveText(typed) }
    }

    /// Hands a text over once, and only when it changed. One that is still out keeps the new words until its answer.
    private func saveText(_ id: String) {
        guard let typed = drafts[id] else { return }
        if let o = out[id], !o.answered { return }
        let row = model?.row(id)
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let was = out[id]?.shown ?? row?.value ?? bases[id] ?? ""
        // a field still typed in keeps its words: what it holds then is compared again when it is left
        if editing != id {
            drafts[id] = nil
            bases[id] = nil
        }
        guard text != was.trimmingCharacters(in: .whitespacesAndNewlines), text != handed[id] else {
            // spaces alone changed, or the page has refused it: the field goes back to what is saved
            if text != typed { objectWillChange.send() }
            return
        }
        if editing == id { handed[id] = text }
        send(.settingsAct(id: id, value: text), for: id, shown: text)
    }

    // MARK: The key

    /// The key field took the keys: its row goes up under the title, where the button under the field stands clear of them
    /// too (the system brings the field alone above the keys, and the button was behind them).
    func keyEntered(_ id: String, on page: String?) {
        seq += 1
        place = Place(seq: seq, page: page, at: id, animated: true)
    }

    /// The key field says whether it holds text.
    func keyTyped(_ on: Bool) {
        guard on != keyTyped else { return }
        keyTyped = on
        note(on ? "the key field holds text" : "the key field is empty")
    }

    private func dropKey() {
        guard model.map(Self.hasKeyField) ?? false || keyTyped else { return }
        keyField += 1
        if keyTyped { note("the key field went with what it held") }
        keyTyped = false
    }

    private static func hasKeyField(_ m: SettingsModel) -> Bool {
        (m.sections + m.pages.flatMap(\.sections)).contains { $0.rows.contains { $0.kind == .secret } }
    }

    // MARK: A file

    /// The picker ended: the file, or nil when the owner thought better of it.
    func picked(_ id: String, _ url: URL?) {
        guard picking == id else { return }
        picking = nil
        guard let url else { return note("\(id): no file") }
        reading.insert(id)
        let era = self.era, read = readFile
        Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) { read(url) }.value
            guard let self, era == self.era, self.reading.remove(id) != nil else { return }
            switch result {
            case .text(let text):
                self.send(.settingsRestore(text: text), for: id, holds: true, spins: true)
            case .tooLarge:
                self.note("\(id): the file is too large")
                self.toast(SettingsImport.tooLarge)
            case .unreadable:
                self.note("\(id): the file is no text")
                self.toast(SettingsImport.invalid)
            case .gone:
                self.note("\(id): the file is gone")
                self.toast(SettingsImport.gone)
            }
        }
    }

    /// Settings is the page's own again: a file picker still up over it goes, with nothing picked (the page would answer
    /// `off` to what it brought).
    func setAside() {
        guard let id = picking else { return }
        picked(id, nil)
        stage?.dropPicker()
    }

    // MARK: Helpers

    private func toast(_ text: String) {
        toasts.append(text)
        if toasts.count > 20 { toasts.removeFirst(toasts.count - 20) }
        hooks.toast(ToastRequest(text: text, style: "err", undo: nil))
    }

    /// A page of the programme's by its kind: its key can hold what a day or a workout is.
    private static func word(_ path: [String]) -> String {
        path.isEmpty ? "the list" : path.map { ProgrammeShelf.holds($0) ? "the programme" : $0 }.joined(separator: " > ")
    }

    private func note(_ line: String) {
        events.append(line)
        if events.count > 80 { events.removeFirst(events.count - 80) }
        Self.log.info("settings: \(line, privacy: .public)")
    }

    /// What the probe reports: ids, kinds and states, never a word typed, the key or the text of a file to import (a
    /// `text` row says only that it is typed in, and the owner's own words stand in no field here).
    public func describe() -> [String: Any] {
        let rows: [[String: Any]] = shown.flatMap(\.rows).map { row in
            var o: [String: Any] = ["id": row.id, "kind": row.kind.name]
            if row.kind == .toggle { o["on"] = isOn(row) }
            if row.kind == .choice { o["chosen"] = chosen(row) ?? NSNull() }
            if isBusy(row) { o["busy"] = true }
            if row.disabled { o["disabled"] = true }
            if out[row.id] != nil { o["out"] = true }
            return o
        }
        return [
            "rev": model?.rev ?? NSNull(), "boot": model?.boot ?? NSNull(), "path": path.map { ProgrammeShelf.holds($0) ? "pg" : $0 }, "rows": rows,
            "editing": editing ?? NSNull(), "picking": picking ?? NSNull(), "keyField": keyTyped ? "typed" : "empty",
            "outcomes": outcomes, "toasts": toasts, "events": Array(events.suffix(40)), "programme": programme.describe(),
        ]
    }
}
#endif
