#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
@testable import FPUI

/// Build 63, F1 (DESIGN section 8, round D): the shell's web view tells `willLoad` of every new main-frame load asked
/// through WKWebView's API, once per call, before WebKit is handed it, and returns WebKit's own answer; the back and
/// forward calls, which can stay inside one document, tell nothing.
@MainActor
final class ShellWebViewLoadTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        try await WebKitWarmUp.ensure()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("fpload-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    /// One told load: the form's name, and what the web view said of its load at that moment.
    struct Told: Equatable {
        let form: String
        let loading: Bool
        let url: String?
    }

    private func view(_ configuration: WKWebViewConfiguration = WKWebViewConfiguration()) -> (ShellWebView, () -> [Told]) {
        let wv = ShellWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), configuration: configuration)
        var told: [Told] = []
        wv.willLoad = { [weak wv] form in told.append(Told(form: form, loading: wv?.isLoading ?? false, url: wv?.url?.absoluteString)) }
        return (wv, { told })
    }

    /// Until the web view has finished what it was asked (bounded).
    private func settled(_ wv: WKWebView, _ what: String) async throws {
        let deadline = Date().addingTimeInterval(30)
        try await Task.sleep(nanoseconds: 50_000_000)
        while wv.isLoading, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertFalse(wv.isLoading, "\(what): the load ended")
    }

    private func page(_ title: String) -> String { "<!doctype html><title>\(title)</title><body>\(title)</body>" }

    private func request(_ url: String) -> URLRequest { URLRequest(url: URL(string: url)!) }

    private func simulatedResponse(_ url: String) -> URLResponse {
        HTTPURLResponse(url: URL(string: url)!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html"])!
    }

    /// Every load form: told once, with its name, while the web view had not yet taken the load (not loading, the URL
    /// still the one before), and WebKit's navigation comes back; after the call the web view is loading.
    func testEveryLoadFormIsToldOnceBeforeWebKitTakesItAndReturnsWebKitsNavigation() async throws {
        let (wv, told) = view()
        let delegate = EndedNavigations()
        wv.navigationDelegate = delegate
        let file = folder.appendingPathComponent("page.html"), second = folder.appendingPathComponent("second.html")
        try Data(page("file").utf8).write(to: file)
        try Data(page("second").utf8).write(to: second)
        let forms: [(String, String?, () -> WKNavigation?)] = [
            ("loadHTMLString", "https://fp.test/one", { wv.loadHTMLString(self.page("one"), baseURL: URL(string: "https://fp.test/one")) }),
            ("loadData", "https://fp.test/two", {
                wv.load(Data(self.page("two").utf8), mimeType: "text/html", characterEncodingName: "utf-8", baseURL: URL(string: "https://fp.test/two")!)
            }),
            ("loadSimulatedRequest", "https://fp.test/three", {
                wv.loadSimulatedRequest(self.request("https://fp.test/three"), response: self.simulatedResponse("https://fp.test/three"),
                                        responseData: Data(self.page("three").utf8))
            }),
            ("loadSimulatedRequest", "https://fp.test/four", { wv.loadSimulatedRequest(self.request("https://fp.test/four"), responseHTML: self.page("four")) }),
            ("loadFileURL", file.absoluteString, { wv.loadFileURL(file, allowingReadAccessTo: self.folder) }),
            ("loadFileRequest", second.absoluteString, { wv.loadFileRequest(URLRequest(url: second), allowingReadAccessTo: self.folder) }),
            // as Capacitor's termination handler calls it: on a parameter typed WKWebView (WebViewDelegationHandler 161)
            ("reload", nil, { (wv as WKWebView).reload() }),
            ("reloadFromOrigin", nil, { wv.reloadFromOrigin() }),
            ("load", "about:blank", { wv.load(self.request("about:blank")) }),
        ]
        for (i, (form, to, load)) in forms.enumerated() {
            let before = wv.url?.absoluteString
            let navigation = load()
            XCTAssertNotNil(navigation, "\(form): WebKit's navigation is returned")
            XCTAssertEqual(told().count, i + 1, "\(form): told once: \(told().map(\.form))")
            XCTAssertEqual(told().last?.form, form)
            XCTAssertEqual(told().last?.loading, false, "\(form): told before WebKit took the load")
            XCTAssertEqual(told().last?.url, before, "\(form): told while the web view still showed the page before")
            XCTAssertTrue(wv.isLoading, "\(form): WebKit took the load after the telling")
            if let to { XCTAssertEqual(wv.url?.absoluteString, to, "\(form): to the URL asked") }
            try await settled(wv, form)
            XCTAssertTrue(delegate.ended.contains { $0 === navigation }, "\(form): the navigation returned is the one WebKit's delegate saw end")
        }
    }

    /// A reload of a web view that never loaded answers as WebKit's own does for one (on iOS 27.0 a navigation, not nil),
    /// and is told all the same (with nothing open, the bridge cancels nothing).
    func testAReloadOfAViewThatNeverLoadedAnswersAsWebKitDoes() {
        let plain = WKWebView(frame: .zero)
        let theirs = (plain.reload() == nil, plain.reloadFromOrigin() == nil)
        let (wv, told) = view()
        XCTAssertEqual(wv.reload() == nil, theirs.0, "reload: as WebKit answers")
        XCTAssertEqual(wv.reloadFromOrigin() == nil, theirs.1, "reloadFromOrigin: as WebKit answers")
        XCTAssertEqual(told().map(\.form), ["reload", "reloadFromOrigin"])
    }

    /// The back and forward calls are not told, whether they move between documents or stay inside one (a fragment's
    /// entry): they can stay inside one, so they are no new page. The pages come from the test's own scheme.
    func testBackAndForwardAreNotTold() async throws {
        let pages = PageScheme()
        pages.pages = ["/a": page("a"), "/b": page("b")]
        let (wv, told) = view(pages.configuration())
        func at(_ want: String, _ what: String) async throws {
            let deadline = Date().addingTimeInterval(10)
            while wv.url?.absoluteString != want || wv.isLoading, Date() < deadline { try await Task.sleep(nanoseconds: 20_000_000) }
            XCTAssertEqual(wv.url?.absoluteString, want, what)
        }
        let a = PageScheme.url("/a").absoluteString, b = PageScheme.url("/b").absoluteString
        wv.load(URLRequest(url: PageScheme.url("/a")))
        try await at(a, "a")
        wv.load(URLRequest(url: PageScheme.url("/b")))
        try await at(b, "b")
        XCTAssertEqual(told().map(\.form), ["load", "load"])
        XCTAssertNotNil(wv.goBack())
        try await at(a, "back to the document before")
        XCTAssertNotNil(wv.goForward())
        try await at(b, "forward to the next")
        if let item = wv.backForwardList.backItem { XCTAssertNotNil(wv.go(to: item)) }
        try await at(a, "go(to:)")
        _ = try await wv.evaluateJavaScript("location.hash = 'x'; 1")
        try await at(a + "#x", "a fragment's entry in the same document")
        wv.goBack()
        try await at(a, "back inside the document")
        wv.goForward()
        try await at(a + "#x", "forward inside the document")
        XCTAssertEqual(told().map(\.form), ["load", "load"], "back, forward and go(to:) told nothing")
    }

    /// The forms this SDK reaches only by their selectors (iOS 27's loadURL:, and the two simulated forms iOS 15 renamed):
    /// each is told once, through the override WebKit's implementation reaches, and WebKit's navigation comes back.
    func testTheFormsReachedThroughAnotherAreToldOnce() async throws {
        let (wv, told) = view()
        typealias URLLoad = @convention(c) (AnyObject, Selector, NSURL) -> WKNavigation?
        typealias Simulated = @convention(c) (AnyObject, Selector, NSURLRequest, URLResponse, NSData) -> WKNavigation?
        typealias SimulatedHTML = @convention(c) (AnyObject, Selector, NSURLRequest, NSString) -> WKNavigation?
        var asked = 0
        let loadURL = NSSelectorFromString("loadURL:")
        if wv.responds(to: loadURL) {
            let f = unsafeBitCast(wv.method(for: loadURL), to: URLLoad.self)
            XCTAssertNotNil(f(wv, loadURL, NSURL(string: "about:blank#url")!), "loadURL:")
            asked += 1
            XCTAssertEqual(told().count, asked, "loadURL: told once: \(told().map(\.form))")
            XCTAssertEqual(told().last?.form, "load", "WebKit's loadURL: reaches the shell's load(_ request:)")
            try await settled(wv, "loadURL:")
        }
        let simulated = NSSelectorFromString("loadSimulatedRequest:withResponse:responseData:")
        if wv.responds(to: simulated) {
            let f = unsafeBitCast(wv.method(for: simulated), to: Simulated.self)
            XCTAssertNotNil(f(wv, simulated, request("https://fp.test/s1") as NSURLRequest, simulatedResponse("https://fp.test/s1"),
                              Data(page("s1").utf8) as NSData), "loadSimulatedRequest:withResponse:responseData:")
            asked += 1
            XCTAssertEqual(told().count, asked, "the renamed simulated form told once: \(told().map(\.form))")
            try await settled(wv, "simulated")
        }
        let html = NSSelectorFromString("loadSimulatedRequest:withResponseHTMLString:")
        if wv.responds(to: html) {
            let f = unsafeBitCast(wv.method(for: html), to: SimulatedHTML.self)
            XCTAssertNotNil(f(wv, html, request("https://fp.test/s2") as NSURLRequest, page("s2") as NSString), "withResponseHTMLString:")
            asked += 1
            XCTAssertEqual(told().count, asked, "the renamed simulated HTML form told once: \(told().map(\.form))")
            try await settled(wv, "simulated HTML")
        }
        XCTAssertGreaterThan(asked, 0, "this SDK has none of them")
    }
}
#endif
