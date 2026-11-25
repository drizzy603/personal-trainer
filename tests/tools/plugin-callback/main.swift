// The driver (tests/tools/plugin-callback, build 63 round C, C-N4): the tree's real TrovoShellPlugin.swift (or the file
// run.sh was given), compiled with this file against CapacitorStandIn.swift, is called as Capacitor calls it
// (CapacitorBridge.handleJSCall's block on the bridge queue) and answered by a host that answers as FPUI's ShellBridge
// does. N-R4: a callback method's final answer releases its call; Capacitor stores a kept-alive call after the plugin's
// method returns; a release that comes before that store leaves the call stored after its final answer (until the next
// navigation's reset). Each case runs under every timing of CapacitorStandIn's Timing and passes when, once every answer
// came: no call is stored (else LEAK), each coachFetch had exactly one final answer and its live answers before it with
// `save` true, nothing was rejected, and the host heard the page's calls in the order the page made them. A released
// case (round D, F1: the host ends the call with a CancellationError, its document gone or being replaced) wants no
// final answer at all, its live answers only, and the call released once Capacitor stored it: nothing after the
// release reaches the page.
import Foundation
import WebKit
import Capacitor

/// A host that answers as ShellBridge does, per case: `script` answers each coachFetch; promise methods answer ok.
@MainActor final class Host: TrovoShellHost {
    var heard: [String] = []
    var script: (_ answer: @escaping (Result<[String: Any], Error>, Bool) -> Void) -> Void = { _ in }

    func shellMessage(_ method: String, options: [String: Any], webView: WKWebView?, done: @escaping (Result<[String: Any], Error>) -> Void) {
        heard.append(method + ":" + (options["id"] as? String ?? "-"))
        done(.success(["ok": true]))
    }

    func shellCallback(_ method: String, options: [String: Any], webView: WKWebView?, answer: @escaping (Result<[String: Any], Error>, Bool) -> Void) {
        heard.append(method + ":" + (options["id"] as? String ?? "-"))
        script(answer)
    }
}

struct HostError: Error {}

struct Case {
    let name: String
    let calls: Int
    /// The host's answers to each coachFetch (nil: no host at all).
    let script: ((_ answer: @escaping (Result<[String: Any], Error>, Bool) -> Void) -> Void)?
    /// Live answers each coachFetch should hear before its final one.
    let lives: Int
    /// A coachCancel right after each coachFetch (the page's Stop): the host must hear them in that order.
    var cancels = false
    /// (round D, F1) The host ends each call with a CancellationError: released unanswered, no final answer.
    var released = false
}

