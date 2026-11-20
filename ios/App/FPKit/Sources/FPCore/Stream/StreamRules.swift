import Foundation

// The small rules of the native stream transport (build 63; DESIGN section 2 and 3, wire-rules A, F, G9): what a
// response is, the status a mid-stream error stands for, the request body with `stream` added, and a tool input cut off
// at max_tokens made whole the way the SDKs' partial-JSON parsers make it.

public enum CoachStream {
    // MARK: What a response is

    /// How a response is read.
    public enum ResponseKind: Equatable, Sendable {
        /// Handed to the page as it came: any status but 200, and a 200 whose media type is JSON (the Debug stand-in,
        /// a proxy that ignored `stream`).
        case asIs
        /// A 200 of any other type, a missing type included: read as server-sent events, and anything that is not a
        /// complete stream ends `incomplete`.
        case stream
    }

    /// The media type is the part before `;`, trimmed and lowercased; `application/json` or any `+json` type is JSON.
    public static func responseKind(status: Int, contentType: String?) -> ResponseKind {
        guard status == 200 else { return .asIs }
        return isJSON(contentType) ? .asIs : .stream
    }

    public static func isJSON(_ contentType: String?) -> Bool {
        guard let contentType else { return false }
        let media = (contentType.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? "")
            .trimmingCharacters(in: .whitespaces).lowercased()
        return media == "application/json" || media.hasSuffix("+json")
    }

    // MARK: A mid-stream error's status (wire-rules F2)

    /// `error.type` to the status a non-streamed call would have answered with.
    public static let errorTypeStatus: [String: Int] = [
        "invalid_request_error": 400, "authentication_error": 401, "billing_error": 402, "permission_error": 403,
        "not_found_error": 404, "conflict_error": 409, "request_too_large": 413, "rate_limit_error": 429,
        "api_error": 500, "timeout_error": 504, "overloaded_error": 529,
    ]

    /// `error.details.error_code` to its status (the Messages API's list, "Errors"), read before `error.type`.
    public static let errorCodeStatus: [String: Int] = [
        "available_tools_limit_exceeded": 400, "claude_code_key_creator_not_member": 400, "claude_code_version_too_old": 400,
        "cmek_key_disabled": 400, "cmek_key_network_blocked": 400, "compaction_block_ambiguous": 400,
        "compaction_block_misplaced": 400, "compaction_content_mismatch": 400, "compaction_incomplete_turn": 400,
        "compaction_nothing_to_summarize": 400, "compaction_signature_invalid": 400, "compaction_too_many_tool_references": 400,
        "compaction_tool_changes_mismatch": 400, "organization_on_hold": 400, "request_body_encoding_invalid": 400,
        "request_body_encoding_unsupported": 400, "thread_already_continued": 400, "thread_continue_in_flight": 400,
        "thread_fingerprint_mismatch": 400, "thread_unsupported_request": 400, "tool_name_conflict": 400,
        "tool_reference_unresolved": 400, "thread_not_found": 404, "skill_read_blocked_undecryptable": 409,
        "request_body_too_large_after_decoding": 413, "enforced_spend_limit_reached": 429, "ramp_limit_exceeded": 429,
        "cmek_key_unreachable": 503, "compaction_unavailable": 529,
    ]

    /// The status an `error` event's data stands for: its `error.details.error_code` when listed, else its `error.type`,
    /// else 500 (an unknown type, data that is not JSON, no data).
    public static func errorStatus(_ data: [UInt8]) -> Int {
        guard let json = RawJSON.parse(data), let error = json["error"] else { return 500 }
        if let code = error["details"]?["error_code"]?.string, let s = errorCodeStatus[code] { return s }
        if let type = error["type"]?.string, let s = errorTypeStatus[type] { return s }
        return 500
    }

    // MARK: The request body

