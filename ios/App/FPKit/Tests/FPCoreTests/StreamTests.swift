import Foundation
import XCTest
import FPCore

/// A deterministic random source (SplitMix64) for the chunkings and the fuzz.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// One fixture of Fixtures/stream (Tools/stream-fixtures.py; the recorded-* ones Tools/stream-recorded.py's).
struct StreamFixture {
    let name: String
    let json: JSONValue
    let status: Int
    let contentType: String?
    let bytes: [UInt8]
    /// A recorded fixture's chunk sizes: the sizes its bytes came in from the real API.
    let recorded: [Int]?

    var outcome: String { json["outcome"]?.string ?? "" }

    /// Every single split point is read while that costs at most this many bytes (n reads of n bytes); past it (the
    /// recorded setup stream, 468 KB, and the recorded cut, 31 KB) a bounded set of points, `splitBudget / n` of them,
    /// half evenly spaced and half seeded random. Each fixture's 24 random chunkings cut it at about n / 19 points more.
    static let splitBudget = 48 * 1024 * 1024

    static func all() throws -> [StreamFixture] {
        try FixtureFiles.files(in: "stream").map { url in
            let json = try JSONText.parse(utf8: Data(contentsOf: url))
            let name = url.deletingPathExtension().lastPathComponent
            var bytes: [UInt8] = []
            if let s = json["sse"]?.string {
                bytes = Array(s.utf8)
            } else if let b = json["sseBase64"]?.string, let d = Data(base64Encoded: b) {
                bytes = [UInt8](d)
            } else if let body = json["body"]?.string {
                bytes = Array(body.utf8)
            }
            return StreamFixture(name: name, json: json, status: json["status"]?.int ?? 200,
                                 contentType: json["contentType"]?.string, bytes: bytes,
                                 recorded: json["chunks"]?.array?.compactMap(\.int))
        }
    }

    /// The fixture read in these chunks: the outcome, and the live text when reading stopped.
    func read(_ chunks: [Range<Int>]) -> (outcome: StreamOutcome, texts: [String]) {
        var r = StreamReader(status: status, contentType: contentType)
        for c in chunks {
            r.feed(bytes[c])
            if r.early != nil { break }
        }
        let texts = r.texts
        return (r.finish(), texts)
    }

    /// Whole, a byte at a time, as it was recorded (a recorded fixture), split at every single point (within
    /// `splitBudget`, else at a bounded set of points), and in random chunkings.
    func chunkings(random: Int = 24, seed: UInt64 = 63) -> [[Range<Int>]] {
        let n = bytes.count
        var out: [[Range<Int>]] = [[0 ..< n], (0 ..< n).map { $0 ..< $0 + 1 }]
        if let sizes = recorded {
            var at = 0
            out.append(sizes.map { len in
                defer { at += len }
                return at ..< at + len
            })
        }
        for i in splitPoints(seed: seed) { out.append([0 ..< i, i ..< n]) }
        var g = SplitMix(seed &+ UInt64(n))
        for _ in 0 ..< random {
            var cuts: [Range<Int>] = []
            var at = 0
            while at < n {
                let len = Int.random(in: 1 ... 37, using: &g)
                cuts.append(at ..< min(n, at + len))
                at += len
            }
            out.append(cuts)
        }
        return out
    }

    /// The single split points read: all of 1 ..< n within `splitBudget`, else `splitBudget / n` of them.
    func splitPoints(seed: UInt64 = 63) -> [Int] {
        let n = bytes.count
        guard n > 1 else { return [] }
        guard n * (n - 1) > Self.splitBudget else { return Array(1 ..< n) }
        let k = max(2, Self.splitBudget / n)
        var points = Set((1 ... k / 2).map { $0 * (n - 1) / (k / 2 + 1) + 1 })
        var g = SplitMix(seed &* 31 &+ UInt64(n))
        while points.count < k { points.insert(Int.random(in: 1 ..< n, using: &g)) }
        return points.sorted()
    }
}

