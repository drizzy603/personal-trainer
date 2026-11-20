#if os(iOS)
import Foundation
import FPCore

/// The native stream transport's seat (build 63, typing replies; DESIGN section 3): what ShellBridge hands a coachFetch
/// that passed its checks. `ShellBridge.environment.coachTransport` holds one; its default sends nothing (fail closed: no
/// test and no host reaches a network unless it installs a transport), and the App installs the live one
/// (`URLStreamTransport`) beside the policy closures.
///
/// Every answer goes to `answer` on the main thread, the last one final; nothing goes after a final or after `cancel`
/// returned. `mark` runs the transport's synchronous work (a chunk's decode and assembly, D3's decision, an answer's
/// build) inside the `stream` short section (ShellBridge's marker): never a network wait.
@MainActor
public protocol CoachTransport: AnyObject {
    /// Whether this transport sends anything. False for the default: the flag carries no `features`, the status says
    /// `unavailable`, and every coachFetch is refused `off`.
    var sends: Bool { get }

    /// Starts one attempt under `key` (unique among the open attempts: the document's boot and the attempt's id).
    func start(_ call: CoachFetchCall, key: String, mark: @escaping (() -> Void) -> Void,
               answer: @escaping (CoachFetchAnswer) -> Void)

    /// Ends the attempt now: its request cancelled, no answer after this returns. True when it was open.
    @discardableResult
    func cancel(_ key: String) -> Bool
}

/// The default transport: it sends nothing and refuses every attempt `off` (the shell refuses before it is asked; this
/// answers anyone who asks anyway).
@MainActor
public final class NoTransport: CoachTransport {
    nonisolated public init() {}

    public var sends: Bool { false }

    public func start(_ call: CoachFetchCall, key: String, mark: @escaping (() -> Void) -> Void,
                      answer: @escaping (CoachFetchAnswer) -> Void) {
        answer(.refused(.off, id: call.id))
    }

    @discardableResult
    public func cancel(_ key: String) -> Bool { false }
}
#endif
