import Foundation

// Swift to page: the named intents of contract v1 (plan task C4; decision.md section 6).
//
// PageLink (C5) calls `window.FPScreens.call(name, args)` through `callAsyncJavaScript` in the page
// world, first in first out, with a timeout of 2 s (5 s for a snapshot); the page answers {ok: true,
// …} or {ok: false, error}. An intent is never resent: after a timeout or a reload, a draft is
// restored instead. Messages are addressed by id, never by index (indexes go stale at the 60-message
// cap). Tests/FPCoreTests/intents.json lists every name and argument; IntentTests holds this file to
// it, and the page's bridge spec (118) can hold FPScreens to the same file.

/// A photo the native composer picked, for `coach.send`: JPEG, downscaled by FPUI (1568 px, 0.82).
public struct CoachImage: Equatable, Sendable {
    public var mediaType: String
    /// Base64, no data: prefix.
    public var data: String

    public init(mediaType: String, data: String) {
        self.mediaType = mediaType
        self.data = data
    }

    var json: JSONValue { ["mediaType": .string(mediaType), "data": .string(data)] }

    init?(json: JSONValue) {
        guard let mediaType = json["mediaType"]?.string, let data = json["data"]?.string else { return nil }
        self.init(mediaType: mediaType, data: data)
    }
}

