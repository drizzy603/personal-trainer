import Foundation

// A streamed Messages API answer put back together as the JSON a non-streamed request returns (build 63; wire-rules C-H
// and N, DESIGN D3).
//
// - `message_start` gives the message whole (every key it carries, `content` empty). Blocks arrive in index order and
//   address their deltas by index: text and thinking grow by their deltas (contents joined as written), a signature is
//   replaced by its delta, a tool input (tool_use, server_tool_use, mcp_tool_use) is buffered and read strictly at the
//   end, then spliced in as the text its deltas spelled; redacted_thinking, fallback and every other block are kept whole
//   as they started. A delta that does not fit its block, an unknown delta, an unknown block and an unknown event whose
//   data is a typed JSON object are kept or ignored, never fatal; an event (an unknown one included) whose data is not
//   a typed JSON object ends the stream incomplete (wire-rules B8), and so does a protocol error (a block out of order,
//   a delta or stop for a block that is not open, a second message_start).
// - `message_delta` sets stop_reason, stop_sequence and stop_details as given, the container when not null, the
//   top-level context_management and input_transformations when not null, and overwrites exactly the usage counters it
//   carries (they are cumulative: never added); the rest of message_start's usage stays.
// - Complete only after `message_stop`, with a stop_reason and every stopped thinking block signed. `message_stop`
//   closes every block still open (DESIGN section 8, F-A: the real API ends a max_tokens cut inside a tool input with no
//   content_block_stop for the open tool_use): a tool input goes through the rule below, a text block keeps its text, a
//   thinking block with no signature is left out (it cannot be echoed; one with its signature is kept). A stream with
//   no `message_stop` is not complete. A `fallback` block relabels `model` (the last one's `to.model`). Empty text
//   blocks are left out (the page would echo `{type:'text', text:''}`).
// - D3, where a stream can differ from the non-streamed answer: a fallback block that starts after output, or a
//   refusal after output, is a re-issue (the caller sends the identical body without `stream`). "Output" is any block
//   but a fallback block or an empty text block. Refusals before output, pre-output fallbacks and sticky turns equal the
//   non-streamed answer and pass through.
// - max_tokens or model_context_window_exceeded with a tool input that does not parse: repaired (`repairedToolInput`,
//   counted for the log). Any other tool input that does not parse is not a complete answer (never `{}`).
// - An `error` event at any point is the status it stands for with its data as the body (wire-rules F2).
//
// Live text (wire-rules H): the text blocks with text so far, in block order (`texts`), never thinking, signatures or
// tool input. Pure: no I/O, no clock, no force unwrap.

public struct StreamAssembler: Sendable {
    public enum Phase: Equatable, Sendable {
        case waiting
        case open
        case stopped
    }

    /// D3's two cases.
    public enum Reissue: String, Equatable, Sendable {
        case fallbackAfterOutput = "fallback-after-output"
        case refusalAfterOutput = "refusal-after-output"
    }

    /// What the stream comes to.
    public enum Decision: Equatable, Sendable {
        /// The message as the non-streamed answer's JSON text.
        case message([UInt8])
        /// An `error` event: the status it stands for and its data, as written, for the body.
        case apiError(status: Int, body: [UInt8])
        /// D3: send the request again without `stream` and hand that answer through.
        case reissue(Reissue)
        /// Not a complete stream: why, for the log (never words of the reply).
        case incomplete(String)
    }

    struct Block: Sendable {
        var type: String
        var start: [RawMember]
        var text: [UInt8] = []
        var thinking: [UInt8] = []
        var signature: [UInt8]?
        var citations: [RawJSON] = []
        var citationsGrew = false
        var input: [UInt16] = []
        var inputDeltas = false
        var assigned: [RawMember] = []
        var stopped = false

        var isOutput: Bool { !(type == "fallback" || (type == "text" && text.isEmpty)) }
    }

    /// The block types whose input arrives as input_json_delta (as the SDKs track them).
    public static let toolTypes: Set<String> = ["tool_use", "server_tool_use", "mcp_tool_use"]

    public private(set) var phase: Phase = .waiting
    var message: [RawMember] = []
    var blocks: [Block] = []
    /// Decided before the end (an error event, D3's fallback case, a protocol error): the caller stops reading.
    public private(set) var decided: Decision?
    /// Rises whenever the live text changes.
    public private(set) var liveVersion = 0
    /// Text blocks stopped so far (a live answer goes at each).
    public private(set) var textStops = 0
    /// Tool inputs repaired at max_tokens (G9).
    public private(set) var repaired = 0
    /// Blocks `message_stop` closed (F-A): open at the end of a complete stream.
    public private(set) var closed = 0
    /// Events, blocks and deltas ignored, and events whose data's type differed from their name.
    public private(set) var ignored = 0

