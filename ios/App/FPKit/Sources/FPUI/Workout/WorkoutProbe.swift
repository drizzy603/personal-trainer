#if os(iOS) && DEBUG
import Foundation
import UIKit
import FPCore

/// ShellProbe's hands on the native workout (build 68), `workout.<verb>`. A press goes where the views' own go, to the store,
/// and only while a finger could make it: the size it is on stands there, no sheet of the page's and no question of the
/// shell's is over it, and what lies on one of its own sheets only while that one is up. An exercise is named by its number
/// in the list, and no answer holds a name or a number of the owner's.
///
/// - `workout.wait {size: full|small|web, sheet?: list|next|fix, over?, ms}`: until it stands at that size with nothing under
///   way: the root at rest, that sheet up or, none named, none, every press counted, and, full, its bottom button measured
///   on the glass. `over: true`: until a rest's "Go" stands there.
/// - `workout.press {what, …}`: `button` (the one big button of the size that is up), `smaller`, `larger`; `tap {id}`
///   (whatever the model has to press, by its act: `rest.more`, `menu.finish`, `lift.skip`, `try`, `alerts.yes`, `end.done`); `look {lift?}`,
///   `effort {value}`, `unfold`; `list`, `numbers`, `open {lift, set}` bring one of its sheets; `pick {lift}` on the list, or
///   sideways without it; on a set's sheet `chosen {value}`, `save`, `remove`; `close` on any. `counted`: the desk took it.
/// - `workout.step {field: load|count, way, fix?}`, `workout.type {field, value, fix?}` (what is typed there, the field
///   left): the next set's, on the screen or on their sheet, or with `fix` those of the set that is put right. `keep: true`:
///   the field itself takes the iPhone's keys, what is typed takes the place of its figure, and the keys stay.
/// - `workout.away`: a finger drags the sheet down.
@available(iOS 26.0, *)
@MainActor
enum WorkoutProbe {
    /// Why no finger could press on this size now, or nil.
    static func notThere(_ root: RootTabController, _ size: RootTabController.WorkoutPlace, confirmOpen: Bool) -> String? {
        let r = root.rules
        if root.fellBack != nil { return "no native workout: the tab root fell back" }
        if root.workout == .web { return size == .web ? nil : "no native workout" }
        guard root.workout == size else { return "the workout is \(root.workout.rawValue)" }
        if size == .full, !r.fullUp { return "the workout is not on screen: \(root.selected) is selected" }
        if size == .small, !r.smallUp { return r.filed ? "a summary has no small size" : "the bar is hidden" }
        if r.sheets { return "the workout is covered: a sheet of the page is open" }
        if confirmOpen { return "the workout is covered: the shell's question is open" }
        return nil
    }

    /// Everything the model gives to press, a menu's rows by what they do ("lift.skip", "menu.finish"), never by whose.
    static func taps(_ m: WorkoutModel, lift: WorkoutModel.Lift?) -> [(id: String, tap: ProgressTap)] {
        func row(_ of: String, _ r: WorkoutModel.Row) -> (String, ProgressTap) {
            let does: String = switch r.tap { case .act(let id, _), .open(let id, _): String(id.prefix { $0 != ":" }); default: "other" }
            return (of + "." + does, r.tap)
        }
        var out: [(String, ProgressTap)] = []
        if let r = m.rest { out += [("rest.less", r.less.tap), ("rest.more", r.more.tap)] }
        if let h = m.at?.hint { out.append(("try", h.button.tap)) }
        if let o = m.offer { out += [("alerts.yes", o.yes.tap), ("alerts.no", o.no.tap)] }
        out += m.menu.map { row("menu", $0) } + (lift?.menu ?? []).map { row("lift", $0) }
        if let e = m.end { out += [("end.done", e.page.float?.tap), ("end.share", e.share?.tap)].compactMap { id, tap in tap.map { (id, $0) } } }
        return out
    }