final class StreamFixtureTests: XCTestCase {
    func testTheFixturesAreTheGeneratorsAndCoverWireRulesL() throws {
        let names = Set(try StreamFixture.all().map(\.name))
        // F01-F52 (wire-rules L), F53, F53b-F53c (build 64, S1: a line that is not UTF-8 after message_stop or after an
        // error event), F54-F61 (DESIGN section 8, F-A), F62-F63 (D3: thinking is output, core-1) and the six content-type
        // rows (DESIGN section 3)
        for n in 1 ... 63 {
            let id = String(format: "F%02d", n)
            XCTAssertTrue(names.contains { $0.hasPrefix(id + "-") }, "no fixture for \(id)")
        }
        for n in 1 ... 6 { XCTAssertTrue(names.contains { $0.hasPrefix("CT\(n)-") }, "no content-type row CT\(n)") }
        // the owner's recording run (R1-RESULTS.md's fixture plan), sanitized: text, a tool round, thinking and a tool,
        // setup's 468 KB stream and the max_tokens cut with no content_block_stop
        for id in ["01", "02", "04", "09", "13"] {
            XCTAssertTrue(names.contains { $0.hasPrefix("recorded-" + id + "-") }, "no recorded fixture \(id)")
        }
        XCTAssertEqual(try StreamFixture.all().count, 83)
        for f in try StreamFixture.all() where f.name.hasPrefix("recorded-") {
            XCTAssertEqual(f.recorded?.reduce(0, +), f.bytes.count, "\(f.name): its recorded chunk sizes cut its bytes")
            XCTAssertEqual(f.contentType, "text/event-stream; charset=utf-8", f.name)
        }
    }

    /// DESIGN section 8, F-A, as the real API sent it (recorded-13): a max_tokens cut inside update_routine_weeks's input
    /// ends input_json_delta, ping, message_delta, message_stop, with no content_block_stop for the open tool_use. It is a
    /// complete answer: stop_reason max_tokens, the open input closed with its whole top-level members in their streamed
    /// order (the non-streamed answer to the same request, 14-cut-plain, carries the same two members), as it came in the
    /// recorded chunks and in every other chunking.
    func testTheRecordedMaxTokensCutWithABlockLeftOpenIsAMessage() throws {
        let f = try XCTUnwrap(try StreamFixture.all().first { $0.name.hasPrefix("recorded-13-") })
        let chunks = try XCTUnwrap(f.chunkings().dropFirst(2).first, "the recorded chunking")
        XCTAssertEqual(chunks.count, f.recorded?.count)
        let (outcome, _) = f.read(chunks)
        guard case .message(let body) = outcome else { return XCTFail("recorded-13: \(outcome.word)") }
        let m = try XCTUnwrap(RawJSON.parse(body))
        XCTAssertEqual(m["stop_reason"]?.string, "max_tokens")
        let blocks = try XCTUnwrap(m["content"]?.elements)
        XCTAssertEqual(blocks.compactMap { $0["type"]?.string }, ["thinking", "tool_use", "tool_use"])
        let cut = try XCTUnwrap(blocks.last)
        XCTAssertEqual(cut["name"]?.string, "update_routine_weeks")
        XCTAssertEqual(cut["input"]?.members?.map(\.name), ["dayNames", "weekPlan"], "the whole members, in their order")
        var r = StreamReader(status: 200, contentType: f.contentType)
        for c in chunks { r.feed(f.bytes[c]) }
        _ = r.finish()
        XCTAssertEqual(r.assembler.closed, 1, "one block closed by message_stop")
        XCTAssertEqual(r.assembler.repaired, 1, "its input repaired")
    }

    /// Every chunking of every fixture gives the outcome the fixture says, and the same live text.
    func testEveryChunkingOfEveryFixtureGivesItsOutcome() throws {
        for f in try StreamFixture.all() {
            let expected = f.json
            var first: (StreamOutcome, [String])?
            for chunks in f.chunkings() {
                if f.outcome == "pending" { break }
                let (outcome, texts) = f.read(chunks)
                if let (o, t) = first {
                    guard outcome == o, texts == t else {
                        return XCTFail("\(f.name): chunks \(chunks.map(\.count)) gave \(outcome.word) \(texts), not \(o.word) \(t)")
                    }
                    continue
                }
                first = (outcome, texts)
                try check(f, outcome, texts, expected)
            }
        }
    }

