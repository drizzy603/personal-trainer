import Foundation

// JSON as the stream's bytes spell it (build 63, typing replies; wire-rules A1, D4, N3).
//
// The streamed answer is put back together from the server's own JSON: every string, number and key keeps the bytes the
// server wrote (escapes as written), text and thinking grow by joining string contents as written (two valid contents
// joined are one valid content whose value is the two values joined, a surrogate pair split between two deltas
// included), and a tool's input goes in as the very text its deltas spelled, so its key order and number spelling are the
// server's (JSONSerialization keeps values but not key order, and reads 9007199254740993 as a double). The page reads the
// handed text with JSON.parse; what it gets is what a non-streamed answer's text would give it.
//
// Pure: no I/O, no clock, no force unwrap. Every parser here answers nil for what it does not read, never traps, and
// stops at `maxDepth` levels of nesting (random bytes cannot exhaust the stack).

/// One JSON value, spelled as its source spelled it.
public indirect enum RawJSON: Equatable, Sendable {
    case object([RawMember])
    case array([RawJSON])
    /// A string literal's content between its quotes, escapes as written (always valid JSON string content).
    case string([UInt8])
    /// A number literal as written.
    case number([UInt8])
    case bool(Bool)
    case null
    /// JSON text spliced in as it is (a tool's input, checked or repaired before it goes in).
    case verbatim([UInt8])

    /// How deep a value may nest before the parsers give up on it.
    public static let maxDepth = 256

    // MARK: Reading

    /// The member's value, by its decoded name (the last one when a name repeats, as JSON.parse keeps).
    public subscript(name: String) -> RawJSON? {
        guard case .object(let members) = self else { return nil }
        return members.last { $0.name == name }?.value
    }

    public var members: [RawMember]? {
        if case .object(let m) = self { return m }
        return nil
    }

    public var elements: [RawJSON]? {
        if case .array(let a) = self { return a }
        return nil
    }

    /// A string's decoded value (lone surrogate halves dropped, as the page's `_wellFormed` drops them).
    public var string: String? {
        guard case .string(let raw) = self, let units = RawJSON.unescape(raw) else { return nil }
        return RawJSON.wellFormed(units)
    }

    /// A string's raw content (escapes as written).
    public var rawString: [UInt8]? {
        if case .string(let raw) = self { return raw }
        return nil
    }

    public var isNull: Bool { self == .null }

    /// A whole number, when the value is a number literal with no fraction or exponent that fits an Int.
    public var int: Int? {
        guard case .number(let raw) = self, !raw.isEmpty, raw.count <= 18 else { return nil }
        var value = 0
        var negative = false
        for (i, b) in raw.enumerated() {
            if i == 0 && b == 0x2D { negative = true; continue }
            guard b >= 0x30 && b <= 0x39 else { return nil }
            value = value * 10 + Int(b - 0x30)
        }
        return negative ? -value : value
    }

    // MARK: Writing

    /// Compact JSON text (no whitespace), every literal as its source spelled it.
    public var bytes: [UInt8] {
        var out: [UInt8] = []
        write(into: &out)
        return out
    }

    public func write(into out: inout [UInt8]) {
        switch self {
        case .object(let members):
            out.append(0x7B)
            for (i, m) in members.enumerated() {
                if i > 0 { out.append(0x2C) }
                out.append(0x22)
                out.append(contentsOf: m.key)
                out.append(0x22)
                out.append(0x3A)
                m.value.write(into: &out)
            }
            out.append(0x7D)
        case .array(let elements):
            out.append(0x5B)
            for (i, e) in elements.enumerated() {
                if i > 0 { out.append(0x2C) }
                e.write(into: &out)
            }
            out.append(0x5D)
        case .string(let raw):
            out.append(0x22)
            out.append(contentsOf: raw)
            out.append(0x22)
        case .number(let raw), .verbatim(let raw):
            out.append(contentsOf: raw)
        case .bool(let b):
            out.append(contentsOf: b ? Array("true".utf8) : Array("false".utf8))
        case .null:
            out.append(contentsOf: Array("null".utf8))
        }
    }

    /// A string value from Swift text, escaped for JSON.
    public static func quoted(_ s: String) -> RawJSON {
        var out: [UInt8] = []
        for u in s.unicodeScalars {
            switch u.value {
            case 0x22: out += [0x5C, 0x22]
            case 0x5C: out += [0x5C, 0x5C]
            case 0x0A: out += [0x5C, 0x6E]
            case 0x0D: out += [0x5C, 0x72]
            case 0x09: out += [0x5C, 0x74]
            case 0x00 ..< 0x20:
                let hex = Array("0123456789abcdef".utf8)
                out += [0x5C, 0x75, 0x30, 0x30, hex[Int(u.value >> 4) & 15], hex[Int(u.value) & 15]]
            default:
                out.append(contentsOf: Array(String(u).utf8))
            }
        }
        return .string(out)
    }

    // MARK: Parsing

    /// Strict JSON (RFC 8259) of exactly one value, whitespace allowed around it; nil for anything else. The bytes must be
    /// UTF-8 (the stream's lines are checked before they get here).
    public static func parse<C: Collection>(_ bytes: C) -> RawJSON? where C.Element == UInt8 {
        var p = Parser(Array(bytes))
        guard let v = p.value(depth: 0) else { return nil }
        p.skipSpace()
        return p.atEnd ? v : nil
    }

    /// The UTF-16 code units a string literal's content stands for; nil for content that is not valid (a control byte, a
    /// bad escape, invalid UTF-8).
    public static func unescape<C: Collection>(_ raw: C) -> [UInt16]? where C.Element == UInt8 {
        let b = Array(raw)
        var out: [UInt16] = []
        out.reserveCapacity(b.count)
        var i = 0
        while i < b.count {
            let c = b[i]
            if c == 0x5C {
                guard i + 1 < b.count else { return nil }
                switch b[i + 1] {
                case 0x22: out.append(0x22)
                case 0x5C: out.append(0x5C)
                case 0x2F: out.append(0x2F)
                case 0x62: out.append(0x08)
                case 0x66: out.append(0x0C)
                case 0x6E: out.append(0x0A)
                case 0x72: out.append(0x0D)
                case 0x74: out.append(0x09)
                case 0x75:
                    guard let v = hex4(b, at: i + 2) else { return nil }
                    out.append(v)
                    i += 6
                    continue
                default: return nil
                }
                i += 2
                continue
            }
            if c < 0x20 { return nil }
            if c < 0x80 {
                out.append(UInt16(c))
                i += 1
                continue
            }
            guard let (scalar, length) = UTF8Check.scalar(b, at: i) else { return nil }
            if scalar >= 0x10000 {
                let v = scalar - 0x10000
                out.append(UInt16(0xD800 + (v >> 10)))
                out.append(UInt16(0xDC00 + (v & 0x3FF)))
            } else {
                out.append(UInt16(scalar))
            }
            i += length
        }
        return out
    }

    /// Text from UTF-16 code units, a lone surrogate half dropped.
    public static func wellFormed(_ units: [UInt16]) -> String {
        var out: [UInt16] = []
        out.reserveCapacity(units.count)
        var i = 0
        while i < units.count {
            let u = units[i]
            if u >= 0xD800 && u <= 0xDBFF {
                if i + 1 < units.count, units[i + 1] >= 0xDC00 && units[i + 1] <= 0xDFFF {
                    out.append(u)
                    out.append(units[i + 1])
                    i += 2
                } else {
                    i += 1
                }
                continue
            }
            if u >= 0xDC00 && u <= 0xDFFF { i += 1; continue }
            out.append(u)
            i += 1
        }
        return String(decoding: out, as: UTF16.self)
    }

    static func hex4(_ b: [UInt8], at i: Int) -> UInt16? {
        guard i >= 0, i + 4 <= b.count else { return nil }
        var v: UInt16 = 0
        for d in b[i ..< i + 4] {
            let n: UInt16
            switch d {
            case 0x30...0x39: n = UInt16(d - 0x30)
            case 0x41...0x46: n = UInt16(d - 0x37)
            case 0x61...0x66: n = UInt16(d - 0x57)
            default: return nil
            }
            v = v << 4 | n
        }
        return v
    }

    /// The strict parser over a byte array.
    struct Parser {
        let b: [UInt8]
        var i = 0

        init(_ bytes: [UInt8]) { b = bytes }

        var atEnd: Bool { i >= b.count }

        mutating func skipSpace() {
            while i < b.count, b[i] == 0x20 || b[i] == 0x09 || b[i] == 0x0A || b[i] == 0x0D { i += 1 }
        }

        mutating func value(depth: Int) -> RawJSON? {
            skipSpace()
            guard i < b.count, depth <= RawJSON.maxDepth else { return nil }
            switch b[i] {
            case 0x7B: return object(depth: depth)
            case 0x5B: return array(depth: depth)
            case 0x22:
                guard let s = stringContent() else { return nil }
                return .string(s)
            case 0x74: return literal("true", .bool(true))
            case 0x66: return literal("false", .bool(false))
            case 0x6E: return literal("null", .null)
            default:
                guard let n = number() else { return nil }
                return .number(n)
            }
        }

        mutating func literal(_ word: String, _ v: RawJSON) -> RawJSON? {
            let w = Array(word.utf8)
            guard i + w.count <= b.count, Array(b[i ..< i + w.count]) == w else { return nil }
            i += w.count
            return v
        }

        mutating func object(depth: Int) -> RawJSON? {
            i += 1   // {
            var members: [RawMember] = []
            skipSpace()
            if i < b.count, b[i] == 0x7D { i += 1; return .object(members) }
            while true {
                skipSpace()
                guard i < b.count, b[i] == 0x22, let key = stringContent(), let units = RawJSON.unescape(key) else { return nil }
                skipSpace()
                guard i < b.count, b[i] == 0x3A else { return nil }
                i += 1
                guard let v = value(depth: depth + 1) else { return nil }
                members.append(RawMember(key: key, name: RawJSON.wellFormed(units), value: v))
                skipSpace()
                guard i < b.count else { return nil }
                if b[i] == 0x2C { i += 1; continue }
                if b[i] == 0x7D { i += 1; return .object(members) }
                return nil
            }
        }

        mutating func array(depth: Int) -> RawJSON? {
            i += 1   // [
            var elements: [RawJSON] = []
            skipSpace()
            if i < b.count, b[i] == 0x5D { i += 1; return .array(elements) }
            while true {
                guard let v = value(depth: depth + 1) else { return nil }
                elements.append(v)
                skipSpace()
                guard i < b.count else { return nil }
                if b[i] == 0x2C { i += 1; continue }
                if b[i] == 0x5D { i += 1; return .array(elements) }
                return nil
            }
        }

        /// A string literal from its opening quote: its content as written, checked (no control byte, every escape valid).
        mutating func stringContent() -> [UInt8]? {
            guard i < b.count, b[i] == 0x22 else { return nil }
            i += 1
            let start = i
            while i < b.count {
                let c = b[i]
                if c == 0x22 {
                    let content = Array(b[start ..< i])
                    i += 1
                    return content
                }
                if c < 0x20 { return nil }
                if c == 0x5C {
                    guard i + 1 < b.count else { return nil }
                    switch b[i + 1] {
                    case 0x22, 0x5C, 0x2F, 0x62, 0x66, 0x6E, 0x72, 0x74: i += 2
                    case 0x75:
                        guard RawJSON.hex4(b, at: i + 2) != nil else { return nil }
                        i += 6
                    default: return nil
                    }
                    continue
                }
                i += 1
            }
            return nil
        }

        /// `-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)?` as written.
        mutating func number() -> [UInt8]? {
            let start = i
            if i < b.count, b[i] == 0x2D { i += 1 }
            guard i < b.count, isDigit(b[i]) else { return nil }
            if b[i] == 0x30 {
                i += 1
            } else {
                while i < b.count, isDigit(b[i]) { i += 1 }
            }
            if i < b.count, b[i] == 0x2E {
                i += 1
                guard i < b.count, isDigit(b[i]) else { return nil }
                while i < b.count, isDigit(b[i]) { i += 1 }
            }
            if i < b.count, b[i] == 0x65 || b[i] == 0x45 {
                i += 1
                if i < b.count, b[i] == 0x2B || b[i] == 0x2D { i += 1 }
                guard i < b.count, isDigit(b[i]) else { return nil }
                while i < b.count, isDigit(b[i]) { i += 1 }
            }
            return Array(b[start ..< i])
        }

        func isDigit(_ c: UInt8) -> Bool { c >= 0x30 && c <= 0x39 }
    }
}

