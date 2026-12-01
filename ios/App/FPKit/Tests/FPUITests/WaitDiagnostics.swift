#if os(iOS)
import Darwin
import Foundation
import Synchronization

// Test-only logging for the polled waits of ShellBridgeTabsTests (`until`, `expect`, `timeOut`). Logging, not a cure: it
// changes no wait's outcome (the same condition, bound, 20 ms poll and Date() deadline) and only makes a wait that runs
// out say what it saw. CI's test08 of 1 Dec (run 46582929937, "never: the push done") has no known cause; three causes
// fit its two lines and nothing CI printed told them apart: the wall clock jumped (the deadline is Date(), ScreenHost's
// timer and Task.sleep run on the uptime clock), the main thread stood still for most of the wait, or it ran and the
// awaited state never came.
//
// - Per poll (`WaitStamps.poll`): three clock reads (Date(); CLOCK_UPTIME_RAW, which stops while the machine sleeps;
//   CLOCK_MONOTONIC_RAW, which does not), the count, the longest gap between two polls on uptime and on the wall clock
//   and when in the wait it began, one atomic store for the watchdog, and one atomic store before and one after
//   `await ok()` (whether the loop is inside the condition). No allocation, no print, no lock.
// - A gap between two polls counts whatever `ok()` awaits: in ShellBridgeTabsTests many conditions read the stand-in
//   page (`evaluate`, bounded at 5 s times the CI factor), and the main thread is free while they wait. So a silence is
//   said `in ok()` (the condition was awaiting, as a page read) or `between polls` (the loop's own steps or its 20 ms
//   sleep: the main thread did not come back to it), read before the suspend and after the resume; the frames say
//   the rest (a condition that blocks the main thread itself is `in ok()` too, and its frames show it).
// - A wait that runs out: its failure line keeps its words and gains one bracket of numbers (`WaitText.bracket`): the
//   time on the three clocks, the polls, the longest gaps, the screen host's state read at the deadline (a hook the
//   class sets) and the watchdog's first capture of the main thread. Read it so: wall far above up, the wall clock
//   jumped; a longest gap near the bound with `main: ... between polls`, the main thread stood still (the capture and
//   the FPWATCH lines say where); with `in ok()`, the condition itself was slow (a page read), not the main thread;
//   neither, the state never came (the host's state says which).
// - The watchdog (`MainWatch`), a background thread that works only while a wait runs: when the wait's last poll is 5 s
//   old on the uptime clock it suspends the main thread for a moment, reads its registers, walks its frame-pointer
//   chain into a buffer allocated before, resumes it, then names the frames (dladdr) and prints them on lines that
//   start `FPWATCH` (one write a line, each under 512 bytes); again at 15 s and 30 s of the same silence. While the
//   main thread is suspended it may hold malloc's, dyld's or the Swift runtime's locks, so between thread_suspend and
//   thread_resume the watchdog allocates nothing, takes no lock, prints nothing and calls nothing that could: only two
//   Mach calls and reads through checked pointers into integers. A capture never fails a case;
//   `.github/scripts/annotate-xc.sh` turns the FPWATCH lines into one notice a job ("poll silences").

// MARK: - The numbers

/// A wait's numbers, in seconds from its start: what the bracket prints.
struct WaitNumbers: Equatable {
    /// The wait's length on the wall clock (Date()), the uptime clock and the continuous clock.
    var wall: Double
    var up: Double
    var cont: Double
    /// Polls made (each an `ok()` answered).
    var polls: Int
    /// The longest gap between two polls on the uptime clock (the wait's start counts as a poll), its length on the
    /// wall clock and when it began (uptime, from the wait's start).
    var gapUp: Double
    var gapUpWall: Double
    var gapUpAt: Double
    /// The longest gap on the wall clock, its length on uptime and when it began (uptime, from the wait's start).
    var gapWall: Double
    var gapWallUp: Double
    var gapWallAt: Double
}

