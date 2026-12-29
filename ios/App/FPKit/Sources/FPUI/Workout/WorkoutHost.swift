#if os(iOS)
import Foundation
import UIKit
import FPCore

extension WorkoutModel: NativeTabModel {
    var leftOut: Int { skipped.count }
}

extension ShellBridge.Binding {
    /// The host of the native workout, for the probe's steps and report.
    var workout: WorkoutHost? { tabs["workout"] as? WorkoutHost }
}

/// What stands behind the native workout for one binding (build 68). To the bridge it is one more native tab, by the name of
/// its piece: its models, its dismissal, a new document and the app's moments come the same way. To the root it is a layer
/// with two sizes, and the root alone decides where it stands: this asks it, and hears of every move (`placed`).
@MainActor
final class WorkoutHost: NativeTabHost {
    let store = WorkoutStore()
    /// The page build a marker names (the linked document's).
    var pageBuild: String? { didSet { if pageBuild != oldValue { refreshMarker() } } }

    private let shellBuild: String
    private let markers: ScreenMarkers
    /// Whether the app is in use (a death while it is not says nothing about this screen).
    private let isActive: () -> Bool
    private var away = false
    private(set) var full: WorkoutFullController?
    private var small: WorkoutBarView?
    private weak var root: UIViewController?
    /// The page build the marker on disk names; nil while there is none.
    private var marked: String?
    /// What the owner feels (tests set their own).
    var feel: (WorkoutDesk.Feel) -> Void = WorkoutHost.haptic
    var say: (String) -> Void = { UIAccessibility.post(notification: .announcement, argument: $0) }
    var awake: (Bool) -> Void = { Awake.shared.hold("workout", $0) }
    var draw: (WorkoutBarView) -> Void = { $0.draw() }

    init(shellBuild: String, pageBuild: String?, folder: URL, isActive: @escaping () -> Bool) {
        self.shellBuild = shellBuild
        self.pageBuild = pageBuild
        self.isActive = isActive
        markers = ScreenMarkers(folder: folder)
    }

    var snapshot: Intent { .workoutSnapshot }
    /// The full workout has no bar under it: its bottom button takes the bar's place, and a message stands 4 above it, not
    /// the 16 it keeps from a bar: it lies in the strip that is kept for it under the answers (`WorkoutScreen`'s slot).
    var over: CGFloat { full.map { max(0, $0.over - (SettingsToastView.gap - 4)) } ?? 0 }
    var sheet: CGFloat { full?.sheets.reach ?? 0 }

    func connect(ask: @escaping (Intent, @escaping (PageLink.Outcome) -> Void) -> Void, toast: @escaping (ToastRequest) -> Void) {
        store.hooks.toast = toast
        store.hooks.size = { [weak self] size, owner in
            guard #available(iOS 26.0, *), let root = self?.root as? RootTabController else { return }
            root.setWorkout(size == .full ? .full : .small, owner: owner)
        }
        store.hooks.go = { [weak self] tap in
            guard #available(iOS 26.0, *), let root = self?.root as? RootTabController else { return }
            switch tap {
            case .tab(let id): root.select(id, source: .tap)
            case .chat:
                root.select("coach", source: .tap)
                if root.coachMode == .native { ask(.coachHomeOpenChat) { _ in } }
            default: return
            }
            root.beginRest(whole: true)
        }
        store.hooks.chosen = { [weak self] in
            guard #available(iOS 26.0, *), let root = self?.root as? RootTabController else { return }
            root.beginRest(whole: true)
        }
        store.hooks.share = { [weak self] png, name in self?.full?.share(png, as: name) }
        store.hooks.feel = { [weak self] f in self?.feel(f) }
        store.hooks.say = { [weak self] words in self?.say(words) }
        store.hooks.awake = { [weak self] on in self?.awake(on) }
        store.hooks.sheet = { [weak self] in self?.full?.sheets.follow() }
    }

