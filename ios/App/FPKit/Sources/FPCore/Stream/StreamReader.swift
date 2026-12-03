import Foundation

// One response of the native stream transport, read as its bytes arrive (build 63; DESIGN section 2): a status and a
// content type decide how (`CoachStream.responseKind`); a body handed as it is is kept whole, a stream goes through the
// SSE decoder and the assembler. The transport (FPUI) feeds it the network's chunks and reads the outcome; the tests feed
// it fixtures in every chunking. Pure: no I/O, no clock, no force unwrap.

/// What a response comes to for the page.
public enum StreamOutcome: Equatable, Sendable {
    /// Handed as it came: any status but 200, or a JSON 200.
    case asIs(status: Int, body: [UInt8])
    /// A 200 stream put back together: the non-streamed answer's JSON text.
    case message([UInt8])
    /// An `error` event inside a 200 stream: the status it stands for, its data as the body.
    case apiError(status: Int, body: [UInt8])
    /// D3: re-issue the request without `stream`.
    case reissue(StreamAssembler.Reissue)
    /// A 200 that is not a complete stream (or a body past the size limit): why, for the log.
    case incomplete(String)

    /// The word the transport's log line says.
    public var word: String {
        switch self {
        case .asIs(let s, _): return "as-is \(s)"
        case .message: return "message"
        case .apiError(let s, _): return "error-event \(s)"
        case .reissue(let r): return "reissue " + r.rawValue
        case .incomplete(let why): return "incomplete (" + why + ")"
        }
    }
}

public struct StreamReader: Sendable {
    /// The most a response may carry (a programme's whole tool input is far below it).
    public static let maxBytes = 32 * 1024 * 1024

    public let status: Int
    public let kind: CoachStream.ResponseKind
    public private(set) var decoder = SSEDecoder()
    public private(set) var assembler = StreamAssembler()
    private var body: [UInt8] = []
    /// Bytes read so far.
    public private(set) var bytes = 0
    private var overflow = false

    public init(status: Int, contentType: String?) {
        self.status = status
        kind = CoachStream.responseKind(status: status, contentType: contentType)
    }

    /// A response handed as it comes whatever its type: D3's re-issue (the request went without `stream`, so its answer
    /// is the non-streamed one by construction).
    public init(wholeBody status: Int) {
        self.status = status
        kind = .asIs
    }

    /// A chunk of the body. Once the stream reached message_stop nothing more is read (build 64, S1): no byte counted, no
    /// line decoded.
    public mutating func feed<C: Collection>(_ chunk: C) where C.Element == UInt8 {
        guard early == nil, assembler.phase != .stopped else { return }
        bytes += chunk.count
        guard bytes <= Self.maxBytes else {
            overflow = true
            return
        }
        switch kind {
        case .asIs:
            body.append(contentsOf: chunk)
        case .stream:
            for e in decoder.feed(chunk) {
                assembler.take(e)
                if assembler.decided != nil { break }
            }
        }
    }

    /// Decided before the body's end: the transport stops reading at once. Nothing once the stream reached message_stop
    /// (its end decides), and a decision already taken (an error event, D3) outranks a bad line after it in the same read
    /// (build 64, S1).
    public var early: StreamOutcome? {
        if assembler.phase == .stopped { return nil }
        if overflow { return .incomplete("over \(Self.maxBytes) bytes") }
        guard kind == .stream else { return nil }
        if let d = assembler.decided { return Self.outcome(d) }
        if let f = decoder.failure { return .incomplete(f == .invalidUTF8 ? "a line that is not UTF-8" : "a line too long") }
        return nil
    }

    /// The body ended (the connection finished cleanly).
    public mutating func finish() -> StreamOutcome {
        if let e = early { return e }
        switch kind {
        case .asIs:
            return .asIs(status: status, body: body)
        case .stream:
            for e in decoder.finish() { assembler.take(e) }
            if assembler.phase != .stopped, let f = decoder.failure { return .incomplete(f == .invalidUTF8 ? "a line that is not UTF-8" : "a line too long") }
            return Self.outcome(assembler.end())
        }
    }

    /// The live text so far (nothing for a body handed as it is).
    public var texts: [String] { kind == .stream ? assembler.texts : [] }
    public var liveVersion: Int { assembler.liveVersion }
    public var textStops: Int { assembler.textStops }

    static func outcome(_ d: StreamAssembler.Decision) -> StreamOutcome {
        switch d {
        case .message(let m): return .message(m)
        case .apiError(let s, let b): return .apiError(status: s, body: b)
        case .reissue(let r): return .reissue(r)
        case .incomplete(let why): return .incomplete(why)
        }
    }
}
