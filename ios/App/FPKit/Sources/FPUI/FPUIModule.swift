#if os(iOS)
import SwiftUI
import FPCore

/// FPUI: the native screens (iOS only).
///
/// Every source stays inside `#if os(iOS)`, so on the Mac this target builds as an empty module and
/// `swift test` still runs; FPUITests run with `xcodebuild test` on an iOS simulator.
///
/// - `Theme/RoomTheme.swift`: the room a screen draws in: FPCore's tokens as SwiftUI colours and
///   faces, the room's structural flavour (paper or studio), the clamped text size and its factor.
/// - `Theme/Fonts.swift`: the bundled faces (`Resources/Fonts`, made by mkfonts.py), registered at
///   runtime; family + weight to a face, WebKit's synthetic italic, tabular figures.
/// - `Theme/Type.swift`: the text size clamp and the web zoom's factor (1, 1.12, 1.24); CSS line boxes.
/// - `Coach/` (plan task C6): the native Coach chat. `CoachChatView` is the screen: header
///   (`CoachHeaderView`, the model switch per spec 114), the conversation (`CoachMessageViews`,
///   `CoachBlockViews`, `CoachInline`, `CoachEmptyState`), the composer (`CoachComposer`, photos
///   prepared by `CoachPhoto` as spec 20's rule says), forwarded toasts and confirms
///   (`CoachOverlays`). `CoachHost` is what it needs from its host (C7's CoachStore). Build 63: the conversation's
///   column (`ChatColumn`) holds only the room under a reply that was written in view, and the chat keeps that reply's
///   top where it stood on screen at its landing whatever the same model does to the rows above it (F3:
///   `CoachChatView.Landing.hold`, `keep`), at the landing's own measure only (round E: the measure carries the landing
///   key of the model it was laid out for, `ChatScroll.key`, so a later change above the reply is the scroll view's).
/// - `Coach/CoachHomeView.swift`, `Coach/CoachHomeStore.swift` (build 61, plan tasks N7, N8; contract 15.2): the
///   native Coach tab's root, which the shell hosts and N draws. `CoachHomeView` draws FPCore's CoachHomeModel (the
///   hub's groups of rows, or the connect screen with the key field) and sends `CoachHomeAction`s to its
///   `CoachHomeHost`; `CoachHomeStore` (one per web view binding, beside CoachStore) holds the page's newest model and
///   sends the presses as `coachHome.*` intents through its hooks, the key once as `setKey {secret}` and kept nowhere;
///   `CoachHomeRoot` is the view ScreenHost hosts as the Coach stack's root (the room's ground until a model, then the
///   hub), and `HubHeaderBottomKey` the meta row's bottom, for the toast anchor.
/// - The screen bridge (plan task C5): `ShellBridge` (the page's TrovoShell messages, the link per web view, the
///   breaker book, crash markers, `ShellWebView`), `PageLink` (intents into the page), `ScreenHost` (screens over the
///   page `.overFullScreen`, the toast window), `SlideTransition.swift` (the slide and the edge pan), `ShellProbe`
///   (Debug: tests/native-shell.sh).
/// - `Tabs/` (build 61, H4; iOS 26 and later): `RootTabController`, the tab root: the glass bar over Log, Progress, Coach
///   and Settings, one web view moved between the slots by one funnel (`select`) and never out of the window, strays
///   counted and redirected, the hold, the bar's state and numbers (`Tests/FPCoreTests/Fixtures/shell/bar.json`), the
///   Coach tab's modes per scene and the fallback's UI half; `TabSlots` (the web slots, the Coach slot with its web area,
///   its navigation controller and the WAITING ground); `TabBarLook` (the room on the bar and the Coach stack only).
/// - ScreenHost's stack mode (build 61, H5): under a live tab root the chat is pushed in the Coach tab's navigation
///   stack (`attachStack`, the root's answers as a `StackState`), never presented; the overlay stays for a classic root
///   and after the fallback (`detachStack`).
/// - `ShellMarkers.swift` (build 61, H6): `SectionMarker`, the short-section crash markers in `Application
///   Support/FPShell` beside 60's `presenting.<screen>.marker`: `section.tabs.marker` (the tab root's construction and
///   its own sections) and `model.<screen>.marker` (every model's decode and apply), a state byte flipped by `pwrite`
///   around each section, read at the next launch. `ShellSwitches.swift`: the shell's own device switches (the tab
///   bar's), `switches.json` read first and a UserDefaults copy.
/// - ShellBridge's tab root (build 61, H7): `install(..., launch:)` decides the scene's root before the page loads
///   (`ShellLaunch`, `ShellInstall`); `adopt(root:)` binds the RootTabController (the Coach tab's stack attached, the
///   root's hooks to the page through weak captures); `selectTab` and `sheets` drive it; `tabs.select` and `tabs.bar`
///   are restated once the link is idle, never resent; the TabsModel decodes inside `model tabs@`; `deepLink(_:)` is the
///   one warm deep-link entry for both roots (the URL an argument of `_trovoOpen`).
/// - ShellBridge II (build 61, H8): hello's `tabs {selected, seq, bar}`, the declines and the Coach tab's modes per scene
///   (WEB, the 3 s WAITING net, a NATIVE tab taken over); the fallback on the link's `fellBack` (the root's half, the
///   stack left, `screens.off` in order, covered off, `dropTabsScript` for the scene's later documents) from each trigger
///   (a hello, `dismiss tabs`, no hello, a trip, the policy, `setSwitch`); the status's root, fallback, switches and
///   policy check, `status {refresh}`; the composer's words on every `screens.off` for the chat, cleared on `took`.
/// - ShellProbe for the tab root (build 61, H11; Debug builds): `tapTab`/`retapTab` send the bar item's control
///   `.touchUpInside` (the item by TabsModel's `a11y`, the control by the title it draws), `stray`, `waitTab`, `navPop`,
///   `press {where: "hub"}` with its match count, `type` (its length only; never a draft for the key field) and
///   `nativeFocus` into the top screen's first text input, the state's `input` (the label VoiceOver reads, never the
///   text) and the page's tabs-mode fields, the App's hooks (`openURL`, `openURLOnActive`, `share`, `sceneCycle`), and
///   `funnel`, `screenChanged`, `trovoOpen` and `ping` events beside page events with their receipt times.
///   `ShellWebView.leftWindowAny` counts a move out of the window in any app state (in Release too: About's `leftAny`).
///   `ShellWebView.willLoad` (build 63, F1) is told of every new main-frame load asked through WKWebView's API before
///   WebKit takes it; ShellBridge then cancels the coachFetch attempts in flight, unanswered (ShellProbe's `newLoad`).
/// - The native Coach tab wired (build 61, H10; contract 15.2): ScreenHost keeps one `CoachHomeStore` per binding (`home`)
///   and hosts N's `CoachHomeRoot` on it once, as the Coach stack's root: `present("coachHome")` on the store's model
///   puts it there through the root's `setHome` (StackState's `setHome`, `setWeb`, `setResume` and the first frame's
///   room; the queue waits a turn after that still change), `dismiss("coachHome")` turns the tab WEB before the chat's
///   still pop, and the marker and the toast anchor (`HubHeaderBottomKey`) follow the stack's top; `describe()`'s stack
///   adds the home's route, rev, `connecting`, the key field's flag (never its text) and `homeGround`, and its `screens`
///   gives `coachHome`'s host (`stack`) while it is up. ShellBridge
///   decodes every `coachHome` model inside `model coachHome@`, asks a NATIVE tab's `coachHome.snapshot` at the resync,
///   and gives the root the home's route for its `describe()`. ShellProbe's `press {where: hub}` is an error under the
///   shell's confirm (delta 17.13).
/// - `Settings/` (build 65): the native Settings tab. `SettingsStore` (one per web view binding, beside CoachHomeStore)
///   holds the page's newest SettingsModel and sends the presses as `settings.*` intents through its hooks;
///   `SettingsNavigationController` is the tab's stack, the list at its root, drawn from the model alone. `SettingsHost`
///   (one per binding) joins them to the bridge and puts the stack into the root's Settings slot.
///
/// Later: CoachStore (C7).
public enum FPUIModule {
    /// The module's name: its folder under Sources/, and the category its log lines can use.
    public static let name = "FPUI"

    /// The FPKit modules FPUI builds on.
    public static let builtOn = [FPCoreModule.name]
}
#endif
