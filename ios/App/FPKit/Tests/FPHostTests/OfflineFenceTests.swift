#if os(iOS)
import Foundation
import WebKit
import XCTest
@testable import FPHost

/// The Debug `-fpOffline` document-start script (round C, O-1: the offline fence) run in a real web view over a stand-in
/// fetch, so nothing here touches the network: the page's fetch to an absolute http(s) URL whose host is not the loopback
/// is refused as a fetch with no connection is (CapacitorHttp's rejection), the GitHub Pages rule still refuses its own
/// way, and the loopback, relative and capacitor:// URLs reach the fetch underneath, which the script keeps as
/// __fpCapFetch.
@MainActor
final class OfflineFenceTests: XCTestCase {
    private var webView: WKWebView!
    private var scheme: CapacitorScheme!

    /// The fetch the shell finds at document start (Capacitor's patch, in the app): it records each URL it is asked
    /// for and answers 200 at once, never a network load.
    static let standIn = """
        window.__seen = []; window.fetch = function (u) { \
        window.__seen.push(String((u && u.url) || u)); \
        return Promise.resolve(new Response('stand-in', { status: 200 })); };
        """

    override func setUp() async throws {
        scheme = CapacitorScheme()
        scheme.pages["/index.html"] = "<!doctype html><title>fence</title><body>fence</body>"
        webView = makeWebView()
    }

    override func tearDown() async throws {
        webView = nil
        scheme = nil
    }

