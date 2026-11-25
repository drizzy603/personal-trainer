import Foundation
import Capacitor
import UIKit
import WebKit

// Page to Swift for the native screens (build 60+, plan task C5; shell contract v1, decision.md section 6): the page's
// half of the screen bridge reaches FPKit's ShellBridge through this plugin. It is thin on purpose: every call hops to
// the main thread (as TrovoIconPlugin's do) and goes, with the web view it came from, to a host the App target sets (an
// adapter over FPUI's ShellBridge in AppDelegate.swift), because CapApp-SPM cannot depend on FPKit: the Capacitor CLI
// rewrites its Package.swift.
//
// Methods (the page sends them only with window.__FP_SHELL and this plugin both; FPCore PageMessage reads them):
//   hello({v, page, screens, boot})         -> {v, screens, up?} (v 0 and why when refused); 61 adds tabs? under a
//                                           live tab root, 62 doc on every reply (refusals too): the document's number
//                                           among its scene's documents that said hello, 1 for the first to say it
//                                           (FPCore HelloReply.doc)
//   bootDone({page})                        the end of the page's boot (disarms the store breaker)
//   present({screen}) / dismiss({screen})   rejects a present the shell will not make (the page shows its own)
//   model({screen, rev, json})              json = _nativeJSON(model)
//   toast({text, style, undo?})             while a native screen covers the page
//   confirm({id, title, body, confirm, cancel, tone})
//   log({text, level?})
//   status()                                Settings > About: every native screen of this binary, on or off and why,
//                                           and the shell's counters (FPCore ScreenStatus)
//   reset({screen})                         Settings > About's "Try the native chat again": the screen's crash verdicts
//                                           and breaker record go, for the next document; answers the status after
//   visibility({state, at?})                the page went hidden or visible while a native screen covered it (counted
//                                           when hidden while the app was in use)
//   selectTab({tab, intent?})               (61) tabs mode: select a tab before the page's local switch -> {tab, seq};
//                                           rejects "off: ..." with no live tab root, "bad-tab: ..." for another id
//   sheets({open})                          (61) tabs mode: an overlay covering the page's bar is open -> {bar}; "off: ..."
//   setSwitch({screen, on})                 (61) the shell's device switch for tabs -> the status; "no-switch: ..." else
//   coachFetch({id, boot, url, headers, body, idleMs, totalMs}, cb)
//                                           (63) a callback method: one attempt of a native-chat turn streamed natively;
//                                           live answers, then one final done or fail; never rejected (FPCore Stream)
//   coachCancel({id})                       (63) cancel that attempt -> {ok, known}
//   coachLive({boot, rev, json})            (63) the live reply's message entry for the native chat
// status() also takes {refresh: true} (61: a forced policy fetch first). A refusal new in 61 reads "<code>: <words>".

/// What the TrovoShell plugin needs from FPKit. Called on the main thread.
@MainActor
public protocol TrovoShellHost: AnyObject {
    /// One page message (`method`, its options) from the page in `webView`; `done` resolves or rejects the call.
    func shellMessage(_ method: String, options: [String: Any], webView: WKWebView?, done: @escaping (Result<[String: Any], Error>) -> Void)
    /// (63) One call of a callback method (coachFetch) from the page in `webView`: `answer` resolves it once per answer,
    /// `final` true on the last. A failure is resolved as a final refusal, never a rejection, except a
    /// `CancellationError`: the shell ended the call with nothing to tell the page (its document went or is being
    /// replaced, F1), and the call is released unanswered.
    func shellCallback(_ method: String, options: [String: Any], webView: WKWebView?,
                       answer: @escaping (Result<[String: Any], Error>, Bool) -> Void)
}