    public init() {}

    /// The live text: every text block with text so far, in block order, decoded.
    public var texts: [String] {
        blocks.compactMap { b in
            guard b.type == "text", !b.text.isEmpty, let units = RawJSON.unescape(b.text) else { return nil }
            return RawJSON.wellFormed(units)
        }
    }

    /// Whether any block so far is output (D3).
    public var hasOutput: Bool { blocks.contains { $0.isOutput } }

    // MARK: Events

    public mutating func take(_ e: SSEEvent) {
        guard decided == nil, phase != .stopped else { return }
        if e.name == "ping" { return }
        if e.name == "error" {
            decided = .apiError(status: CoachStream.errorStatus(e.data), body: e.data)
            return
        }
        guard e.name != nil, e.hasData, !e.data.isEmpty else {
            ignored += 1   // an event with no name or no data (both SDKs skip it)
            return
        }
        guard let json = RawJSON.parse(e.data), json.members != nil, let type = json["type"]?.string else {
            return fail("an event whose data is not a typed JSON object")
        }
        if type != e.name { ignored += 1 }   // the data's type wins
        switch type {
        case "ping":
            return
        case "error":
            decided = .apiError(status: CoachStream.errorStatus(e.data), body: e.data)
        case "message_start":
            guard phase == .waiting else { return fail("a second message_start") }
            guard let m = json["message"]?.members else { return fail("message_start with no message") }
            message = m
            phase = .open
        case "content_block_start":
            blockStart(json)
        case "content_block_delta":
            blockDelta(json)
        case "content_block_stop":
            guard phase == .open else { return fail("a block before message_start") }
            guard let k = json["index"]?.int, blocks.indices.contains(k), !blocks[k].stopped else {
                return fail("a stop for a block that is not open")
            }
            blocks[k].stopped = true
            if blocks[k].type == "text" { textStops += 1 }
        case "message_delta":
            messageDelta(json)
        case "message_stop":
            guard phase == .open else { return fail("message_stop before message_start") }
            phase = .stopped
        default:
            ignored += 1
        }
    }

    private mutating func fail(_ why: String) {
        decided = .incomplete(why)
    }

    private mutating func blockStart(_ json: RawJSON) {
        guard phase == .open else { return fail("a block before message_start") }
        guard let k = json["index"]?.int, k == blocks.count else { return fail("a block out of order") }
        guard let start = json["content_block"]?.members, let type = start.value("type")?.string else {
            return fail("a block with no type")
        }
        if type == "fallback" {
            if hasOutput {
                decided = .reissue(.fallbackAfterOutput)
                return
            }
            if let to = start.value("to")?["model"], to.string != nil { message.set("model", to) }
        }
        var b = Block(type: type, start: start)
        switch type {
        case "text":
            b.text = start.value("text")?.rawString ?? []
            b.citations = start.value("citations")?.elements ?? []
            if !b.text.isEmpty { liveVersion += 1 }
        case "thinking":
            b.thinking = start.value("thinking")?.rawString ?? []
            b.signature = start.value("signature")?.rawString
        default:
            break
        }
        blocks.append(b)
    }

    private mutating func blockDelta(_ json: RawJSON) {
        guard phase == .open else { return fail("a delta before message_start") }
        guard let k = json["index"]?.int, blocks.indices.contains(k), !blocks[k].stopped else {
            return fail("a delta for a block that is not open")
        }
        guard let d = json["delta"], let dtype = d["type"]?.string else {
            ignored += 1
            return
        }
        let type = blocks[k].type
        switch dtype {
        case "text_delta" where type == "text":
            guard let raw = d["text"]?.rawString else { ignored += 1; return }
            blocks[k].text += raw
            if !raw.isEmpty { liveVersion += 1 }
        case "citations_delta" where type == "text":
            guard let c = d["citation"] else { ignored += 1; return }
            blocks[k].citations.append(c)
            blocks[k].citationsGrew = true
        case "thinking_delta" where type == "thinking":
            guard let raw = d["thinking"]?.rawString else { ignored += 1; return }
            blocks[k].thinking += raw
        case "signature_delta" where type == "thinking":
            guard let raw = d["signature"]?.rawString else { ignored += 1; return }
            blocks[k].signature = raw
        case "input_json_delta" where Self.toolTypes.contains(type):
            guard let raw = d["partial_json"]?.rawString, let units = RawJSON.unescape(raw) else { ignored += 1; return }
            blocks[k].input += units
            blocks[k].inputDeltas = true
        case "compaction_delta" where type == "compaction":
            // the delta carries the block's final value: assigned (as the TypeScript SDK does)
            for m in d.members ?? [] where m.name != "type" { blocks[k].assigned.set(m.name, m.value) }
        default:
            ignored += 1
        }
    }

