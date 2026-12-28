import Foundation

/// A form of the native Log, as the page describes it (`log.read {what: 'form'}`): its fields and what stands in them.
/// What is typed never goes into it: that is a `LogDraft`'s.
public struct LogForm: Equatable, Sendable {
    /// The kinds of field this build draws, sorted: the flag's `log.fields`.
    public static let fields: [String] = Field.readers.keys.sorted()

    public let key: String
    public let title: String
    public let fields: [Field]
    /// The button's words.
    public let save: String
    /// The line under the figures.
    public let live: String?
    /// What was left out, each named once by its place and what was missing.
    public let skipped: [String]

    public func field(_ id: String) -> Field? { fields.first { $0.id == id } }

    /// What stands in a field: text, or the movements of a workout.
    public enum Value: Equatable, Sendable {
        case text(String)
        case moves([Move])

        public var text: String { if case .text(let s) = self { return s } else { return "" } }
        public var moves: [Move] { if case .moves(let m) = self { return m } else { return [] } }

        public var json: JSONValue {
            switch self {
            case .text(let s): return .string(s)
            case .moves(let m): return .array(m.map { ["name": .string($0.name), "reps": .string($0.reps), "load": .string($0.load)] })
            }
        }
    }

    public struct Move: Equatable, Sendable {
        public var name: String
        public var reps: String
        public var load: String
        public init(name: String = "", reps: String = "", load: String = "") { self.name = name; self.reps = reps; self.load = load }
    }

    public struct Field: Equatable, Sendable {
        public let id: String
        public let label: String
        public let value: Value
        /// It stands behind the row "More".
        public let more: Bool
        public let kind: Kind
    }

    public enum Keys: String, Equatable, Sendable { case decimal, number }

    public enum Kind: Equatable, Sendable {
        case number(unit: String, keys: Keys, big: Bool, hint: String?)
        /// Minutes and seconds, the digits from the right.
        case time(hint: String?, big: Bool)
        case stepper(unit: String, step: Double, least: Double, most: Double, keys: Keys)
        /// How it felt: the first of five names is "1".
        case faces([String])
        case choice([Option], none: Bool, chips: Bool)
        /// `words` name the value while nobody has chosen another: "Today".
        case date(max: ProgressDay, words: String?)
        case text(hint: String?, long: Bool)
        case moves(names: [String], unit: String)
        case describe(hint: String?, button: String)
        case link(ProgressTap)

        /// The page's word for it.
        public var name: String {
            switch self {
            case .number: return "number"
            case .time: return "time"
            case .stepper: return "stepper"
            case .faces: return "faces"
            case .choice: return "choice"
            case .date: return "date"
            case .text: return "text"
            case .moves: return "moves"
            case .describe: return "describe"
            case .link: return "link"
            }
        }
    }

    public struct Option: Equatable, Sendable {
        public let value: String
        public let words: String
    }

    public enum DecodeError: Error, Equatable, CustomStringConvertible {
        case notAForm
        public var description: String { "the answer holds no form" }
    }

    /// From the page's whole answer, `{ok: true, form: {…}}`.
    public init(answer: JSONValue) throws { try self.init(json: answer["form"] ?? .null) }

    /// From the form itself.
    public init(json: JSONValue) throws {
        guard let key = progressText(json["key"]) else { throw DecodeError.notAForm }
        self.key = key
        title = json["title"]?.string ?? ""
        save = progressText(json["save"]) ?? "Save"
        live = progressText(json["live"])
        var skips = Skips(at: "form"), seen: Set<String> = []
        fields = skips.list(json["fields"], "fields") { f, out in
            let field = try Field(json: f, out: &out)
            guard seen.insert(field.id).inserted else { throw Missing("a field twice") }
            return field
        }
        // without a field there is nothing to type
        guard !fields.isEmpty else { throw DecodeError.notAForm }
        skipped = skips.lines
    }
}

extension LogForm.Field {
    static let readers: [String: @Sendable (JSONValue, inout Skips) throws -> LogForm.Kind] = [
        "number": { f, _ in .number(unit: f["unit"]?.string ?? "", keys: keys(f), big: f["big"]?.bool ?? false, hint: progressText(f["hint"])) },
        "time": { f, _ in .time(hint: progressText(f["hint"]), big: f["big"]?.bool ?? false) },
        "stepper": { f, _ in
            guard let step = figure(f["step"]), step > 0 else { throw Missing("no step") }
            let least = figure(f["least"]) ?? 0, most = figure(f["most"]) ?? .greatestFiniteMagnitude
            guard least < most else { throw Missing("no room to step") }
            return .stepper(unit: f["unit"]?.string ?? "", step: step, least: least, most: most, keys: keys(f))
        },
        "faces": { f, _ in
            let names = (f["names"]?.array ?? []).compactMap(progressText)
            guard names.count == 5 else { throw Missing("\(names.count) names for five faces") }
            return .faces(names)
        },
        "choice": { f, out in
            let options = out.list(f["options"], "options") { o, _ -> LogForm.Option in
                guard let value = progressText(o[0]) else { throw Missing("no value") }
                return LogForm.Option(value: value, words: progressText(o[1]) ?? value)
            }
            guard !options.isEmpty else { throw Missing("no options") }
            return .choice(options, none: f["none"]?.bool ?? false, chips: f["chips"]?.bool ?? false)
        },
        "date": { f, _ in
            guard f["value"]?.string.flatMap(ProgressDay.init(_:)) != nil, let max = f["max"]?.string.flatMap(ProgressDay.init(_:)) else { throw Missing("no day") }
            return .date(max: max, words: progressText(f["words"]))
        },
        "text": { f, _ in .text(hint: progressText(f["hint"]), long: f["long"]?.bool ?? false) },
        "moves": { f, _ in .moves(names: (f["names"]?.array ?? []).compactMap(progressText), unit: f["unit"]?.string ?? "") },
        "describe": { f, _ in .describe(hint: progressText(f["hint"]), button: progressText(f["button"]) ?? "Fill it in") },
        "link": { f, _ in
            guard let tap = ProgressTap(json: f["tap"]) else { throw Missing("unknown tap") }
            return .link(tap)
        },
    ]