@objc(TrovoShellPlugin)
public class TrovoShellPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "TrovoShellPlugin"
    public let jsName = "TrovoShell"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "hello", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "bootDone", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "present", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "dismiss", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "model", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "toast", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "confirm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "log", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "status", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "reset", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "visibility", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "selectTab", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "sheets", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setSwitch", returnType: CAPPluginReturnPromise),
        // Build 63 (typing replies): coachFetch is a callback method (keepAlive, answered several times, never rejected).
        CAPPluginMethod(name: "coachFetch", returnType: CAPPluginReturnCallback),
        CAPPluginMethod(name: "coachCancel", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "coachLive", returnType: CAPPluginReturnPromise),
    ]

    /// Set by the App target before registration.
    public var host: TrovoShellHost?

    @objc func hello(_ call: CAPPluginCall) { forward("hello", call) }
    @objc func bootDone(_ call: CAPPluginCall) { forward("bootDone", call) }
    @objc func present(_ call: CAPPluginCall) { forward("present", call) }
    @objc func dismiss(_ call: CAPPluginCall) { forward("dismiss", call) }
    @objc func model(_ call: CAPPluginCall) { forward("model", call) }
    @objc func toast(_ call: CAPPluginCall) { forward("toast", call) }
    @objc func confirm(_ call: CAPPluginCall) { forward("confirm", call) }
    @objc func log(_ call: CAPPluginCall) { forward("log", call) }
    @objc func status(_ call: CAPPluginCall) { forward("status", call) }
    @objc func reset(_ call: CAPPluginCall) { forward("reset", call) }
    @objc func visibility(_ call: CAPPluginCall) { forward("visibility", call) }
    @objc func selectTab(_ call: CAPPluginCall) { forward("selectTab", call) }
    @objc func sheets(_ call: CAPPluginCall) { forward("sheets", call) }
    @objc func setSwitch(_ call: CAPPluginCall) { forward("setSwitch", call) }
    @objc func coachFetch(_ call: CAPPluginCall) {
        call.keepAlive = true
        forward("coachFetch", call, stored: StoredGate.after(savingOn: (bridge as? CapacitorBridge)?.dispatchQueue))
    }
    @objc func coachCancel(_ call: CAPPluginCall) { forward("coachCancel", call) }
    @objc func coachLive(_ call: CAPPluginCall) { forward("coachLive", call) }

    /// Calls arrive off the main thread, in the order the page made them; one hop to main keeps that order. A callback
    /// method's @objc body sets `keepAlive` before it forwards (coachFetch, 63): its call is never rejected (DESIGN section
    /// 2): every answer resolves it, the final one with `keepAlive` false and then the call released, and every failure
    /// before or during dispatch (no host, a host's error) resolves a final `{t:'fail', reason:'refused', code}`; a host's
    /// `CancellationError` releases the call with no answer (F1: its document went or is being replaced). The final
    /// answer and that release wait for `stored` (N-R4): Capacitor stores the call after this method returns, so the
    /// release must come after that store, never before it (a call released before it is stored stays stored until the
    /// next navigation).
    private func forward(_ method: String, _ call: CAPPluginCall, stored: StoredGate? = nil) {
        let callback = call.keepAlive
        var options: [String: Any] = [:]
        for (k, v) in call.options ?? [:] {
            if let key = k as? String { options[key] = v }
        }
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                if callback {
                    let settle = CallbackSettle(call: call, bridge: self?.bridge, stored: stored ?? StoredGate.alreadyOpen())
                    guard let self, let host = self.host else {
                        settle.answer(["t": "fail", "reason": "refused", "code": "off"], final: true)
                        return
                    }
                    host.shellCallback(method, options: options, webView: self.bridge?.webView) { result, final in
                        switch result {
                        case .success(let value): settle.answer(value, final: final)
                        case .failure(let error) where error is CancellationError: settle.release()
                        case .failure: settle.answer(["t": "fail", "reason": "refused", "code": "bad"], final: true)
                        }
                    }
                    return
                }
                guard let self, let host = self.host else {
                    call.reject("the native screens are not available")
                    return
                }
                host.shellMessage(method, options: options, webView: self.bridge?.webView) { result in
                    switch result {
                    case .success(let value): call.resolve(value)
                    case .failure(let error): call.reject(String(describing: error))
                    }
                }
            }
        }
    }
}

/// A callback method's answers to one call (63): a live answer resolves it as it comes (the call kept alive), the final
/// one resolves it with `keepAlive` false and releases it once Capacitor has stored it (`stored`), and nothing goes after
/// the final one. `keepAlive` is written only then: before the store, Capacitor's queue still reads it. `release` ends
/// the call the same way with no answer at all (the shell ended it for a document that went or is being replaced).
@MainActor
private final class CallbackSettle {
    private let call: CAPPluginCall
    private weak var bridge: CAPBridgeProtocol?
    private let stored: StoredGate
    private var settled = false

    init(call: CAPPluginCall, bridge: CAPBridgeProtocol?, stored: StoredGate) {
        self.call = call
        self.bridge = bridge
        self.stored = stored
    }

    func answer(_ value: [String: Any], final: Bool) {
        guard !settled else { return }
        guard final else { return call.resolve(value) }
        settled = true
        let call = self.call
        let bridge = self.bridge
        stored.afterStored { [weak bridge] in
            call.keepAlive = false
            call.resolve(value)
            bridge?.releaseCall(call)
        }
    }

    /// The call ends unanswered: released once Capacitor has stored it, nothing resolved (the page hears nothing).
    func release() {
        guard !settled else { return }
        settled = true
        let call = self.call
        let bridge = self.bridge
        stored.afterStored { [weak bridge] in
            call.keepAlive = false
            bridge?.releaseCall(call)
        }
    }
}

/// When Capacitor has stored a kept-alive call (63, N-R4). CapacitorBridge.handleJSCall (Capacitor 8.3.1) runs a call's
/// @objc method and then, in the same block on its serial `dispatchQueue`, `saveCall` when the call is kept alive. A
/// block the method queues on that queue cannot start before that block has returned, so it runs after the save, and
/// from it the gate opens on the main thread: a final answer that waits for the gate releases the call after Capacitor
/// stored it, never before (released first, the call would be stored afterwards and kept until the next navigation's
/// reset). The call's own hop to main is not held, so the page's calls keep their order; only the release waits. With
/// no CapacitorBridge (no queue to wait on) the gate opens one main-queue turn later.
final class StoredGate: @unchecked Sendable {
    // touched on the main thread only (made on Capacitor's queue, handed over through a dispatch)
    private var isOpen = false
    private var waiting: (@MainActor () -> Void)?

    /// A gate that opens once the blocks queued on `queue` before this call have run (a barrier: whatever the queue).
    static func after(savingOn queue: DispatchQueue?) -> StoredGate {
        let g = StoredGate()
        let toMain = { DispatchQueue.main.async { MainActor.assumeIsolated { g.opened() } } }
        if let queue { queue.async(flags: .barrier, execute: toMain) } else { toMain() }
        return g
    }

    /// A gate already open.
    static func alreadyOpen() -> StoredGate {
        let g = StoredGate()
        g.isOpen = true
        return g
    }

    @MainActor private func opened() {
        isOpen = true
        let w = waiting
        waiting = nil
        w?()
    }

    /// `body` now when the call was stored, else as soon as it is.
    @MainActor func afterStored(_ body: @escaping @MainActor () -> Void) {
        if isOpen { body() } else { waiting = body }
    }
}
