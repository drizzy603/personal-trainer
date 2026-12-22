#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// A transport that sends nothing on its own: the bridge's cases script what it answers (build 63).
@MainActor
final class ScriptedTransport: CoachTransport {
    var sends = true
    struct Started {
        let call: CoachFetchCall
        let key: String
        let mark: (() -> Void) -> Void
        let answer: (CoachFetchAnswer) -> Void
    }
    private(set) var started: [Started] = []
    private(set) var cancelled: [String] = []
    private var open: Set<String> = []

    func start(_ call: CoachFetchCall, key: String, mark: @escaping (() -> Void) -> Void, answer: @escaping (CoachFetchAnswer) -> Void) {
        started.append(Started(call: call, key: key, mark: mark, answer: answer))
        open.insert(key)
    }

    @discardableResult
    func cancel(_ key: String) -> Bool {
        cancelled.append(key)
        return open.remove(key) != nil
    }

    /// The attempt answers, as a live transport would from its delegate (only while it is open).
    func answer(_ i: Int, _ a: CoachFetchAnswer) {
        guard started.indices.contains(i), open.contains(started[i].key) else { return }
        if a.isFinal { open.remove(started[i].key) }
        started[i].answer(a)
    }

    /// An answer a transport should never give: after its final one, or after its cancel. The bridge must drop it.
    func late(_ i: Int, _ a: CoachFetchAnswer) {
        guard started.indices.contains(i) else { return }
        started[i].answer(a)
    }

    /// The attempts still open.
    var openKeys: [String] { open.sorted() }
}

/// What one coachFetch's callback heard: every answer the plugin would resolve, and whether each was the final one;
/// `released`: the times the shell ended the call with no answer (a `CancellationError`, which the plugin turns into a
/// release of the stored call and nothing for the page), `rejected` any other failure (the plugin would answer it as a
/// refusal).
@MainActor
final class Heard {
    var answers: [[String: Any]] = []
    var finals: [Bool] = []
    var released = 0
    var rejected = 0
    var last: [String: Any]? { answers.last }
    var summary: String {
        answers.map { a in
            [a["t"], a["reason"], a["code"], a["status"]].compactMap { $0.map { "\($0)" } }.joined(separator: " ")
        }.joined(separator: ", ")
    }
}