/// One frame of the main thread's stack, named after the main thread was resumed.
struct WaitFrame: Equatable {
    var address: UInt64
    var symbol: String
    var offset: UInt64
    var image: String
    /// In the test binary (FPUI is linked into it): the first such frame is the bracket's `own`.
    var own: Bool

    var full: String { String(format: "0x%llx ", address) + symbol + " + \(offset) (\(image))" }
    var short: String { Self.shorten(symbol) }

    /// A frame as the bracket names it: a Swift function by its last two names (no module, arguments or result), a
    /// closure as "closure #N in" its function, anything else as it is; 60 characters at most. The demangler's
    /// wrappings (`stripped`) go first.
    static func shorten(_ symbol: String) -> String {
        var s = stripped(symbol)
        var lead = ""
        while s.hasPrefix("closure #") || s.hasPrefix("implicit closure #"), let hash = s.firstIndex(of: "#"),
              let inRange = s.range(of: " in ") {
            let digits = s[s.index(after: hash)...].prefix { $0.isNumber }
            lead += String(s[...hash]) + digits + " in "
            s = stripped(String(s[inRange.upperBound...]))
        }
        if !s.hasPrefix("+["), !s.hasPrefix("-["), let paren = s.firstIndex(of: "("), paren > s.startIndex {
            let names = s[..<paren].split(separator: ".")
            s = names.suffix(2).joined(separator: ".")
        }
        s = lead + s
        return s.count > 60 ? String(s.prefix(57)) + "..." : s
    }

    /// A symbol without the demangler's wrappings in front of the function it names: `(1) await resume partial
    /// function for `, `partial apply for `, `partial apply forwarder for `, `merged `, `dispatch thunk of `,
    /// `(extension in M):` and `generic specialization <...> of `, as many as there are.
    static func stripped(_ symbol: String) -> String {
        var s = Substring(symbol)
        while true {
            let before = s
            for p in ["partial apply for ", "partial apply forwarder for ", "merged ", "dispatch thunk of "] where s.hasPrefix(p) {
                s = s.dropFirst(p.count)
            }
            if s.hasPrefix("("), let close = s.firstIndex(of: ")") {
                let inside = s[s.index(after: s.startIndex)..<close]
                if !inside.isEmpty, inside.allSatisfy(\.isNumber), let r = s.range(of: " partial function for "),
                   s.distance(from: close, to: r.lowerBound) < 24 {
                    s = s[r.upperBound...]
                }
            }
            if s.hasPrefix("(extension in "), let r = s.range(of: "):") { s = s[r.upperBound...] }
            let spec = "generic specialization <"
            if s.hasPrefix(spec) {
                var depth = 0
                var prev: Character = " "
                var i = s.index(s.startIndex, offsetBy: spec.count - 1)
                while i < s.endIndex {
                    let ch = s[i]
                    if ch == "<" { depth += 1 } else if ch == ">", prev != "-" { depth -= 1 }
                    prev = ch
                    i = s.index(after: i)
                    if depth == 0 { break }
                }
                if depth == 0, s[i...].hasPrefix(" of ") { s = s[s.index(i, offsetBy: 4)...] }
            }
            if s == before { return String(s) }
        }
    }
}

/// One capture of the main thread: how long it had been silent (no poll), from when in the wait, where the poll loop
/// stood (`place`), its frames (innermost first) or why there are none.
struct WaitCapture: Equatable {
    var silent: Double
    var from: Double
    /// `in ok()` (the loop was awaiting its condition, as a page read: the main thread may be free), `between polls`
    /// (the loop's own steps or its 20 ms sleep), or `entering or leaving ok()` when the two reads around the capture
    /// differ.
    var place: String
    var frames: [WaitFrame]
    var failure: String?