/// An intent: a named call into the page.
public enum Intent: Equatable, Sendable {
    /// Is the page there and on contract v1? (The -fpSmoke launch logs "fp: ping ok v1".)
    case ping
    /// The shell covers the page (a native screen is up): the page skips programmatic focus.
    case shellCovered(on: Bool)
    /// The coach model now (answers {ok, json}).
    case coachSnapshot
    /// Send the owner's message. Idempotent by nonce: the page remembers the last 20.
    /// `image`: a photo Swift picked; `usePending`: send with the page's pending (shared) photo.
    case coachSend(text: String, image: CoachImage?, usePending: Bool?, nonce: String)
    /// Send an empty-state suggestion chip's words.
    case coachChip(text: String, nonce: String)
    /// A %% reply's action chip: the page sends `text` if message `id` is still the newest reply.
    case coachAction(id: String, text: String)
    case coachStop
    case coachRetry
    /// PLAN CHANGES: Keep changes (or Got it) on message `id`.
    case coachKeep(id: String)
    /// PLAN CHANGES: Undo on message `id` (the page asks first, through a forwarded confirm).
    case coachUndo(id: String)
    /// Switch the coach model (the header's switch sends its `next`).
    case coachModel(model: String)
    /// Leave the chat for the Coach home.
    case coachBack
    /// Stop programme setup (the page asks first).
    case coachCancelIntake
    case coachRestorePrevious
    /// Reset programme (the empty chat's button; the page asks first).
    case coachRegenerate
    case coachOpenSettings
    /// The page's pending photo with this key (answers {ok, mediaType, data}).
    case coachImage(key: String)
    /// Drop the page's pending photo.
    case coachClearImage
    /// The native composer took the page's draft with this nonce.
    case coachDraftTaken(nonce: String)
    /// The owner's answer to a forwarded confirm (answers {ok: false, error: "stale"} after a reload).
    case confirm(id: String, yes: Bool)
    /// Undo on a forwarded toast.
    case toastUndo(id: String)
    /// A native screen is off for the rest of the document: the page shows its own again. `why` is
    /// LinkState's `ScreenOffReason.code` (no-hello, failures, withdrawn, needs) or, for `tabs`, the fallback's
    /// `FellBackWhy`. `draft` (only with `coach`, contract 4.2): the native composer's unsent words, which the page takes.
    case screensOff(screen: String, why: String?, draft: String? = nil)
    /// Tabs mode (contract 4.1): the shell selected `tab` (the owner's tap, a deep link, a stray redirected) as funnel run
    /// `seq`; `again` is the owner's re-tap of the selected tab.
    case tabsSelect(tab: String, seq: Int, again: Bool?)
    /// Tabs mode: a bar geometry change the shell made on its own.
    case tabsBar(BarMetrics)
    /// The native Coach tab's model now (answers {ok, json}).
    case coachHomeSnapshot
    case coachHomeOpenChat
    /// The connect screen's key (contract 5): the only intent that carries it, under `secret` (never `key`, `id` or
    /// `nonce`, which PageLink records). Printed as `•••`.
    case coachHomeSetKey(secret: String)
    case coachHomeDisconnect
    case coachHomeClearChat
    case coachHomeStartIntake
    case coachHomeOpenStarter
    /// The native Settings tab's model now (answers {ok, json}; build 65).
    case settingsSnapshot
    /// What a row's control does: an action or a note's act (`id` alone), a toggle (`value` on or off), a choice (its
    /// id), a text field left changed (its text).
    case settingsAct(id: String, value: String?)
    /// Open the page's own sheet behind a `web` row.
    case settingsOpen(id: String)
    /// The native pages now open, outermost first (empty: the list itself).
    case settingsPage(path: [String])
    /// The key typed into the secret row: with `coachHomeSetKey` the only carrier of it, under `secret`. Printed as `•••`.
    case settingsSetKey(secret: String)
    /// The text of the file the owner picked to import: a whole backup. Printed as `•••`.
    case settingsRestore(text: String)
    /// The native Progress tab's model now (answers {ok, json}; build 66).
    case progressSnapshot
    /// One thing the model leaves out (`what`): `page`, what stands behind a row or a day, by its key ("lift:Bench Press",
    /// "day:2026-12-17"; answers {ok, page}), or `picture`, the one `progressShare` asked for (answers {ok, png, name}).
    case progressRead(what: String, key: String)
    /// What a control does, by `settingsAct`'s rule: `value` is the wanted value, none for an action (a delete).
    case progressAct(id: String, value: String?)
    /// Open the page's own screen for this (an editor, `edit:run:<id>:<day>`; Compare's result), with what it opens on.
    case progressOpen(id: String, args: [String: String]?)
    /// Draw this picture (`what`: month or workout); the model says when `progressRead` can fetch it.
    case progressShare(what: String, key: String)
    /// The native Log's model now (answers {ok, json}; build 67).
    case logSnapshot
    /// Where the glass is: the place, its day, the pages open over it and the form, so the page keeps its own place with it.
    case logAt(place: String, day: String?, path: [String]?, form: String?)
    /// What the model leaves out: `page` and `picture` as `progressRead`'s; `form` (answers {ok, form}); `check`, the line
    /// under a form's figures for `fields` as typed (answers {ok, live}); `fill`, what the Coach reads out of `text` for a
    /// form (answers {ok, fields}, after up to 35 s: `waits`). A field's value is text, a list of rows for `moves`.
    case logRead(what: String, key: String, fields: [String: JSONValue]?, text: String?)
    /// What a control does, by `progressAct`'s rule.
    case logAct(id: String, value: String?)
    /// Save a form as it is typed. Idempotent by nonce, as `coachSend`; refused `invalid` with the field and why.
    case logSave(key: String, fields: [String: JSONValue], nonce: String)
    /// Open the page's own screen for this, or a place in Settings.
    case logOpen(id: String, args: [String: String]?)
    /// Draw this picture (`what`: month, week or workout), as `progressShare`.
    case logShare(what: String, key: String)
    /// The native workout's model now (answers {ok, json}; build 68).
    case workoutSnapshot
    /// Where the glass has it: `full`, over the Log, or `small`, the bar over the tab bar.
    case workoutAt(size: String)
    /// The picture `workoutShare` asked for (`what`: picture; answers {ok, png, name}).
    case workoutRead(what: String, key: String)
    /// What a button does, by `progressAct`'s rule.
    case workoutAct(id: String, value: String?)
    /// One set: `log` (idempotent by nonce), `numbers` while they are being set, `effort` (`value`), `fix` and `remove` (`seen`:
    /// how many sets the glass showed done). `set` counts from 0. A number is text as typed, in the unit on screen; nil: nobody
    /// touched it. True once answered; refused `invalid` with the field and why.
    case workoutSet(id: String, lift: String, set: Int, seen: Int?, load: String?, count: String?, value: String?, nonce: String?)
    /// Open the page's own sheet over the workout: an exercise's cues, its numbers, another in its place, one more.
    case workoutOpen(id: String, args: [String: String]?)
    /// Draw the finished workout's picture, as `progressShare`.
    case workoutShare(what: String, key: String)
    /// Where the native programme stands (build 69): `pg:plan`, `pg:plan:3/Push` or `pg:log:<id>:<date>`, or "" once it is gone.
    /// One stay is one step for Restore previous programme, and a key ends the route that asked for it.
    case programmeAt(key: String)
    /// One of its screens (`what`: `plan`, `lift`, `choose` or `log`; answers {ok, <what>}). `fields`: a lift's, as they stand,
    /// for what a save would do; `text`: a search, or the lift to add to a past workout.
    case programmeRead(what: String, key: String, fields: [String: String]?, text: String?)
    /// What a press does (`save:3/Push/Bench Press`), done before it is answered; idempotent by nonce. A field is text as typed,
    /// only what was touched; refused `invalid` with the field and why.
    case programmeAct(id: String, value: String?, fields: [String: String]?, nonce: String)
    /// Open the page's own screen over it: the next round, the Coach's build of a day.
    case programmeOpen(id: String)

