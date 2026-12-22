#if os(iOS)
import Foundation
import SwiftUI
import os.log
import FPCore

// The native Settings' store (build 65): the seam between the shell, which hosts and hands over the page's models, and
// the screens, which draw them and send what the owner pressed. As CoachHomeStore's: nothing here sees PageLink (only
// the outcome its hooks hand back), ShellBridge, the root or the web view, and nothing here decides a rule of the page's.
//
// The names and signatures are the agreement the shell's half and the screens' half are both built on. So far the store
// holds the page's newest model and nothing else: the presses, the pages opened and the page's document going are to come.

/// The page's newest SettingsModel, the pages open over the list, and where the presses go. One per web view binding.
@MainActor
public final class SettingsStore: ObservableObject {
    /// What the store asks of its host.
    public struct Hooks {
        /// An intent for the page, and how it ended (unwired: nothing is linked).
        public var ask: (Intent, @escaping (PageLink.Outcome) -> Void) -> Void = { _, done in done(.notLinked) }
        /// A toast of the store's own, shown where the page's forwarded ones are.
        public var toast: (ToastRequest) -> Void = { _ in }
        public init() {}
    }

    /// The page's newest model (nil before the first).
    @Published public private(set) var model: SettingsModel?
    /// The ids of the pages open over the list, the top one last ([] on the list).
    @Published public private(set) var path: [String] = []
    public var hooks = Hooks()

    public init() {}

    /// A model the link accepted. Within a document only a newer rev replaces the one drawn (false: stale, ignored); a
    /// model of another document replaces it whatever its rev.
    @discardableResult
    public func apply(_ m: SettingsModel) -> Bool {
        if let cur = model, cur.boot == m.boot, m.rev <= cur.rev { return false }
        model = m
        return true
    }

    /// The page's document went (a reload, a WebContent restart). `keep` (Settings is native): the model stays drawn
    /// until the next document's.
    public func documentGone(keep: Bool) {
        if !keep { model = nil }
    }

    /// The next document said hello and Settings is still its own: the presses reach it from here on.
    public func linked() {}

    /// The owner went to another tab.
    public func left() {}

    /// The Settings tab was tapped while it was already selected.
    public func retap() {}

    /// A visit to one of the page's own sheets from Settings began (the page is on screen) or ended.
    public func visit(_ on: Bool) {}

    /// The owner pressed a row, or set its value.
    public func press(_ id: String, value: String?) {}

    /// The binding is going: the model and the open pages go with it.
    public func tearDown() {
        model = nil
        path = []
    }

    /// What the probe reports: ids, counts and states, never a word typed, the key or the text of a file to import.
    public func describe() -> [String: Any] {
        ["rev": model?.rev ?? NSNull(), "boot": model?.boot ?? NSNull(), "path": path]
    }
}
#endif
