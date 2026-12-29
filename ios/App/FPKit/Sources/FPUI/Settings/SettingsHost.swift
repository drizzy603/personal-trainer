#if os(iOS)
import Foundation
import UIKit
import os.log
import FPCore

extension SettingsModel: NativeTabModel {
    var leftOut: Int { skipped }
}

extension ShellBridge.Binding {
    /// The host of the native Settings, for the probe's steps and report.
    var settings: SettingsHost? { tabs["settings"] as? SettingsHost }
}

/// The native Settings of one binding (build 65): its store, its stack, made at the first present and kept for the scene,
/// and its crash marker. ShellBridge owns it beside ScreenHost and hands it the page's models and the owner's coming and
/// going; the tab root decides what is on screen, and this asks the root (`onScreen`) and keeps no copy of the answer.
@MainActor
final class SettingsHost: NativeTabHost {
    let store = SettingsStore()
    /// The page build a marker names (the linked document's).
    var pageBuild: String? { didSet { if pageBuild != oldValue { refreshMarker() } } }

    private let shellBuild: String
    private let markers: ScreenMarkers
    /// Whether the app is in use (a death while it is not says nothing about this screen).
    private let isActive: () -> Bool
    private var away = false
    private var nav: SettingsNavigationController?
    private weak var root: UIViewController?
    /// The marker on disk, the piece and the page build it names; nil while there is none.
    private var marked: ScreenMark?
    /// What the store was told of the shell's moments, the last 40 (the state report and the tests read it).
    var told: [String] = []

    private static let screen = "settings"
    private static let log = Logger(subsystem: "app.kt.trainer", category: "screens")

    init(shellBuild: String, pageBuild: String?, folder: URL, isActive: @escaping () -> Bool) {
        self.shellBuild = shellBuild
        self.pageBuild = pageBuild
        self.isActive = isActive
        markers = ScreenMarkers(folder: folder)
    }

    var snapshot: Intent { .settingsSnapshot }

    func connect(ask: @escaping (Intent, @escaping (PageLink.Outcome) -> Void) -> Void, toast: @escaping (ToastRequest) -> Void) {
        store.hooks.ask = ask
        store.hooks.toast = toast
        store.programme.turned = { [weak self] in self?.refreshMarker() }
        store.programme.closed = { [weak self] in
            if #available(iOS 26.0, *), let root = self?.root as? RootTabController { root.beginRest(whole: true) }
        }
    }

    func connect(said: @escaping (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void) { store.hooks.said = said }

    func programmeOff() { store.programmeOff() }

    /// The page's model (its verdict the link's, its decode the bridge's), drawn whether or not Settings is on screen.
    /// False for one that is stale there too.
    func update(_ m: SettingsModel) -> Bool { store.apply(m) }

    /// Settings turns native in `root`: false, and nothing changes, when the page has sent no model to open on. The stack
    /// is made here, in the room the root wears, so its first frame is right before the model is read.
    @available(iOS 26.0, *)
    func present(in root: RootTabController) -> Bool {
        guard store.model != nil else { return false }
        self.root = root
        let stack = nav ?? SettingsNavigationController(store: store, room: root.look.room, paper: root.look.paper)
        nav = stack
        root.install(stack, for: Self.screen)
        root.setMode(.native, for: Self.screen)
        return root.mode(of: Self.screen) == .native
    }

    /// Settings is the page's own again. The stack and the document's model stay for the next present.
    func dismiss() {
        store.setAside()
        if #available(iOS 26.0, *), let root = root as? RootTabController { root.setMode(.web, for: Self.screen) }
    }

    /// The page's document went; `keep` while Settings is native: the next document takes it over.
    func forgetModels(keep: Bool) {
        tell(keep ? "gone keep" : "gone") { store.documentGone(keep: keep) }
    }

    /// The new document has taken the native Settings over and its model is drawn.
    func linked() { tell("linked") { store.linked() } }

    /// The button of a page of the programme, and the sheet over one.
    var over: CGFloat { store.programme.over }
    var sheet: CGFloat { store.programme.reach }

    /// A second tap on the tab.
    func retap() { tell("retap") { store.retap() } }

    private func tell(_ word: String, _ body: () -> Void) {
        told.append(word)
        if told.count > 40 { told.removeFirst(told.count - 40) }
        body()
    }

    /// The native Settings came on screen or left it (another tab, WEB, the fallback).
    func shown(_ on: Bool) {
        if !on { tell("left") { store.left() } }
        store.inFront(on)
        // the fallback turns it WEB by itself
        if #available(iOS 26.0, *), !on, (root as? RootTabController)?.mode(of: Self.screen) != .native { store.setAside() }
        refreshMarker()
    }

    func visit(_ on: Bool) {
        tell(on ? "visit on" : "visit off") { store.visit(on) }
        refreshMarker()
    }

    /// The shell's question opened over the native Settings, or went: VoiceOver goes back to the row that asked.
    func question(_ on: Bool) { store.question(on, here: onScreen) }

    /// A question's end is the store's to say to VoiceOver (`SettingsStore.question`), not the overlay's.
    var returnsFocus: Bool { onScreen && store.returnsFocus }

    /// The app stopped being in use, or is again: what was typed is as good as left, a half-typed key is not yet.
    func appActive(_ on: Bool) {
        away = !on
        if !on, onScreen { tell("away") { store.away() } }
        refreshMarker()
    }

    /// The app went to the background: it was left.
    func appLeft() { tell("left") { store.left() } }

    func tearDown() {
        store.setAside()
        root = nil
        refreshMarker()
        store.tearDown()
        store.hooks = SettingsStore.Hooks()
        nav = nil
    }

    /// The native list is what the owner sees and touches: never in a visit, where the page is.
    private var onScreen: Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        return root.selected == Self.screen && root.mode(of: Self.screen) == .native && root.covers
    }

    /// `presenting.settings.marker` while the native list covers the page and the app is in use: a death then turns
    /// Settings off for this shell and page build at the next launch; the programme's while a page of it is on the glass,
    /// and then that one alone.
    private func refreshMarker() {
        let want = !away && onScreen && isActive() ? ScreenMark(piece: store.programme.front == nil ? Self.screen : "programme", page: pageBuild ?? "unknown") : nil
        markers.change(from: &marked, to: want, shell: shellBuild)
    }

    /// For the state report: ids, counts and states, never a word typed (the store's own rule).
    func describe() -> [String: Any] {
        ["made": nav != nil, "onScreen": onScreen, "marker": marked?.page ?? NSNull(), "told": told, "store": store.describe()]
    }
}
#endif
