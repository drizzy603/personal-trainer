#if os(iOS)
import Foundation
import UIKit
import FPCore

extension ProgressModel: NativeTabModel {
    var leftOut: Int { skipped.count }
}

extension ShellBridge.Binding {
    /// The host of the native Progress, for the probe's steps and report.
    var progress: ProgressHost? { tabs["progress"] as? ProgressHost }
}

/// The native Progress of one binding (build 66), as SettingsHost is of Settings: its store, its stack, made at the first
/// present and kept for the scene, and its crash marker. The tab root decides what is on screen, and this asks the root
/// (`onScreen`) and keeps no copy of the answer.
@MainActor
final class ProgressHost: NativeTabHost {
    let store = ProgressStore()
    /// The page build a marker names (the linked document's).
    var pageBuild: String? { didSet { if pageBuild != oldValue { refreshMarker() } } }

    private let shellBuild: String
    private let markers: ScreenMarkers
    /// Whether the app is in use (a death while it is not says nothing about this screen).
    private let isActive: () -> Bool
    private var away = false
    private var deck: ProgressDeck?
    private weak var root: UIViewController?
    /// The page build the marker on disk names; nil while there is none.
    private var marked: String?
    /// What the store was told of the shell's moments, the last 40 (the state report and the tests read it).
    var told: [String] = []

    private static let screen = "progress"

    init(shellBuild: String, pageBuild: String?, folder: URL, isActive: @escaping () -> Bool) {
        self.shellBuild = shellBuild
        self.pageBuild = pageBuild
        self.isActive = isActive
        markers = ScreenMarkers(folder: folder)
    }

    var snapshot: Intent { .progressSnapshot }

    func connect(ask: @escaping (Intent, @escaping (PageLink.Outcome) -> Void) -> Void, toast: @escaping (ToastRequest) -> Void) {
        store.hooks.ask = ask
        store.hooks.toast = toast
        store.hooks.raised = { [weak self] on in
            guard #available(iOS 26.0, *), let self, let root = self.root as? RootTabController else { return }
            self.deck?.raised(on)
            root.setCard(on, for: Self.screen)
        }
        store.hooks.share = { [weak self] png, name in self?.deck?.share(png, as: name) }
        store.hooks.tab = { [weak self] id in
            guard #available(iOS 26.0, *), let root = self?.root as? RootTabController else { return }
            root.select(id, source: .tap)
            root.beginRest(whole: true)
        }
    }

    func update(_ m: ProgressModel) -> Bool {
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
        root.install(stack, for: Self.screen)
        root.setCard(store.card != nil, for: Self.screen)
        root.setMode(.native, for: Self.screen)
        settle()
        return native
    }

    /// The stack and the document's model stay for the next present.
    func dismiss() {
        if #available(iOS 26.0, *), let root = root as? RootTabController { root.setMode(.web, for: Self.screen) }
        settle()
    }

    func forgetModels(keep: Bool) {
        tell(keep ? "gone keep" : "gone") { store.documentGone(keep: keep) }
    }

    func linked() { tell("linked") { store.linked() } }

    func retap() { tell("retap") { store.retap() } }

    private func tell(_ word: String, _ body: () -> Void) {
        told.append(word)
        if told.count > 40 { told.removeFirst(told.count - 40) }
        body()
    }

    func shown(_ on: Bool) {
        settle()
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

    /// No row of Progress asks a question of the shell's: its end is the overlay's to say to VoiceOver.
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

    /// The native Progress is what the owner sees and touches: never in a visit, where the page is.
    private var onScreen: Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        return root.selected == Self.screen && native && root.covers
    }

    private var native: Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        return root.mode(of: Self.screen) == .native
    }

    /// The page answers a read only while Progress is native.
    private func settle() { store.native(native) }

    /// `presenting.progress.marker` while the native Progress covers the page and the app is in use: a death then turns
    /// Progress off for this shell and page build at the next launch.
    private func refreshMarker() {
        let want = !away && onScreen && isActive() ? pageBuild ?? "unknown" : nil
        guard want != marked else { return }
        marked = want
        if let want { markers.write(Self.screen, page: want, shell: shellBuild) } else { markers.remove(Self.screen) }
    }

    /// For the state report (the store's own rule: never a word of the owner's).
    func describe() -> [String: Any] {
        ["made": deck != nil, "onScreen": onScreen, "marker": marked ?? NSNull(), "told": told, "store": store.describe()]
    }
}
#endif
