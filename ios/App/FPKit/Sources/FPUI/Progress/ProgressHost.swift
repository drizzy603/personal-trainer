#if os(iOS)
import Foundation
import UIKit
import FPCore

extension ShellBridge.Binding {
    /// The hosts of the native Progress and the native Log, for the probe's steps and report.
    var progress: ProgressHost? { tabs["progress"] as? ProgressHost }
    var log: LogHost? { tabs["log"] as? LogHost }
}

typealias ProgressHost = BlockTabHost<ProgressModel>
typealias LogHost = BlockTabHost<LogModel>

/// A tab drawn from blocks, for one binding (the native Progress, build 66; the native Log, build 67), as SettingsHost is of
/// Settings: its store, its stack, made at the first present and kept for the scene, and its crash marker. The tab root
/// decides what is on screen, and this asks the root (`onScreen`) and keeps no copy of the answer.
@MainActor
final class BlockTabHost<Model: BlockTabModel>: NativeTabHost {
    let store = ProgressStore(tab: Model.tab)
    /// The page build a marker names (the linked document's).
    var pageBuild: String? { didSet { if pageBuild != oldValue { refreshMarker() } } }

    private let shellBuild: String
    private let markers: ScreenMarkers
    /// Whether the app is in use (a death while it is not says nothing about this screen).
    private let isActive: () -> Bool
    private var away = false
    private var deck: ProgressDeck?
    private weak var root: UIViewController?
    /// The marker on disk, the piece and the page build it names; nil while there is none.
    private var marked: ScreenMark?
    /// What the store was told of the shell's moments, the last 40 (the state report and the tests read it).
    var told: [String] = []

    private var screen: String { store.tab.id }

    init(shellBuild: String, pageBuild: String?, folder: URL, isActive: @escaping () -> Bool) {
        self.shellBuild = shellBuild
        self.pageBuild = pageBuild
        self.isActive = isActive
        markers = ScreenMarkers(folder: folder)
    }

    var snapshot: Intent { store.tab.snapshot }
    var over: CGFloat { max(store.over, store.programme.over) }
    var sheet: CGFloat { max(deck?.forms.reach ?? 0, store.programme.reach) }

    func connect(ask: @escaping (Intent, @escaping (PageLink.Outcome) -> Void) -> Void, toast: @escaping (ToastRequest) -> Void) {
        store.hooks.ask = ask
        store.hooks.toast = toast
        store.hooks.raised = { [weak self] on in
            guard #available(iOS 26.0, *), let self, let root = self.root as? RootTabController else { return }
            self.deck?.raised(on)
            root.setCard(on, for: screen)
        }
        store.hooks.share = { [weak self] png, name in self?.deck?.share(png, as: name) }
        store.hooks.formed = { [weak self] back in
            guard let self else { return }
            self.deck?.formChanged()
            // what the sheet covered is back under the finger: the list, where Save and Cancel were. Not when another tab,
            // a workout or a screen of the page's took its place: that is the page's own, with every touch
            guard back, self.store.form == nil, self.store.up, !self.store.visiting else { return }
            if #available(iOS 26.0, *), let root = self.root as? RootTabController { root.beginRest(whole: true) }
        }
        store.programme.turned = { [weak self] in self?.refreshMarker() }
        store.programme.closed = { [weak self] in
            if #available(iOS 26.0, *), let root = self?.root as? RootTabController { root.beginRest(whole: true) }
        }
        store.hooks.tab = { [weak self] id in self?.select(id) }
        store.hooks.chat = { [weak self] in
            // the page opens it over its native hub; a web Coach stands as it was left
            if self?.select("coach") == true { ask(.coachHomeOpenChat) { _ in } }
        }
    }

    func connect(said: @escaping (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void) { store.hooks.said = said }

    /// Another tab, from a button here. Whether the Coach's is native, for the button that wants its chat.
    @discardableResult
    private func select(_ id: String) -> Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        root.select(id, source: .tap)
        root.beginRest(whole: true)
        return root.coachMode == .native
    }

    func update(_ m: Model) -> Bool {
        settle()
        return store.apply(m)
    }

    /// The stack is made here, in the room the root wears, so its first frame is right before the model is read.
    @available(iOS 26.0, *)
    func present(in root: RootTabController) -> Bool {
        guard store.model != nil else { return false }
        self.root = root
        let stack = deck ?? ProgressDeck(store: store, room: root.look.room, paper: root.look.paper)
        deck = stack
        root.install(stack, for: screen)
        root.setCard(store.card != nil, for: screen)
        root.setMode(.native, for: screen)
        settle()
        return native
    }

    /// The stack and the document's model stay for the next present. The Log goes for a workout (or to its switch) and comes
    /// back after it on today's page: the ones that were open over it led there.
    func dismiss() {
        if #available(iOS 26.0, *), let root = root as? RootTabController { root.setMode(.web, for: screen) }
        settle()
        store.takenBack()
    }

    func forgetModels(keep: Bool) {
        tell(keep ? "gone keep" : "gone") { store.documentGone(keep: keep) }
    }

    func linked() { tell("linked") { store.linked() } }

    func retap() { tell("retap") { store.retap() } }

    func programmeOff() { store.programmeOff() }

    private func tell(_ word: String, _ body: () -> Void) {
        told.append(word)
        if told.count > 40 { told.removeFirst(told.count - 40) }
        body()
    }

    func shown(_ on: Bool) {
        settle()
        store.inFront(on)
        if !on {
            tell("left") { store.left() }
            // as the page's own day sheet, which does not outlive its tab
            store.closeCard()
        }
        refreshMarker()
    }

    func visit(_ on: Bool) {
        tell(on ? "visit on" : "visit off") { store.visit(on) }
        refreshMarker()
    }

    /// No row of these tabs asks a question of the shell's: its end is the overlay's to say to VoiceOver.
    func question(_ on: Bool) {}
    var returnsFocus: Bool { false }

    func appActive(_ on: Bool) {
        away = !on
        refreshMarker()
        if on { store.appBack() }
    }

    func appLeft() { tell("left") { store.appLeft() } }

    func tearDown() {
        root = nil
        refreshMarker()
        store.tearDown()
        store.hooks = ProgressStore.Hooks()
        deck = nil
    }

    /// The native tab is what the owner sees and touches: never in a visit, where the page is, nor under the full workout.
    private var onScreen: Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        return root.rules.front == screen && root.covers
    }

    private var native: Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        return root.mode(of: screen) == .native
    }

    /// The page answers a read only while the tab is native.
    private func settle() { store.native(native) }

    /// `presenting.<tab>.marker` while the native tab covers the page and the app is in use: a death then turns that tab
    /// off for this shell and page build at the next launch; the programme's while a page of it is on the glass, and then
    /// that one alone.
    private func refreshMarker() {
        let want = !away && onScreen && isActive() ? ScreenMark(piece: store.programme.front == nil ? screen : "programme", page: pageBuild ?? "unknown") : nil
        markers.change(from: &marked, to: want, shell: shellBuild)
    }

    /// For the state report (the store's own rule: never a word of the owner's).
    func describe() -> [String: Any] {
        ["made": deck != nil, "onScreen": onScreen, "marker": marked?.page ?? NSNull(), "told": told, "store": store.describe()]
    }
}
#endif
