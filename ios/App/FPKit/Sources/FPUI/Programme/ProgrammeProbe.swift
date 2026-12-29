#if os(iOS) && DEBUG
import Foundation
import UIKit
import FPCore

/// ShellProbe's hands on the native programme (build 69), `programme.<verb>`: on its page that is on the glass, whichever tab's
/// stack that stands on. A press goes where the views' own go, to the page's store, and only while a finger could make it: with
/// nothing of the page's or the shell's over it, and what lies on the sheet only while that is up. An exercise is named by its
/// number on its day, in its workout or in the list, and no answer holds a name or a number of the owner's.
///
/// - `programme.wait {kind?: plan|log, week?, day?, sheet?: lift|list|set, ms}`: until a page of it stands there, read, with
///   nothing under way: its stack at rest, every answer in, that on its sheet or, none named, no sheet, and every press counted.
/// - `programme.press {what, …}`: on the programme `week {n}`, `day {i}`, `lift {i}`, `place {from, to}`, `tick {i}`, `build`; in
///   a filed workout `set {lift, set}`; on the sheet `pick {i}` (the nth that can be had, or `make: true`), `answer {id, value}`,
///   `save`, `less`, `close`; anywhere `tap {id}`, whatever the page gives to press there, by what it does (`taps`).
///   `counted`: the page took it.
/// - `programme.step {field: load|sets|count, way}`, `programme.type {field, value}`, `programme.look {value}`: what lies on the
///   sheet.
/// - `programme.away`: a finger drags the sheet down.
@available(iOS 26.0, *)
@MainActor
enum ProgrammeProbe {
    static let steps: Set<String> = ["programme.wait", "programme.press", "programme.step", "programme.type", "programme.look", "programme.away"]

    static func shelf(_ host: (any NativeTabHost)?) -> ProgrammeShelf? {
        (host as? SettingsHost)?.store.programme ?? (host as? ProgressHost)?.store.programme ?? (host as? LogHost)?.store.programme
    }

    /// What lies on the sheet.
    static func top(_ d: ProgrammeDesk) -> String? { d.list != nil ? "list" : d.set != nil ? "set" : d.lift != nil ? "lift" : nil }

    /// Everything the page gives to press where the finger is, by what it does, never by whose: a second one of a kind has its
    /// number behind it ("menu.place", "menu.place#2").
    static func taps(_ d: ProgrammeDesk) -> [(id: String, tap: ProgressTap)] {
        func does(_ t: ProgressTap) -> String { switch t { case .act(let id, _), .open(let id, _), .page(let id): String(id.prefix { $0 != ":" }); default: "other" } }
        var out: [(String, ProgressTap)] = []
        switch top(d) {
        case "lift"?:
            guard let r = d.lift?.read else { break }
            out += r.menu.map { ("menu." + does($0.tap), $0.tap) }
            if let c = r.coach { out.append(("coach", c.button.tap)) }
            if let b = r.over?.button { out.append(("now", b.tap)) }
        case nil:
            if let p = d.plan, let w = p.week(d.week), let day = d.shownDay {
                out += day.foot.map { ("foot." + does($0.tap), $0.tap) }
                if let l = day.last { out.append(("last", l.tap)) }
                if day.rows.isEmpty, !w.gone, let c = p.empty[day.id]?.coach { out.append(("coach", c.tap)) }
                if let r = p.round { out.append(("round", r.tap)) }
                if ProgrammeDayView.float(p, w, day, ticked: 1) == .add { out.append(("add", .page("add:\(w.n)/\(day.id)"))) }
            }
            if let l = d.log {
                out += l.lifts.flatMap { x in x.menu.map { ("menu.\(x.i)." + does($0.tap), $0.tap) } }
                if let add = l.add { out.append(("add", add)) }
            }
        default: break
        }
        var seen: [String: Int] = [:]
        return out.map { id, tap in
            seen[id, default: 0] += 1
            return (seen[id] == 1 ? id : "\(id)#\(seen[id]!)", tap)
        }
    }

    /// What can be had of the list, top to bottom.
    private static func rows(_ d: ProgrammeDesk) -> [String] { (d.list?.read?.lists ?? []).flatMap(\.rows).filter { $0.off == nil }.map(\.id) }