    /// The name `FPScreens.call` receives.
    public var name: String {
        switch self {
        case .ping: return "ping"
        case .shellCovered: return "shell.covered"
        case .coachSnapshot: return "coach.snapshot"
        case .coachSend: return "coach.send"
        case .coachChip: return "coach.chip"
        case .coachAction: return "coach.action"
        case .coachStop: return "coach.stop"
        case .coachRetry: return "coach.retry"
        case .coachKeep: return "coach.keep"
        case .coachUndo: return "coach.undo"
        case .coachModel: return "coach.model"
        case .coachBack: return "coach.back"
        case .coachCancelIntake: return "coach.cancelIntake"
        case .coachRestorePrevious: return "coach.restorePrevious"
        case .coachRegenerate: return "coach.regenerate"
        case .coachOpenSettings: return "coach.openSettings"
        case .coachImage: return "coach.image"
        case .coachClearImage: return "coach.clearImage"
        case .coachDraftTaken: return "coach.draftTaken"
        case .confirm: return "confirm"
        case .toastUndo: return "toast.undo"
        case .screensOff: return "screens.off"
        case .tabsSelect: return "tabs.select"
        case .tabsBar: return "tabs.bar"
        case .coachHomeSnapshot: return "coachHome.snapshot"
        case .coachHomeOpenChat: return "coachHome.openChat"
        case .coachHomeSetKey: return "coachHome.setKey"
        case .coachHomeDisconnect: return "coachHome.disconnect"
        case .coachHomeClearChat: return "coachHome.clearChat"
        case .coachHomeStartIntake: return "coachHome.startIntake"
        case .coachHomeOpenStarter: return "coachHome.openStarter"
        case .settingsSnapshot: return "settings.snapshot"
        case .settingsAct: return "settings.act"
        case .settingsOpen: return "settings.open"
        case .settingsPage: return "settings.page"
        case .settingsSetKey: return "settings.setKey"
        case .settingsRestore: return "settings.restore"
        case .progressSnapshot: return "progress.snapshot"
        case .progressRead: return "progress.read"
        case .progressAct: return "progress.act"
        case .progressOpen: return "progress.open"
        case .progressShare: return "progress.share"
        case .logSnapshot: return "log.snapshot"
        case .logAt: return "log.at"
        case .logRead: return "log.read"
        case .logAct: return "log.act"
        case .logSave: return "log.save"
        case .logOpen: return "log.open"
        case .logShare: return "log.share"
        case .workoutSnapshot: return "workout.snapshot"
        case .workoutAt: return "workout.at"
        case .workoutRead: return "workout.read"
        case .workoutAct: return "workout.act"
        case .workoutSet: return "workout.set"
        case .workoutOpen: return "workout.open"
        case .workoutShare: return "workout.share"
        case .programmeAt: return "programme.at"
        case .programmeRead: return "programme.read"
        case .programmeAct: return "programme.act"
        case .programmeOpen: return "programme.open"
        }
    }