    /// F52: what was read before a Stop decides nothing (the transport cancels and hands nothing more).
    func testACancelledStreamIsUndecidedByWhatCameBeforeIt() throws {
        let f = try XCTUnwrap(try StreamFixture.all().first { $0.name.hasPrefix("F52-") })
        let prefix = try XCTUnwrap(f.json["prefix"]?.int)
        for cut in [prefix, prefix - 1, prefix + 1] {
            var r = StreamReader(status: 200, contentType: "text/event-stream")
            r.feed(f.bytes[0 ..< cut])
            XCTAssertNil(r.early, "nothing is decided before the stream's end")
        }
        var r = StreamReader(status: 200, contentType: "text/event-stream")
        r.feed(f.bytes[0 ..< prefix])
        XCTAssertEqual(r.texts, f.json["texts"]?.array?.compactMap(\.string))
    }

    /// Build 64 (S1, core-2): once the stream reached message_stop nothing read after it unmakes the message: a line that is
    /// not UTF-8, or a body past 32 MiB; before message_stop the same line still fails the stream (F11's rule).
    func testNothingReadAfterMessageStopUnmakesTheMessage() throws {
        let f = try XCTUnwrap(try StreamFixture.all().first { $0.name.hasPrefix("F01-") })
        let bad: [UInt8] = Array("data: ".utf8) + [0xC3, 0x28, 0x0A]
        var r = StreamReader(status: 200, contentType: "text/event-stream")
        r.feed(f.bytes)
        r.feed(bad)
        XCTAssertNil(r.early, "nothing after message_stop decides")
        guard case .message(let body) = r.finish() else { return XCTFail("a bad line after message_stop") }
        XCTAssertEqual(try JSONText.parse(utf8: Data(body)), f.json["message"])
        var big = StreamReader(status: 200, contentType: "text/event-stream")
        big.feed(f.bytes)
        big.feed([UInt8](repeating: 0x20, count: StreamReader.maxBytes))
        XCTAssertNil(big.early)
        guard case .message = big.finish() else { return XCTFail("32 MiB after message_stop") }
        let stop = try XCTUnwrap(String(decoding: f.bytes, as: UTF8.self).range(of: "event: message_stop"))
        var cut = StreamReader(status: 200, contentType: "text/event-stream")
        cut.feed(f.bytes[0 ..< String(decoding: f.bytes, as: UTF8.self)[..<stop.lowerBound].utf8.count])
        cut.feed(bad)
        XCTAssertEqual(cut.early, .incomplete("a line that is not UTF-8"), "before message_stop it still counts")
    }

    private func check(_ f: StreamFixture, _ outcome: StreamOutcome, _ texts: [String], _ e: JSONValue) throws {
        if let t = e["texts"]?.array { XCTAssertEqual(texts, t.compactMap(\.string), "\(f.name): live text") }
        switch (f.outcome, outcome) {
        case ("message", .message(let body)):
            XCTAssertNotNil(RawJSON.parse(body), "\(f.name): the handed text is strict JSON")
            let got = try JSONText.parse(utf8: Data(body))
            XCTAssertEqual(got, e["message"], "\(f.name): the message\n\(String(decoding: body, as: UTF8.self))")
            if let inputs = e["inputs"]?.array?.compactMap(\.string) {
                let handed = try XCTUnwrap(RawJSON.parse(body)?["content"]?.elements)
                let tools = handed.filter { StreamAssembler.toolTypes.contains($0["type"]?.string ?? "") }
                XCTAssertEqual(tools.count, inputs.count, "\(f.name): tool blocks")
                for (b, raw) in zip(tools, inputs) {
                    // compact forms compare key order and literal spelling, whatever the whitespace
                    XCTAssertEqual(b["input"]?.bytes, RawJSON.parse(Array(raw.utf8))?.bytes,
                                   "\(f.name): the input as its deltas spelled it")
                }
            }
        case ("asIs", .asIs(let status, let body)):
            XCTAssertEqual(status, f.status, f.name)
            XCTAssertEqual(body, f.bytes, "\(f.name): the body as it came")
        case ("apiError", .apiError(let status, let body)):
            XCTAssertEqual(status, e["errorStatus"]?.int, f.name)
            XCTAssertEqual(String(decoding: body, as: UTF8.self), e["errorBody"]?.string, "\(f.name): the event's data, as written")
        case ("reissue", .reissue(let why)):
            XCTAssertEqual(why.rawValue, e["reissue"]?.string, f.name)
        case ("incomplete", .incomplete):
            break
        default:
            XCTFail("\(f.name): \(outcome.word), expected \(f.outcome)")
        }
    }

