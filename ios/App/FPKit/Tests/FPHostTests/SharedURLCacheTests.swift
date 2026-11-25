#if os(iOS)
import Foundation
import XCTest
@testable import FPHost

/// F2 (build 63; DESIGN section 8, round D): the shared URL cache keeps nothing, and the old cache's files go at launch.
/// The removal runs on a folder of the test's own; the behaviour sends a POST with a canary key and body to a loopback
/// listener (nothing leaves the Mac) through a session made as CapacitorHttp makes its own, under the no-capacity cache
/// and, as the control, under a cache of the default kind in a folder of its own.
final class SharedURLCacheTests: XCTestCase {
    private var folder: URL!
    private var lines: [String] = []
    private var shared: URLCache!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("fpcache-\(UUID().uuidString)", isDirectory: true)
        lines = []
        shared = URLCache.shared
    }

    override func tearDown() {
        URLCache.shared = shared
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    private func cache(_ fm: FileManager = .default) -> SharedURLCache {
        SharedURLCache(folder: folder, fileManager: fm, log: { [weak self] in self?.lines.append($0) })
    }

    private func write(_ name: String, _ text: String = "x") throws {
        let url = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func exists(_ name: String) -> Bool { FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path) }

    /// Exactly Cache.db, its -wal and -shm and the fsCachedData folder go; everything else in the folder stays (WebKit's
    /// caches beside them, the no-capacity cache's own folder, look-alike names); each removal is one line naming its
    /// file alone; a second run finds nothing and says nothing; a folder that is not there is nothing.
    func testTheRemovalTakesExactlyTheOldFilesAndOnlyOnce() throws {
        XCTAssertEqual(cache().removeOldFiles(), [], "no folder: nothing")
        XCTAssertEqual(lines, [], "and nothing said")
        for name in ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData/0C6E1F2A-1", "fsCachedData/0C6E1F2A-2",
                     "WebKit/NetworkCache/Version 17/Records/x", "fp-no-url-cache/Cache.db", "Cache.db.bak", "Cache.db-journal2",
                     "other.db", "Cache", "fsCachedData2/y", "nested/Cache.db"] {
            try write(name)
        }
        XCTAssertEqual(cache().removeOldFiles(), ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData"])
        for gone in SharedURLCache.oldFiles { XCTAssertFalse(exists(gone), gone) }
        for kept in ["WebKit/NetworkCache/Version 17/Records/x", "fp-no-url-cache/Cache.db", "Cache.db.bak", "Cache.db-journal2", "other.db",
                     "Cache", "fsCachedData2/y", "nested/Cache.db"] {
            XCTAssertTrue(exists(kept), "\(kept) stays")
        }
        XCTAssertEqual(lines, SharedURLCache.oldFiles.map { "url cache: removed \($0) (the shared URL cache's old file)" })
        lines = []
        XCTAssertEqual(cache().removeOldFiles(), [], "the next launch finds nothing")
        XCTAssertEqual(lines, [], "and says nothing")
        // only some of them: those go
        try write("Cache.db-wal")
        XCTAssertEqual(cache().removeOldFiles(), ["Cache.db-wal"])
        XCTAssertEqual(lines, ["url cache: removed Cache.db-wal (the shared URL cache's old file)"])
    }

    /// A removal that fails is said (its file's name and the error's code, nothing else) and the rest still go; nothing
    /// throws out of the launch's step.
    func testARemovalThatFailsIsSaidAndTheLaunchGoesOn() throws {
        for name in SharedURLCache.oldFiles { try write(name == "fsCachedData" ? "fsCachedData/a" : name) }
        let fm = RefusingFileManager()
        fm.refused = "Cache.db-wal"
        XCTAssertEqual(cache(fm).removeOldFiles(), ["Cache.db", "Cache.db-shm", "fsCachedData"])
        XCTAssertTrue(exists("Cache.db-wal"))
        XCTAssertEqual(lines.filter { $0.contains("could not be removed") }, ["url cache: Cache.db-wal could not be removed (error 513); the launch goes on"])
        XCTAssertEqual(lines.count, 4)
        lines = []
        cache().atLaunch()
        XCTAssertEqual(lines, ["url cache: removed Cache.db-wal (the shared URL cache's old file)"], "the next launch takes what was left")
    }

    /// install(): a URLCache of no capacity is the shared one, in its own folder inside the app's.
    func testInstallMakesACacheOfNoCapacityTheSharedOne() {
        let c = cache().install()
        XCTAssertTrue(URLCache.shared === c)
        XCTAssertEqual(c.memoryCapacity, 0)
        XCTAssertEqual(c.diskCapacity, 0)
        let made = URLSessionConfiguration.default
        XCTAssertTrue(made.urlCache === c, "a session of the default configuration made now (CapacitorHttp's disableRedirects path) reads it")
    }

    // MARK: Behaviour

    static let key = "sk-cache-canary-key-63"
    static let words = "cache-canary-words-63"
    static let answer = "cache-canary-answer-63"

    /// The request CapacitorHttp builds for the page's fetch (HttpRequestHandler.request: a URLRequest with the page's
    /// method, headers and body, Accept-Language, a 600 s timeout, the default cache policy).
    private func request(_ url: URL) -> URLRequest {
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.addValue("en-US,en;q=0.5", forHTTPHeaderField: "Accept-Language")
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.setValue(Self.key, forHTTPHeaderField: "x-api-key")
        r.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        r.setValue("true", forHTTPHeaderField: "anthropic-dangerous-direct-browser-access")
        r.httpBody = Data(#"{"model":"claude-haiku-4-5","messages":[{"role":"user","content":"\#(Self.words)"}]}"#.utf8)
        r.timeoutInterval = 600
        return r
    }

    /// Sends the request on `session` and waits for its answer.
    private func send(_ session: URLSession, _ url: URL) async throws -> (Int, String) {
        let (data, response) = try await session.data(for: request(url))
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, String(decoding: data, as: UTF8.self))
    }

    /// The canaries found in any file under `dir` (every file's bytes, the sqlite database, its -wal and fsCachedData).
    private func canaries(in dir: URL) -> Set<String> {
        var found: Set<String> = []
        guard let walk = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.isRegularFileKey]) else { return found }
        for case let url as URL in walk {
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true, let data = try? Data(contentsOf: url) else { continue }
            for c in [Self.key, Self.words, Self.answer] where data.range(of: Data(c.utf8)) != nil { found.insert(c) }
        }
        return found
    }

    /// The files under `dir`, by their path inside it.
    private func files(in dir: URL) -> [String] {
        guard let walk = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return [] }
        return walk.compactMap { ($0 as? URL)?.path.replacingOccurrences(of: dir.path + "/", with: "") }.sorted()
    }

    /// Waits as long as CFNetwork's write can take: polls `dir` until `wanted` canaries are there or `seconds` passed.
    private func waitForWrite(in dir: URL, wanted: Set<String>, seconds: TimeInterval) async throws -> (Set<String>, TimeInterval) {
        let start = Date()
        var found = canaries(in: dir)
        while !found.isSuperset(of: wanted), Date().timeIntervalSince(start) < seconds {
            try await Task.sleep(nanoseconds: 100_000_000)
            found = canaries(in: dir)
        }
        return (found, Date().timeIntervalSince(start))
    }

    /// A 200 with a body and no Cache-Control (the API's non-streamed answer): under a cache of the default kind the key,
    /// the words and the answer are kept on disk (the control: what the app did until build 63); under the no-capacity
    /// shared cache, waited for the same way, none of them is in any file of its folder, nor of the app's folder. Both
    /// of CapacitorHttp's sessions: `URLSession.shared` (the page's fetch: CapacitorUrlRequest.getUrlSession without
    /// disableRedirects), which reads URLCache.shared as it stands, and one made from URLSessionConfiguration.default
    /// (with disableRedirects), which reads it when it is made.
    func testTheNoCapacityCacheKeepsNoRequestWhereADefaultCacheKeepsItWhole() async throws {
        let server = try XCTUnwrap(CacheLoopback(body: #"{"id":"msg_1","content":[{"type":"text","text":"\#(Self.answer)"}]}"#))
        defer { server.stop() }
        let all: Set<String> = [Self.key, Self.words, Self.answer]
        let bound: TimeInterval = 10
        var notes: [String] = []
        for kind in ["URLSession.shared", "a default session"] {
            func session() -> URLSession { kind == "URLSession.shared" ? .shared : URLSession(configuration: .default) }
            // the control: a cache of the default kind (the sizes CFNetwork gives the shared one) in a folder of its own
            let control = folder.appendingPathComponent("control \(kind)", isDirectory: true)
            URLCache.shared = URLCache(memoryCapacity: 512 * 1024, diskCapacity: 10 * 1024 * 1024, directory: control)
            let s1 = session()
            let (st1, body1) = try await send(s1, server.url)
            XCTAssertEqual(st1, 200, kind)
            XCTAssertTrue(body1.contains(Self.answer), kind)
            let (kept, took) = try await waitForWrite(in: control, wanted: all, seconds: bound)
            if s1 !== URLSession.shared { s1.finishTasksAndInvalidate() }
            XCTAssertEqual(kept, all, "\(kind): the control keeps the key, the words and the answer on disk (\(took) s): \(files(in: control))")

            // the app's: the no-capacity cache, installed as the launch installs it, its folder inside the app's
            let app = folder.appendingPathComponent("app \(kind)", isDirectory: true)
            SharedURLCache(folder: app, log: { _ in }).install()
            let s2 = session()
            let (st2, body2) = try await send(s2, server.url)
            XCTAssertEqual(st2, 200, kind)
            XCTAssertTrue(body2.contains(Self.answer), kind)
            let (found, waited) = try await waitForWrite(in: app, wanted: all, seconds: max(bound, took * 3))
            if s2 !== URLSession.shared { s2.finishTasksAndInvalidate() }
            XCTAssertEqual(found, [], "\(kind): nothing of the request or its answer is kept: \(files(in: app)) after \(waited) s")
            notes.append("\(kind): control wrote in \(took) s \(files(in: control)); no-capacity folder \(files(in: app))")
        }
        XCTAssertEqual(server.requests, 4, "every request reached the listener")
        print("SharedURLCacheTests: " + notes.joined(separator: "; "))
    }
}

/// A FileManager whose removal of one name fails, as a file the app may not remove would (NSFileWriteNoPermissionError).
final class RefusingFileManager: FileManager, @unchecked Sendable {
    var refused = ""

    override func removeItem(at URL: URL) throws {
        if URL.lastPathComponent == refused { throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError) }
        try super.removeItem(at: URL)
    }
}