    /// The arguments `FPScreens.call` receives (optional ones only when set).
    public var arguments: [String: JSONValue] {
        switch self {
        case .ping, .coachSnapshot, .coachStop, .coachRetry, .coachBack, .coachCancelIntake,
             .coachRestorePrevious, .coachRegenerate, .coachOpenSettings, .coachClearImage,
             .coachHomeSnapshot, .coachHomeOpenChat, .coachHomeDisconnect, .coachHomeClearChat, .coachHomeStartIntake,
             .coachHomeOpenStarter, .settingsSnapshot, .progressSnapshot, .logSnapshot, .workoutSnapshot:
            return [:]
        case .shellCovered(let on): return ["on": .bool(on)]
        case .coachSend(let text, let image, let usePending, let nonce):
            var a: [String: JSONValue] = ["text": .string(text), "nonce": .string(nonce)]
            if let image { a["image"] = image.json }
            if let usePending { a["usePending"] = .bool(usePending) }
            return a
        case .coachChip(let text, let nonce): return ["text": .string(text), "nonce": .string(nonce)]
        case .coachAction(let id, let text): return ["id": .string(id), "text": .string(text)]
        case .coachKeep(let id), .coachUndo(let id): return ["id": .string(id)]
        case .coachModel(let model): return ["model": .string(model)]
        case .coachImage(let key): return ["key": .string(key)]
        case .coachDraftTaken(let nonce): return ["nonce": .string(nonce)]
        case .confirm(let id, let yes): return ["id": .string(id), "yes": .bool(yes)]
        case .toastUndo(let id): return ["id": .string(id)]
        case .screensOff(let screen, let why, let draft):
            var a: [String: JSONValue] = ["screen": .string(screen)]
            if let why { a["why"] = .string(why) }
            if let draft { a["draft"] = .string(draft) }
            return a
        case .tabsSelect(let tab, let seq, let again):
            var a: [String: JSONValue] = ["tab": .string(tab), "seq": .number(Double(seq))]
            if let again { a["again"] = .bool(again) }
            return a
        case .tabsBar(let bar): return ["h": .number(Double(bar.h)), "safe": .number(Double(bar.safe)), "rev": .number(Double(bar.rev))]
        case .coachHomeSetKey(let secret), .settingsSetKey(let secret): return ["secret": .string(secret)]
        case .settingsAct(let id, let value), .progressAct(let id, let value), .logAct(let id, let value), .workoutAct(let id, let value):
            var a: [String: JSONValue] = ["id": .string(id)]
            if let value { a["value"] = .string(value) }
            return a
        case .settingsOpen(let id): return ["id": .string(id)]
        case .settingsPage(let path): return ["path": .array(path.map(JSONValue.string))]
        case .settingsRestore(let text): return ["text": .string(text)]
        case .progressRead(let what, let key), .progressShare(let what, let key), .logShare(let what, let key),
             .workoutRead(let what, let key), .workoutShare(let what, let key):
            return ["what": .string(what), "key": .string(key)]
        case .logAt(let place, let day, let path, let form):
            var a: [String: JSONValue] = ["place": .string(place)]
            if let day { a["day"] = .string(day) }
            if let path { a["path"] = .array(path.map(JSONValue.string)) }
            if let form { a["form"] = .string(form) }
            return a
        case .logRead(let what, let key, let fields, let text):
            var a: [String: JSONValue] = ["what": .string(what), "key": .string(key)]
            if let fields { a["fields"] = .object(fields) }
            if let text { a["text"] = .string(text) }
            return a
        case .logSave(let key, let fields, let nonce): return ["key": .string(key), "fields": .object(fields), "nonce": .string(nonce)]
        case .workoutAt(let size): return ["size": .string(size)]
        case .workoutSet(let id, let lift, let set, let seen, let load, let count, let value, let nonce):
            var a: [String: JSONValue] = ["id": .string(id), "lift": .string(lift), "set": .number(Double(set))]
            if let seen { a["seen"] = .number(Double(seen)) }
            for (k, v) in [("load", load), ("count", count), ("value", value), ("nonce", nonce)] { if let v { a[k] = .string(v) } }
            return a
        case .programmeAt(let key): return ["key": .string(key)]
        case .programmeRead(let what, let key, let fields, let text):
            var a: [String: JSONValue] = ["what": .string(what), "key": .string(key)]
            if let fields { a["fields"] = .object(fields.mapValues(JSONValue.string)) }
            if let text { a["text"] = .string(text) }
            return a
        case .programmeAct(let id, let value, let fields, let nonce):
            var a: [String: JSONValue] = ["id": .string(id), "nonce": .string(nonce)]
            if let value { a["value"] = .string(value) }
            if let fields { a["fields"] = .object(fields.mapValues(JSONValue.string)) }
            return a
        case .programmeOpen(let id): return ["id": .string(id)]
        case .progressOpen(let id, let args), .logOpen(let id, let args), .workoutOpen(let id, let args):
            var a: [String: JSONValue] = ["id": .string(id)]
            if let args { a["args"] = .object(args.mapValues(JSONValue.string)) }
            return a
        }
    }

    /// `callAsyncJavaScript`'s arguments for `return await window.FPScreens.call(name, args)`.
    public var callArguments: [String: Any] {
        ["name": name, "args": JSONValue.object(arguments).foundation]
    }

    /// The source `callAsyncJavaScript` runs with `callArguments`.
    public static let callSource = "return await window.FPScreens.call(name, args);"

    /// The page works on it for as long as a request to the Coach takes: PageLink sends it beside its queue, where it
    /// holds back nothing asked for after it.
    public var waits: Bool {
        if case .logRead(what: "fill", _, _, _) = self { return true }
        return false
    }

    /// How long PageLink waits for the answer. The page ends its own wait first (35 s).
    public var timeout: TimeInterval { waits ? 40 : IntentSignature.named(name)?.timeout ?? 2 }

