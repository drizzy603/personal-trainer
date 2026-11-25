#if os(iOS)
import Foundation
import os.log

/// The process's shared URL cache keeps nothing (build 63, F2; DESIGN section 8, round D; not new in 63: there since
/// CapacitorHttp was enabled).
///
/// CapacitorHttp (on in capacitor.config.json) sends the page's own requests natively: every coach call that is not a
/// streamed native-chat turn (the web chat's turns, every turn with typing replies off, the morning card, the debrief,
/// the AI fills, the key check) and the page's OTA check. `HttpRequestHandler.request` (Capacitor 8.3.1) sends them on
/// `CapacitorUrlRequest.getUrlSession`: `URLSession.shared`, or with `disableRedirects` (which the page's fetch never
/// sets) a session of `URLSessionConfiguration.default`. Both read their cache from `URLCache.shared`, which CFNetwork
/// keeps on disk in `Library/Caches/<bundle id>/` (Cache.db, its -wal and -shm, and fsCachedData for larger bodies).
/// A 200 with no Cache-Control (the API's non-streamed answers) is kept there whole: the request with every header, the
/// owner's x-api-key among them, its body (the conversation, the profile, the programme), and the answer. Disconnect
/// and Clear Chat History never reached it.
///
/// At launch, before any URLSession exists (AppDelegate.didFinishLaunching, first), `atLaunch()` makes a URLCache of no
/// capacity the shared one (`install()`), so nothing is kept from then on, then removes the old cache's files from
/// `folder` (`removeOldFiles()`): exactly `oldFiles`, nothing else there (WebKit's own caches live beside them, in
/// `WebKit/`). Nothing the app does needs that cache: the page's files come through the capacitor:// scheme handler,
/// WebKit's network cache is its own, and the policy fetch and the stream transport use ephemeral sessions. Each
/// removal is logged by its file name alone; a failure is logged and never stops the launch; a launch that finds
/// nothing says nothing. The no-capacity cache's own folder (`emptyFolderName`, inside `folder`) is never swept: what
/// CFNetwork makes there for a cache of no capacity holds nothing.
public struct SharedURLCache {
    /// The shared cache's files CFNetwork keeps in the app's folder, the only names `removeOldFiles()` touches.
    public static let oldFiles = ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData"]
    /// The no-capacity cache's own folder, inside `folder`.
    public static let emptyFolderName = "fp-no-url-cache"

    nonisolated static let logger = Logger(subsystem: "app.kt.trainer", category: "cache")

    /// Where CFNetwork keeps the app's shared URL cache: `Library/Caches/<bundle id>` (`app`); tests pass their own.
    public let folder: URL
    let log: (String) -> Void
    let fileManager: FileManager

    public init(folder: URL, fileManager: FileManager = .default, log: ((String) -> Void)? = nil) {
        self.folder = folder
        self.fileManager = fileManager
        self.log = log ?? { SharedURLCache.logger.notice("\($0, privacy: .public)") }
    }

    /// The app's: `Library/Caches/<bundle id>`, the folder CFNetwork uses for the app's shared URL cache.
    public static var app: SharedURLCache {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return SharedURLCache(folder: caches.appendingPathComponent(Bundle.main.bundleIdentifier ?? "app.kt.trainer", isDirectory: true))
    }

    /// The launch's step: the no-capacity cache becomes the shared one, then the old cache's files go.
    public func atLaunch() {
        install()
        removeOldFiles()
    }

    /// A URLCache of no capacity (memory and disk), in its own folder, made the shared one: every session made from
    /// `URLSessionConfiguration.default` from now on, and `URLSession.shared` when it is first made after this, keeps
    /// nothing. Answers the cache.
    @discardableResult
    public func install() -> URLCache {
        let empty = URLCache(memoryCapacity: 0, diskCapacity: 0, directory: folder.appendingPathComponent(Self.emptyFolderName, isDirectory: true))
        URLCache.shared = empty
        return empty
    }

    /// Removes the old shared cache's files from `folder`: each of `oldFiles` that is there, nothing else. Answers the
    /// names removed. A missing folder or file is nothing to say; a removal that fails is logged and the launch goes on.
    @discardableResult
    public func removeOldFiles() -> [String] {
        var removed: [String] = []
        for name in Self.oldFiles {
            let url = folder.appendingPathComponent(name)
            // a link is removed as itself, never followed: only what CFNetwork left here goes
            guard (try? url.checkResourceIsReachable()) == true || isLink(url) else { continue }
            do {
                try fileManager.removeItem(at: url)
                removed.append(name)
                log("url cache: removed \(name) (the shared URL cache's old file)")
            } catch {
                let code = (error as NSError).code
                log("url cache: \(name) could not be removed (error \(code)); the launch goes on")
            }
        }
        return removed
    }

    private func isLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true
    }
}
#endif