let refusal: [String: Any] = ["t": "fail", "reason": "refused", "code": "stale"]
let cases: [Case] = [
    // the race: a refusal answered at once on main (ShellBridge's stale, off, url, bad), inside the gap
    Case(name: "refused at once", calls: 20, script: { answer in answer(.success(refusal), true) }, lives: 0),
    // no host: the plugin's own final refusal (off)
    Case(name: "no host", calls: 5, script: nil, lives: 0),
    // the host's error: the plugin's final refusal (bad), never a rejection
    Case(name: "host error", calls: 5, script: { answer in answer(.failure(HostError()), true) }, lives: 0),
    // a final one main-queue turn later (a refusal after a hop)
    Case(name: "refused a turn later", calls: 10, script: { answer in
        DispatchQueue.main.async { answer(.success(refusal), true) }
    }, lives: 0),
    // a streamed attempt: two live answers at once, the final later
    Case(name: "live then final", calls: 10, script: { answer in
        answer(.success(["t": "live", "seq": 1, "texts": ["Hel"]]), false)
        answer(.success(["t": "live", "seq": 2, "texts": ["Hello"]]), false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            answer(.success(["t": "done", "status": 200]), true)
            answer(.success(["t": "live", "seq": 3, "texts": ["late"]]), false)   // after the final: never resolved
        }
    }, lives: 2),
    // Stop: a coachCancel right behind each coachFetch reaches the host after it (the call's own hop is not held)
    Case(name: "fetch then cancel", calls: 10, script: { answer in
        answer(.success(["t": "live", "seq": 1, "texts": ["Hi"]]), false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { answer(.success(["t": "fail", "reason": "cancelled"]), true) }
    }, lives: 1, cancels: true),
    // (round D, F1) the shell ends the call for a document that went or is being replaced: a CancellationError at once,
    // inside the gap: released unanswered, and only once Capacitor stored it
    Case(name: "released at once", calls: 20, script: { answer in answer(.failure(CancellationError()), true) }, lives: 0,
         released: true),
    // (round D, F1) a streamed attempt cut by a new page: its live answer, then the release; nothing after it is resolved
    Case(name: "live then released", calls: 10, script: { answer in
        answer(.success(["t": "live", "seq": 1, "texts": ["Hi"]]), false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            answer(.failure(CancellationError()), true)
            answer(.success(["t": "live", "seq": 2, "texts": ["late"]]), false)   // after the release: never resolved
            answer(.success(["t": "done", "status": 200]), true)                   // nor this
        }
    }, lives: 1, released: true),
]

let bridge = CapacitorBridge()
let plugin = TrovoShellPlugin()
plugin.bridge = bridge
let host = MainActor.assumeIsolated { Host() }

/// One case under one timing: whether it passed, and whether a call stayed stored after its final answer.
func run(_ c: Case, _ timing: CapacitorBridge.Timing) -> (ok: Bool, leak: Bool) {
    let label = "\(c.name) [\(timing.rawValue)]"
    bridge.timing = timing
    MainActor.assumeIsolated {
        host.heard = []
        if let s = c.script { host.script = s; plugin.host = host } else { plugin.host = nil }
    }
    var fetches: [CAPPluginCall] = []
    var order: [String] = []
    for i in 0 ..< c.calls {
        let id = "a\(i)"
        let f = CAPPluginCall(callbackId: "\(c.name)-\(timing.rawValue)-f\(i)", methodName: "coachFetch",
                              options: ["id": id, "boot": "b1", "url": "https://api.anthropic.com/v1/messages", "headers": [:], "body": "{}",
                                        "idleMs": 1000, "totalMs": 2000])
        fetches.append(f)
        bridge.handleJSCall(plugin, f)
        order.append("coachFetch:" + id)
        if c.cancels {
            bridge.handleJSCall(plugin, CAPPluginCall(callbackId: "\(c.name)-\(timing.rawValue)-c\(i)", methodName: "coachCancel", options: ["id": id]))
            order.append("coachCancel:" + id)
        }
    }
    // run the main thread until every block ran and every coachFetch had its final answer (a released case: the host
    // heard every call and none is stored) (or 10 s)
    let deadline = Date().addingTimeInterval(10)
    while Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        if c.released {
            if bridge.pending == 0, bridge.stored.isEmpty, MainActor.assumeIsolated({ host.heard.count }) == order.count { break }
        } else if bridge.pending == 0, fetches.allSatisfy({ f in f.answers.contains { a in !a.save } }) { break }
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))   // anything that would come late (it must not)
    let stored = bridge.stored
    let finals = fetches.map { f in f.answers.filter { !$0.save }.count }
    let lives = fetches.map { f in f.answers.filter { $0.save }.count }
    let lastIsFinal = fetches.allSatisfy { f in f.answers.last.map { a in !a.save } ?? false }
    let rejects = fetches.reduce(0) { $0 + $1.rejects.count }
    let heard = MainActor.assumeIsolated { host.heard }
    let inOrder = c.script == nil || heard == order
    var why: [String] = []
    let wantFinals = c.released ? 0 : 1
    if !stored.isEmpty { why.append("LEAK: \(stored.count) stored after their " + (c.released ? "release" : "final answers")) }
    if Set(finals) != [wantFinals] { why.append("finals per call \(Set(finals).sorted()), wanted [\(wantFinals)]") }
    if Set(lives) != [c.lives] { why.append("live answers per call \(Set(lives).sorted()), wanted [\(c.lives)]") }
    if !c.released, !lastIsFinal { why.append("an answer after a final one") }
    if rejects > 0 { why.append("\(rejects) rejected (a callback method is never rejected)") }
    if !inOrder { why.append("the host heard \(heard.prefix(6)) for \(order.prefix(6))") }
    if c.script == nil, !fetches.allSatisfy({ ($0.answers.last?.data["code"] as? String) == "off" }) { why.append("no host: not refused off") }
    if c.name == "host error", !fetches.allSatisfy({ ($0.answers.last?.data["code"] as? String) == "bad" }) { why.append("host error: not refused bad") }
    for f in fetches { bridge.releaseCall(f) }
    let ok = why.isEmpty
    print("\(label): \(c.calls) calls, stored after their \(c.released ? "release" : "final answers"): \(stored.count), finals per call \(Set(finals).sorted()), "
          + "lives per call \(Set(lives).sorted()), rejects \(rejects) -> " + (ok ? "ok" : why.joined(separator: "; ")))
    return (ok, !stored.isEmpty)
}

var failed: [String] = []
var leaks: [String] = []
for c in cases {
    for t in CapacitorBridge.Timing.allCases {
        let r = run(c, t)
        if !r.ok { failed.append("\(c.name) [\(t.rawValue)]") }
        if r.leak { leaks.append("\(c.name) [\(t.rawValue)]") }
    }
}
if failed.isEmpty {
    print("plugin-callback: PASS (\(cases.count) cases x \(CapacitorBridge.Timing.allCases.count) timings: no call stored after its final answer"
          + " or its release)")
    exit(0)
}
if !leaks.isEmpty { print("plugin-callback: LEAK: a call stayed stored after its final answer or its release in " + leaks.joined(separator: ", ")) }
print("plugin-callback: FAIL (\(failed.count) of \(cases.count * CapacitorBridge.Timing.allCases.count)): " + failed.joined(separator: ", "))
exit(1)