    /// The native piece it belongs to, for the breaker (contract 4.4): the name's part before the first `.` when it is a
    /// piece (`coach.*`, `coachHome.*`, `log.*`, `programme.*`, `progress.*`, `settings.*`, `tabs.*`, `workout.*`); nil for the shell's own (ping, shell.covered, confirm,
    /// toast.undo, screens.off), which count against every live piece.
    public var screen: String? {
        guard let dot = name.firstIndex(of: ".") else { return nil }
        let head = String(name[..<dot])
        return ShellPieces.all.contains(head) ? head : nil
    }

    /// A fresh nonce for a send.
    public static func nonce() -> String { "n" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(16) }

    public enum ParseError: Error, Equatable {
        case unknownName(String)
        case missing(String)
        case wrongType(String)
    }

    /// The intent with this name and these arguments (the inverse of `name` and `arguments`).
    public init(name: String, arguments a: [String: JSONValue]) throws {
        func str(_ k: String) throws -> String {
            guard let v = a[k] else { throw ParseError.missing(k) }
            guard let s = v.string else { throw ParseError.wrongType(k) }
            return s
        }
        func flag(_ k: String) throws -> Bool {
            guard let v = a[k] else { throw ParseError.missing(k) }
            guard let b = v.bool else { throw ParseError.wrongType(k) }
            return b
        }
        func optionalFlag(_ k: String) throws -> Bool? {
            guard let v = a[k], !v.isNull else { return nil }
            guard let b = v.bool else { throw ParseError.wrongType(k) }
            return b
        }
        func optionalStr(_ k: String) throws -> String? {
            guard let v = a[k], !v.isNull else { return nil }
            guard let s = v.string else { throw ParseError.wrongType(k) }
            return s
        }
        func int(_ k: String) throws -> Int {
            guard let v = a[k] else { throw ParseError.missing(k) }
            guard let i = v.int else { throw ParseError.wrongType(k) }
            return i
        }
        func strings(_ k: String) throws -> [String] {
            guard let v = a[k] else { throw ParseError.missing(k) }
            guard let l = v.array, case let s = l.compactMap(\.string), s.count == l.count else { throw ParseError.wrongType(k) }
            return s
        }
        func optionalTexts(_ k: String) throws -> [String: String]? {
            guard let v = a[k], !v.isNull else { return nil }
            guard let o = v.object, case let t = o.compactMapValues(\.string), t.count == o.count else { throw ParseError.wrongType(k) }
            return t
        }
        func object(_ k: String) throws -> [String: JSONValue] {
            guard let v = a[k] else { throw ParseError.missing(k) }
            guard let o = v.object else { throw ParseError.wrongType(k) }
            return o
        }
        func optional<T>(_ k: String, _ read: (String) throws -> T) throws -> T? {
            guard let v = a[k], !v.isNull else { return nil }
            return try read(k)
        }
        switch name {
        case "ping": self = .ping
        case "shell.covered": self = .shellCovered(on: try flag("on"))
        case "coach.snapshot": self = .coachSnapshot
        case "coach.send":
            var image: CoachImage?
            if let v = a["image"], !v.isNull {
                guard let i = CoachImage(json: v) else { throw ParseError.wrongType("image") }
                image = i
            }
            self = .coachSend(text: try str("text"), image: image, usePending: try optionalFlag("usePending"), nonce: try str("nonce"))
        case "coach.chip": self = .coachChip(text: try str("text"), nonce: try str("nonce"))
        case "coach.action": self = .coachAction(id: try str("id"), text: try str("text"))
        case "coach.stop": self = .coachStop
        case "coach.retry": self = .coachRetry
        case "coach.keep": self = .coachKeep(id: try str("id"))
        case "coach.undo": self = .coachUndo(id: try str("id"))
        case "coach.model": self = .coachModel(model: try str("model"))
        case "coach.back": self = .coachBack
        case "coach.cancelIntake": self = .coachCancelIntake
        case "coach.restorePrevious": self = .coachRestorePrevious
        case "coach.regenerate": self = .coachRegenerate
        case "coach.openSettings": self = .coachOpenSettings
        case "coach.image": self = .coachImage(key: try str("key"))
        case "coach.clearImage": self = .coachClearImage
        case "coach.draftTaken": self = .coachDraftTaken(nonce: try str("nonce"))
        case "confirm": self = .confirm(id: try str("id"), yes: try flag("yes"))
        case "toast.undo": self = .toastUndo(id: try str("id"))
        case "screens.off": self = .screensOff(screen: try str("screen"), why: try optionalStr("why"), draft: try optionalStr("draft"))
        case "tabs.select": self = .tabsSelect(tab: try str("tab"), seq: try int("seq"), again: try optionalFlag("again"))
        case "tabs.bar": self = .tabsBar(BarMetrics(h: try int("h"), safe: try int("safe"), rev: try int("rev")))
        case "coachHome.snapshot": self = .coachHomeSnapshot
        case "coachHome.openChat": self = .coachHomeOpenChat
        case "coachHome.setKey": self = .coachHomeSetKey(secret: try str("secret"))
        case "coachHome.disconnect": self = .coachHomeDisconnect
        case "coachHome.clearChat": self = .coachHomeClearChat
        case "coachHome.startIntake": self = .coachHomeStartIntake
        case "coachHome.openStarter": self = .coachHomeOpenStarter
        case "settings.snapshot": self = .settingsSnapshot
        case "settings.act": self = .settingsAct(id: try str("id"), value: try optionalStr("value"))
        case "settings.open": self = .settingsOpen(id: try str("id"))
        case "settings.page": self = .settingsPage(path: try strings("path"))
        case "settings.setKey": self = .settingsSetKey(secret: try str("secret"))
        case "settings.restore": self = .settingsRestore(text: try str("text"))
        case "progress.snapshot": self = .progressSnapshot
        case "progress.read": self = .progressRead(what: try str("what"), key: try str("key"))
        case "progress.act": self = .progressAct(id: try str("id"), value: try optionalStr("value"))
        case "progress.open": self = .progressOpen(id: try str("id"), args: try optionalTexts("args"))
        case "progress.share": self = .progressShare(what: try str("what"), key: try str("key"))
        case "log.snapshot": self = .logSnapshot
        case "log.at": self = .logAt(place: try str("place"), day: try optionalStr("day"), path: try optional("path", strings), form: try optionalStr("form"))
        case "log.read": self = .logRead(what: try str("what"), key: try str("key"), fields: try optional("fields", object), text: try optionalStr("text"))
        case "log.act": self = .logAct(id: try str("id"), value: try optionalStr("value"))
        case "log.save": self = .logSave(key: try str("key"), fields: try object("fields"), nonce: try str("nonce"))
        case "log.open": self = .logOpen(id: try str("id"), args: try optionalTexts("args"))
        case "log.share": self = .logShare(what: try str("what"), key: try str("key"))
        case "workout.snapshot": self = .workoutSnapshot
        case "workout.at": self = .workoutAt(size: try str("size"))
        case "workout.read": self = .workoutRead(what: try str("what"), key: try str("key"))
        case "workout.act": self = .workoutAct(id: try str("id"), value: try optionalStr("value"))
        case "workout.set":
            self = .workoutSet(id: try str("id"), lift: try str("lift"), set: try int("set"), seen: try optional("seen", int), load: try optionalStr("load"),
                               count: try optionalStr("count"), value: try optionalStr("value"), nonce: try optionalStr("nonce"))
        case "workout.open": self = .workoutOpen(id: try str("id"), args: try optionalTexts("args"))
        case "workout.share": self = .workoutShare(what: try str("what"), key: try str("key"))
        case "programme.at": self = .programmeAt(key: try str("key"))
        case "programme.read": self = .programmeRead(what: try str("what"), key: try str("key"), fields: try optionalTexts("fields"), text: try optionalStr("text"))
        case "programme.act": self = .programmeAct(id: try str("id"), value: try optionalStr("value"), fields: try optionalTexts("fields"), nonce: try str("nonce"))
        case "programme.open": self = .programmeOpen(id: try str("id"))
        default: throw ParseError.unknownName(name)
        }
    }
}