    /// The top frames as the bracket gives them: innermost first, joined by " < ", the first frame of the test binary
    /// added when it is not among them.
    func top(_ n: Int) -> String {
        if let failure { return failure }
        if frames.isEmpty { return "no frames" }
        var s = frames.prefix(n).map(\.short).joined(separator: " < ")
        if let i = frames.firstIndex(where: \.own), i >= n { s += " ... #\(i) " + frames[i].short }
        return s
    }
}

/// What one wait saw: its outcome, its numbers, the host's state at its deadline (nil while it passed) and the
/// watchdog's captures during it.
struct WaitRecord {
    var passed: Bool
    var numbers: WaitNumbers
    var host: String?
    var captures: [WaitCapture]

    var bracket: String { WaitText.bracket(numbers, host: host, main: WaitText.main(captures)) }
}

// MARK: - The text

enum WaitText {
    static func f2(_ x: Double) -> String { String(format: "%.2f", x) }
    static func f1(_ x: Double) -> String { String(format: "%.1f", x) }

    /// The failure line's bracket: numbers only, never a cause.
    static func bracket(_ n: WaitNumbers, host: String?, main: String) -> String {
        var s = "[wall \(f2(n.wall)) s, up \(f2(n.up)) s, cont \(f2(n.cont)) s; \(n.polls) polls; "
        s += "longest gap \(f2(n.gapUp)) s (wall \(f2(n.gapUpWall)) s) at \(f1(n.gapUpAt)) s"
        if n.gapWall > n.gapUpWall + 0.5 {
            s += "; longest wall gap \(f2(n.gapWall)) s (up \(f2(n.gapWallUp)) s) at \(f1(n.gapWallAt)) s"
        }
        return s + "; " + (host ?? "host: none") + "; " + main + "]"
    }

    /// The bracket's `main:`: the wait's first capture with where the poll loop stood, and a short note when a later
    /// one's top or place differs.
    static func main(_ captures: [WaitCapture]) -> String {
        guard let first = captures.first else { return "main: no silence over 5 s" }
        var s = "main: silent \(f1(first.silent)) s from \(f1(first.from)) s \(first.place): " + first.top(4)
        let head = first.frames.prefix(3).map(\.symbol)
        if let later = captures.dropFirst().first(where: {
            $0.frames.prefix(3).map(\.symbol) != head || $0.failure != first.failure || $0.place != first.place
        }) {
            s += "; at \(f1(later.silent)) s \(later.place): " + later.top(2)
        }
        return s
    }

    /// The bracket's `host:` from ScreenHost's `describe()` and the link's queue.
    static func host(_ d: [String: Any], pending: Int?, inFlight: String?) -> String {
        func v(_ x: Any?) -> String {
            switch x {
            case nil: return "?"
            case is NSNull: return "none"
            case let b as Bool: return b ? "true" : "false"
            case let a as [String]: return a.isEmpty ? "[]" : a.joined(separator: ",")
            case let x?: return "\(x)"
            }
        }
        let transitions = d["transitions"] as? [String] ?? []
        var s = "host: busy=\(v(d["busy"])) ops=\(v(d["ops"])) up=\(v(d["up"])) mode=\(v(d["mode"]))"
        s += " last=" + (transitions.suffix(2).isEmpty ? "none" : transitions.suffix(2).joined(separator: ","))
        if let st = d["stack"] as? [String: Any] {
            s += "; stack: depth=\(v(st["depth"])) top=\(v(st["top"])) selected=\(v(st["selected"])) native=\(v(st["native"]))"
            s += " held=\(v(st["held"])) inWindow=\(v(st["inWindow"])) waiting=\(v(st["waiting"]))"
            s += " heldByUIKit=\(v(st["waitHeldByUIKit"])) foreignPop=\(v(st["foreignPop"])) standingDown=\(v(st["standingDown"]))"
        } else {
            s += "; stack: none"
        }
        return s + "; link: pending=\(pending.map(String.init) ?? "?") inFlight=\(inFlight ?? "none")"
    }
}

