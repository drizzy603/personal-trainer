// A stand-in for the parts of Capacitor that ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift touches, built
// as a module named Capacitor so the tree's real plugin file compiles against it unchanged (tests/tools/plugin-callback,
// build 63 round C, C-N4).
//
// It mirrors Capacitor 8.3.1 (node_modules/@capacitor/ios, Capacitor/Capacitor/CapacitorBridge.swift 507-536, the block
// handleJSCall queues): on the bridge's serial `dispatchQueue` (CapacitorBridge.swift 131: DispatchQueue(label:
// "bridge")), ONE block builds the call, performs the plugin's @objc method, then reads `keepAlive` and, while it is set,
// `saveCall`s the call (storedCalls, CapacitorBridge.swift 396-410; `releaseCall` removes it). A resolve answers the page
// with `save: keepAlive` as Capacitor's success closure does (toJs(result:save:)). run.sh checks that the installed
// Capacitor is that version and that its handleJSCall still has that order, and says so loudly when it does not.
//
// `timing` places what the main thread does relative to that block, so the race N-R4 names happens on demand instead of
// once in many runs: `gap` lets main run everything queued so far between the keepAlive read and the save (a final answer
// released there is released before the call is stored: the call then stays stored until the next navigation's reset,
// a leak); `before` lets main run between perform and the read; `none` is Capacitor's own block, untouched.
import Foundation
import WebKit

public let CAPPluginReturnNone = "none"
public let CAPPluginReturnCallback = "callback"
public let CAPPluginReturnPromise = "promise"

public class CAPPluginMethod: NSObject {
    public let name: String
    public let returnType: String
    public init(name: String, returnType: String) {
        self.name = name
        self.returnType = returnType
    }
}

@objc public protocol CAPBridgeProtocol: NSObjectProtocol {
    var webView: WKWebView? { get }
    func saveCall(_ call: CAPPluginCall)
    func releaseCall(_ call: CAPPluginCall)
}

public protocol CAPBridgedPlugin {
    var identifier: String { get }
    var jsName: String { get }
    var pluginMethods: [CAPPluginMethod] { get }
}

open class CAPPlugin: NSObject {
    public weak var bridge: CAPBridgeProtocol?
}

/// One call from the page. Every answer is recorded (the harness reads them from the main thread and the bridge queue,
/// so every touch takes the lock).
public final class CAPPluginCall: NSObject, @unchecked Sendable {
    public struct Answer {
        public let save: Bool
        public let data: [String: Any]
    }

    public let callbackId: String
    public let methodName: String
    private let lock = NSLock()
    private var _keepAlive = false
    private var _answers: [Answer] = []
    private var _rejects: [String] = []
    public var options: [AnyHashable: Any]? = [:]

    public init(callbackId: String, methodName: String, options: [AnyHashable: Any] = [:]) {
        self.callbackId = callbackId
        self.methodName = methodName
        self.options = options
    }

    public var keepAlive: Bool {
        get { lock.withLock { _keepAlive } }
        set { lock.withLock { _keepAlive = newValue } }
    }

    /// As Capacitor's success closure: the page is answered with `save: keepAlive`.
    public func resolve(_ data: [String: Any] = [:]) {
        lock.withLock { _answers.append(Answer(save: _keepAlive, data: data)) }
    }

    public func reject(_ message: String, _ code: String? = nil, _ error: Error? = nil, _ data: [String: Any]? = nil) {
        lock.withLock { _rejects.append(message) }
    }

    public var answers: [Answer] { lock.withLock { _answers } }
    public var rejects: [String] { lock.withLock { _rejects } }
}

open class CapacitorBridge: NSObject, CAPBridgeProtocol {
    public enum Timing: String, CaseIterable {
        case none, before, gap
    }

    /// CapacitorBridge.swift 131.
    open private(set) var dispatchQueue = DispatchQueue(label: "bridge")
    public var webView: WKWebView? { nil }
    public var timing: Timing = .gap
    private let lock = NSLock()
    private var storedCalls: [String: CAPPluginCall] = [:]
    private var inFlight = 0

    public func saveCall(_ call: CAPPluginCall) { lock.withLock { storedCalls[call.callbackId] = call } }
    public func releaseCall(_ call: CAPPluginCall) { lock.withLock { storedCalls[call.callbackId] = nil } }
    /// The calls stored now (Capacitor keeps them until each is released or the next navigation's reset).
    public var stored: [String] { lock.withLock { storedCalls.keys.sorted() } }
    /// handleJSCall blocks queued and not yet run to their end.
    public var pending: Int { lock.withLock { inFlight } }

    /// The page's call of `method` on `plugin`: handleJSCall's block (CapacitorBridge.swift 507-536).
    public func handleJSCall(_ plugin: NSObject, _ call: CAPPluginCall) {
        let selector = NSSelectorFromString(call.methodName + ":")
        let timing = self.timing
        lock.withLock { inFlight += 1 }
        dispatchQueue.async { [weak self] in
            plugin.perform(selector, with: call)                         // CapacitorBridge.swift 532
            if timing == .before { DispatchQueue.main.sync {} }
            if call.keepAlive {                                          // 533
                if timing == .gap { DispatchQueue.main.sync {} }
                self?.saveCall(call)                                     // 534
            }
            self?.lock.withLock { self?.inFlight -= 1 }
        }
    }
}