    /// A step's answer; `wait` is its caller's to poll (`notYet`).
    static func run(_ shelf: ProgrammeShelf, _ verb: String, _ step: [String: Any]) -> [String: Any] {
        func failed(_ words: String) -> [String: Any] { ["ok": false, "error": words] }
        guard let store = shelf.front.flatMap({ shelf.stores[$0] }) else { return failed("no page of the programme is on the glass") }
        let what = step["what"] as? String ?? "", d = store.desk, sheet = shelf.sheets?.sheet, i = step["i"] as? Int ?? -1
        /// Why a press that lies on the sheet with one of these on it, or with none named on the page, could not be made.
        func off(_ on: String...) -> String? {
            if on.isEmpty { return top(d) != nil || sheet != nil ? "a sheet is over it" : nil }
            guard let up = top(d) else { return "no sheet is up" }
            return !on.contains(up) ? "another sheet is up" : sheet?.up == true ? nil : "its sheet is moving"
        }
        func pressed(_ p: ProgrammeDesk.Press) -> [String: Any] {
            let n = store.desk.presses
            store.press(p)
            return ["ok": true, "what": what, "counted": store.desk.presses != n]
        }
        switch verb {
        case "press":
            let plan = ["week", "day", "lift", "place", "tick", "build"], sheets = ["pick": ["list"], "answer": ["lift", "set"], "save": ["lift", "set"], "less": ["set"], "close": ["lift", "list", "set"]]
            if let on = sheets[what] {
                let why = on.contains(top(d) ?? "") ? off(top(d)!) : off(on[0])
                if let why { return failed(why) }
            } else if what != "tap", let why = off() { return failed(why) }
            if plan.contains(what), d.plan == nil { return failed("it is no programme") }
            let days = d.plan?.week(d.week)?.days ?? []
            switch what {
            case "week": return pressed(.week(step["n"] as? Int ?? 0))
            case "day": return days.indices.contains(i) ? pressed(.day(days[i].id)) : failed("no such day")
            case "lift":
                guard let rows = d.shownDay?.rows, rows.indices.contains(i) else { return failed("no such exercise") }
                return pressed(.lift(ProgrammePlan.key(d.week, rows[i])))
            case "place": return pressed(.place(from: step["from"] as? Int ?? -1, to: step["to"] as? Int ?? -1))
            case "tick":
                guard let day = d.shownDay, day.rows.isEmpty, let rows = d.plan?.empty[day.id]?.rows, rows.indices.contains(i) else { return failed("nothing to tick there") }
                return pressed(.tick(day: day.id, name: rows[i].title))
            case "build": return pressed(.build(day: d.shownDay?.id ?? ""))
            case "set": return d.log == nil ? failed("it is no workout") : pressed(.set(lift: step["lift"] as? Int ?? -1, set: step["set"] as? Int ?? -1))
            case "pick":
                if step["make"] as? Bool == true { return d.list?.read?.make.map { pressed(.pick($0.id)) } ?? failed("nothing is made there") }
                let all = rows(d)
                return all.indices.contains(i) ? pressed(.pick(all[i])) : failed("no such row")
            case "answer":
                store.answer(step["value"] as? String ?? "", step["id"] as? String ?? "")
                return ["ok": true, "what": what]
            case "save": return pressed(.save)
            case "less": return pressed(.less)
            case "close": return pressed(.close)
            case "tap":
                if let up = top(d), let why = off(up) { return failed(why) }
                let all = taps(d)
                guard let t = all.first(where: { $0.id == step["id"] as? String }) else { return failed("nothing to press there but \(all.map(\.id).joined(separator: ", "))") }
                return pressed(.tap(t.tap))
            default: return failed("no such press")
            }
        case "step", "type":
            guard let f = (step["field"] as? String).flatMap(ProgrammeDesk.Field.init(rawValue:)) else { return failed("no such field") }
            if let why = off(top(d) == "set" ? "set" : "lift") { return failed(why) }
            func text() -> String? { store.desk.set?.text(f) ?? store.desk.lift?.text(f) }
            let was = text()
            if verb == "step" { store.step(f, step["way"] as? Int ?? 1) } else { store.type(step["value"] as? String ?? "", f) }
            return ["ok": true, "counted": text() != was]
        case "look":
            if let why = off("list") { return failed(why) }
            store.look(step["value"] as? String ?? "")
            return ["ok": true]
        case "away":
            if let why = off(top(d) ?? "lift") { return failed(why) }
            guard let sheet, let presentation = sheet.presentationController else { return failed("no sheet is up") }
            sheet.dismiss(animated: true) { sheet.presentationControllerDidDismiss(presentation) }
            return ["ok": true]
        default: return failed("no such step")
        }
    }

    /// Why the page on the glass is not read yet, or nil.
    static func notRead(_ shelf: ProgrammeShelf) -> String? {
        guard let desk = shelf.front.flatMap({ shelf.stores[$0] })?.desk else { return "no page of the programme is on the glass" }
        return desk.missing ? "it could not be read" : desk.plan == nil && desk.log == nil ? "its page has no answer yet" : nil
    }

    /// Why a `programme.wait` waits on, or nil. `now`: the store's own clock is another one than the wall's.
    static func notYet(_ shelf: ProgrammeShelf, _ step: [String: Any]) -> String? {
        if let why = notRead(shelf) { return why }
        let store = shelf.stores[shelf.front!]!, d = store.desk, wants = step["sheet"] as? String, sheet = shelf.sheets?.sheet
        if let kind = step["kind"] as? String, kind != (d.log == nil ? "plan" : "log") { return "it is another page" }
        if let n = step["week"] as? Int, n != d.week { return "it is week \(d.week)" }
        if let i = step["day"] as? Int, d.plan?.week(d.week)?.days.firstIndex(where: { $0.id == d.shownDay?.id }) != i { return "it is another day" }
        if top(d) != wants { return top(d) == nil ? "no sheet is up" : wants == nil ? "a sheet is over it" : "another sheet is up" }
        if wants != nil ? sheet?.up != true : sheet != nil { return "its sheet is moving" }
        if d.waits { return "an answer is on its way" }
        return d.rests(store.now) ? "it rests" : nil
    }

    static func report(_ shelf: ProgrammeShelf?) -> Any {
        guard let shelf, let store = shelf.front.flatMap({ shelf.stores[$0] }) else { return NSNull() }
        let sheet = shelf.sheets?.sheet, d = store.desk
        var o: [String: Any] = store.describe()
        o["top"] = top(d) ?? NSNull()
        o["sheet"] = sheet.map { $0.up ? "up" : "moving" } ?? NSNull()
        o["reach"] = Double(shelf.reach.rounded())
        o["over"] = Double(shelf.over.rounded())
        o["taps"] = taps(d).map(\.id)
        o["days"] = d.plan?.week(d.week)?.days.map(\.rows.count) ?? NSNull()
        o["places"] = d.shownDay?.places.count ?? NSNull()
        o["movable"] = d.movable
        o["had"] = rows(d).count
        o["can"] = d.lift?.can ?? d.set?.can ?? NSNull()
        o["pages"] = shelf.stores.count
        return o
    }
}
#endif
