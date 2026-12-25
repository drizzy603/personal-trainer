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
/// - **The place the page asks for** (`route`) is followed once per document and number.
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
        follow(m)
        return true
    }

    /// The place the page asks for, once per document and number.
    private func follow(_ m: ProgressModel) {
        guard let r = m.route else { return }
        if let f = followed, f.boot == m.boot, r.n <= f.n { return }
        followed = (m.boot, r.n)
        note("route \(r.n): \(Self.word(r.path))\(r.at.map { " at " + $0 } ?? "")")
        go(to: r.at, on: nil, animated: false)
    }

    /// The page's document went (a reload, a WebContent restart). `keep` (Progress is native): the model and the pages open
    /// stay drawn until the next document's.
    func documentGone(keep: Bool) {
        note(keep ? "the page's document went: its model stays drawn" : "the page's document went: its model goes with it")
        if !keep { clear() }
    }

    /// The next document took Progress over.
    func linked() {}

    /// The binding is going: the model and the open pages go with it, and an answer still on its way is ignored.
    func tearDown() {
        era += 1
        clear()
        note("torn down")
    }

    private func clear() {
        gone = [:]
        kept = ProgressKept()
        place = nil
        card = nil
        model = nil
        if !pages.isEmpty {
            pages = []
            stage?.pathChanged(animated: false)
        }
        stage?.modelChanged()
    }

    // MARK: What a screen draws

    /// A page to draw: the open one, or, while it slides away, the one that went.
    func opened(_ key: String) -> Opened? { pages.first { $0.key == key } ?? (card?.key == key ? card : nil) ?? gone[key] }

    /// What only the glass knows of a screen (nil: the main one).
    func kept(on page: String?) -> ProgressKept {
        guard let page else { return kept }
        return opened(page)?.kept ?? ProgressKept()
    }

    func keep(_ k: ProgressKept, on page: String?) {
        guard let page else { return kept = k }
        if let i = pages.firstIndex(where: { $0.key == page }) { pages[i].kept = k } else if card?.key == page { card?.kept = k }
    }

    // MARK: Presses

    /// What the views of a screen tell.
    func actions(on page: String?) -> ProgressActions {
        var a = ProgressActions()
        a.say = { [weak self] text in self?.hooks.toast(ToastRequest(text: text, style: nil, undo: nil)) }
        return a
    }

    // MARK: Moving

    /// The Progress tab was tapped while it was already selected: the card closes, else back to the main screen, else to its
    /// top.
    func retap() {
        go(to: nil, on: nil, animated: true)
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

    /// The tab, the app or native Progress was left.
    func left() { stage?.endEditing() }

    /// A visit to one of the page's own sheets began (the page is on screen: no field keeps the keys) or ended.
    func visit(_ on: Bool) {
        visiting = on
        if on { stage?.endEditing() }
    }

    // MARK: Helpers

    /// A key's kind, or a path's: what may be logged of it.
    static func word(_ key: String) -> String { key.prefix { $0 != ":" }.prefix(24).description }
    static func word(_ path: [String]) -> String { path.isEmpty ? "the main screen" : path.map(word).joined(separator: " > ") }

    private func said(_ out: [String]) {
        for line in out where saidOut.count < 200 && saidOut.insert(line).inserted { note("left out: \(line)") }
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
            "card": card.map(page) ?? NSNull(), "visiting": visiting, "outcomes": outcomes, "toasts": toasts, "events": Array(events.suffix(40)),
        ]
    }
}

extension ProgressStore: TabPages {
    var look: (any NativeTabModel)? { model }
    /// A card is a screen of the stack like any other until it has a view of its own.
    var path: [String] { pages.map(\.key) }
    func stackIs(_ now: [String]) {}
    func landed() { gone = [:] }
}
#endif