    private func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(scheme, forURLScheme: "capacitor")
        let content = config.userContentController
        content.addUserScript(WKUserScript(source: Self.standIn, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        for s in DebugOptions(arguments: ["App", "-fpOffline"]).documentStartScripts {
            content.addUserScript(WKUserScript(source: s, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        return WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: config)
    }

    /// Whether a page has loaded in this process yet (KTUIProxyTests' rule: the first web view in a fresh simulator can
    /// wait for WebKit's processes, so until one has loaded a view gets 60 s, five views at most; then 20 s).
    private static var warm = false

    private struct PageNeverLoaded: Error, CustomStringConvertible {
        let why: String
        var description: String { why }
    }

    private func load() async throws {
        let start = Date()
        var last = "nothing yet"
        for attempt in 1...(Self.warm ? 1 : 5) {
            if attempt > 1 { webView = makeWebView() }
            webView.load(URLRequest(url: URL(string: "capacitor://localhost/index.html")!))
            let began = Date()
            while Date().timeIntervalSince(began) < (Self.warm ? 20 : 60) {
                try await Task.sleep(nanoseconds: 50_000_000)
                if webView.isLoading { last = "still loading"; continue }
                let state = await readyState()
                if state == "complete" {
                    Self.warm = true
                    return
                }
                last = state
            }
        }
        let why = "the page never loaded in \(Int(Date().timeIntervalSince(start))) s (last: \(last))"
        XCTFail(why)
        throw PageNeverLoaded(why: why)
    }

    /// `document.readyState`, or why not (bounded: a WebKit process that never answers ends the read).
    private func readyState(within seconds: Double = 10) async -> String {
        await withCheckedContinuation { (c: CheckedContinuation<String, Never>) in
            var open = true
            webView.evaluateJavaScript("document.readyState") { value, error in
                guard open else { return }
                open = false
                if let s = value as? String { return c.resume(returning: s) }
                c.resume(returning: error.map { "\($0)" } ?? "nil")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                guard open else { return }
                open = false
                c.resume(returning: "no answer in \(Int(seconds)) s")
            }
        }
    }

    /// What the page's fetch did with `arg` (JavaScript that builds the argument): "passed" with the URL the stand-in
    /// was asked for, or "refused" with the rejection's constructor name, message and code.
    private func outcome(_ arg: String) async throws -> [String: Any] {
        let src = """
            var before = window.__seen.length, n0 = window.__fpOfflineFenced | 0;
            try { var r = await fetch(\(arg)); return { how: 'passed', status: r.status, asked: window.__seen.slice(before), fenced: (window.__fpOfflineFenced | 0) - n0 }; }
            catch (e) { return { how: 'refused', name: (e && e.constructor && e.constructor.name) || '', message: String(e && e.message),
                                 code: (e && e.code) || null, asked: window.__seen.slice(before), fenced: (window.__fpOfflineFenced | 0) - n0 }; }
            """
        let v = try await webView.callAsyncJavaScript(src, arguments: [:], in: nil, contentWorld: .page)
        return try XCTUnwrap(v as? [String: Any], "an answer for \(arg)")
    }

    func testTheOfflineFenceRefusesEveryHostButTheLoopback() async throws {
        try await load()
        // the fetch it found (the stand-in here, Capacitor's patch in the app) is kept as __fpCapFetch, under the fence
        let found = try await webView.callAsyncJavaScript("""
            var before = window.__seen.length; await window.__fpCapFetch('https://example.com/kept');
            return { kind: typeof window.__fpCapFetch, under: window.__fpCapFetch !== window.fetch, asked: window.__seen.slice(before) };
            """, arguments: [:], in: nil, contentWorld: .page)
        let kept = try XCTUnwrap(found as? [String: Any])
        XCTAssertEqual(kept["kind"] as? String, "function")
        XCTAssertEqual(kept["under"] as? Bool, true, "the page's fetch is the fence, the kept one is under it")
        XCTAssertEqual(kept["asked"] as? [String], ["https://example.com/kept"], "__fpCapFetch is the fetch the shell found")
        // refused, as a fetch with no connection is (nothing reaches the stand-in)
        for url in ["https://api.anthropic.com/v1/messages", "https://example.com/", "http://127.0.0.1.example.com/",
                    "http://localhost@example.com/", "http://[::1]:9/x", "HTTPS://API.ANTHROPIC.COM/v1/messages",
                    "http://localhost.example.com:8080/x", "https://127.0.0.2/x"] {
            // (WebKit's Request refuses a URL with credentials itself, before any fetch: the string and URL forms hold it)
            let forms = ["'\(url)'", "new URL('\(url)')"] + (url.contains("@") ? [] : ["new Request('\(url)', { method: 'POST', body: 'x' })"])
            for arg in forms {
                let o = try await outcome(arg)
                XCTAssertEqual(o["how"] as? String, "refused", "\(arg): \(o)")
                XCTAssertEqual(o["message"] as? String, "The Internet connection appears to be offline.", arg)
                XCTAssertEqual(o["code"] as? String, "NSURLErrorDomain", arg)
                XCTAssertEqual((o["asked"] as? [Any])?.count, 0, "\(arg): nothing reached the fetch underneath")
                XCTAssertEqual(o["fenced"] as? Int, 1, "\(arg): counted once")
            }
        }
        // a URL that does not parse is refused too
        let bad = try await outcome("'http://exa mple.com/'")
        XCTAssertEqual(bad["how"] as? String, "refused", "\(bad)")
        // passed through to the fetch underneath: the loopback (any port), relative and capacitor:// URLs
        for (arg, asked) in [("'http://127.0.0.1:9/x'", "http://127.0.0.1:9/x"), ("'http://localhost:8080/x'", "http://localhost:8080/x"),
                             ("'https://127.0.0.1:4443/v1/messages'", "https://127.0.0.1:4443/v1/messages"),
                             ("'http://LOCALHOST:7/x'", "http://LOCALHOST:7/x"),
                             ("'capacitor://localhost/x'", "capacitor://localhost/x"), ("'build.txt'", "build.txt"),
                             ("new Request('http://127.0.0.1:9/v1/messages', { method: 'POST', body: '{}' })", "http://127.0.0.1:9/v1/messages"),
                             ("new URL('http://localhost:1/y')", "http://localhost:1/y")] {
            let o = try await outcome(arg)
            XCTAssertEqual(o["how"] as? String, "passed", "\(arg): \(o)")
            XCTAssertEqual(o["asked"] as? [String], [asked], arg)
            XCTAssertEqual(o["fenced"] as? Int, 0, arg)
        }
        // GitHub Pages: refused its own way, first (tools and logs read its 'fpOffline'), and not counted as fenced
        for url in ["https://drizzy603.github.io/personal-trainer/build.txt?_=1", "https://drizzy603.github.io/personal-trainer/index.html"] {
            let o = try await outcome("'\(url)'")
            XCTAssertEqual(o["how"] as? String, "refused", url)
            XCTAssertEqual(o["message"] as? String, "fpOffline", url)
            XCTAssertEqual(o["fenced"] as? Int, 0, url)
            XCTAssertEqual((o["asked"] as? [Any])?.count, 0, url)
        }
    }

    /// A page stub put in after the fence (native-shell.py's STUB_JS) answers its own URLs before the fence sees them,
    /// and what it hands down meets the fence.
    func testAPageStubOnTopStillAnswers() async throws {
        try await load()
        let src = """
            var real = window.fetch;
            window.fetch = function (u) { if (String((u && u.url) || u).indexOf('anthropic') < 0) return real.apply(this, arguments);
              return Promise.resolve(new Response('{"stub":true}', { status: 200 })); };
            var a = await (await fetch('https://api.anthropic.com/v1/messages', { method: 'POST', body: '{}' })).text();
            var b = 'none'; try { await fetch('https://example.com/'); b = 'passed'; } catch (e) { b = e.message; }
            return { a: a, b: b, seen: window.__seen.length };
            """
        let answer = try await webView.callAsyncJavaScript(src, arguments: [:], in: nil, contentWorld: .page)
        let v = try XCTUnwrap(answer as? [String: Any])
        XCTAssertEqual(v["a"] as? String, #"{"stub":true}"#, "the stub answers the API's URL")
        XCTAssertEqual(v["b"] as? String, "The Internet connection appears to be offline.", "what it hands down is fenced")
        XCTAssertEqual(v["seen"] as? Int, 0)
    }
}
#endif