    /// A figure of the description: a number, or one as text.
    private static func figure(_ json: JSONValue?) -> Double? { json?.double ?? json?.string.flatMap(LogTyping.number) }
    private static func keys(_ json: JSONValue) -> LogForm.Keys { json["keys"]?.string.flatMap(LogForm.Keys.init(rawValue:)) ?? .decimal }

    init(json: JSONValue, out: inout Skips) throws {
        id = try need(try object(json), "id")
        let kind = json["kind"]?.string ?? ""
        guard let read = Self.readers[kind] else { throw Missing("unknown kind \(kind.prefix(24))") }
        self.kind = try read(json, &out)
        label = json["label"]?.string ?? ""
        more = json["more"]?.bool ?? false
        if kind == "moves" {
            value = .moves((json["value"]?.array ?? []).filter { $0.object != nil }.map {
                LogForm.Move(name: $0["name"]?.string ?? "", reps: $0["reps"]?.string ?? "", load: $0["load"]?.string ?? "")
            })
        } else {
            if let v = json["value"], !v.isNull, v.string == nil { out.add("value is no text") }
            value = .text(json["value"]?.string ?? "")
        }
    }
}

/// How figures are typed: pure functions, the drawing's.
public enum LogTyping {
    // MARK: Times

    /// The digits typed, without the zeros before them, six at most.
    private static func digits(_ text: String) -> String {
        String(plain(text).filter { $0.isASCII && $0.isNumber }.drop { $0 == "0" }.prefix(6))
    }

    /// What a field shows while the digits come in from the right: 2830 is 28:30, 10500 is 1:05:00. One or two stand alone.
    public static func time(typed text: String) -> String {
        let d = digits(text), n = d.count
        guard n > 2 else { return d }
        let seconds = d.suffix(2), minutes = d.dropLast(2)
        return minutes.count > 2 ? "\(minutes.dropLast(2)):\(minutes.suffix(2)):\(seconds)" : "\(minutes):\(seconds)"
    }

    /// The seconds in it: one or two digits alone are minutes; nil: nothing typed.
    public static func seconds(_ text: String) -> Int? {
        // a clock's own zero counts: 0:45 is no 45 minutes
        let d = text.contains(":") ? String(plain(text).filter { $0.isASCII && $0.isNumber }.prefix(6)) : digits(text)
        guard let n = Int(d), n > 0 else { return nil }
        return d.count < 3 ? n * 60 : (n / 10000) * 3600 + (n / 100 % 100) * 60 + n % 100
    }

    /// "28:30", "1:05:00": as it is sent, and as it stands once the field is left.
    public static func clock(_ seconds: Int) -> String {
        func two(_ n: Int) -> String { n < 10 ? "0\(n)" : String(n) }
        let h = seconds / 3600, m = seconds / 60 % 60, s = seconds % 60
        return h > 0 ? "\(h):\(two(m)):\(two(s))" : "\(m):\(two(s))"
    }

    // MARK: The keys

    /// The digits of any script, and the decimal point of Arabic's, as the page reads them. Whatever else was typed stays.
    static func plain(_ text: String) -> String {
        String(text.map { c -> Character in
            if c == "\u{066B}" { return "." }
            guard !c.isASCII, let s = c.unicodeScalars.first, c.unicodeScalars.count == 1, s.properties.numericType == .decimal, let v = c.wholeNumberValue else { return c }
            return Character(String(v))
        })
    }

    // MARK: Numbers

    /// A number typed with a comma or a point; nil for anything else.
    public static func number(_ text: String) -> Double? {
        let s = plain(text).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard s.contains(where: { $0.isNumber }), s.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }), s.filter({ $0 == "." }).count <= 1 else { return nil }
        return Double(s.hasSuffix(".") ? s + "0" : s)
    }

    /// What a number's field keeps of a text (a paste, another keyboard): digits, and one comma or point.
    public static func number(typed text: String, _ keys: LogForm.Keys) -> String {
        var point = false
        return String(plain(text).filter { c in
            if c.isASCII, c.isNumber { return true }
            guard keys == .decimal, c == "." || c == ",", !point else { return false }
            point = true
            return true
        }.prefix(8))
    }

    /// The figure one step on: the next one of the scale, whatever stood there (from 47 to 50, from 180.4 to 180.6).
    public static func stepped(_ text: String, by way: Int, step: Double, least: Double, most: Double) -> String {
        let v = number(text) ?? least, at = v / step
        // what a tenth is in binary is no step of its own
        let near = at.rounded(), n = abs(at - near) < 1e-6 ? near + Double(way) : way > 0 ? at.rounded(.up) : at.rounded(.down)
        return figure(min(most, max(least, n * step)), as: step)
    }

    /// A figure with as many places as its step has, and no zeros behind the point.
    static func figure(_ v: Double, as step: Double) -> String {
        var places = 0, s = step
        while places < 3, abs(s - s.rounded()) > 1e-6 { s *= 10; places += 1 }
        let scale = pow(10, Double(places)), n = Int((v * scale).rounded()), whole = n / Int(scale), rest = n % Int(scale)
        guard rest > 0 else { return String(whole) }
        let digits = String(rest), padded = String(repeating: "0", count: places - digits.count) + digits
        return "\(whole).\(String(padded.reversed().drop { $0 == "0" }.reversed()))"
    }
}