/// Build 63's bridge (DESIGN sections 2 and 3): the flag's `features` and its conditions, the status, `reset`, the
/// `stream` short section, the flag's features for the scene's next documents after the policy file moves.
@MainActor
final class StreamBridgeTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite: String!
    private var window: UIWindow!
    private var root: UIViewController!
    private var webView: WKWebView!

    override func setUp() async throws {
        try await WebKitWarmUp.ensure()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("fpstream-\(UUID().uuidString)", isDirectory: true)
        suite = "fp.stream.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        root = UIViewController()
        root.view = webView
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { window.windowScene = scene }
        window.rootViewController = root
        window.makeKeyAndVisible()
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        defaults?.removePersistentDomain(forName: suite)
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    /// Build 63's bridge: 61's pieces, shell "63"; a scripted transport unless `noTransport` (the default sends nothing)
    /// or `transport` names one.
    func bridge63(noTransport: Bool = false, transport: CoachTransport? = nil, policy: @escaping () -> Policy = { .defaults }) -> ShellBridge {
        let b = ShellBridge(defaults: defaults, folder: folder, shellBuild: "63", binary: ShellBridgeTests.build61, linkConfig: ShellBridgeTests.patient)
        b.osMajor = { 27 }
        if !noTransport { b.environment.coachTransport = transport ?? ScriptedTransport() }
        b.environment.policy = policy
        b.appActive = { true }
        return b
    }

    @discardableResult
    func install(_ b: ShellBridge, page: String = "P1") -> ShellInstall {
        b.install(webView: webView, presenter: root, pageBuild: page, launch: nil)
    }

    func message(_ b: ShellBridge, _ method: String, _ options: [String: Any]) async -> Result<[String: Any], Error> {
        await withCheckedContinuation { c in
            b.pageMessage(method, options: options, webView: webView) { c.resume(returning: $0) }
        }
    }

    func loadPage() async throws {
        webView.loadHTMLString(PageLinkTests.page, baseURL: URL(string: "https://fp.test/"))
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
            if !webView.isLoading, (try? await webView.evaluateJavaScript("typeof window.FPScreens")) as? String == "object" { return }
        }
        XCTFail("the stand-in page did not load")
    }

    /// The file a launch that died inside a `stream` section leaves.
    func leftOpen(shell: String = "63", page: String = "P1") throws {
        let m = try XCTUnwrap(SectionMarker(folder: folder, piece: .stream))
        XCTAssertTrue(m.begin(shell: shell, page: page))
        m.enter()   // and the process dies here
    }

    func streamStatus(_ b: ShellBridge) async throws -> [String: Any] {
        let st = try await message(b, "status", [:]).get()
        let features = try XCTUnwrap(st["features"] as? [[String: Any]])
        XCTAssertEqual(features.count, 1)
        return try XCTUnwrap(features.first { $0["name"] as? String == "stream" })
    }

    /// DESIGN section 2: the flag offers `features: ['stream']` only when a transport is installed, the policy's
    /// `screens.stream` is not "off" and no stream verdict stands for the (shell, page) pair; the status says why not.
    func testTheFlagOffersStreamOnlyWithATransportThePolicyAndNoVerdict() async throws {
        XCTAssertEqual(install(bridge63(noTransport: true)).features, [], "the default transport sends nothing: fail closed")
        let plain = bridge63(noTransport: true)
        install(plain)
        var s = try await streamStatus(plain)
        XCTAssertEqual(s["on"] as? Bool, false)
        XCTAssertEqual(s["why"] as? String, "unavailable")
        XCTAssertEqual(install(bridge63()).features, ["stream"])
        let on = bridge63()
        install(on)
        s = try await streamStatus(on)
        XCTAssertEqual(s["on"] as? Bool, true)
        XCTAssertNil(s["why"])
        XCTAssertEqual(s["canReset"] as? Bool, false)
        let offPolicy = bridge63(policy: { Policy(screens: ["stream": .off]) })
        XCTAssertEqual(install(offPolicy).features, [], "a flag built under an off policy carries no features")
        s = try await streamStatus(offPolicy)
        XCTAssertEqual(s["why"] as? String, "policy")
        XCTAssertEqual(s["canReset"] as? Bool, false)
        XCTAssertEqual(install(bridge63()).screens, ["coach"], "the screens are not the feature's")
    }

    /// DESIGN section 8, F-G: the flag offers `features: ['stream']` on iOS 18 and later only (the OS check injected):
    /// below it the status says off with why `os` (round C, C-N3: `{name: 'stream', on: false, why: 'os', canReset:
    /// false}`, named before a missing transport, the policy and a verdict), no Try again, a reset leaves it as it is (as
    /// it leaves `unavailable`), and a coachFetch is refused `off` before any request.
    func testTheFlagOffersStreamOnIOS18AndLaterOnly() async throws {
        for os in [17, 16] {
            let t = ScriptedTransport()
            let b = bridge63(transport: t)
            b.osMajor = { os }
            XCTAssertEqual(install(b).features, [], "iOS \(os): no features in the flag")
            let s = try await streamStatus(b)
            XCTAssertEqual(s["on"] as? Bool, false, "iOS \(os)")
            XCTAssertEqual(s["why"] as? String, "os", "iOS \(os)")
            XCTAssertEqual(s["canReset"] as? Bool, false, "iOS \(os): nothing to try again")
            XCTAssertEqual(Set(s.keys), ["name", "on", "why", "canReset"], "iOS \(os): the entry's shape")
            try await linked(b)
            refused(fetch(b, options()), "off", "iOS \(os)")
            XCTAssertTrue(t.started.isEmpty, "iOS \(os): no request")
            // a reset leaves it off for the OS: the status as it stands, the next document's flag still without features
            let st = try await message(b, "reset", ["screen": "stream"]).get()
            let after = try XCTUnwrap((st["features"] as? [[String: Any]])?.first)
            XCTAssertEqual([after["on"] as? Bool, after["canReset"] as? Bool], [false, false], "iOS \(os): reset")
            XCTAssertEqual(after["why"] as? String, "os", "iOS \(os): reset")
            let next = bridge63(transport: ScriptedTransport())
            next.osMajor = { os }
            XCTAssertEqual(install(next).features, [], "iOS \(os): still no features after the reset")
        }
        // with no transport on iOS 18 and later the why stays `unavailable`, and a reset leaves it as it leaves `os`
        let plain = bridge63(noTransport: true)
        install(plain)
        let st = try await message(plain, "reset", ["screen": "stream"]).get()
        let after = try XCTUnwrap((st["features"] as? [[String: Any]])?.first)
        XCTAssertEqual(after["why"] as? String, "unavailable")
        XCTAssertEqual([after["on"] as? Bool, after["canReset"] as? Bool], [false, false])
        for os in [18, 26, 27] {
            let b = bridge63()
            b.osMajor = { os }
            XCTAssertEqual(install(b).features, ["stream"], "iOS \(os)")
            let s = try await streamStatus(b)
            XCTAssertEqual(s["on"] as? Bool, true, "iOS \(os)")
        }
        // the OS is named before every other reason: no transport, the policy, a verdict
        try leftOpen()
        let makers: [(String, () -> ShellBridge)] = [("no transport", { self.bridge63(noTransport: true) }),
                                                     ("policy off", { self.bridge63(policy: { Policy(screens: ["stream": .off]) }) }),
                                                     ("a verdict", { self.bridge63() })]
        for (label, make) in makers {
            let b = make()   // made after the last one's install: the marker's verdict is in the book it reads
            b.osMajor = { 17 }
            XCTAssertEqual(install(b).features, [], "iOS 17, \(label)")
            let s = try await streamStatus(b)
            XCTAssertEqual(s["why"] as? String, "os", "iOS 17, \(label)")
            XCTAssertEqual(s["canReset"] as? Bool, false, "iOS 17, \(label): no Try again")
        }
        XCTAssertEqual(ShellBridge.loadBook(folder: folder, defaults: defaults).disabled.map { "\($0.piece) \($0.shell) \($0.page)" }, ["stream 63 P1"],
                       "the verdict the last case was named over")
    }

    /// DESIGN D8: a `stream` section left open (a death inside the transport's synchronous work) gives one verdict for its
    /// pair at the next launch, the file going; the flag then carries no features; `reset {screen:'stream'}` clears it
    /// for the next launch's flag and the status at once; the launch after finds nothing.
    func testAStreamMarkerMakesAVerdictForItsPairAndResetClearsIt() async throws {
        try leftOpen()
        let b = bridge63()
        XCTAssertEqual(install(b).features, [], "a flag built under a verdict carries no features")
        XCTAssertEqual(b.markersFound, ["stream@P1 shell 63"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("section.stream.marker").path), "it acts once")
        XCTAssertEqual(ShellBridge.loadBook(folder: folder, defaults: defaults).disabled.map { "\($0.piece) \($0.shell) \($0.page)" }, ["stream 63 P1"])
        XCTAssertEqual(b.launchCounts.markers, 1)
        var s = try await streamStatus(b)
        XCTAssertEqual(s["on"] as? Bool, false)
        XCTAssertEqual(s["why"] as? String, "crashes")
        XCTAssertEqual(s["canReset"] as? Bool, true)
        XCTAssertEqual(install(bridge63(), page: "P2").features, ["stream"], "another page build is clean")
        XCTAssertEqual(install(bridge63()).features, [], "the verdict holds for its pair at the next launch")
        // Try again
        let again = bridge63()
        install(again)
        let st = try await message(again, "reset", ["screen": "stream"]).get()
        let after = try XCTUnwrap((st["features"] as? [[String: Any]])?.first)
        XCTAssertEqual(after["on"] as? Bool, true, "the status answers the reset")
        s = try await streamStatus(again)
        XCTAssertEqual(s["canReset"] as? Bool, false)
        XCTAssertTrue(ShellBridge.loadBook(folder: folder, defaults: defaults).disabled.isEmpty, "the book is saved")
        XCTAssertEqual(install(bridge63()).features, ["stream"], "the next launch's flag")
        // a reset of a name this binary has neither as a screen nor as a feature is refused
        guard case .failure = await message(again, "reset", ["screen": "streams"]) else { return XCTFail("reset streams") }
    }

    /// Round D, C-5: the shell's log text for typing replies' state names each why as the status does, with what it
    /// means (the OS with its version and the iOS it needs), and About's reset says what it did: a stream verdict
    /// cleared (and typing replies on, or still off for the reason left), or nothing to reset.
    func testTheShellsLinesForTypingRepliesSayWhyAndWhatAResetDid() async throws {
        XCTAssertEqual(ShellBridge.describeStream(nil, os: 27), "on")
        XCTAssertEqual(ShellBridge.describeStream(.os, os: 17), "off (os: iOS 17, needs 18 or later)")
        XCTAssertEqual(ShellBridge.describeStream(.os, os: 16), "off (os: iOS 16, needs 18 or later)")
        XCTAssertEqual(ShellBridge.describeStream(.policy, os: 27), "off (policy: the policy file's screens.stream is off)")
        XCTAssertEqual(ShellBridge.describeStream(.crashes, os: 27), "off (crashes: a crash verdict for this shell and page build)")
        XCTAssertEqual(ShellBridge.describeStream(.unavailable, os: 27), "off (unavailable: no stream transport in this binary)")
        let b0 = bridge63()
        b0.osMajor = { 17 }
        XCTAssertEqual(b0.describeStream(.os), "off (os: iOS 17, needs 18 or later)", "the bridge's reads this iPhone's iOS")

        func reset(_ b: ShellBridge, _ screen: String) async throws -> String? {
            _ = try await message(b, "reset", ["screen": screen]).get()
            return b.lastResetLine
        }
        let head = "shell: reset stream (Settings > About): "
        // iOS 17 with a stream verdict: the verdict goes, typing replies stay off for the OS; then nothing to reset
        try leftOpen()
        let old = bridge63()
        old.osMajor = { 17 }
        install(old)
        var line = try await reset(old, "stream")
        XCTAssertEqual(line, head + "the crash verdict is cleared; typing replies stay off (os: iOS 17, needs 18 or later)")
        XCTAssertTrue(ShellBridge.loadBook(folder: folder, defaults: defaults).disabled.isEmpty, "the verdict is gone")
        line = try await reset(old, "stream")
        XCTAssertEqual(line, head + "nothing to reset; typing replies stay off (os: iOS 17, needs 18 or later)")
        // iOS 27 with a verdict: cleared, on from the next document; again: nothing to reset, on
        try leftOpen()
        let now = bridge63()
        install(now)
        line = try await reset(now, "stream")
        XCTAssertEqual(line, head + "the crash verdict is cleared; typing replies on from the next document")
        line = try await reset(now, "stream")
        XCTAssertEqual(line, head + "nothing to reset; typing replies stay on")
        // a verdict under a policy file that turns typing off: cleared, still off for the policy
        try leftOpen()
        let policy = bridge63(policy: { Policy(screens: ["stream": .off]) })
        install(policy)
        line = try await reset(policy, "stream")
        XCTAssertEqual(line, head + "the crash verdict is cleared; typing replies stay off (policy: the policy file's screens.stream is off)")
        // no transport: nothing to reset, off for it
        let none = bridge63(noTransport: true)
        install(none, page: "P2")
        line = try await reset(none, "stream")
        XCTAssertEqual(line, head + "nothing to reset; typing replies stay off (unavailable: no stream transport in this binary)")
        // the Coach's Try again (reset coach) clears a stream verdict too, and says so; without one it says what it did before
        try leftOpen()
        let coach = bridge63()
        install(coach)
        line = try await reset(coach, "coach")
        XCTAssertEqual(line, "shell: the owner turned coach back on (Settings > About): from the next document; "
                       + "typing replies' crash verdict is cleared too, typing replies on")
        line = try await reset(coach, "coach")
        XCTAssertEqual(line, "shell: the owner turned coach back on (Settings > About): from the next document")
        // the Coach tab's own reset leaves a stream verdict, and its line says nothing of typing replies
        try leftOpen()
        let home = bridge63()
        install(home)
        line = try await reset(home, "coachHome")
        XCTAssertEqual(line, "shell: the owner turned coachHome back on (Settings > About): from the next document")
        let s = try await streamStatus(home)
        XCTAssertEqual(s["why"] as? String, "crashes", "the stream verdict stands")
    }

    /// About's Try again for the Coach (its reset of `coach`) clears a stream verdict too (DESIGN D8).
    func testTheCoachsTryAgainClearsAStreamVerdict() async throws {
        try leftOpen()
        let b = bridge63()
        install(b)
        _ = try await message(b, "reset", ["screen": "coachHome"]).get()
        var s = try await streamStatus(b)
        XCTAssertEqual(s["why"] as? String, "crashes", "the Coach tab's own reset leaves it")
        _ = try await message(b, "reset", ["screen": "coach"]).get()
        s = try await streamStatus(b)
        XCTAssertEqual(s["on"] as? Bool, true)
    }

    /// The `stream` section is marked like the other kinds: a section open holds its byte at 1, a closed one at 0.
    func testTheStreamSectionHoldsItsMarkerWhileItRuns() throws {
        let b = bridge63()
        install(b)
        let url = folder.appendingPathComponent("section.stream.marker")
        var inside: UInt8?
        b.section("stream") { inside = (try? Data(contentsOf: url))?.last }
        XCTAssertEqual(inside, SectionMarker.inside)
        XCTAssertEqual(String(decoding: try Data(contentsOf: url), as: UTF8.self), "stream@P1 shell 63\n0")
    }

    /// Build 64 (S2): a `stream` section and every `model <screen>` section entered while the app is not active write no
    /// marker, inside or after (a swipe-away mid-reply is no crash); entered while active they hold 1 as before; a section
    /// skipped inside one that entered leaves the outer one's byte alone; `tabs` is written in any state.
    func testASectionEnteredWhileTheAppIsNotActiveWritesNoMarkerButTabsDoes() throws {
        let b = bridge63()
        install(b)
        let binding = try XCTUnwrap(b.binding)
        func byte(_ name: String) -> UInt8? { (try? Data(contentsOf: folder.appendingPathComponent(name)))?.last }
        let files = ["stream": "section.stream.marker", "coach": "model.coach.marker", "coachHome": "model.coachHome.marker", "tabs": "model.tabs.marker"]
        func run() -> [String: UInt8?] {
            var seen: [String: UInt8?] = [:]
            b.section("stream") { seen["stream"] = byte(files["stream"]!) }
            for s in ["coach", "coachHome", "tabs"] { b.modelSection(s, binding) { seen[s] = byte(files[s]!) } }
            return seen
        }
        b.appActive = { false }
        XCTAssertEqual(run(), ["stream": nil, "coach": nil, "coachHome": nil, "tabs": nil], "no marker inside")
        for f in files.values { XCTAssertNil(byte(f), "\(f): none left") }
        var tabs: UInt8?
        b.section("tabs") { tabs = byte("section.tabs.marker") }
        XCTAssertEqual(tabs, SectionMarker.inside, "the tab root's section is written in any state")
        b.appActive = { true }
        XCTAssertEqual(run(), ["stream": SectionMarker.inside, "coach": SectionMarker.inside, "coachHome": SectionMarker.inside, "tabs": SectionMarker.inside])
        for f in files.values { XCTAssertEqual(byte(f), SectionMarker.outside, "\(f): out again") }
        var outer: UInt8?
        b.section("stream") {
            b.appActive = { false }
            b.section("stream") {}
            outer = byte("section.stream.marker")
        }
        XCTAssertEqual(outer, SectionMarker.inside, "the skipped inner section left the outer one's byte at 1")
        XCTAssertEqual(byte("section.stream.marker"), SectionMarker.outside)
    }

    /// DESIGN D8: a policyChanged that turns `screens.stream` off adds a document-start script that drops the flag's
    /// `features` for the scene's later documents (the one on screen keeps what it booted with); turned back on, the
    /// next document finds it again.
    func testThePolicyTurningStreamOffDropsTheFlagsFeaturesForLaterDocuments() async throws {
        var policy = Policy.defaults
        let b = bridge63(policy: { policy })
        let decided = install(b)
        XCTAssertEqual(decided.features, ["stream"])
        webView.configuration.userContentController.addUserScript(WKUserScript(
            source: ShellFlag(contract: b.shell, screens: decided.screens, features: decided.features).script,
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        func features() async throws -> [String]? {
            try await webView.evaluateJavaScript("window.__FP_SHELL && window.__FP_SHELL.features || null") as? [String]
        }
        try await loadPage()
        var got = try await features()
        XCTAssertEqual(got, ["stream"])
        policy = Policy(screens: ["stream": .off])
        b.policyChanged(screens: ["stream"])
        got = try await features()
        XCTAssertEqual(got, ["stream"], "the document on screen keeps its flag (every coachFetch reads the policy anyway)")
        try await loadPage()
        got = try await features()
        XCTAssertNil(got, "the next document finds no features")
        let s = try await streamStatus(b)
        XCTAssertEqual(s["why"] as? String, "policy")
        b.policyChanged(screens: ["stream"])   // a second notice of the same state adds nothing
        policy = .defaults
        b.policyChanged(screens: ["stream"])
        try await loadPage()
        got = try await features()
        XCTAssertEqual(got, ["stream"], "back on for the next document")
        let scripts = webView.configuration.userContentController.userScripts.filter { $0.source.contains("features") }
        XCTAssertEqual(scripts.count, 3, "the flag's, the drop and the put back: nothing for the repeated notice")
    }

    // MARK: coachFetch and coachCancel (DESIGN section 2, D7, D8)

    static let canary = "sk-test-canary-63"

    /// One coachFetch through the callback path, as the plugin sends it.
    @discardableResult
    func fetch(_ b: ShellBridge, _ options: [String: Any], method: String = "coachFetch", from: WKWebView? = nil) -> Heard {
        let h = Heard()
        b.pageCallback(method, options: options, webView: from ?? webView) { result, final in
            switch result {
            case .success(let v):
                h.answers.append(v)
                h.finals.append(final)
            case .failure(let e) where e is CancellationError && final:
                h.released += 1
            case .failure:
                h.rejected += 1
            }
        }
        return h
    }

    func options(id: String = "a1", boot: String = "b1", url: String = CoachFetchCall.apiURL) -> [String: Any] {
        ["id": id, "boot": boot, "url": url,
         "headers": ["content-type": "application/json", "x-api-key": Self.canary, "anthropic-version": "2023-06-01",
                     "anthropic-dangerous-direct-browser-access": "true"],
         "body": #"{"model":"claude-sonnet-5-5","max_tokens":64,"messages":[{"role":"user","content":"Bench?"}]}"#,
         "idleMs": 180_000, "totalMs": 600_000]
    }

    /// The one answer of a refused call: a success, final, `{t:'fail', reason:'refused', code}`.
    func refused(_ h: Heard, _ code: String, _ what: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(h.rejected, 0, "never rejected \(what)", file: file, line: line)
        XCTAssertEqual(h.finals, [true], "one final answer \(what): \(h.summary)", file: file, line: line)
        XCTAssertEqual(h.last?["t"] as? String, "fail", what, file: file, line: line)
        XCTAssertEqual(h.last?["reason"] as? String, "refused", what, file: file, line: line)
        XCTAssertEqual(h.last?["code"] as? String, code, "\(what): \(h.summary)", file: file, line: line)
    }

    func linked(_ b: ShellBridge, boot: String = "b1") async throws {
        _ = try await message(b, "hello", ["v": 1, "page": "P1", "screens": ["coach"], "boot": boot]).get()
    }

    /// DESIGN section 2: coachFetch is never rejected. What does not read is a final refused `bad`, answered as a success;
    /// a call with no linked document, of another boot or from another web view is `stale`; a URL the transport does not
    /// send to is `url`, and in a Debug launch with -fpOffline the API's own is `offline`; an id already in flight is
    /// `bad`. None of them starts a request.
    func testEveryRefusalOfACoachFetchIsAFinalSuccessAndStartsNothing() async throws {
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        refused(fetch(b, options()), "stale", "before the shell is bound to a web view")
        install(b)
        refused(fetch(b, options()), "stale", "with no document linked")
        try await linked(b)
        refused(fetch(b, options(boot: "b0")), "stale", "another boot")
        refused(fetch(b, options(), from: WKWebView(frame: .zero)), "stale", "another web view")
        // what does not read
        refused(fetch(b, [:]), "bad", "nothing")
        for (what, change) in [("no body", ["body": NSNull()]), ("a header that is no string", ["headers": ["x-api-key": 7]]),
                               ("a body with its own stream key", ["body": #"{"stream":false,"model":"x"}"#]),
                               ("a body that is no object", ["body": "[1]"]), ("a total of 0", ["totalMs": 0]),
                               ("an idle bound that is no number", ["idleMs": "soon"]), ("an id that is no string", ["id": 7]),
                               ("no boot", ["boot": ""]), ("a header that breaks its line", ["headers": ["x-api-key": "a\r\nx-evil: 1"]]),
                               ("a header name with a space", ["headers": ["x api key": "a"]])] as [(String, [String: Any])] {
            var o = options()
            for (k, v) in change { o[k] = v }
            refused(fetch(b, o), "bad", what)
        }
        refused(fetch(b, options(), method: "coachStream"), "bad", "another method")
        // the URL: the API's own and nothing else (Debug: the loopback stand-in too)
        for url in ["https://api.anthropic.com/v1/messages?x=1", "https://api.anthropic.com/v1/complete", "http://api.anthropic.com/v1/messages",
                    "https://api.anthropic.com.evil.example/v1/messages", "https://example.com/v1/messages", "http://127.0.0.1/v1/messages",
                    "http://127.0.0.1:99999/v1/messages", "http://127.0.0.1:8763/v1/other", "http://10.0.0.2:8763/v1/messages", ""] {
            refused(fetch(b, options(url: url)), "url", url)
        }
        XCTAssertTrue(t.started.isEmpty, "no refusal started a request")
        // a call that reads starts one attempt; its id again while it is open is bad
        let first = fetch(b, options())
        XCTAssertEqual(t.started.map(\.key), ["b1/a1"])
        XCTAssertTrue(first.answers.isEmpty, "nothing answered until the transport answers")
        refused(fetch(b, options()), "bad", "an id already in flight")
        fetch(b, options(id: "a2", url: "http://127.0.0.1:8763/v1/messages"))
        fetch(b, options(id: "a3", url: "http://localhost:8763/v1/messages"))
        XCTAssertEqual(t.started.map(\.key), ["b1/a1", "b1/a2", "b1/a3"], "the Debug build's loopback stand-in passes")
        // a Debug launch with -fpOffline: the API's own URL is refused, so the page's own fetch (a tool's stub) answers
        let offline = bridge63(transport: t)
        offline.launchArguments = { ["App", "-fpOffline"] }
        install(offline)
        try await linked(offline)
        refused(fetch(offline, options(id: "a4")), "offline")
        fetch(offline, options(id: "a5", url: "http://127.0.0.1:8763/v1/messages"))
        XCTAssertEqual(t.started.map(\.key).last, "b1/a5")
        XCTAssertEqual(t.started.count, 4)
    }

    /// The transport's answers reach the page as successes, in order, the last one final; then the attempt is closed and
    /// anything said after it goes nowhere. What the transport is handed: the call as validated (the body with stream
    /// after its brace) and a `mark` that runs its synchronous work inside the `stream` short section.
    func testTheTransportsAnswersReachThePageInOrderAndTheFinalOneClosesTheAttempt() async throws {
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        install(b)
        try await linked(b)
        let h = fetch(b, options())
        let started = try XCTUnwrap(t.started.first)
        XCTAssertEqual([started.call.id, started.call.boot, started.call.url, started.key], ["a1", "b1", CoachFetchCall.apiURL, "b1/a1"])
        XCTAssertTrue(started.call.streamBody.hasPrefix(#"{"stream":true,"model":"claude-sonnet-5-5","#), started.call.streamBody)
        XCTAssertEqual(started.call.body, options()["body"] as? String, "the page's body as it sent it, for D3's re-issue")
        XCTAssertEqual(started.call.headers.values["x-api-key"], Self.canary)
        XCTAssertNil(started.call.headers.forNativeRequest[CoachHeaders.browserOnly])
        XCTAssertEqual([started.call.idleMs, started.call.totalMs], [180_000, 600_000])
        let marker = folder.appendingPathComponent("section.stream.marker")
        var inside: UInt8?
        started.mark { inside = (try? Data(contentsOf: marker))?.last }
        XCTAssertEqual(inside, SectionMarker.inside, "the transport's work runs inside the stream section")
        XCTAssertEqual(String(decoding: try Data(contentsOf: marker), as: UTF8.self), "stream@P1 shell 63\n0")
        t.answer(0, .live(id: "a1", seq: 1, texts: ["Hel"]))
        t.answer(0, .live(id: "a1", seq: 2, texts: ["Hello.", "Second block"]))
        t.answer(0, .done(id: "a1", status: 200, headers: ["content-type": "application/json", "request-id": "req_1"], body: #"{"id":"msg_1"}"#))
        XCTAssertEqual(h.rejected, 0)
        XCTAssertEqual(h.finals, [false, false, true])
        XCTAssertEqual(h.answers.map { $0["t"] as? String }, ["live", "live", "done"])
        XCTAssertEqual(h.answers.map { $0["id"] as? String }, ["a1", "a1", "a1"])
        XCTAssertEqual(h.answers[1]["seq"] as? Int, 2)
        XCTAssertEqual(h.answers[1]["texts"] as? [String], ["Hello.", "Second block"])
        XCTAssertEqual(h.answers[2]["status"] as? Int, 200)
        XCTAssertEqual(h.answers[2]["headers"] as? [String: String], ["content-type": "application/json", "request-id": "req_1"])
        XCTAssertEqual(h.answers[2]["body"] as? String, #"{"id":"msg_1"}"#)
        XCTAssertTrue(try XCTUnwrap(b.binding).attempts.isEmpty, "closed at its final answer")
        t.late(0, .live(id: "a1", seq: 3, texts: ["late"]))
        t.late(0, .fail(id: "a1", reason: .network, code: nil))
        XCTAssertEqual(h.answers.count, 3, "nothing after the final answer")
        // the id is free again, and a failure is a success for the plugin too
        let again = fetch(b, options())
        XCTAssertEqual(t.started.count, 2)
        t.answer(1, .fail(id: "a1", reason: .incomplete, code: nil))
        XCTAssertEqual(again.finals, [true])
        XCTAssertEqual(again.rejected, 0)
        XCTAssertEqual(again.last?["reason"] as? String, "incomplete")
        XCTAssertNil(again.last?["code"])
    }

    /// coachCancel (Stop, Clear chat, the page's backstop): the attempt's request goes at once, the cancel answers `{ok,
    /// known: true}`, and the attempt's own callback hears one final `cancelled`; nothing the transport says later is
    /// passed on. An id that is not open (or none) answers `known: false` and cancels nothing.
    func testCoachCancelEndsTheAttemptAndItsCallbackHearsCancelled() async throws {
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        install(b)
        var r = try await message(b, "coachCancel", ["id": "a1"]).get()
        XCTAssertEqual(r["known"] as? Bool, false, "nothing linked, nothing open")
        try await linked(b)
        let h = fetch(b, options())
        let other = fetch(b, options(id: "a2"))
        t.answer(0, .live(id: "a1", seq: 1, texts: ["Hel"]))
        r = try await message(b, "coachCancel", ["id": "a1"]).get()
        XCTAssertEqual(r["ok"] as? Bool, true)
        XCTAssertEqual(r["known"] as? Bool, true)
        XCTAssertEqual(t.cancelled, ["b1/a1"], "the request is cancelled at once")
        XCTAssertEqual(h.finals, [false, true])
        XCTAssertEqual(h.last?["t"] as? String, "fail")
        XCTAssertEqual(h.last?["reason"] as? String, "cancelled")
        XCTAssertEqual(h.last?["id"] as? String, "a1")
        XCTAssertNil(h.last?["code"])
        XCTAssertEqual(h.rejected, 0)
        t.late(0, .done(id: "a1", status: 200, headers: [:], body: "{}"))
        XCTAssertEqual(h.answers.count, 2, "nothing after the cancel")
        XCTAssertTrue(other.answers.isEmpty, "the other attempt is untouched")
        XCTAssertEqual(t.openKeys, ["b1/a2"])
        for options in [["id": "a1"], ["id": "zz"], [:], ["id": 7]] as [[String: Any]] {
            r = try await message(b, "coachCancel", options).get()
            XCTAssertEqual(r["ok"] as? Bool, true)
            XCTAssertEqual(r["known"] as? Bool, false, "\(options)")
        }
        XCTAssertEqual(t.cancelled, ["b1/a1"], "an id that is not open cancels nothing")
        XCTAssertEqual(h.answers.count, 2)
    }

    /// Build 64 (S5): the idle timer the live transport turned off while a reply types is given back when the page's
    /// link goes (a document gone, the scene's end), since the bridge cancels every attempt then.
    func testTheIdleTimerIsGivenBackWhenThePagesLinkGoes() async throws {
        final class AwakeBox { var on = false }
        let box = AwakeBox()
        let t = URLStreamTransport(configuration: StreamStub.configuration(), logger: { _ in }, background: .init(begin: { _, _ in 7 }, end: { _ in }),
                                   presence: .init(state: { .active }, center: NotificationCenter()),
                                   keepAwake: .init(isOn: { box.on }, set: { box.on = $0 }))
        var thinking = StreamStub.Reply()
        thinking.noResponse = true
        StreamStub.reset([thinking, thinking])
        let b = bridge63(transport: t)
        install(b)
        try await loadPage()
        try await linked(b)
        let h1 = fetch(b, options())
        XCTAssertTrue(box.on, "off while the reply types")
        // the document went
        try await linked(b, boot: "b2")
        XCTAssertFalse(box.on, "given back when the document went")
        XCTAssertEqual(h1.released, 1)
        let h2 = fetch(b, options(id: "a2", boot: "b2"))
        XCTAssertTrue(box.on, "off again for the next document's reply")
        // the scene's end
        b.sceneDisconnected(webView: webView)
        XCTAssertFalse(box.on, "given back at the scene's end")
        XCTAssertEqual(h2.released, 1)
        StreamStub.reset([])
    }

    /// D7: a document that goes takes its attempts with it, unanswered: at a hello of another boot, at a new document's
    /// start, at the binding's end. Their requests are cancelled, nothing is answered into the next document, and a call
    /// the document that went still had on its way is stale.
    func testADocumentThatGoesCancelsItsAttemptsAndNothingIsAnsweredAfter() async throws {
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        install(b)
        try await loadPage()
        try await linked(b)
        let h1 = fetch(b, options())
        t.answer(0, .live(id: "a1", seq: 1, texts: ["Hel"]))
        // a hello of another boot with no start seen: the linked document is gone
        try await linked(b, boot: "b2")
        XCTAssertEqual(t.cancelled, ["b1/a1"])
        XCTAssertEqual(h1.finals, [false], "unanswered: no final answer goes into the next document")
        XCTAssertEqual(h1.released, 1, "its stored call released (N-R4)")
        t.late(0, .done(id: "a1", status: 200, headers: [:], body: "{}"))
        XCTAssertEqual(h1.answers.count, 1)
        refused(fetch(b, options(id: "a9")), "stale", "a call of the document that went")
        // a new document's start
        let h2 = fetch(b, options(id: "a2", boot: "b2"))
        XCTAssertEqual(t.started.map(\.key), ["b1/a1", "b2/a2"])
        try await loadPage()
        XCTAssertEqual(t.cancelled, ["b1/a1", "b2/a2"])
        t.late(1, .live(id: "a2", seq: 1, texts: ["late"]))
        XCTAssertTrue(h2.answers.isEmpty, "nothing answered into the new document")
        XCTAssertEqual(h2.released, 1, "its stored call released")
        refused(fetch(b, options(id: "a3", boot: "b2")), "stale", "before the new document's hello")
        // the binding's end (the scene went)
        try await linked(b, boot: "b3")
        let h3 = fetch(b, options(id: "a4", boot: "b3"))
        b.sceneDisconnected(webView: webView)
        XCTAssertEqual(t.cancelled, ["b1/a1", "b2/a2", "b3/a4"])
        t.late(2, .done(id: "a4", status: 200, headers: [:], body: "{}"))
        XCTAssertTrue(h3.answers.isEmpty)
        XCTAssertEqual(h3.released, 1, "its stored call released")
        XCTAssertEqual([h1.rejected, h2.rejected, h3.rejected], [0, 0, 0], "a release is no refusal")
        XCTAssertTrue(t.openKeys.isEmpty)
        refused(fetch(b, options(id: "a5", boot: "b3")), "stale", "after the binding went")
    }

    /// F1 (DESIGN section 8, round D; D7's fourth trigger): a new main-frame load asked of the shell's web view through
    /// its API (Capacitor's `reload()` at a WebContent's death, the store's Put back) ends the document's attempts at
    /// once, before WebKit starts the load: the transport hears the cancel in the same turn as the reload, the page hears
    /// nothing (its stored call is released), and nothing else of the link moves then. The next document's start finds
    /// nothing left to cancel; its own coachFetch is taken and answered. With nothing in flight a load does nothing; in
    /// the background the same.
    func testANewPageAskedOfTheWebViewCancelsItsAttemptsAtOnceAndAnswersNothing() async throws {
        // the stand-in page from a scheme of the test's own, so the reloads load it again from here (nothing leaves the test)
        let pages = PageScheme()
        pages.pages = ["/index.html": PageLinkTests.page]
        let sw = ShellWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: pages.configuration())
        webView = sw
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        install(b)
        sw.load(URLRequest(url: PageScheme.url("/index.html")))   // a load told with nothing in flight (the launch's first)
        try await waitForPage(b, after: 0)
        XCTAssertTrue(t.cancelled.isEmpty, "the first load cancels nothing")
        try await linked(b)
        let binding = try XCTUnwrap(b.binding)
        let h = fetch(b, options())
        t.answer(0, .live(id: "a1", seq: 1, texts: ["Hel"]))
        let link = binding.link, documents = binding.documents
        XCTAssertNotNil(sw.reload(), "WebKit's own navigation comes back")
        // the same turn: no await between the reload and these reads
        XCTAssertEqual(t.cancelled, ["b1/a1"], "the request is cancelled at the reload, not at the next document's start")
        XCTAssertTrue(binding.attempts.isEmpty)
        XCTAssertEqual(h.finals, [false], "the page hears nothing: no final answer")
        XCTAssertEqual(h.released, 1, "its stored call is released")
        XCTAssertEqual(h.rejected, 0)
        XCTAssertEqual(binding.link, link, "nothing of the link moved at the announce: no document gone, no hello, the same link")
        XCTAssertEqual(binding.documents, documents, "no document counted")
        t.late(0, .done(id: "a1", status: 200, headers: [:], body: "{}"))
        XCTAssertEqual(h.answers.count, 1, "nothing after the cancel")
        // the new document: its start finds nothing to cancel, its hello links it, its coachFetch is taken and answered
        try await waitForPage(b, after: documents)
        XCTAssertEqual(t.cancelled, ["b1/a1"], "the next document's start cancelled nothing more")
        XCTAssertEqual(h.answers.count, 1)
        try await linked(b, boot: "b2")
        let h2 = fetch(b, options(id: "a2", boot: "b2"))
        XCTAssertEqual(t.started.map(\.key), ["b1/a1", "b2/a2"])
        t.answer(1, .live(id: "a2", seq: 1, texts: ["Hi"]))
        t.answer(1, .done(id: "a2", status: 200, headers: ["content-type": "application/json"], body: #"{"id":"msg_2"}"#))
        XCTAssertEqual(h2.finals, [false, true])
        XCTAssertEqual(h2.last?["t"] as? String, "done")
        XCTAssertEqual(h2.released, 0)
        // nothing in flight: a load does nothing
        let afterDocs = binding.documents
        XCTAssertNotNil(sw.reloadFromOrigin())
        XCTAssertEqual(t.cancelled, ["b1/a1"], "nothing open, nothing cancelled")
        XCTAssertEqual(h2.answers.count, 2)
        try await waitForPage(b, after: afterDocs)
        // in the background: the same (the announce reads no app state)
        try await linked(b, boot: "b3")
        _ = b.binding?.link.setForeground(false, at: Date())
        let h3 = fetch(b, options(id: "a3", boot: "b3"))
        let backLink = try XCTUnwrap(b.binding).link
        sw.load(URLRequest(url: PageScheme.url("/index.html")))
        XCTAssertEqual(t.cancelled, ["b1/a1", "b3/a3"], "cancelled at the load while the app is in the background")
        XCTAssertEqual(h3.finals, [], "unanswered")
        XCTAssertEqual(h3.released, 1)
        XCTAssertEqual(b.binding?.link, backLink, "the link unmoved")
        XCTAssertEqual(Set(pages.asked), ["/index.html"], "every document came from the test's own scheme")
    }

    /// F1 with two attempts open at once (round E, F1c): the bridge keeps the attempts by boot and id and refuses only a
    /// second one with the same id, so a document can have two in flight (the page keeps one at a time today). A new page
    /// asked of the web view ends every one: both requests cancelled, neither answered, both stored calls released, and
    /// the shell counts both (the count its log line says, which the probe's `newLoad` carries).
    func testANewPageAskedOfTheWebViewCancelsEveryAttemptOpen() async throws {
        let pages = PageScheme()
        pages.pages = ["/index.html": PageLinkTests.page]
        let sw = ShellWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: pages.configuration())
        webView = sw
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        install(b)
        sw.load(URLRequest(url: PageScheme.url("/index.html")))
        try await waitForPage(b, after: 0)
        try await linked(b)
        let binding = try XCTUnwrap(b.binding)
        #if DEBUG
        var events: [[String: Any]] = []
        ShellProbe.shared = ShellProbe(bridge: b) { events.append($0) }
        defer { ShellProbe.shared = nil }
        #endif
        let h1 = fetch(b, options())
        let h2 = fetch(b, options(id: "a2"))
        t.answer(0, .live(id: "a1", seq: 1, texts: ["Hel"]))
        XCTAssertEqual(t.openKeys, ["b1/a1", "b1/a2"], "two attempts of the document in flight")
        XCTAssertEqual(binding.attempts.count, 2)
        let documents = binding.documents
        XCTAssertNotNil(sw.reload())
        // the same turn: no await between the reload and these reads
        XCTAssertEqual(t.cancelled.sorted(), ["b1/a1", "b1/a2"], "every request is cancelled at the reload")
        XCTAssertTrue(t.openKeys.isEmpty)
        XCTAssertTrue(binding.attempts.isEmpty)
        XCTAssertEqual(h1.finals, [false], "the page hears nothing more of the one that had answered")
        XCTAssertEqual(h2.finals, [], "nor anything of the other")
        XCTAssertEqual([h1.released, h2.released], [1, 1], "each stored call is released")
        XCTAssertEqual([h1.rejected, h2.rejected], [0, 0])
        #if DEBUG
        let told = events.filter { $0["ev"] as? String == "newLoad" }
        XCTAssertEqual(told.count, 1, "\(told)")
        XCTAssertEqual(told.last?["form"] as? String, "reload")
        XCTAssertEqual(told.last?["cancelled"] as? Int, 2, "the shell counts both")
        #endif
        t.late(0, .done(id: "a1", status: 200, headers: [:], body: "{}"))
        t.late(1, .live(id: "a2", seq: 1, texts: ["late"]))
        XCTAssertEqual(h1.answers.count, 1, "nothing after the cancel")
        XCTAssertTrue(h2.answers.isEmpty)
        try await waitForPage(b, after: documents)
        XCTAssertEqual(t.cancelled.count, 2, "the next document's start cancelled nothing more")
        XCTAssertEqual(Set(pages.asked), ["/index.html"], "every document came from the test's own scheme")
    }

    /// Waits until a document after the binding's `after`th has started and the stand-in page is up.
    func waitForPage(_ b: ShellBridge, after: Int) async throws {
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
            if (b.binding?.documents ?? 0) > after, !webView.isLoading,
               (try? await webView.evaluateJavaScript("typeof window.FPScreens")) as? String == "object" { return }
        }
        XCTFail("no new document after the \(after)th")
    }

    /// D8: the policy file is read at every coachFetch. Turned off, the next call is refused `off` before any request,
    /// with or without the policy's notice, while an attempt already open runs to its end; a stream verdict and a host
    /// with no transport refuse the same way.
    func testThePolicyIsReadAtEveryCoachFetchAndAnOpenAttemptRunsToItsEnd() async throws {
        var policy = Policy.defaults
        let t = ScriptedTransport()
        let b = bridge63(transport: t, policy: { policy })
        install(b)
        try await linked(b)
        let open = fetch(b, options())
        t.answer(0, .live(id: "a1", seq: 1, texts: ["Hel"]))
        policy = Policy(screens: ["stream": .off])
        refused(fetch(b, options(id: "a2")), "off", "read at the call, before any notice")
        b.policyChanged(screens: ["stream"])
        refused(fetch(b, options(id: "a3")), "off")
        XCTAssertEqual(t.started.count, 1, "zero requests after the flip")
        XCTAssertTrue(t.cancelled.isEmpty, "the open attempt is not cancelled")
        t.answer(0, .live(id: "a1", seq: 2, texts: ["Hello."]))
        t.answer(0, .done(id: "a1", status: 200, headers: ["content-type": "application/json"], body: #"{"id":"msg_1"}"#))
        XCTAssertEqual(open.finals, [false, false, true], "the attempt open at the flip ran to its end")
        XCTAssertEqual(open.last?["t"] as? String, "done")
        policy = .defaults
        fetch(b, options(id: "a4"))
        XCTAssertEqual(t.started.map(\.key), ["b1/a1", "b1/a4"], "back on at the next call")
        // a stream verdict for the pair
        try leftOpen()
        let verdict = bridge63(transport: t)
        install(verdict)
        try await linked(verdict)
        refused(fetch(verdict, options(id: "a5")), "off", "a stream verdict")
        // no transport installed: fail closed
        let none = bridge63(noTransport: true)
        install(none, page: "P2")
        _ = try await message(none, "hello", ["v": 1, "page": "P2", "screens": ["coach"], "boot": "b1"]).get()
        refused(fetch(none, options(id: "a6")), "off", "no transport")
        XCTAssertEqual(t.started.count, 2)
    }

    /// A slow page never trips the breaker: a reply's answers go back on the call's own callback, never as intents through
    /// the link, so however many come while the page answers nothing, no intent is sent or counted and the chat stays
    /// live.
    func testAStreamsAnswersNeverGoThroughTheLinkSoASlowPageTripsNothing() async throws {
        let t = ScriptedTransport()
        let b = bridge63(transport: t)
        install(b)
        try await loadPage()
        try await linked(b)
        let binding = try XCTUnwrap(b.binding)
        XCTAssertEqual(binding.link.liveScreens, ["coach"])
        let before = binding.pageLink.records.count
        let h = fetch(b, options())
        for i in 1 ... 300 { t.answer(0, .live(id: "a1", seq: i, texts: [String(repeating: "word ", count: i)])) }
        try await Task.sleep(nanoseconds: 300_000_000)
        t.answer(0, .done(id: "a1", status: 200, headers: [:], body: "{}"))
        XCTAssertEqual(h.answers.count, 301)
        XCTAssertEqual(binding.pageLink.records.count, before, "no intent was sent for any answer")
        XCTAssertEqual(binding.pageLink.pending, 0)
        XCTAssertEqual(binding.link.liveScreens, ["coach"], "the chat is still live")
        XCTAssertTrue(binding.link.book.screens.isEmpty, "nothing tripped: \(binding.link.book.screens)")
        let st = try await message(b, "status", [:]).get()
        let coach = try XCTUnwrap((st["screens"] as? [String: Any])?["coach"] as? [String: Any])
        XCTAssertEqual(coach["on"] as? Bool, true)
        XCTAssertTrue(coach["trip"] is NSNull, "\(coach)")
    }

    // MARK: coachLive (N4)

    /// The Heavyweight fixture as boot `boot`'s model JSON for a streaming turn: a reply loading under `liveId`.
    func streamingModelJSON(boot: String, rev: Int, liveId: String? = LiveFixtures.reply, loading: Bool = true) throws -> String {
        let url = CoachFixtures.coachDir.appendingPathComponent("heavyweight-chat.json")
        var o = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        o["boot"] = boot
        o["rev"] = rev
        o["loading"] = loading
        if let liveId { o["liveId"] = liveId }
        return String(decoding: try JSONSerialization.data(withJSONObject: o), as: UTF8.self)
    }

    /// coachLive's `json`: `{live: <the reply's entry over text>}` as the page's _nativeJSON writes it.
    func liveJSON(_ text: String, id: String = LiveFixtures.reply) -> String {
        let body: Any = text.isEmpty ? "" : ["k": "md", "blocks": [["k": "p", "r": [text]]]]
        let o: [String: Any] = ["live": ["id": id, "role": "assistant", "at": 1_791_600_000_000 as Double, "local": false, "error": false,
                                         "stopped": false, "pills": [], "body": body]]
        return String(decoding: (try? JSONSerialization.data(withJSONObject: o)) ?? Data(), as: UTF8.self)
    }

    /// DESIGN section 2 and 3: coachLive answers `{ok:true}` at once, whatever it carries; only the linked document's,
    /// while the chat is this document's, reaches the chat's store, by rev within the drawn model's boot, decoded and
    /// applied inside the `stream` short section (and `model coach`). What does not read (no boot, no rev, no `live`
    /// entry, one with no id) and what is not this document's is dropped, never touches the section and trips nothing.
    func testACoachLiveReachesTheChatOnlyFromTheLinkedDocumentInsideTheStreamSection() async throws {
        let b = bridge63()
        install(b)
        let marker = folder.appendingPathComponent("section.stream.marker")
        func live(_ options: [String: Any], _ what: String, file: StaticString = #filePath, line: UInt = #line) async throws {
            let r = try await message(b, "coachLive", options).get()
            XCTAssertEqual(r["ok"] as? Bool, true, "answered ok: \(what)", file: file, line: line)
        }
        // no document linked yet: dropped
        try await live(["boot": "b1", "rev": 1, "json": liveJSON("Add")], "before hello")
        _ = try await message(b, "hello", ["v": 1, "page": "P1", "screens": ["coach"], "boot": "b1"]).get()
        let binding = try XCTUnwrap(b.binding)
        let store = binding.screens.coach
        _ = try await message(b, "model", ["screen": "coach", "rev": 1, "json": try streamingModelJSON(boot: "b1", rev: 1)]).get()
        XCTAssertEqual(store.display?.liveId, LiveFixtures.reply, "the streaming turn's model is drawn")
        // what does not read, and what is another document's
        try await live(["rev": 2, "json": liveJSON("Add")], "no boot")
        try await live(["boot": "b1", "json": liveJSON("Add")], "no rev")
        try await live(["boot": "b1", "rev": 2, "json": #"{"not":"live"}"#], "no live entry")
        try await live(["boot": "b1", "rev": 2, "json": #"{"live":null}"#], "a null entry")
        try await live(["boot": "b1", "rev": 2, "json": liveJSON("Add", id: "")], "an entry with no id")
        try await live(["boot": "b1", "rev": 2, "json": "not json"], "no JSON")
        try await live(["boot": "b0", "rev": 2, "json": liveJSON("Add")], "another boot")
        XCTAssertNil(store.live.shown, "nothing shows")
        // (an entry that does not decode is dropped inside the section, where its decode runs; the rest before it)
        let afterDrops = (try? Data(contentsOf: marker)).map { String(decoding: $0, as: UTF8.self) }
        XCTAssertTrue(afterDrops == nil || afterDrops?.hasSuffix("\n" + String(UnicodeScalar(SectionMarker.outside))) == true,
                      "no dropped push was left inside the stream section: \(afterDrops ?? "-")")
        // the linked document's: shown, inside the stream section
        try await live(["boot": "b1", "rev": 2, "json": liveJSON("Add a set")], "the linked document's")
        XCTAssertEqual(store.live.shown?.id, LiveFixtures.reply)
        XCTAssertEqual(store.live.shown?.body.plainText, "Add a set")
        XCTAssertEqual(String(decoding: try Data(contentsOf: marker), as: UTF8.self).components(separatedBy: "\n").first, "stream@P1 shell 63",
                       "decoded and applied inside the stream section of the pair")
        XCTAssertEqual((try Data(contentsOf: marker)).last.map { $0 != SectionMarker.inside }, true, "and out of it again")
        // by rev within the boot: an older or equal rev is stale
        try await live(["boot": "b1", "rev": 2, "json": liveJSON("Add a set of five")], "the same rev")
        try await live(["boot": "b1", "rev": 1, "json": liveJSON("Add")], "an older rev")
        XCTAssertEqual(store.live.shown?.body.plainText, "Add a set")
        try await live(["boot": "b1", "rev": 3, "json": liveJSON("Add a set of five")], "a newer rev")
        XCTAssertEqual(store.live.shown?.body.plainText, "Add a set of five")
        // a retraction: the same id with an empty body; nothing shows, the turn still loads
        try await live(["boot": "b1", "rev": 4, "json": liveJSON("")], "a retraction")
        XCTAssertNil(store.live.shown)
        XCTAssertNil(store.lastLiveID)
        // nothing of this went through the link or counted against the chat
        XCTAssertEqual(binding.link.liveScreens, ["coach"])
        XCTAssertTrue(binding.link.book.screens.isEmpty, "nothing tripped: \(binding.link.book.screens)")
        // another document's hello: the push of the boot that went is dropped
        _ = try await message(b, "hello", ["v": 1, "page": "P1", "screens": ["coach"], "boot": "b2"]).get()
        try await live(["boot": "b1", "rev": 5, "json": liveJSON("Late words")], "the boot that went")
        XCTAssertNil(store.live.shown, "never drawn into another document's chat")
    }

    /// A document whose hello did not get the chat (the native chat off for it): its coachLive pushes are dropped before
    /// their decode, as its models would be.
    func testACoachLiveOfADocumentWithoutTheNativeChatIsDropped() async throws {
        let b = bridge63()
        install(b)
        _ = try await message(b, "hello", ["v": 1, "page": "P1", "screens": [] as [String], "boot": "b1"]).get()
        let r = try await message(b, "coachLive", ["boot": "b1", "rev": 1, "json": liveJSON("Add")]).get()
        XCTAssertEqual(r["ok"] as? Bool, true)
        XCTAssertNil(try XCTUnwrap(b.binding).screens.coach.live.shown)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("section.stream.marker").path),
                       "no stream section was entered")
    }
}
#endif
