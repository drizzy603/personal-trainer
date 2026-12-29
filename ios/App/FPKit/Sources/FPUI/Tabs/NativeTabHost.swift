#if os(iOS)
import Foundation
import FPCore

/// What the bridge and the overlay read of a native tab's model, whatever the tab draws from it.
protocol NativeTabModel {
    var rev: Int { get }
    var boot: String { get }
    /// The entries left out because this build does not read them.
    var leftOut: Int { get }
    /// The room: the shell's own toasts and questions take it from the newest model.
    var tokens: Tokens { get }
    var paper: Bool { get }
    var dynTypeOn: Bool { get }
    static func decode(json text: String) throws -> Self
}

/// What stands behind one native tab over the page, for one binding: its store, its stack, made at the first present and
/// kept for the scene, and its crash marker (`presenting.<id>.marker`). ShellBridge makes one for every row of the tab
/// root's table (`tabHosts`) and hands it the page's models and the owner's coming and going; the root decides what is on
/// screen, and a host keeps no copy of the answer.
@MainActor
protocol NativeTabHost: AnyObject {
    associatedtype Model: NativeTabModel

    /// The page build a marker names (the linked document's).
    var pageBuild: String? { get set }
    /// What asks the page for this tab's model: a new document's first.
    var snapshot: Intent { get }
    /// Where the store's intents and its own toasts go.
    func connect(ask: @escaping (Intent, @escaping (PageLink.Outcome) -> Void) -> Void, toast: @escaping (ToastRequest) -> Void)
    /// The same way to the page for a tab that reads what the page says beside a refusal (the Log's forms).
    func connect(said: @escaping (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void)

    /// The page's model, drawn whether or not the tab is on screen. False for one that is stale there too.
    func update(_ m: Model) -> Bool
    /// The page's document went; `keep` while the tab is native: the next document takes it over.
    func forgetModels(keep: Bool)
    /// The new document has taken the native tab over and its model is drawn.
    func linked()

    /// The tab turns native in `root`: false, and nothing changes, when the page has sent no model to open on.
    @available(iOS 26.0, *)
    func present(in root: RootTabController) -> Bool
    /// The tab is the page's own again.
    func dismiss()

    /// How far a button of its own stands up over the tab bar: the shell's toast goes above it.
    var over: CGFloat { get }
    /// How far a sheet of its own reaches up from the screen's bottom edge, over the bar: the toast goes above that too,
    /// or it would cover the sheet's Save.
    var sheet: CGFloat { get }

    /// A second tap on the tab.
    func retap()
    /// The native tab came on screen or left it (another tab, WEB, the fallback).
    func shown(_ on: Bool)
    /// A sheet of the page's opened over it, or went.
    func visit(_ on: Bool)
    /// The shell's question opened over it, or went; and whether its end is the store's to say to VoiceOver.
    func question(_ on: Bool)
    var returnsFocus: Bool { get }
    /// The app stopped being in use, or is again; and it went to the background.
    func appActive(_ on: Bool)
    func appLeft()
    /// The programme was switched off in the middle: none of its pages stays on the stack (build 69).
    func programmeOff()

    func tearDown()
    /// For the state report: ids, counts and states, never a word typed.
    func describe() -> [String: Any]
}

extension NativeTabHost {
    func connect(said: @escaping (Intent, @escaping (PageLink.Outcome, IntentReply?) -> Void) -> Void) {}
    var over: CGFloat { 0 }
    var sheet: CGFloat { 0 }
    func programmeOff() {}
}
#endif