    /// A step's answer; nil: `wait`, which its caller polls (`notYet`).
    static func run(_ root: RootTabController, _ host: WorkoutHost, _ verb: String, _ step: [String: Any], confirmOpen: Bool) -> [String: Any] {
        func failed(_ words: String) -> [String: Any] { ["ok": false, "error": words] }
        let store = host.store, what = step["what"] as? String ?? "", place = root.workout, slot = host.full?.sheets
        if let why = notThere(root, place == .web ? .full : place, confirmOpen: confirmOpen) { return failed(why) }
        guard let m = store.model else { return failed("no model") }
        /// Why a press that lies on one of these sheets (nil: on the screen) could not be made.
        func off(_ on: [WorkoutDesk.Sheet?]) -> String? {
            guard let up = store.desk.sheet else { return !on.contains(nil) ? "no sheet is up" : slot?.sheet == nil ? nil : "a sheet is over it" }
            return !on.contains(up) ? "a sheet is over it" : slot?.sheet?.up == true ? nil : "its sheet is moving"
        }
        func pressed(_ act: () -> Void) -> [String: Any] {
            let n = store.presses
            act()
            return ["ok": true, "what": what, "counted": store.presses != n]
        }
        let fix = step["fix"] as? Bool == true
        switch verb {
        case "press":
            let i = step["lift"] as? Int, set = step["set"] as? Int, value = step["value"] as? String ?? ""
            if let i, !m.lifts.indices.contains(i) { return failed("no such exercise") }
            let on: [String: [WorkoutDesk.Sheet?]] = ["chosen": [.fix], "save": [.fix], "remove": [.fix], "close": [.list, .next, .fix], "pick": [.list, nil]]
            if let why = off(on[what] ?? [nil]) { return failed(why) }
            if place == .small, !["button", "larger"].contains(what) { return failed("the small bar has no such press") }
            switch what {
            case "button": return pressed { store.press(.button) }
            case "smaller":
                if place != .full { return failed("it is small") }
                return pressed { store.smaller() }
            case "larger":
                if place != .small { return failed("it is full") }
                return pressed { store.larger() }
            case "look": return pressed { store.press(.look(i.map { m.lifts[$0].key })) }
            case "pick":
                guard let i else { return failed("no exercise named") }
                return pressed { store.press(.pick(m.lifts[i].key)) }
            case "list": return pressed { store.press(.list) }
            case "numbers": return pressed { store.press(.numbers) }
            case "effort": return pressed { store.press(.effort(value)) }
            case "unfold": return pressed { store.press(.unfold) }
            case "open":
                guard let i, let set else { return failed("no exercise and set named") }
                return pressed { store.press(.open(lift: m.lifts[i].key, set: set)) }
            case "chosen": return pressed { store.press(.chosen(value)) }
            case "save": return pressed { store.press(.save) }
            case "remove": return pressed { store.press(.remove) }
            case "close": return pressed { store.press(.close) }
            case "tap":
                let all = taps(m, lift: store.desk.lift)
                guard let t = all.first(where: { $0.id == step["id"] as? String }) else { return failed("nothing to press there but \(all.map(\.id).joined(separator: ", "))") }
                return pressed { store.press(.tap(t.tap)) }
            default: return failed("no such press")
            }
        case "step", "type":
            guard let f = (step["field"] as? String).flatMap(WorkoutDesk.Field.init(rawValue:)) else { return failed("no such field") }
            if let why = off(fix ? [.fix] : [.next, nil]) { return failed(why) }
            if place != .full { return failed("the small bar has no fields") }
            if !fix, m.at == nil { return failed("no set is next") }
            let which: WorkoutDesk.Which = fix ? .fix : .next
            if verb == "step" {
                let was = store.desk.text(f, which)
                store.step(f, step["way"] as? Int ?? 1, which)
                return ["ok": true, "counted": store.desk.text(f, which) != was]
            }
            let text = step["value"] as? String ?? ""
            if step["keep"] as? Bool == true {
                guard let own = field(f.rawValue, in: store.desk.sheet == nil ? host.full?.view : slot?.sheet?.view) else { return failed("no such field on the glass") }
                guard own.becomeFirstResponder() else { return failed("it does not take the keys") }
                // after the field has selected what stands in it, as the first key comes after the tap
                DispatchQueue.main.async { own.insertText(text) }
                return ["ok": true, "length": text.utf16.count]
            }
            store.begin(f, which)
            store.type(text, into: f, which)
            store.leave(f, which)
            return ["ok": true, "length": text.utf16.count]
        case "away":
            if let why = off([.list, .next, .fix]) { return failed(why) }
            guard let sheet = slot?.sheet, let presentation = sheet.presentationController else { return failed("no sheet is up") }
            sheet.dismiss(animated: true) { sheet.presentationControllerDidDismiss(presentation) }
            return ["ok": true]
        default: return failed("no such step")
        }
    }

    /// The figure's own field, by its id, among what is drawn there.
    static func field(_ id: String, in view: UIView?) -> UITextField? {
        guard let view, !view.isHidden else { return nil }
        if let f = view as? UITextField { return f.accessibilityIdentifier == id ? f : nil }
        for v in view.subviews { if let f = field(id, in: v) { return f } }
        return nil
    }

    /// Why a `workout.wait` waits on, or nil.
    static func notYet(_ root: RootTabController, _ host: WorkoutHost, _ step: [String: Any], confirmOpen: Bool, now: Date = Date()) -> String? {
        guard let size = RootTabController.WorkoutPlace(rawValue: step["size"] as? String ?? "") else { return "no such size" }
        if let why = notThere(root, size, confirmOpen: confirmOpen) { return why }
        if root.moving != nil { return "it is moving" }
        guard size != .web else { return nil }
        let store = host.store, slot = host.full?.sheets, wants = step["sheet"] as? String
        if store.model == nil { return "no model" }
        if store.desk.sheet?.rawValue != wants { return store.desk.sheet == nil ? "no sheet is up" : wants == nil ? "a sheet is over it" : "another sheet is up" }
        if wants != nil ? slot?.sheet?.up != true : slot?.sheet != nil || host.full?.presentedViewController != nil { return "its sheet is moving" }
        if step["over"] as? Bool == true { return store.over ? nil : "no rest has just ended" }
        if store.desk.rests(now) || store.desk.buttonRests(now) { return "it rests" }
        if size == .full, (host.full?.over ?? 0) <= 0 { return "its bottom button is not on the glass" }
        return nil
    }

    static func report(_ root: RootTabController, _ host: WorkoutHost) -> [String: Any] {
        let r = root.rules, store = host.store, slot = host.full?.sheets
        return ["place": root.workout.rawValue, "full": r.fullUp, "small": r.smallUp, "accessory": root.bottomAccessory != nil, "visit": r.sheets && r.fullUp,
                "over": Double((host.full?.over ?? 0).rounded()), "sheet": slot?.sheet.map { $0.up ? "up" : "moving" } ?? NSNull(), "sheetTall": slot?.sheet.map { Double($0.tall.rounded()) } ?? NSNull(),
                "awake": Awake.shared.holds("workout"), "go": store.over,
                "taps": store.model.map { taps($0, lift: store.desk.lift).map(\.id) } ?? []].merging(host.describe()) { a, _ in a }
    }
}
#endif