// MARK: Printed forms (contract 5 K4)

/// An intent prints as its name and arguments, with `secret` (the owner's API key), `settings.restore`'s `text` (a
/// whole backup) and what is typed in a form of the Log's or of the programme's (`fields`, `text`) shown as `•••`: no log line,
/// string interpolation, `dump` or XCTest failure message can print either, even by mistake.
extension Intent: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// The arguments that are never printed, whichever intent carries them.
    public static let secretArguments: Set<String> = ["secret"]
    /// The arguments of this intent that are never printed.
    var unprinted: Set<String> {
        switch self {
        case .settingsRestore: return Self.secretArguments.union(["text"])
        case .logRead, .logSave, .programmeRead, .programmeAct: return Self.secretArguments.union(["fields", "text"])
        default: return Self.secretArguments
        }
    }
    static let redacted = "•••"

    /// The arguments as printed: the `unprinted` ones replaced.
    var printedArguments: [String: JSONValue] {
        var a = arguments
        for k in unprinted where a[k] != nil { a[k] = .string(Self.redacted) }
        return a
    }

    public var description: String {
        let a = printedArguments
        guard !a.isEmpty else { return name }
        return name + " " + JSONValue.object(a).jsonText
    }

    public var debugDescription: String { "Intent(" + description + ")" }

    public var customMirror: Mirror {
        Mirror(self, children: ["name": name, "arguments": JSONValue.object(printedArguments).jsonText], displayStyle: .enum)
    }
}