    func connect(said: @escaping (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void) { store.hooks.ask = said }

    private static func haptic(_ f: WorkoutDesk.Feel) {
        switch f {
        case .set: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .record: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .done: UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    func update(_ m: WorkoutModel) -> Bool {
        // before the model's own wish: a summary that comes while the workout is small takes the small bar away
        if #available(iOS 26.0, *), let root = root as? RootTabController, native { root.workoutFiled = m.state == .end }
        defer { if size == .small { small.map(draw) } }   // in this model's own section
        return store.apply(m)
    }

    /// The small bar comes up in `comes`, and what stands on it draws before this returns, with the workout's mark on disk: a
    /// death in there turns the workout off alone.
    func smallComes(_ comes: () -> Void) {
        let mark = marked == nil && isActive()
        if mark { markers.write("workout", page: pageBuild ?? "unknown", shell: shellBuild) }
        comes()
        small.map(draw)
        if mark, marked == nil { markers.remove("workout") }
    }

    /// Both sizes are made here, in the room the root wears, so their first frame is right before a model is read.
    @available(iOS 26.0, *)
    func present(in root: RootTabController) -> Bool {
        guard let m = store.model else { return false }
        self.root = root
        if full == nil {
            let c = WorkoutFullController(store: store), bar = WorkoutBarView(store: store)
            (full, small) = (c, bar)
            root.installWorkout(full: c, small: bar)
        }
        root.workoutFiled = m.state == .end
        root.setWorkout(store.present() == .full ? .full : .small)
        return native
    }

    func dismiss() {
        if #available(iOS 26.0, *), let root = root as? RootTabController { root.setWorkout(.web) }
        placed()
    }

    /// The root has put the workout somewhere, or taken it away.
    func placed() {
        store.placed(size)
        refreshMarker()
    }

    func forgetModels(keep: Bool) { store.documentGone(keep: keep) }

    /// The page has put the workout back from what it kept: where the glass is now it hears again, in case that changed
    /// while no page was there.
    func linked() {
        guard let size else { return }
        store.hooks.ask(.workoutAt(size: size.rawValue)) { _, _ in }
    }

    func retap() {}

    func shown(_ on: Bool) { refreshMarker() }

    func visit(_ on: Bool) {
        store.visit(on)
        refreshMarker()
    }

    func question(_ on: Bool) {}
    var returnsFocus: Bool { false }

    func appActive(_ on: Bool) {
        away = !on
        refreshMarker()
        store.active(on)
    }

    func appLeft() {}

    func tearDown() {
        root = nil
        refreshMarker()
        store.tearDown()
        store.hooks = WorkoutStore.Hooks()
        (full, small) = (nil, nil)
    }

    private var size: WorkoutModel.Size? {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return nil }
        switch root.workout {
        case .web: return nil
        case .full: return .full
        case .small: return .small
        }
    }

    private var native: Bool { size != nil }

    /// The full workout is what the owner sees and touches: never in a visit, where the page is.
    private var onScreen: Bool {
        guard #available(iOS 26.0, *), let root = root as? RootTabController else { return false }
        return root.rules.front == "workout" && root.covers
    }

    /// `presenting.workout.marker` while the full workout covers the page and the app is in use: a death then turns the native
    /// workout off for this shell and page build at the next launch, and the page's own stands there.
    private func refreshMarker() {
        let want = !away && onScreen && isActive() ? pageBuild ?? "unknown" : nil
        guard want != marked else { return }
        marked = want
        if let want { markers.write("workout", page: want, shell: shellBuild) } else { markers.remove("workout") }
    }

    /// For the state report (the store's own rule: never a word of the owner's).
    func describe() -> [String: Any] {
        ["made": full != nil, "onScreen": onScreen, "marker": marked ?? NSNull(), "store": store.describe()]
    }
}

/// The iPhone's screen kept on, for whoever needs it: off again only when nobody does, and never for one who kept it on
/// before all of them.
@MainActor
final class Awake {
    static let shared = Awake(isOn: { UIApplication.shared.isIdleTimerDisabled }, set: { UIApplication.shared.isIdleTimerDisabled = $0 })

    private let isOn: () -> Bool
    private let set: (Bool) -> Void
    private var holders: Set<String> = []
    private var before = false

    init(isOn: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
        self.isOn = isOn
        self.set = set
    }

    func hold(_ who: String, _ on: Bool) {
        guard holders.contains(who) != on else { return }
        if on {
            if holders.isEmpty {
                before = isOn()
                set(true)
            }
            holders.insert(who)
        } else {
            holders.remove(who)
            if holders.isEmpty, !before { set(false) }
        }
    }

    func holds(_ who: String) -> Bool { holders.contains(who) }
}
#endif