    /// D3 (DESIGN): a fallback block after output is decided as it starts, so the transport cancels at once; the stream's
    /// later bytes change nothing.
    func testAFallbackAfterOutputIsDecidedAtTheBlocksStart() throws {
        let f = try XCTUnwrap(try StreamFixture.all().first { $0.name.hasPrefix("F48-") })
        let text = String(decoding: f.bytes, as: UTF8.self)
        let cut = try XCTUnwrap(text.range(of: "\"type\": \"fallback\""))
        let through = text[..<cut.upperBound].utf8.count + text[cut.upperBound...].prefix { $0 != "\n" }.utf8.count + 2
        var r = StreamReader(status: 200, contentType: "text/event-stream")
        r.feed(f.bytes[0 ..< through])
        XCTAssertEqual(r.early, .reissue(.fallbackAfterOutput))
    }
}

final class SSEDecoderTests: XCTestCase {
    private func events(_ chunks: [String]) -> [SSEEvent] {
        var d = SSEDecoder()
        var out: [SSEEvent] = []
        for c in chunks { out += d.feed(Array(c.utf8)) }
        return out + d.finish()
    }

    func testLineEndsAreLFCRLFOrALoneCR() {
        let want = [SSEEvent(name: "a", text: "1"), SSEEvent(name: "b", text: "2")]
        XCTAssertEqual(events(["event: a\ndata: 1\n\nevent: b\ndata: 2\n\n"]), want)
        XCTAssertEqual(events(["event: a\r\ndata: 1\r\n\r\nevent: b\r\ndata: 2\r\n\r\n"]), want)
        XCTAssertEqual(events(["event: a\rdata: 1\r\revent: b\rdata: 2\r\r"]), want)
        XCTAssertEqual(events(["event: a\ndata: 1\r\n\revent: b\r\ndata: 2\n\r\n"]), want, "mixed")
    }

    func testACREndingAChunkWaitsForItsLF() {
        // the LF in the next chunk completes the CRLF: one line end, not a blank line
        XCTAssertEqual(events(["data: 1\r", "\ndata: 2\r", "\n\r", "\n"]), [SSEEvent(name: nil, text: "1\n2")])
        // a CR then a CR: two line ends, the second a blank line
        XCTAssertEqual(events(["data: 1\r", "\rdata: 2\r\r"]), [SSEEvent(name: nil, text: "1"), SSEEvent(name: nil, text: "2")])
    }

    func testFieldsValuesCommentsAndIgnoredFields() {
        XCTAssertEqual(events(["data:x\n\n"]), [SSEEvent(name: nil, text: "x")], "no space after the colon")
        XCTAssertEqual(events(["data:  two\n\n"]), [SSEEvent(name: nil, text: " two")], "one leading space only")
        XCTAssertEqual(events(["data\n\n"]), [SSEEvent(name: nil, text: "")], "no colon: the whole line is the field")
        XCTAssertEqual(events(["data: a\ndata: b\ndata:\n\n"]), [SSEEvent(name: nil, text: "a\nb\n")], "joined with \\n")
        XCTAssertEqual(events([": hi\nid: 3\nretry: 10\nfoo: bar\nevent: x\ndata: y\n\n"]), [SSEEvent(name: "x", text: "y")])
        XCTAssertEqual(events(["event: x\n\n"]), [SSEEvent(name: "x", data: [], hasData: false)], "a named event with no data")
        XCTAssertEqual(events(["\n\n\n"]), [], "blank lines with nothing waiting")
        XCTAssertEqual(events(["\u{FEFF}data: a\n\n\u{FEFF}data: b\n\n"]), [SSEEvent(name: nil, text: "a"), SSEEvent(name: nil, text: "b")],
                       "a byte order mark at a line's start is dropped")
        XCTAssertEqual(events(["event: é\ndata: ü\n\n"]), [SSEEvent(name: "é", text: "ü")])
    }