    private mutating func messageDelta(_ json: RawJSON) {
        guard phase == .open else { return fail("message_delta before message_start") }
        if let d = json["delta"]?.members {
            for key in ["stop_reason", "stop_sequence", "stop_details"] {
                if let v = d.value(key) { message.set(key, v) }
            }
            if let c = d.value("container"), !c.isNull { message.set("container", c) }
        }
        for key in ["context_management", "input_transformations"] {
            if let v = json[key], !v.isNull { message.set(key, v) }
        }
        if let u = json["usage"]?.members {
            var usage = message.value("usage")?.members ?? []
            for m in u where !m.value.isNull { usage.set(m.name, m.value) }
            message.set("usage", .object(usage))
        }
    }

    // MARK: The end

    /// At the end of the stream (wire-rules N1 with D3 and F-A): an early decision stands; no message_stop is not a
    /// complete answer; a refusal after output is a re-issue and one before output passes through; at max_tokens or
    /// model_context_window_exceeded a tool input that does not parse is repaired, under any other stop_reason it is not
    /// a complete answer (stopped or left open alike); every block message_stop left open is closed by it (a text block
    /// keeps its text, a thinking block with no signature is left out); a stopped thinking block with no signature is not
    /// a complete answer; then the message.
    public mutating func end() -> Decision {
        if let d = decided { return d }
        guard phase == .stopped else { return .incomplete(phase == .waiting ? "no message_start" : "no message_stop") }
        guard let stop = message.value("stop_reason"), let reason = stop.string else { return .incomplete("no stop_reason") }
        if reason == "refusal" {
            if hasOutput { return .reissue(.refusalAfterOutput) }
            return .message(build([:]))
        }
        var inputs: [Int: [UInt8]] = [:]
        for (k, b) in blocks.enumerated() where Self.toolTypes.contains(b.type) && b.inputDeltas {
            let text = Self.trimmed(Array(RawJSON.wellFormed(b.input).utf8))
            if text.isEmpty {
                inputs[k] = Array("{}".utf8)
            } else if let j = RawJSON.parse(text), j.members != nil {
                inputs[k] = text
            } else if reason == "max_tokens" || reason == "model_context_window_exceeded" {
                inputs[k] = CoachStream.repairedToolInput(text) ?? Array("{}".utf8)
                repaired += 1
            } else {
                return .incomplete("a tool input that does not parse")
            }
        }
        // F-A: message_stop (phase .stopped, above) closes what is still open
        var left: Set<Int> = []
        var open = 0
        for (k, b) in blocks.enumerated() {
            if !b.stopped { open += 1 }
            if b.type == "thinking", (b.signature ?? []).isEmpty {
                guard !b.stopped else { return .incomplete("a thinking block with no signature") }
                left.insert(k)   // cut before its signature came: it cannot be echoed
            }
        }
        closed = open
        return .message(build(inputs, leaving: left))
    }

    /// The message's JSON text: message_start's members with `content` built (empty text blocks and `leaving` left out).
    private func build(_ inputs: [Int: [UInt8]], leaving: Set<Int> = []) -> [UInt8] {
        var content: [RawJSON] = []
        for (k, b) in blocks.enumerated() {
            if b.type == "text" && b.text.isEmpty || leaving.contains(k) { continue }
            var m = b.start
            switch b.type {
            case "text":
                m.set("text", .string(b.text))
                if b.citationsGrew { m.set("citations", .array(b.citations)) }
            case "thinking":
                m.set("thinking", .string(b.thinking))
                m.set("signature", .string(b.signature ?? []))
            default:
                if let input = inputs[k] { m.set("input", .verbatim(input)) }
                for a in b.assigned { m.set(a.name, a.value) }
            }
            content.append(.object(m))
        }
        var msg = message
        msg.set("content", .array(content))
        return RawJSON.object(msg).bytes
    }

    static func trimmed(_ b: [UInt8]) -> [UInt8] {
        func space(_ c: UInt8) -> Bool { c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D }
        guard let first = b.firstIndex(where: { !space($0) }), let last = b.lastIndex(where: { !space($0) }) else { return [] }
        return Array(b[first ... last])
    }
}