/// An object's member: its key as written, its decoded name (for lookups) and its value.
public struct RawMember: Equatable, Sendable {
    public var key: [UInt8]
    public var name: String
    public var value: RawJSON

    public init(key: [UInt8], name: String, value: RawJSON) {
        self.key = key
        self.name = name
        self.value = value
    }

    /// A member named by Swift text (escaped as JSON needs).
    public init(_ name: String, _ value: RawJSON) {
        if case .string(let raw) = RawJSON.quoted(name) { key = raw } else { key = [] }
        self.name = name
        self.value = value
    }
}

extension Array where Element == RawMember {
    /// The value of the member named `name` set (the first such member, in place), or a member added at the end.
    mutating func set(_ name: String, _ value: RawJSON) {
        guard let at = firstIndex(where: { $0.name == name }) else {
            append(RawMember(name, value))
            return
        }
        self[at].value = value
        // a name the source repeated keeps one member, where the first stood
        var kept = false
        removeAll { m in
            guard m.name == name else { return false }
            if kept { return true }
            kept = true
            return false
        }
    }

    func value(_ name: String) -> RawJSON? { last { $0.name == name }?.value }
}

/// Strict UTF-8 (wire-rules B1): no overlong form, no surrogate, nothing past U+10FFFF.
public enum UTF8Check {
    public static func isValid<C: Collection>(_ bytes: C) -> Bool where C.Element == UInt8 {
        let b = Array(bytes)
        var i = 0
        while i < b.count {
            if b[i] < 0x80 { i += 1; continue }
            guard let (_, n) = scalar(b, at: i) else { return false }
            i += n
        }
        return true
    }