    func testTheEndDropsAWaitingEventExceptMessageStop() {
        XCTAssertEqual(events(["data: a\n\ndata: b\n"]), [SSEEvent(name: nil, text: "a")], "an unterminated event is dropped")
        XCTAssertEqual(events(["data: a\n\ndata: b"]), [SSEEvent(name: nil, text: "a")], "a last line with no line end too")
        let stop = SSEEvent(name: "message_stop", text: #"{"type":"message_stop"}"#)
        XCTAssertEqual(events(["event: message_stop\ndata: {\"type\":\"message_stop\"}\n"]), [stop])
        XCTAssertEqual(events(["event: message_stop\ndata: {\"type\":\"message_stop\"}"]), [stop])
        XCTAssertEqual(events(["event: message_stop\ndata: {\"type\":\"ping\"}"]), [], "only data of type message_stop")
        XCTAssertEqual(events(["event: message_stop\n"]), [], "no data")
        XCTAssertEqual(events(["event: content_block_stop\ndata: {\"type\":\"message_stop\"}"]), [], "only an event named so")
        var d = SSEDecoder()
        _ = d.finish()
        XCTAssertEqual(d.feed(Array("data: a\n\n".utf8)), [], "nothing after the end")
    }

    func testInvalidUTF8IsAProtocolError() {
        for bad: [UInt8] in [[0xC3, 0x28], [0xC0, 0xAF], [0xE0, 0x80, 0xAF], [0xED, 0xA0, 0x80], [0xF4, 0x90, 0x80, 0x80], [0xFF],
                             [0xF0, 0x9F, 0x92]] {
            var d = SSEDecoder()
            let out = d.feed(Array("data: ok\n\ndata: ".utf8) + bad + Array("\n\ndata: later\n\n".utf8))
            XCTAssertEqual(out, [SSEEvent(name: nil, text: "ok")], "\(bad)")
            XCTAssertEqual(d.failure, .invalidUTF8, "\(bad)")
            XCTAssertEqual(d.feed(Array("data: x\n\n".utf8)), [], "nothing after a failure")
        }
        // a character split between chunks is whole once its line is
        var d = SSEDecoder()
        let emoji = Array("data: \u{1F4AA}\n\n".utf8)
        var out: [SSEEvent] = []
        for b in emoji { out += d.feed([b]) }
        XCTAssertEqual(out, [SSEEvent(name: nil, text: "\u{1F4AA}")])
        XCTAssertNil(d.failure)
    }

    func testALineTooLongStopsTheDecoder() {
        var d = SSEDecoder()
        _ = d.feed([UInt8](repeating: 0x61, count: SSEDecoder.maxLine + 1))
        XCTAssertEqual(d.failure, .lineTooLong)
    }
}

final class StreamRulesTests: XCTestCase {
    func testResponseKind() {
        let rows: [(Int, String?, CoachStream.ResponseKind)] = [
            (200, "text/event-stream; charset=utf-8", .stream), (200, "Text/Event-Stream;charset=UTF-8", .stream), (200, nil, .stream),
            (200, "application/json; charset=utf-8", .asIs), (200, "application/problem+json", .asIs), (200, "text/html", .stream),
            (200, " Application/JSON ", .asIs), (200, "", .stream), (200, "application/jsonx", .stream),
            (429, "application/json", .asIs), (529, "text/event-stream", .asIs), (301, nil, .asIs), (201, "text/event-stream", .asIs),
        ]
        for (status, type, kind) in rows {
            XCTAssertEqual(CoachStream.responseKind(status: status, contentType: type), kind, "\(status) \(type ?? "none")")
        }
    }

