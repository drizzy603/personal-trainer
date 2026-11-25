#if os(iOS)
import Foundation
import WebKit

/// Pages for a web view under a scheme of the test's own (`fptest:`), so a reload or a back navigation loads them again
/// from here: nothing leaves the test.
final class PageScheme: NSObject, WKURLSchemeHandler {
    static let scheme = "fptest"
    var pages: [String: String] = [:]
    private(set) var asked: [String] = []

    /// A configuration with this handler for `fptest:`.
    func configuration() -> WKWebViewConfiguration {
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(self, forURLScheme: Self.scheme)
        return c
    }

    static func url(_ path: String) -> URL { URL(string: "\(scheme)://pages\(path)")! }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        let path = task.request.url?.path ?? "/"
        asked.append(path)
        let body = Data((pages[path] ?? "<!doctype html><title>404</title>").utf8)
        let response = HTTPURLResponse(url: task.request.url!, statusCode: pages[path] == nil ? 404 : 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "text/html; charset=utf-8"])!
        task.didReceive(response)
        task.didReceive(body)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// The navigations a web view's delegate saw end (finished or failed).
final class EndedNavigations: NSObject, WKNavigationDelegate {
    private(set) var ended: [WKNavigation] = []

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { if let navigation { ended.append(navigation) } }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { if let navigation { ended.append(navigation) } }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if let navigation { ended.append(navigation) }
    }
}
#endif