// MARK: - The poll loop

/// A wait's stamps, kept on the main thread alone: three clock reads and integer writes a poll.
struct WaitStamps {
    let wall0: Double
    let up0: UInt64
    let cont0: UInt64
    var lastWall: Double
    var lastUp: UInt64
    var lastCont: UInt64
    var polls = 0
    var gapUp: UInt64 = 0
    var gapUpWall: Double = 0
    var gapUpAt: UInt64 = 0
    var gapWall: Double = 0
    var gapWallUp: UInt64 = 0
    var gapWallAt: UInt64 = 0

    init(_ start: Date) {
        wall0 = start.timeIntervalSinceReferenceDate
        up0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        cont0 = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        lastWall = wall0
        lastUp = up0
        lastCont = cont0
    }

    /// One poll: `now` is the Date() the deadline is checked against.
    mutating func poll(_ now: Date) {
        let w = now.timeIntervalSinceReferenceDate
        let u = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let c = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        polls += 1
        let du = u &- lastUp
        let dw = w - lastWall
        if du > gapUp { gapUp = du; gapUpWall = dw; gapUpAt = lastUp &- up0 }
        if dw > gapWall { gapWall = dw; gapWallUp = du; gapWallAt = lastUp &- up0 }
        lastWall = w
        lastUp = u
        lastCont = c
    }

    var numbers: WaitNumbers {
        func s(_ ns: UInt64) -> Double { Double(ns) / 1e9 }
        return WaitNumbers(wall: lastWall - wall0, up: s(lastUp &- up0), cont: s(lastCont &- cont0), polls: polls,
                           gapUp: s(gapUp), gapUpWall: gapUpWall, gapUpAt: s(gapUpAt),
                           gapWall: gapWall, gapWallUp: s(gapWallUp), gapWallAt: s(gapWallAt))
    }
}