    func testTheErrorTable() {
        let types: [String: Int] = [
            "overloaded_error": 529, "rate_limit_error": 429, "api_error": 500, "timeout_error": 504, "invalid_request_error": 400,
            "authentication_error": 401, "billing_error": 402, "permission_error": 403, "not_found_error": 404, "conflict_error": 409,
            "request_too_large": 413,
        ]
        XCTAssertEqual(CoachStream.errorTypeStatus, types, "DESIGN section 2's table")
        for (t, s) in types {
            XCTAssertEqual(CoachStream.errorStatus(Array(#"{"type":"error","error":{"type":"\#(t)","message":"m"}}"#.utf8)), s, t)
        }
        for (code, s) in ["enforced_spend_limit_reached": 429, "ramp_limit_exceeded": 429, "cmek_key_unreachable": 503,
                          "compaction_unavailable": 529, "thread_not_found": 404, "skill_read_blocked_undecryptable": 409,
                          "request_body_too_large_after_decoding": 413, "organization_on_hold": 400] {
            XCTAssertEqual(CoachStream.errorCodeStatus[code], s, code)
            let data = #"{"type":"error","error":{"type":"api_error","message":"m","details":{"error_code":"\#(code)"}}}"#
            XCTAssertEqual(CoachStream.errorStatus(Array(data.utf8)), s, "the code comes first: \(code)")
        }
        XCTAssertEqual(CoachStream.errorCodeStatus.count, 29, "every code the Messages API lists")
        let unknownCode = #"{"type":"error","error":{"type":"overloaded_error","details":{"error_code":"future_code"}}}"#
        XCTAssertEqual(CoachStream.errorStatus(Array(unknownCode.utf8)), 529, "an unknown code falls to the type")
        for junk in ["", "{", "[]", "null", #"{"error":"x"}"#, #"{"error":{"type":"future"}}"#, #"{"error":{"type":5}}"#] {
            XCTAssertEqual(CoachStream.errorStatus(Array(junk.utf8)), 500, junk)
        }
    }

    func testTheStreamingBody() {
        let page = #"{"model":"claude-sonnet-5-5","max_tokens":16384,"system":[{"type":"text","text":"x","cache_control":{"type":"ephemeral"}}],"messages":[{"role":"user","content":"stream"}],"tools":[]}"#
        XCTAssertEqual(CoachStream.streamingBody(page), #"{"stream":true,"model":"claude-sonnet-5-5","max_tokens":16384,"system":[{"type":"text","text":"x","cache_control":{"type":"ephemeral"}}],"messages":[{"role":"user","content":"stream"}],"tools":[]}"#)
        XCTAssertEqual(CoachStream.streamingBody(" {\"a\":1}"), " {\"stream\":true,\"a\":1}", "whitespace before the object stays")
        XCTAssertEqual(CoachStream.streamingBody(#"{"a":{"stream":false}}"#), #"{"stream":true,"a":{"stream":false}}"#,
                       "a nested stream key is not the request's")
        for bad in ["{}", " { } ", "[1]", "\"x\"", "", "{", #"{"stream":false,"a":1}"#, #"{"a":1,"stream":true}"#, #"{"a":1,}"#,
                    #"{"a":1} {"b":2}"#, "{\"a\":\u{1}}"] {
            XCTAssertNil(CoachStream.streamingBody(bad), bad)
        }
        // the result reads as the page's object with stream first
        let out = CoachStream.streamingBody(page) ?? ""
        XCTAssertEqual(RawJSON.parse(Array(out.utf8))?.members?.first?.name, "stream")
    }

    /// G9: a tool input cut off at max_tokens, made whole as the SDKs' partial parsers make it (jiter's partial mode).
    func testTheRepairOfACutToolInput() {
        let rows: [(String, String?)] = [
            (#"{"week": 3"#, #"{"week": 3}"#),
            (#"{"week": 3.5"#, #"{"week": 3.5}"#),
            (#"{"week": 3."#, "{}"),
            (#"{"week": -"#, "{}"),
            (#"{"week": 1e"#, "{}"),
            (#"{"a": 1, "#, #"{"a": 1}"#),
            (#"{"a": 1, "b"#, #"{"a": 1}"#),
            (#"{"a": 1, "b":"#, #"{"a": 1}"#),
            (#"{"a": 1, "b": "par"#, #"{"a": 1}"#),
            (#"{"a": 1, "b": tr"#, #"{"a": 1}"#),
            (#"{"a": 1, "b": true"#, #"{"a": 1, "b": true}"#),
            (#"{"a": [1, 2"#, #"{"a": [1, 2]}"#),
            (#"{"a": [1, 2, "x"#, #"{"a": [1, 2]}"#),
            (#"{"a": {"x": 1, "y": "ab"#, #"{"a": {"x": 1}}"#),
            (#"{"a": {"x": "ab"#, #"{"a": {}}"#),
            // an object cut inside its first member is closed empty and kept, as jiter keeps it
            (#"{"weeks": [{"wk": 1, "days": [{"n": "Push"}, {"n": "Pu"#, #"{"weeks": [{"wk": 1, "days": [{"n": "Push"}, {}]}]}"#),
            ("{", "{}"),
            ("  {  ", "  {}"),
            (#"{"esc": "a\"b\u00e9", "c": "\u00"#, #"{"esc": "a\"b\u00e9"}"#),
            (#"{"a": 1}}"#, #"{"a": 1}"#),
            ("[1, 2", nil),
            ("\"x", nil),
            ("", nil),
            ("x", nil),
        ]
        for (cut, want) in rows {
            let got = CoachStream.repairedToolInput(Array(cut.utf8)).map { String(decoding: $0, as: UTF8.self) }
            XCTAssertEqual(got, want, cut)
            if let got { XCTAssertNotNil(RawJSON.parse(Array(got.utf8))?.members, "\(cut): an object") }
        }
    }

    func testRawJSONKeepsSpellingAndOrder() throws {
        let text = #"{"z": 1, "a": [1e2, -0, 0.10, 9007199254740993], "s": "a\/b\u00e9\ud83d\ude00", "t": true, "n": null}"#
        let v = try XCTUnwrap(RawJSON.parse(Array(text.utf8)))
        XCTAssertEqual(String(decoding: v.bytes, as: UTF8.self),
                       #"{"z":1,"a":[1e2,-0,0.10,9007199254740993],"s":"a\/b\u00e9\ud83d\ude00","t":true,"n":null}"#)
        XCTAssertEqual(v["s"]?.string, "a/bé\u{1F600}")
        XCTAssertEqual(v["z"]?.int, 1)
        XCTAssertNil(v["a"]?.int)
        // a pair split between two contents is whole once they are joined
        XCTAssertEqual(RawJSON.string(Array(#"x\ud83d"#.utf8) + Array(#"\ude00y"#.utf8)).string, "x\u{1F600}y")
        XCTAssertEqual(RawJSON.string(Array(#"x\ud83d"#.utf8)).string, "x", "a lone half is dropped")
        for bad in ["01", "1.", "-", "+1", "[1,]", "{\"a\" 1}", "\"\u{1}\"", "\"\\x\"", "\"\\u12\"", "tru", "nul", "{} x", "[[[", "\"abc"] {
            XCTAssertNil(RawJSON.parse(Array(bad.utf8)), bad)
        }
        let deep = String(repeating: "[", count: 5000) + String(repeating: "]", count: 5000)
        XCTAssertNil(RawJSON.parse(Array(deep.utf8)), "past maxDepth: nil, never the stack")
        XCTAssertEqual(RawJSON.quoted("a\"b\\c\n\u{1}é").bytes, Array(#""a\"b\\c\n\u0001é""#.utf8))
    }
}

/// Random bytes and broken fixtures through every parser: nothing traps (a trap ends the test run).
final class StreamFuzzTests: XCTestCase {
    func testRandomBytesNeverTrap() {
        var g = SplitMix(0x63)
        let alphabet = Array("event: data: message_start content_block_delta {}[]\":,\\u00e9\n\r\n0123456789 tf-.".utf8) + [0xC3, 0xE2, 0xF0, 0x80, 0xFF, 0x00]
        for round in 0 ..< 20000 {
            let n = Int.random(in: 0 ... 400, using: &g)
            let bytes: [UInt8] = (0 ..< n).map { _ in
                round % 3 == 0 ? UInt8.random(in: 0 ... 255, using: &g) : alphabet[Int.random(in: 0 ..< alphabet.count, using: &g)]
            }
            var r = StreamReader(status: 200, contentType: round % 5 == 0 ? nil : "text/event-stream")
            var at = 0
            while at < bytes.count {
                let len = Int.random(in: 1 ... 50, using: &g)
                r.feed(bytes[at ..< min(bytes.count, at + len)])
                at += len
            }
            _ = r.texts
            _ = r.finish()
            _ = RawJSON.parse(bytes)
            _ = CoachStream.repairedToolInput(bytes)
            _ = CoachStream.errorStatus(bytes)
            _ = RawJSON.unescape(bytes)
            _ = CoachStream.streamingBody(String(decoding: bytes, as: UTF8.self))
        }
    }

    func testBrokenFixturesNeverTrap() throws {
        var g = SplitMix(0x6363)
        let fixtures = try StreamFixture.all().filter { !$0.bytes.isEmpty }
        let structural = Array("{}[]\":,\n\r\\".utf8)
        for round in 0 ..< 10000 {
            var b = fixtures[round % fixtures.count].bytes
            for _ in 0 ..< Int.random(in: 1 ... 6, using: &g) {
                let at = Int.random(in: 0 ..< max(b.count, 1), using: &g)
                switch Int.random(in: 0 ... 3, using: &g) {
                case 0 where at < b.count: b[at] = UInt8.random(in: 0 ... 255, using: &g)
                case 1 where at < b.count: b.remove(at: at)
                case 2: b.insert(structural[Int.random(in: 0 ..< structural.count, using: &g)], at: min(at, b.count))
                default: b = Array(b.prefix(at))
                }
            }
            var r = StreamReader(status: 200, contentType: "text/event-stream")
            var at = 0
            while at < b.count {
                let len = Int.random(in: 1 ... 200, using: &g)
                r.feed(b[at ..< min(b.count, at + len)])
                at += len
            }
            _ = r.texts
            _ = r.finish()
        }
    }

    func testDeepNestingInAToolInputNeverTraps() {
        let deep = "{\"a\":" + String(repeating: "[", count: 100_000)
        XCTAssertNotNil(CoachStream.repairedToolInput(Array(deep.utf8)), "cut at the depth limit, closed")
        var a = StreamAssembler()
        let lines = [
            #"{"type":"message_start","message":{"id":"m","type":"message","role":"assistant","content":[],"model":"x","stop_reason":null,"usage":{}}}"#,
            #"{"type":"content_block_start","index":0,"content_block":{"type":"tool_use","id":"t","name":"n","input":{}}}"#,
        ]
        for l in lines { a.take(SSEEvent(name: RawJSON.parse(Array(l.utf8))?["type"]?.string, text: l)) }
        let quoted = RawJSON.quoted(deep).bytes
        a.take(SSEEvent(name: "content_block_delta", text: #"{"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"# + String(decoding: quoted, as: UTF8.self) + "}}"))
        a.take(SSEEvent(name: "content_block_stop", text: #"{"type":"content_block_stop","index":0}"#))
        a.take(SSEEvent(name: "message_delta", text: #"{"type":"message_delta","delta":{"stop_reason":"max_tokens"}}"#))
        a.take(SSEEvent(name: "message_stop", text: #"{"type":"message_stop"}"#))
        guard case .message = a.end() else { return XCTFail("a deep cut input repaired at the depth limit") }
    }
}
