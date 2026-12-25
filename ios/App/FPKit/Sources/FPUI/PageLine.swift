#if os(iOS)
import Foundation
import WebKit
import FPCore

/// The page's own line to the shell (build 66).
///
/// Capacitor performs every plugin call of the page, whichever plugin it is for, on ONE serial queue (CapacitorBridge's
/// `dispatchQueue`), so a plugin that waits for a system service holds back each call the page makes after it. On 24 Dec
/// 2026, on a simulator, `LocalNotifications.cancel` (the page clears its reminders at every start) waited 177 s for the
/// notification service: the native screens' models, questions and toasts waited behind it, and a page of native Settings
/// opened meanwhile stood empty. Held on purpose (that service stopped before a start), it does so every time.
///
/// So the shell's messages take a message handler of their own: straight to the main thread, in the page's order, each
/// answered as a promise (a refusal as an Error whose message is the refusal's words, as the plugin's is). `script`, added
/// AFTER the plugin's own script, points TrovoShell's methods at it, so the page calls what it always called; where there
/// is no handler the plugin's own way is taken. Once the shell let go of the web view, WebKit refuses a call at once, as
/// the shell itself refuses a page it is not bound to. A call never throws, as the plugin's never does.
///
/// `coachFetch` and `coachCancel` keep the plugin's way, the two together: coachFetch is a callback method, answered many
/// times, and a cancel must never overtake the fetch it cancels.
@MainActor
final class PageLine: NSObject, WKScriptMessageHandlerWithReply {
    nonisolated static let name = "fpShellLine"
    nonisolated static let methods = PageMessage.methods.filter { $0 != "coachFetch" && $0 != "coachCancel" }

    /// At document start, after Capacitor has made `Capacitor.Plugins.TrovoShell`.
    nonisolated static let script = """
        (function () { try {
          var h = window.webkit.messageHandlers.\(name), t = window.Capacitor.Plugins.TrovoShell;
          if (!h || !t) return;
          [\(methods.map { "'\($0)'" }.joined(separator: ","))].forEach(function (m) {
            if (typeof t[m] !== 'function') return;
            t[m] = function (o) { try { return h.postMessage({ m: m, o: o || {} }); } catch (e) { return Promise.reject(e); } };
          });
        } catch (e) {} })();
        """

    typealias Take = (_ method: String, _ options: [String: Any], _ webView: WKWebView, _ done: @escaping (Result<[String: Any], Error>) -> Void) -> Void
    private let take: Take

    init(take: @escaping Take) { self.take = take }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame, let webView = message.webView, let body = message.body as? [String: Any],
              let method = body["m"] as? String, Self.methods.contains(method) else {
            return replyHandler(nil, "bad message: not one of the shell's")
        }
        // WebKit takes one answer
        var answered = false
        take(method, body["o"] as? [String: Any] ?? [:], webView) { result in
            guard !answered else { return }
            answered = true
            switch result {
            case .success(let value): replyHandler(value, nil)
            case .failure(let error): replyHandler(nil, String(describing: error))
            }
        }
    }
}
#endif