@available(iOS 18.0, *)
enum WaitProbe {
    /// The polled wait of ShellBridgeTabsTests' `until`, as it was: `ok()`, then the deadline on Date(), then 20 ms;
    /// true as soon as `ok()` holds, false once a poll after the deadline still finds it false. It also stamps each poll
    /// and keeps the watchdog on the wait. `host` is read once, at a deadline that ran out (on the main thread).
    @MainActor
    static func poll(for seconds: Double, test: String, words: String, line: UInt, host: (() -> String)?,
                     _ ok: () async -> Bool) async throws -> WaitRecord {
        let watch = MainWatch.shared
        let seq = watch.begin(test: test, words: words, line: line)
        let start = Date()
        let end = start.addingTimeInterval(seconds)
        var stamps = WaitStamps(start)
        watch.stamp(stamps.up0)
        defer { watch.end(seq, up: stamps.lastUp) }
        while true {
            watch.inside(true)
            let held = await ok()
            watch.inside(false)
            let now = Date()
            stamps.poll(now)
            watch.stamp(stamps.lastUp)
            if held { return WaitRecord(passed: true, numbers: stamps.numbers, host: nil, captures: watch.captures(seq)) }
            if now > end {
                return WaitRecord(passed: false, numbers: stamps.numbers, host: host?() ?? "host: none", captures: watch.captures(seq))
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }
}

// MARK: - The watchdog

/// The main thread's stack, read from a background thread while a wait runs (`WaitProbe.poll`). One for the process,
/// made on the main thread at the first wait: its Mach port and stack bounds are read there.
@available(iOS 18.0, *)
final class MainWatch: @unchecked Sendable {
    static let shared = MainWatch()

    /// Captures a silence takes, at these seconds of it (on the uptime clock).
    static let marks: [UInt64] = [5, 15, 30].map { $0 * 1_000_000_000 }
    /// Frames a capture keeps at most.
    static let depth = 48

    // Written by the main thread, read by the watchdog: the wait running (0: none) and its last poll (uptime, ns);
    // the last wait that ended and its last poll.
    private let running = Atomic<Int>(0)
    private let lastPoll = Atomic<UInt64>(0)
    /// 1 while the poll loop awaits its condition (`ok()`), else 0.
    private let inOk = Atomic<Int>(0)
    private let endedSeq = Atomic<Int>(0)
    private let endedUp = Atomic<UInt64>(0)

    private struct Wait {
        var seq = 0
        var test = ""
        var words = ""
        var line: UInt = 0
        var up0: UInt64 = 0
        var captures: [Int: [WaitCapture]] = [:]
    }
    /// Never held across a suspend: the watchdog reads it before and writes it after.
    private let wait = Mutex(Wait())

    /// Set on the main thread in init, read by the watchdog only.
    private let context: Context?
    private let pid = getpid()

    /// Everything the capture touches between the suspend and the resume: integers and buffers allocated here.
    struct Context {
        var port: mach_port_t
        var low: UInt64
        var high: UInt64
        var frames: UnsafeMutablePointer<UInt64>
        var state: UnsafeMutablePointer<UInt64>
        var state32: UnsafeMutablePointer<natural_t>
        var count: UnsafeMutablePointer<mach_msg_type_number_t>
        var countMax: mach_msg_type_number_t
        /// Frames `frames` holds.
        var max: Int
    }

    /// What a capture brought back: frames written, and the Mach call that failed (`call` 0: none, 1 thread_suspend,
    /// 2 thread_get_state, 3 thread_resume; 8: the watchdog was not made on the main thread, 9: not on this architecture)
    /// with its code.
    struct Raw {
        var count: Int
        var code: kern_return_t
        var call: Int
    }

    private init() {
        guard pthread_main_np() != 0 else { context = nil; return }
        let me = pthread_self()
        let top = UInt64(UInt(bitPattern: pthread_get_stackaddr_np(me)))
        let size = UInt64(pthread_get_stacksize_np(me))
        let state = UnsafeMutablePointer<UInt64>.allocate(capacity: 64)
        state.initialize(repeating: 0, count: 64)
        let frames = UnsafeMutablePointer<UInt64>.allocate(capacity: Self.depth)
        frames.initialize(repeating: 0, count: Self.depth)
        let count = UnsafeMutablePointer<mach_msg_type_number_t>.allocate(capacity: 1)
        count.initialize(to: 0)
        #if arch(arm64)
        let countMax = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        #elseif arch(x86_64)
        let countMax = mach_msg_type_number_t(MemoryLayout<x86_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        #else
        let countMax: mach_msg_type_number_t = 0
        #endif
        context = Context(port: pthread_mach_thread_np(me), low: top - size, high: top, frames: frames, state: state,
                          state32: UnsafeMutablePointer<natural_t>(OpaquePointer(state)), count: count, countMax: countMax, max: Self.depth)
        let thread = Thread { [self] in watch() }
        thread.name = "FPWATCH"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// A wait begins (main thread): its number.
    func begin(test: String, words: String, line: UInt) -> Int {
        let up0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let seq = wait.withLock { w -> Int in
            w = Wait(seq: w.seq + 1, test: test, words: words, line: line, up0: up0)
            return w.seq
        }
        lastPoll.store(up0, ordering: .releasing)
        inOk.store(0, ordering: .releasing)
        running.store(seq, ordering: .releasing)
        return seq
    }

    /// A poll (main thread): one atomic store.
    func stamp(_ up: UInt64) { lastPoll.store(up, ordering: .releasing) }

    /// The poll loop enters (true) or leaves (false) `await ok()` (main thread): one atomic store.
    func inside(_ on: Bool) { inOk.store(on ? 1 : 0, ordering: .releasing) }

    /// The wait ends (main thread).
    func end(_ seq: Int, up: UInt64) {
        inOk.store(0, ordering: .releasing)
        endedUp.store(up, ordering: .releasing)
        endedSeq.store(seq, ordering: .releasing)
        _ = running.compareExchange(expected: seq, desired: 0, ordering: .acquiringAndReleasing)
    }

    /// The captures made during wait `seq` so far.
    func captures(_ seq: Int) -> [WaitCapture] { wait.withLock { $0.captures[seq] ?? [] } }

    // MARK: The watchdog thread

    private func watch() {
        warmUp()
        var seen = 0                 // the wait watched
        var since: UInt64 = 0        // its last poll seen: the silence's start
        var taken = 0                // captures in this silence
        var silences = 0             // silences of this wait with a capture
        var id = ""
        while true {
            usleep(100_000)
            let seq = running.load(ordering: .acquiring)
            let last = lastPoll.load(ordering: .acquiring)
            if seq != seen || last != since {
                if taken > 0 {
                    // The silence captured is over: the next poll (or the wait's end) came.
                    var back: UInt64?
                    if seq == seen, last > since { back = last - since }
                    else if endedSeq.load(ordering: .acquiring) == seen {
                        let e = endedUp.load(ordering: .acquiring)
                        if e > since { back = e - since }
                    }
                    let tail = back.map { "back after \(WaitText.f2(Double($0) / 1e9)) s" } ?? "back (the wait ended)"
                    say(["FPWATCH \(id) \(tail)"])
                }
                if seq != seen { silences = 0 }
                seen = seq
                since = last
                taken = 0
            }
            guard seq != 0, taken < Self.marks.count else { continue }
            let now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
            guard now > since, now - since >= Self.marks[taken] else { continue }
            if taken == 0 { silences += 1 }
            taken += 1
            let w = wait.withLock { ($0.seq, $0.test, $0.words, $0.line, $0.up0) }
            guard w.0 == seq else { continue }
            let silent = Double(now - since) / 1e9
            let from = since > w.4 ? Double(since - w.4) / 1e9 : 0
            id = "\(pid).\(seq).\(silences)"
            // Where the poll loop stands, read before the suspend and again after the resume: a slow condition (a page
            // read) leaves the main thread free, a silence between polls does not.
            let inBefore = inOk.load(ordering: .acquiring)
            let raw = context.map { Self.capture($0) } ?? Raw(count: 0, code: 0, call: 8)
            let inAfter = inOk.load(ordering: .acquiring)
            let place = inBefore != inAfter ? "entering or leaving ok()" : inBefore != 0 ? "in ok()" : "between polls"
            let capture = describe(raw, silent: silent, from: from, place: place)
            let head = "FPWATCH \(id).\(taken) silent \(WaitText.f1(silent)) s \(place) | \(Self.clean(w.1))"
                + " | wait \"\(Self.clean(w.2))\" line \(w.3) | from \(WaitText.f1(from)) s into the wait"
                + " | capture \(taken) of \(Self.marks.count) at most"
            var lines = [head]
            if let failure = capture.failure { lines.append("FPWATCH \(id).\(taken) \(failure)") }
            for (i, f) in capture.frames.enumerated() {
                lines.append(Self.fit("FPWATCH \(id).\(taken) #\(i) " + String(format: "0x%llx ", f.address), f.symbol,
                                      " + \(f.offset) (\(f.image))"))
            }
            say(lines)
            wait.withLock { if $0.seq == seq { $0.captures[seq, default: []].append(capture) } }
        }
    }

    /// Binds every call the capture makes and runs its walk once on an empty state, before any real suspend: a first
    /// call that resolved something lazily could take a lock.
    private func warmUp() {
        _ = thread_suspend(mach_port_t(MACH_PORT_NULL))
        _ = thread_resume(mach_port_t(MACH_PORT_NULL))
        guard let c = context else { return }
        c.count.pointee = c.countMax
        _ = Self.walk(c)   // the state is all zeros: fp 0 is out of the stack, so it writes the pc and lr only
        // thread_get_state on the running main thread (the kernel stops it for the read): its MIG reply port is made here.
        _ = thread_get_state(c.port, Self.flavor, c.state32, c.count)
        _ = thread_resume(c.port)   // not suspended: KERN_FAILURE, nothing done
    }

    #if arch(arm64)
    static let flavor = thread_state_flavor_t(ARM_THREAD_STATE64)
    #elseif arch(x86_64)
    static let flavor = thread_state_flavor_t(x86_THREAD_STATE64)
    #else
    static let flavor = thread_state_flavor_t(0)
    #endif

    /// Suspends the main thread, reads its registers, walks its frames into `c.frames`, resumes it. Between
    /// thread_suspend and thread_resume: no allocation, no lock, no print, no Objective-C or Swift runtime call; only
    /// the Mach call that reads the registers and the walk (reads through checked pointers, integer writes into the
    /// buffer). Static, on a context of integers and pointers copied by value: no class is touched.
    static func capture(_ c: Context) -> Raw {
        #if arch(arm64) || arch(x86_64)
        let flavor = Self.flavor
        c.count.pointee = c.countMax
        let suspended = thread_suspend(c.port)
        if suspended != KERN_SUCCESS { return Raw(count: 0, code: suspended, call: 1) }
        let got = thread_get_state(c.port, flavor, c.state32, c.count)
        let n = got == KERN_SUCCESS ? walk(c) : 0
        let resumed = thread_resume(c.port)
        if resumed != KERN_SUCCESS { return Raw(count: n, code: resumed, call: 3) }
        if got != KERN_SUCCESS { return Raw(count: 0, code: got, call: 2) }
        return Raw(count: n, code: KERN_SUCCESS, call: 0)
        #else
        return Raw(count: 0, code: 0, call: 9)
        #endif
    }

    /// The walk inside the suspend: the pc (and on arm64 the link register), then each frame record's return address,
    /// a frame pointer read only while it lies inside the main thread's stack, aligned and rising. Integers only.
    static func walk(_ c: Context) -> Int {
        #if arch(arm64)
        let mask: UInt64 = 0x0000_7FFF_FFFF_FFFF   // pointer authentication bits off
        let align: UInt64 = 15
        var fp = c.state[29]
        c.frames[0] = c.state[32] & mask
        c.frames[1] = c.state[30] & mask
        var n = 2
        #elseif arch(x86_64)
        let mask: UInt64 = ~0
        let align: UInt64 = 7
        var fp = c.state[6]
        c.frames[0] = c.state[16]
        var n = 1
        #else
        return 0
        #endif
        #if arch(arm64) || arch(x86_64)
        let top = c.high &- 16
        while n < c.max, fp >= c.low, fp <= top, fp & align == 0 {
            guard let record = UnsafePointer<UInt64>(bitPattern: UInt(fp)) else { break }
            let next = record[0]
            let ret = record[1] & mask
            if ret == 0 { break }
            #if arch(arm64)
            if !(n == 2 && ret == c.frames[1]) { c.frames[n] = ret; n += 1 }
            #else
            c.frames[n] = ret
            n += 1
            #endif
            if next <= fp { break }
            fp = next
        }
        return n
        #endif
    }

    /// Names a capture's frames (after the resume: dladdr takes dyld's lock).
    private func describe(_ raw: Raw, silent: Double, from: Double, place: String) -> WaitCapture {
        var capture = WaitCapture(silent: silent, from: from, place: place, frames: [], failure: nil)
        switch raw.call {
        case 0: break
        case 8: capture.failure = "capture failed: the watchdog was not made on the main thread"
        case 9: capture.failure = "capture: not on this architecture"
        default:
            let call = ["", "thread_suspend", "thread_get_state", "thread_resume"][min(raw.call, 3)]
            capture.failure = "capture failed: \(raw.code) (\(call))"
        }
        guard let c = context else { return capture }
        for i in 0..<raw.count { capture.frames.append(frame(c.frames[i], index: i)) }
        return capture
    }

    private func frame(_ address: UInt64, index: Int) -> WaitFrame {
        var info = Dl_info()
        let look = index == 0 || address == 0 ? address : address - 1   // a return address points after its call
        guard dladdr(UnsafeRawPointer(bitPattern: UInt(look)), &info) != 0 else {
            return WaitFrame(address: address, symbol: "?", offset: 0, image: "?", own: false)
        }
        let path = info.dli_fname.map { String(cString: $0) } ?? "?"
        let symbol = info.dli_sname.map { Self.demangle(String(cString: $0)) } ?? "?"
        let base = info.dli_saddr.map { UInt64(UInt(bitPattern: $0)) } ?? address
        return WaitFrame(address: address, symbol: symbol, offset: address >= base ? address - base : 0,
                         image: (path as NSString).lastPathComponent, own: Self.isOwn(info.dli_fbase))
    }

    /// Whether an image base (dladdr's `dli_fbase`, the image's Mach-O header) is this file's image: the test binary,
    /// which FPUI is linked into. Compared by address, not by path (a symlink or a realpath would differ).
    static func isOwn(_ base: UnsafeMutableRawPointer?) -> Bool {
        base.map { UnsafeRawPointer($0) == #dsohandle } ?? false
    }

    /// One FPWATCH frame line under 512 bytes with its newline: `head`, the symbol (cut at its end with "..." when the
    /// line would be longer) and `tail`, each made one line (`clean`).
    static func fit(_ head: String, _ symbol: String, _ tail: String, bytes: Int = 510) -> String {
        let head = clean(head), tail = clean(tail)
        var symbol = clean(symbol)
        let room = bytes - head.utf8.count - tail.utf8.count
        if symbol.utf8.count > room {
            var kept = ""
            for ch in symbol {
                if kept.utf8.count + ch.utf8.count + 3 > room { break }
                kept.append(ch)
            }
            symbol = kept + "..."
        }
        let line = head + symbol + tail
        return line.utf8.count > bytes ? cut(line, bytes: bytes) : line
    }

    /// A line cut to `bytes` UTF-8 bytes on a character boundary.
    static func cut(_ s: String, bytes: Int = 510) -> String {
        guard s.utf8.count > bytes else { return s }
        var kept = ""
        for ch in s {
            if kept.utf8.count + ch.utf8.count > bytes { break }
            kept.append(ch)
        }
        return kept
    }

    static func demangle(_ name: String) -> String {
        guard name.hasPrefix("$s") || name.hasPrefix("_$s") else { return name }
        return name.withCString { p in
            guard let d = fpSwiftDemangle(p, UInt(strlen(p)), nil, nil, 0) else { return name }
            defer { free(d) }
            return String(cString: d)
        }
    }

    /// One line's text: no line breaks, no `|` (the head line's separator).
    static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "|", with: "/")
    }

    /// To the test log at once: one write(2) a line, each under 512 bytes (PIPE_BUF), so a line of xcodebuild's own can
    /// come between two of them but never inside one.
    private func say(_ lines: [String]) {
        for line in lines {
            // Each part was made one line (`clean`) where it was put together; the head line's `|` are its own.
            let text = Self.cut(line.replacingOccurrences(of: "\n", with: " ")) + "\n"
            text.withCString { p in _ = Darwin.write(STDERR_FILENO, p, strlen(p)) }
        }
    }
}

@_silgen_name("swift_demangle")
private func fpSwiftDemangle(_ name: UnsafePointer<CChar>?, _ length: UInt, _ out: UnsafeMutablePointer<CChar>?,
                             _ outLength: UnsafeMutablePointer<UInt>?, _ flags: UInt32) -> UnsafeMutablePointer<CChar>?
#endif