/// One HTTP listener on the loopback (nothing leaves the Mac): each request is read to its Content-Length, counted, and
/// answered 200 with `body`, a JSON content type and no Cache-Control.
final class CacheLoopback: @unchecked Sendable {
    let port: UInt16
    private let listener: Int32
    private let lock = NSLock()
    private var count = 0
    private var stopped = false
    private let body: String

    init?(body: String) {
        self.body = body
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        var one: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let size = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(fd, $0, size) } }
        var len = size
        let named = withUnsafeMutablePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &len) } }
        guard bound == 0, named == 0, listen(fd, 4) == 0 else {
            close(fd)
            return nil
        }
        listener = fd
        port = UInt16(bigEndian: addr.sin_port)
        Thread.detachNewThread { [self] in run() }
    }

    var url: URL { URL(string: "http://127.0.0.1:\(port)/v1/messages")! }
    var requests: Int { lock.withLock { count } }

    func stop() { lock.withLock { stopped = true } }

    private func run() {
        while !lock.withLock({ stopped }) {
            var p = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
            guard poll(&p, 1, 50) > 0 else { continue }
            let fd = accept(listener, nil, nil)
            guard fd >= 0 else { continue }
            var one: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
            if Self.read(fd) {
                lock.withLock { count += 1 }
                let bytes = Array(body.utf8)
                let head = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nrequest-id: req_cache\r\nContent-Length: \(bytes.count)\r\nConnection: close\r\n\r\n"
                Self.send(fd, Array(head.utf8) + bytes)
            }
            close(fd)
        }
        close(listener)
    }

    private static func send(_ fd: Int32, _ bytes: [UInt8]) {
        var sent = 0
        while sent < bytes.count {
            let n = bytes.withUnsafeBytes { raw -> Int in
                guard let base = raw.baseAddress else { return -1 }
                return Darwin.send(fd, base.advanced(by: sent), bytes.count - sent, 0)
            }
            if n <= 0 { return }
            sent += n
        }
    }

    /// Reads one request to its Content-Length: whether one came.
    private static func read(_ fd: Int32) -> Bool {
        var tv = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        let terminator = Data("\r\n\r\n".utf8)
        var end: Int?
        while end == nil {
            let n = recv(fd, &buffer, buffer.count, 0)
            if n <= 0 { return false }
            data.append(buffer, count: n)
            end = data.range(of: terminator)?.upperBound
        }
        guard let end else { return false }
        let head = String(decoding: data.prefix(end), as: UTF8.self)
        var length = 0
        for line in head.components(separatedBy: "\r\n") where line.lowercased().hasPrefix("content-length:") {
            length = Int(line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) ?? 0
        }
        while data.count - end < length {
            let n = recv(fd, &buffer, buffer.count, 0)
            if n <= 0 { break }
            data.append(buffer, count: n)
        }
        return true
    }
}
#endif