/// An intent's name, arguments and timeout, as intents.json writes them.
public struct IntentSignature: Equatable, Sendable {
    public enum ArgType: String, Equatable, Sendable {
        case string, bool, int, image
        case strings = "[string]"
        /// An object whose values are strings (coachFetch's headers, what progress.open opens on).
        case stringMap = "{string}"
        /// A form's words by field id: a text each, or a list of rows whose values are texts (the kind `moves`).
        case fields = "{field}"
    }

    public struct Arg: Equatable, Sendable {
        public var name: String
        public var type: ArgType
        public var optional: Bool

        /// "text" + "string?" -> text, string, optional.
        public init?(name: String, spec: String) {
            let optional = spec.hasSuffix("?")
            guard let type = ArgType(rawValue: optional ? String(spec.dropLast()) : spec) else { return nil }
            self.name = name
            self.type = type
            self.optional = optional
        }

        public var spec: String { type.rawValue + (optional ? "?" : "") }

        /// Whether a value is of this argument's type.
        public func accepts(_ v: JSONValue) -> Bool {
            switch type {
            case .string: return v.string != nil
            case .bool: return v.bool != nil
            case .int: return v.int != nil
            case .image: return CoachImage(json: v) != nil
            case .strings: return v.array?.allSatisfy { $0.string != nil } ?? false
            case .stringMap: return v.object?.values.allSatisfy { $0.string != nil } ?? false
            case .fields:
                return v.object?.values.allSatisfy { f in
                    f.string != nil || f.array?.allSatisfy { $0.object?.values.allSatisfy { $0.string != nil } ?? false } ?? false
                } ?? false
            }
        }
    }

    public var name: String
    public var args: [Arg]
    public var timeout: TimeInterval

    init(_ name: String, _ args: KeyValuePairs<String, String> = [:], timeout: TimeInterval = 2) {
        self.name = name
        self.args = args.map { Arg(name: $0.key, spec: $0.value)! }
        self.timeout = timeout
    }

    /// Every intent of contract v1.
    public static let all: [IntentSignature] = [
        .init("ping"),
        .init("shell.covered", ["on": "bool"]),
        .init("coach.snapshot", timeout: 5),
        .init("coach.send", ["text": "string", "image": "image?", "usePending": "bool?", "nonce": "string"]),
        .init("coach.chip", ["text": "string", "nonce": "string"]),
        .init("coach.action", ["id": "string", "text": "string"]),
        .init("coach.stop"),
        .init("coach.retry"),
        .init("coach.keep", ["id": "string"]),
        .init("coach.undo", ["id": "string"]),
        .init("coach.model", ["model": "string"]),
        .init("coach.back"),
        .init("coach.cancelIntake"),
        .init("coach.restorePrevious"),
        .init("coach.regenerate"),
        .init("coach.openSettings"),
        .init("coach.image", ["key": "string"]),
        .init("coach.clearImage"),
        .init("coach.draftTaken", ["nonce": "string"]),
        .init("confirm", ["id": "string", "yes": "bool"]),
        .init("toast.undo", ["id": "string"]),
        .init("screens.off", ["screen": "string", "why": "string?", "draft": "string?"]),
        .init("tabs.select", ["tab": "string", "seq": "int", "again": "bool?"]),
        .init("tabs.bar", ["h": "int", "safe": "int", "rev": "int"]),
        .init("coachHome.snapshot", timeout: 5),
        .init("coachHome.openChat"),
        .init("coachHome.setKey", ["secret": "string"]),
        .init("coachHome.disconnect"),
        .init("coachHome.clearChat"),
        .init("coachHome.startIntake"),
        .init("coachHome.openStarter"),
        .init("settings.snapshot", timeout: 5),
        .init("settings.act", ["id": "string", "value": "string?"]),
        .init("settings.open", ["id": "string"]),
        .init("settings.page", ["path": "[string]"]),
        .init("settings.setKey", ["secret": "string"]),
        .init("settings.restore", ["text": "string"], timeout: 15),
        .init("progress.snapshot", timeout: 5),
        .init("progress.read", ["what": "string", "key": "string"], timeout: 5),
        .init("progress.act", ["id": "string", "value": "string?"]),
        .init("progress.open", ["id": "string", "args": "{string}?"]),
        .init("progress.share", ["what": "string", "key": "string"]),
        .init("log.snapshot", timeout: 5),
        .init("log.at", ["place": "string", "day": "string?", "path": "[string]?", "form": "string?"]),
        .init("log.read", ["what": "string", "key": "string", "fields": "{field}?", "text": "string?"], timeout: 5),
        .init("log.act", ["id": "string", "value": "string?"]),
        .init("log.save", ["key": "string", "fields": "{field}", "nonce": "string"], timeout: 5),
        .init("log.open", ["id": "string", "args": "{string}?"]),
        .init("log.share", ["what": "string", "key": "string"]),
        .init("workout.snapshot", timeout: 5),
        .init("workout.at", ["size": "string"]),
        .init("workout.read", ["what": "string", "key": "string"], timeout: 5),
        .init("workout.act", ["id": "string", "value": "string?"], timeout: 5),
        .init("workout.set", ["id": "string", "lift": "string", "set": "int", "seen": "int?", "load": "string?", "count": "string?", "value": "string?", "nonce": "string?"], timeout: 5),
        .init("workout.open", ["id": "string", "args": "{string}?"]),
        .init("workout.share", ["what": "string", "key": "string"]),
        .init("programme.at", ["key": "string"]),
        .init("programme.read", ["what": "string", "key": "string", "fields": "{string}?", "text": "string?"], timeout: 5),
        .init("programme.act", ["id": "string", "value": "string?", "fields": "{string}?", "nonce": "string"], timeout: 5),
        .init("programme.open", ["id": "string"]),
    ]

