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

    /// The fetch the shell finds at document start (Capacitor's patch, in the app): it records what it is handed (the
    /// URL; whether the argument is the very object the page passed, `window.__fpArg`, and its kind; the init, and
    /// whether it is the page's own, `window.__fpInit`, with its method, headers and body; a Request's method, headers
    /// and body; how many arguments came) and answers 200 at once, never a network load.
    static let standIn = """
        window.__seen = []; window.fetch = function (u, init) { \
        var isReq = typeof Request === 'function' && u instanceof Request; \
        var r = { url: String((u && u.url) || u), n: arguments.length, sameArg: u === window.__fpArg, sameInit: init === window.__fpInit, \
        kind: isReq ? 'Request' : (typeof URL === 'function' && u instanceof URL) ? 'URL' : typeof u, request: isReq }; \
        var hd = function (h) { var o = {}; if (!h) return o; if (typeof h.forEach === 'function') h.forEach(function (v, k) { o[k] = v; }); \
        else Object.keys(h).forEach(function (k) { o[k.toLowerCase()] = String(h[k]); }); return o; }; \
        if (init) { r.method = init.method || null; r.headers = hd(init.headers); r.body = init.body == null ? null : String(init.body); } \
        var done = function () { window.__seen.push(r); return new Response('stand-in', { status: 200 }); }; \
        if (isReq) { r.reqMethod = u.method; r.reqHeaders = hd(u.headers); return u.clone().text().then(function (t) { r.reqBody = t; return done(); }); } \
        return Promise.resolve().then(done); };
        """

    /// Capacitor's own `Capacitor.Exception` as native-bridge.js defines it (8.3.1, CapacitorException: an Error whose
    /// constructor takes the message, a code and data), put in before the fence as the app's bridge is.
    static let capacitorStandIn = """
        (function () { class CapacitorException extends Error { constructor(message, code, data) { super(message); \
        this.message = message; this.code = code; this.data = data; } } \
        window.Capacitor = { Exception: CapacitorException }; })();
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

    /// `capacitor`: the document also has Capacitor's bridge (its Exception) before the fence, as the app's does.
    private func makeWebView(capacitor: Bool = false) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(scheme, forURLScheme: "capacitor")
        let content = config.userContentController
        if capacitor { content.addUserScript(WKUserScript(source: Self.capacitorStandIn, injectionTime: .atDocumentStart, forMainFrameOnly: true)) }
        content.addUserScript(WKUserScript(source: Self.standIn, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        for s in DebugOptions(arguments: ["App", "-fpOffline"]).documentStartScripts {
            content.addUserScript(WKUserScript(source: s, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        return WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: config)
    }

    /// Whether a page has loaded in this process yet (KTUIProxyTests' rule: the first web view in a fresh simulator can
    /// wait for WebKit's processes, and on a GitHub runner that first view never finished its page while later views
    /// loaded at once, so until one has loaded a view that has not finished in 60 s is replaced by a new one, five views
    /// at most; then a page gets 20 s). This class cannot see FPUITests' WebKitWarmUp: the loop in `load` is its warm-up,
    /// and .github/scripts/fpkit-lint.sh lists it as reviewed (HOST_REVIEWED). A page that never loads ends its case.
    private static var warm = false

    private struct PageNeverLoaded: Error, CustomStringConvertible {
        let why: String
        var description: String { why }
    }

    private func load(capacitor: Bool = false) async throws {
        let start = Date()
        var last = "nothing yet"
        if capacitor { webView = makeWebView(capacitor: true) }
        for attempt in 1...(Self.warm ? 1 : 5) {
            if attempt > 1 { webView = makeWebView(capacitor: capacitor) }
            webView.load(URLRequest(url: URL(string: "capacitor://localhost/index.html")!))
            let began = Date()
            while Date().timeIntervalSince(began) < (Self.warm ? 20 : 60) {
                try await Task.sleep(nanoseconds: 50_000_000)
                if webView.isLoading { last = "still loading"; continue }
                let state = await readyState()
                if state == "complete" {
                    if !Self.warm { print("OfflineFenceTests: the first page loaded on view \(attempt) after \(Int(Date().timeIntervalSince(start))) s") }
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

    /// What the page's fetch did with `arg` (JavaScript that builds the argument) and `options` (JavaScript for the second
    /// argument, none when nil): "passed" with the URLs the stand-in was asked for (`asked`) and what it was handed
    /// (`calls`, the stand-in's records), or "refused" with the rejection's constructor (its name, and whether it is
    /// window.Capacitor.Exception or Error itself), message and code.
    private func outcome(_ arg: String, options: String? = nil) async throws -> [String: Any] {
        let call = options.map { _ in "fetch(window.__fpArg, window.__fpInit)" } ?? "fetch(window.__fpArg)"
        let src = """
            window.__fpArg = \(arg); window.__fpInit = \(options ?? "undefined");
            var before = window.__seen.length, n0 = window.__fpOfflineFenced | 0;
            var seen = function () { var c = window.__seen.slice(before); return { asked: c.map(function (x) { return x.url; }), calls: c }; };
            try { var r = await \(call); var s = seen();
                  return { how: 'passed', status: r.status, asked: s.asked, calls: s.calls, fenced: (window.__fpOfflineFenced | 0) - n0 }; }
            catch (e) { var s = seen(), C = window.Capacitor;
                        return { how: 'refused', name: (e && e.constructor && e.constructor.name) || '', message: String(e && e.message),
                                 code: (e && e.code) || null, isCapacitors: !!(C && C.Exception && e instanceof C.Exception && e.constructor === C.Exception),
                                 isError: !!(e && e.constructor === Error), asked: s.asked, calls: s.calls, fenced: (window.__fpOfflineFenced | 0) - n0 }; }
            """
        let v = try await webView.callAsyncJavaScript(src, arguments: [:], in: nil, contentWorld: .page)
        return try XCTUnwrap(v as? [String: Any], "an answer for \(arg)")
    }

    func testTheOfflineFenceRefusesEveryHostButTheLoopback() async throws {
        try await load()
        // the fetch it found (the stand-in here, Capacitor's patch in the app) is kept as __fpCapFetch, under the fence
        let found = try await webView.callAsyncJavaScript("""
            var before = window.__seen.length; await window.__fpCapFetch('https://example.com/kept');
            return { kind: typeof window.__fpCapFetch, under: window.__fpCapFetch !== window.fetch,
                     asked: window.__seen.slice(before).map(function (x) { return x.url; }) };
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
                XCTAssertEqual(o["isError"] as? Bool, true, "\(arg): with no Capacitor in the document, an Error itself: \(o)")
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
            let c = try XCTUnwrap((o["calls"] as? [[String: Any]])?.first, arg)
            XCTAssertEqual(c["sameArg"] as? Bool, true, "\(arg): the page's own argument handed down, not a copy: \(c)")
            XCTAssertEqual(c["n"] as? Int, 1, "\(arg): one argument, as the page gave")
        }
        // data: and blob: URLs are no http(s) load: handed down as they are (only http and https are fenced)
        for (arg, prefix, kind) in [("'data:text/plain,canary'", "data:text/plain,canary", "string"),
                                    ("new URL('data:application/json,{}')", "data:application/json,{}", "URL"),
                                    ("URL.createObjectURL(new Blob(['canary'], { type: 'text/plain' }))", "blob:", "string")] {
            let o = try await outcome(arg)
            XCTAssertEqual(o["how"] as? String, "passed", "\(arg): \(o)")
            XCTAssertEqual(o["fenced"] as? Int, 0, arg)
            let c = try XCTUnwrap((o["calls"] as? [[String: Any]])?.first, arg)
            XCTAssertTrue((c["url"] as? String)?.hasPrefix(prefix) == true, "\(arg): \(c)")
            XCTAssertEqual(c["kind"] as? String, kind, arg)
            XCTAssertEqual(c["sameArg"] as? Bool, true, arg)
        }
        // the loopback POSTs the coach makes: every argument handed down whole (the same objects, the init's method,
        // headers and body, a Request's own), never a string made of the URL
        let headers = "{ 'content-type': 'application/json', 'x-api-key': 'sk-fence-canary', 'anthropic-version': '2023-06-01' }"
        let body = #"'{"model":"claude-haiku-4-5","messages":[]}'"#
        for (arg, kind) in [("'http://127.0.0.1:9/v1/messages'", "string"), ("new URL('http://localhost:9/v1/messages')", "URL")] {
            let o = try await outcome(arg, options: "{ method: 'POST', headers: \(headers), body: \(body) }")
            XCTAssertEqual(o["how"] as? String, "passed", "\(arg): \(o)")
            let c = try XCTUnwrap((o["calls"] as? [[String: Any]])?.first, arg)
            XCTAssertEqual(c["kind"] as? String, kind, "\(arg): \(c)")
            XCTAssertEqual(c["sameArg"] as? Bool, true, "\(arg): the page's own argument")
            XCTAssertEqual(c["sameInit"] as? Bool, true, "\(arg): the page's own init")
            XCTAssertEqual(c["n"] as? Int, 2, arg)
            XCTAssertEqual(c["request"] as? Bool, false, arg)
            XCTAssertEqual(c["method"] as? String, "POST", arg)
            XCTAssertEqual(c["headers"] as? [String: String], ["content-type": "application/json", "x-api-key": "sk-fence-canary",
                                                                "anthropic-version": "2023-06-01"], arg)
            XCTAssertEqual(c["body"] as? String, #"{"model":"claude-haiku-4-5","messages":[]}"#, arg)
        }
        let req = try await outcome("new Request('http://127.0.0.1:9/v1/messages', { method: 'POST', headers: \(headers), body: \(body) })")
        XCTAssertEqual(req["how"] as? String, "passed", "\(req)")
        let rc = try XCTUnwrap((req["calls"] as? [[String: Any]])?.first)
        XCTAssertEqual(rc["request"] as? Bool, true, "a Request handed down as the Request: \(rc)")
        XCTAssertEqual(rc["sameArg"] as? Bool, true)
        XCTAssertEqual(rc["n"] as? Int, 1)
        XCTAssertEqual(rc["reqMethod"] as? String, "POST")
        XCTAssertEqual((rc["reqHeaders"] as? [String: String])?["x-api-key"], "sk-fence-canary")
        XCTAssertEqual(rc["reqBody"] as? String, #"{"model":"claude-haiku-4-5","messages":[]}"#)
        // GitHub Pages: refused its own way, first (tools and logs read its 'fpOffline'), and not counted as fenced
        for url in ["https://drizzy603.github.io/personal-trainer/build.txt?_=1", "https://drizzy603.github.io/personal-trainer/index.html"] {
            let o = try await outcome("'\(url)'")
            XCTAssertEqual(o["how"] as? String, "refused", url)
            XCTAssertEqual(o["message"] as? String, "fpOffline", url)
            XCTAssertEqual(o["fenced"] as? Int, 0, url)
            XCTAssertEqual((o["asked"] as? [Any])?.count, 0, url)
        }
    }

    /// Round D, C-2: where Capacitor's bridge is in the document (the app's case: CapacitorHttp on), the refusal is
    /// Capacitor's own `Capacitor.Exception`, as CapacitorHttp rejects a fetch with no connection: that class itself (not
    /// an Error made to look like it), the message URLError gives, and its domain as the code. Its data is left unset.
    func testTheRefusalIsCapacitorsOwnExceptionWhereItsBridgeIsUp() async throws {
        try await load(capacitor: true)
        for arg in ["'https://api.anthropic.com/v1/messages'", "new URL('https://example.com/')",
                    "new Request('https://api.anthropic.com/v1/messages', { method: 'POST', body: 'x' })"] {
            let o = try await outcome(arg)
            XCTAssertEqual(o["how"] as? String, "refused", "\(arg): \(o)")
            XCTAssertEqual(o["isCapacitors"] as? Bool, true, "\(arg): window.Capacitor.Exception itself: \(o)")
            XCTAssertEqual(o["isError"] as? Bool, false, "\(arg): not a plain Error")
            XCTAssertEqual(o["name"] as? String, "CapacitorException", arg)
            XCTAssertEqual(o["message"] as? String, "The Internet connection appears to be offline.", arg)
            XCTAssertEqual(o["code"] as? String, "NSURLErrorDomain", arg)
            XCTAssertEqual((o["asked"] as? [Any])?.count, 0, arg)
            XCTAssertEqual(o["fenced"] as? Int, 1, arg)
        }
        // and the loopback still passes there, as it came
        let o = try await outcome("'http://127.0.0.1:9/x'")
        XCTAssertEqual(o["how"] as? String, "passed", "\(o)")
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
