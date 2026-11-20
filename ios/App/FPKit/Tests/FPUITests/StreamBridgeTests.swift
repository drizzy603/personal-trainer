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
        let b = ShellBridge(defaults: defaults, folder: folder, shellBuild: "63", linkConfig: ShellBridgeTests.patient)
        b.osMajor = { 27 }
        if !noTransport { b.environment.coachTransport = transport ?? ScriptedTransport() }
        b.environment.policy = policy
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
}
#endif
