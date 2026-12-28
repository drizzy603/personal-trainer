import Foundation

/// What only the glass knows of the native Log, kept by whoever holds its views: the place and the day on it, what each page
/// has folded open and how far it is scrolled, and what was typed into its forms. Nothing of it goes to a disk.
public struct LogKept: Equatable, Sendable {
    /// The place on the glass; nil: the first.
    public private(set) var place: String?
    /// The day on the glass, by its place; none: today's, and the next one when that begins.
    private var days: [String: String] = [:]
    /// What the glass knows of each page, by `name`.
    public var pages: [String: ProgressKept] = [:]
    /// How far each page is scrolled, by `name`.
    public var scroll: [String: Double] = [:]
    /// What was typed into the forms, by a form's key.
    public private(set) var drafts: [String: LogDraft] = [:]
    /// While an activity's form is up: what was typed into the types that were left for another one, whose own fields have their
    /// words again when their chip is chosen again.
    private var left: [String: LogDraft] = [:]

    public init() {}

    // MARK: The place and the day

    public func place(in m: LogModel) -> LogModel.Place { m.places.first { $0.id == place } ?? m.places[0] }

    public func page(in m: LogModel) -> ProgressPage {
        let p = place(in: m)
        return days[p.id].flatMap(p.page) ?? p.page(p.first) ?? p.pages[0]
    }

    /// A page's name among what is kept.
    public static func name(_ place: String, _ page: String) -> String { "\(place)/\(page)" }

    /// The page on the glass, by its name.
    public func name(in m: LogModel) -> String { Self.name(place(in: m).id, page(in: m).key) }

    /// Goes to a place, on the day it was left on; false: there is none of that name, or it is on the glass.
    @discardableResult
    public mutating func go(_ id: String, in m: LogModel) -> Bool {
        guard m.places.contains(where: { $0.id == id }), place(in: m).id != id else { return false }
        place = id
        return true
    }

    /// Turns to a day (or to today's, `first`), at its top; false: no such day in the week.
    @discardableResult
    public mutating func turn(_ id: String, in m: LogModel) -> Bool {
        let p = place(in: m)
        guard p.page(id) != nil else { return false }
        days[p.id] = id == p.first ? nil : id
        scroll[Self.name(p.id, id)] = nil
        return true
    }

    /// To the first place and today's page (the tab pressed again).
    public mutating func home(in m: LogModel) {
        place = nil
        turn(m.places[0].first, in: m)
    }

    /// A new model came. A place or a day that is gone gives way to the first, and a day that has become today is today's
    /// from now on: it goes along when the next one begins.
    public mutating func settle(_ m: LogModel) {
        if !m.places.contains(where: { $0.id == place }) { place = nil }
        var names: Set<String> = []
        for p in m.places {
            if let d = days[p.id], d == p.first || p.page(d) == nil { days[p.id] = nil }
            for page in p.pages {
                let name = Self.name(p.id, page.key)
                names.insert(name)
                pages[name]?.settle(page.blocks)
            }
        }
        days = days.filter { d in m.places.contains { $0.id == d.key } }
        pages = pages.filter { names.contains($0.key) }
        scroll = scroll.filter { names.contains($0.key) }
    }

    // MARK: What was typed

    /// The words for a form that was just read: those typed into it before, else its own. A form read again brings only its
    /// description. `from`: the form it takes the place of, in another type of activity: the minutes, the day and the notes
    /// typed there go along.
    @discardableResult
    public mutating func open(_ form: LogForm, from old: String? = nil) -> LogDraft {
        var draft = drafts[form.key] ?? left.removeValue(forKey: form.key) ?? LogDraft()
        if let old, old != form.key, let was = drafts.removeValue(forKey: old) {
            draft.take(was, to: form)
            left[old] = was.without("type")   // chosen there was the type it was left for
        }
        draft.settle(form)
        drafts[form.key] = draft
        return draft
    }

    /// Something was typed or chosen.
    public mutating func type(_ value: LogForm.Value, into field: String, of key: String) { drafts[key]?.type(value, into: field) }

    /// The sheet is gone: its words stay, but where nobody had typed any.
    public mutating func put(away key: String) {
        left = [:]
        if drafts[key]?.touched.isEmpty == true { drafts[key] = nil }
    }

    /// Saved or cancelled: its words go.
    public mutating func drop(_ key: String) {
        left = [:]
        drafts[key] = nil
    }
}

/// What stands in a form on the glass.
public struct LogDraft: Equatable, Sendable {
    public private(set) var values: [String: LogForm.Value] = [:]
    /// The fields somebody typed into or chose in.
    public private(set) var touched: Set<String> = []

    public init() {}

    func without(_ field: String) -> LogDraft {
        var d = self
        d.values[field] = nil
        d.touched.remove(field)
        return d
    }

    mutating func type(_ value: LogForm.Value, into field: String) {
        guard values[field] != value else { return }
        values[field] = value
        touched.insert(field)
    }

    /// What every type of activity has: the page's own names.
    static let common: Set<String> = ["minutes", "date", "notes"]

    /// Of the form it takes the place of, what was typed into the fields every type has. What nobody typed is the new
    /// form's own (another type's usual length is not this one's), and a field of one type alone stays there: its name may
    /// come again in another unit.
    mutating func take(_ was: LogDraft, to form: LogForm) {
        for f in form.fields where Self.common.contains(f.id) && was.touched.contains(f.id) {
            guard let typed = was.values[f.id] else { continue }
            values[f.id] = typed
            touched.insert(f.id)
        }
    }

    /// Fits it to a description: every field has a value, and none stands for a field that is gone or cannot hold it.
    mutating func settle(_ form: LogForm) {
        var next: [String: LogForm.Value] = [:]
        for f in form.fields {
            // a day nobody chose is the form's own: today's
            if let mine = values[f.id], f.holds(mine), !(f.isDate && !touched.contains(f.id)) { next[f.id] = mine } else {
                next[f.id] = f.value
                touched.remove(f.id)
            }
        }
        values = next
        touched.formIntersection(next.keys)
    }

    public subscript(_ id: String) -> LogForm.Value { values[id] ?? .text("") }

    /// What `log.save` and `log.read {what: 'check'}` send. A day nobody chose is today, also when the form was opened
    /// yesterday; a time as a clock, a number with a point.
    public func fields(_ form: LogForm, today: ProgressDay?) -> JSONValue {
        var o: [String: JSONValue] = [:]
        for f in form.fields {
            let v = values[f.id] ?? f.value
            switch f.kind {
            case .link: continue
            case .date(let max, _):
                let untouched = !touched.contains(f.id) && v.text == max.iso
                o[f.id] = .string(untouched ? today?.iso ?? v.text : v.text)
            case .time: o[f.id] = .string(LogTyping.seconds(v.text).map(LogTyping.clock) ?? "")
            case .number, .stepper: o[f.id] = .string(v.text.replacingOccurrences(of: ",", with: "."))
            default: o[f.id] = v.json
            }
        }
        return .object(o)
    }
}

private extension LogForm.Field {
    var isDate: Bool { if case .date = kind { return true } else { return false } }

    /// Whether a value typed under another description can stand in this field.
    func holds(_ v: LogForm.Value) -> Bool {
        switch (kind, v) {
        case (.moves, .moves): return true
        case (.moves, _), (_, .moves), (.link, _): return false
        case (.choice(let options, let none, _), .text(let s)): return options.contains { $0.value == s } || (none && s.isEmpty) || value == v
        case (.date(let max, _), .text(let s)): return ProgressDay(s).map { $0 <= max } ?? false
        default: return true
        }
    }
}