    public static func named(_ name: String) -> IntentSignature? { all.first { $0.name == name } }

    /// Problems with these arguments for this intent: a missing required one, a wrong type, an extra.
    public func problems(with a: [String: JSONValue]) -> [String] {
        var out: [String] = []
        for arg in args {
            guard let v = a[arg.name], !v.isNull else {
                if !arg.optional { out.append("\(name): missing \(arg.name)") }
                continue
            }
            if !arg.accepts(v) { out.append("\(name): \(arg.name) is not \(arg.spec)") }
        }
        for k in a.keys.sorted() where !args.contains(where: { $0.name == k }) { out.append("\(name): extra \(k)") }
        return out
    }
}

/// The page's answer to an intent.
public struct IntentReply: Equatable, Sendable {
    public var ok: Bool
    public var error: String?
    /// The whole answer (a snapshot's json, an image's data).
    public var value: JSONValue

    public init(json: JSONValue) {
        value = json
        ok = json["ok"]?.bool ?? false
        error = json["error"]?.string
    }
}

/// What came of an intent, as the link breaker counts it.
public enum IntentOutcome: Equatable, Sendable {
    /// {ok: true}.
    case done(IntentReply)
    /// {ok: false} with the page's own reason (stale, busy, loading, gone, …): the bridge works.
    case refused(String)
    /// The bridge did not work: counted toward the 3-failure breaker.
    case failed(IntentFailure)

    /// Failure codes a page answers with when the bridge, not the request, is at fault.
    public static let failureCodes: Set<String> = ["unknown-intent", "bad-args", "exception"]

    /// From `callAsyncJavaScript`'s result or error, or nil for a timeout.
    public static func classify(result: Any?, error: Error?, timedOut: Bool = false) -> IntentOutcome {
        if timedOut { return .failed(.timeout) }
        if let error { return .failed(.javascript((error as NSError).localizedDescription)) }
        guard let result, let json = try? JSONValue(foundation: result), json.object != nil else {
            return .failed(.malformedReply(result.map { "\(type(of: $0))" } ?? "nothing"))
        }
        return classify(reply: IntentReply(json: json))
    }

    public static func classify(reply: IntentReply) -> IntentOutcome {
        if reply.value["ok"]?.bool == nil { return .failed(.malformedReply("no ok")) }
        if reply.ok { return .done(reply) }
        let code = reply.error ?? ""
        if failureCodes.contains(code) { return .failed(.page(code)) }
        return .refused(code)
    }

    public var countsAsFailure: Bool {
        if case .failed = self { return true }
        return false
    }
}

public enum IntentFailure: Equatable, Sendable {
    /// No answer within the intent's timeout.
    case timeout
    /// The call threw: no FPScreens, an exception in the page, a web view gone.
    case javascript(String)
    /// An answer that is not {ok, …}.
    case malformedReply(String)
    /// {ok: false} with a failure code (unknown-intent, bad-args, exception).
    case page(String)
}