    /// The page's body with `"stream":true,` right after its `{`, or nil when the body is not a JSON object whose first
    /// member follows its `{` (no other member order can take the key without reading the whole body back) or it already
    /// has a top-level `stream` key (the page never sends one: a second key would make the request ambiguous). The re-issue
    /// of D3 sends the page's body as it is.
    public static func streamingBody(_ body: String) -> String? {
        let bytes = Array(body.utf8)
        guard let json = RawJSON.parse(bytes), let members = json.members, !members.isEmpty,
              !members.contains(where: { $0.name == "stream" }) else { return nil }
        // the first `{` is the object's own: only whitespace may come before it
        guard let open = bytes.firstIndex(of: 0x7B) else { return nil }
        return String(decoding: bytes[..<(open + 1)] + Array(#""stream":true,"#.utf8) + bytes[(open + 1)...], as: UTF8.self)
    }

    // MARK: A cut-off tool input (wire-rules G9)

    /// A tool input buffer that does not parse, made whole as the SDKs' partial-JSON parsers make it at max_tokens
    /// (jiter's partial mode, the Python SDK's): every complete member and element kept as written, an incomplete one at
    /// the end dropped (a string not closed, a key with no value, a literal or number cut short), open arrays and objects
    /// closed. A number at the very end is kept when it is a whole number literal. Nil when nothing of an object can be
    /// kept (the caller hands `{}` and says so in its log).
    public static func repairedToolInput(_ buffer: [UInt8]) -> [UInt8]? {
        var r = Repair(buffer)
        guard let text = r.run(), let json = RawJSON.parse(text), json.members != nil else { return nil }
        return text
    }

    /// The cut points of a buffer: places where the text so far, its open containers closed, is valid JSON.
    struct Repair {
        let b: [UInt8]
        var i = 0
        /// Open containers, innermost last: `true` for an object.
        var stack: [Bool] = []
        /// The last cut: the text's end there and the containers open then.
        var cut: (end: Int, open: [Bool])?

        init(_ bytes: [UInt8]) { b = bytes }

        mutating func run() -> [UInt8]? {
            skipSpace()
            guard i < b.count, b[i] == 0x7B else { return nil }
            _ = value(depth: 0)
            guard let c = cut else { return nil }
            var out = Array(b[..<c.end])
            // a trailing comma or space at the cut never reaches the output: cuts sit after a value or an opening
            for open in c.open.reversed() { out.append(open ? 0x7D : 0x5D) }
            return out
        }

        mutating func skipSpace() {
            while i < b.count, b[i] == 0x20 || b[i] == 0x09 || b[i] == 0x0A || b[i] == 0x0D { i += 1 }
        }

        mutating func mark() { cut = (i, stack) }

        /// Reads one value; false when the buffer ends (or breaks) inside it.
        mutating func value(depth: Int) -> Bool {
            skipSpace()
            guard i < b.count, depth <= RawJSON.maxDepth else { return false }
            switch b[i] {
            case 0x7B:
                i += 1
                stack.append(true)
                mark()
                guard members(depth: depth) else { return false }
                return true
            case 0x5B:
                i += 1
                stack.append(false)
                mark()
                guard elements(depth: depth) else { return false }
                return true
            case 0x22:
                return string()
            case 0x74: return word("true")
            case 0x66: return word("false")
            case 0x6E: return word("null")
            default:
                return number()
            }
        }

        mutating func members(depth: Int) -> Bool {
            skipSpace()
            if i < b.count, b[i] == 0x7D {
                i += 1
                stack.removeLast()
                return true
            }
            while true {
                skipSpace()
                guard i < b.count, b[i] == 0x22, string() else { return false }
                skipSpace()
                guard i < b.count, b[i] == 0x3A else { return false }
                i += 1
                guard value(depth: depth + 1) else { return false }
                mark()   // a whole member
                skipSpace()
                guard i < b.count else { return false }
                if b[i] == 0x2C { i += 1; continue }
                if b[i] == 0x7D {
                    i += 1
                    stack.removeLast()
                    return true
                }
                return false
            }
        }

        mutating func elements(depth: Int) -> Bool {
            skipSpace()
            if i < b.count, b[i] == 0x5D {
                i += 1
                stack.removeLast()
                return true
            }
            while true {
                guard value(depth: depth + 1) else { return false }
                mark()   // a whole element
                skipSpace()
                guard i < b.count else { return false }
                if b[i] == 0x2C { i += 1; continue }
                if b[i] == 0x5D {
                    i += 1
                    stack.removeLast()
                    return true
                }
                return false
            }
        }

        mutating func string() -> Bool {
            var p = RawJSON.Parser(b)
            p.i = i
            guard p.stringContent() != nil else { return false }
            i = p.i
            return true
        }

        mutating func word(_ w: String) -> Bool {
            let bytes = Array(w.utf8)
            guard i + bytes.count <= b.count, Array(b[i ..< i + bytes.count]) == bytes else { return false }
            i += bytes.count
            return true
        }

        /// A number; one that runs to the buffer's very end counts when it is whole as written (jiter keeps it).
        mutating func number() -> Bool {
            var p = RawJSON.Parser(b)
            p.i = i
            guard p.number() != nil else { return false }
            i = p.i
            return true
        }
    }
}