    /// The scalar a multi-byte sequence at `i` encodes and its length; nil for an invalid one.
    static func scalar(_ b: [UInt8], at i: Int) -> (UInt32, Int)? {
        guard i < b.count else { return nil }
        let b0 = b[i]
        func cont(_ k: Int) -> UInt32? {
            guard i + k < b.count, b[i + k] & 0xC0 == 0x80 else { return nil }
            return UInt32(b[i + k] & 0x3F)
        }
        switch b0 {
        case 0xC2...0xDF:
            guard let c1 = cont(1) else { return nil }
            return (UInt32(b0 & 0x1F) << 6 | c1, 2)
        case 0xE0...0xEF:
            guard let c1 = cont(1), let c2 = cont(2) else { return nil }
            if b0 == 0xE0 && b[i + 1] < 0xA0 { return nil }          // overlong
            if b0 == 0xED && b[i + 1] >= 0xA0 { return nil }         // a surrogate
            return (UInt32(b0 & 0x0F) << 12 | c1 << 6 | c2, 3)
        case 0xF0...0xF4:
            guard let c1 = cont(1), let c2 = cont(2), let c3 = cont(3) else { return nil }
            if b0 == 0xF0 && b[i + 1] < 0x90 { return nil }          // overlong
            if b0 == 0xF4 && b[i + 1] > 0x8F { return nil }          // past U+10FFFF
            return (UInt32(b0 & 0x07) << 18 | c1 << 12 | c2 << 6 | c3, 4)
        default:
            return nil
        }
    }
}
