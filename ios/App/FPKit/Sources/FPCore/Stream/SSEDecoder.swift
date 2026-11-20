import Foundation

// Server-sent events from bytes (build 63; wire-rules B1-B9), fed as the network hands them over.
//
// - Lines end at LF, CRLF or a lone CR. A line ends at its CR at once; a LF that follows it, in the same chunk or the
//   next (the CR that ended a chunk is held as "a LF may follow"), belongs to the same line end.
// - Each line is checked as strict UTF-8 once it is whole (a chunk can split a character; a line cannot): invalid UTF-8
//   is a protocol error, never U+FFFD (a replaced character would be echoed to the API as text the model never wrote).
// - A UTF-8 byte order mark at a line's start is dropped (the TypeScript SDK drops it at any line's start).
// - A blank line dispatches the event. A line starting with ':' is a comment. Otherwise the field is the text before the
//   first ':' (no colon: the whole line, value empty) and the value the text after it, one leading space dropped.
//   `event` names the event, each `data` line adds to its data (joined with "\n"), `id`, `retry` and any other field
//   are ignored (no reconnection: the transport never resumes a stream).
// - At the end of the stream a last line with no line end is read as a line, and an event still waiting for its blank
//   line is dropped (both SDKs drop it), with one exception: a waiting `message_stop` whose data is a JSON object of type
//   `message_stop` is dispatched (it carries nothing, and a lost last blank line must not fail a whole message).
//
// Foundation's `lines` is not used: it drops the blank lines SSE dispatches on (wire-rules B9, probed on macOS 27.2).

/// One dispatched event: its name (nil when it had no `event` line) and its data lines joined with "\n" (UTF-8).
public struct SSEEvent: Equatable, Sendable {
    public var name: String?
    public var data: [UInt8]
    /// At least one `data` line came (an event whose data is empty text still has one).
    public var hasData: Bool

    public init(name: String?, data: [UInt8], hasData: Bool = true) {
        self.name = name
        self.data = data
        self.hasData = hasData
    }

    public init(name: String?, text: String) {
        self.init(name: name, data: Array(text.utf8))
    }

    public var text: String { String(decoding: data, as: UTF8.self) }
}

/// The incremental decoder.
public struct SSEDecoder: Sendable {
    /// Why the decoder stopped.
    public enum Failure: Error, Equatable, Sendable {
        /// A line that is not strict UTF-8.
        case invalidUTF8
        /// A line longer than `maxLine` bytes (no event of the Messages API comes near it).
        case lineTooLong
    }

    /// The longest line the decoder keeps (8 MiB: a tool input of a whole programme arrives in one delta's line).
    public static let maxLine = 8 * 1024 * 1024

    private var line: [UInt8] = []
    private var lfMayFollow = false
    private var name: String?
    private var data: [UInt8] = []
    private var dataLines = 0
    private var ended = false
    public private(set) var failure: Failure?

    public init() {}

    /// Bytes in; the events they completed out. Nothing more once the decoder has failed or finished.
    public mutating func feed<C: Sequence>(_ bytes: C) -> [SSEEvent] where C.Element == UInt8 {
        guard failure == nil, !ended else { return [] }
        var out: [SSEEvent] = []
        for c in bytes {
            if lfMayFollow {
                lfMayFollow = false
                if c == 0x0A { continue }
            }
            if c == 0x0A || c == 0x0D {
                if c == 0x0D { lfMayFollow = true }
                if let e = endLine() { out.append(e) }
                if failure != nil { return out }
                continue
            }
            guard line.count < Self.maxLine else {
                failure = .lineTooLong
                return out
            }
            line.append(c)
        }
        return out
    }

    /// The end of the stream: the last line with no line end is read, and only the waiting `message_stop` dispatches
    /// (B7). Nothing more after it.
    public mutating func finish() -> [SSEEvent] {
        guard failure == nil, !ended else { return [] }
        ended = true
        if !line.isEmpty {
            // a last line with no line end is a field line, never a dispatch
            if let e = endLine() { return [e] }
            if failure != nil { return [] }
        }
        guard name == "message_stop", dataLines > 0, let json = RawJSON.parse(data), json["type"]?.string == "message_stop" else { return [] }
        let e = SSEEvent(name: name, data: data, hasData: true)
        name = nil
        data = []
        dataLines = 0
        return [e]
    }

    /// The line read so far has ended: a dispatch for a blank line, else a field (nil).
    private mutating func endLine() -> SSEEvent? {
        var bytes = line[...]
        line = []
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes = bytes.dropFirst(3) }
        guard UTF8Check.isValid(bytes) else {
            failure = .invalidUTF8
            return nil
        }
        if bytes.isEmpty {
            guard name != nil || dataLines > 0 else { return nil }
            let e = SSEEvent(name: name, data: data, hasData: dataLines > 0)
            name = nil
            data = []
            dataLines = 0
            return e
        }
        if bytes.first == 0x3A { return nil }   // a comment
        let field: ArraySlice<UInt8>
        var value: ArraySlice<UInt8>
        if let colon = bytes.firstIndex(of: 0x3A) {
            field = bytes[bytes.startIndex ..< colon]
            value = bytes[bytes.index(after: colon)...]
            if value.first == 0x20 { value = value.dropFirst() }
        } else {
            field = bytes
            value = []
        }
        switch Array(field) {
        case Array("event".utf8):
            name = String(decoding: value, as: UTF8.self)
        case Array("data".utf8):
            guard data.count + value.count < Self.maxLine else {
                failure = .lineTooLong
                return nil
            }
            if dataLines > 0 { data.append(0x0A) }
            data.append(contentsOf: value)
            dataLines += 1
        default:
            break   // id, retry and anything else
        }
        return nil
    }
}
