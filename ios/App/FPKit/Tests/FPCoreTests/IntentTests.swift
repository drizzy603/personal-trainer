import Foundation
import XCTest
import FPCore

final class IntentTests: XCTestCase {
    static func contractFile() throws -> JSONValue {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "intents", withExtension: "json"))
        return try JSONText.parse(utf8: Data(contentsOf: url))
    }

    /// One of every intent.
    static let samples: [Intent] = [
        .ping,
        .shellCovered(on: true),
        .coachSnapshot,
        .coachSend(text: "How did my run look?", image: CoachImage(mediaType: "image/jpeg", data: "/9j/4AAQ"), usePending: false, nonce: "n1"),
        .coachChip(text: "Am I progressing on track?", nonce: "n2"),
        .coachAction(id: "m12", text: "Set my run goal pace to 8:05/km"),
        .coachStop,
        .coachRetry,
        .coachKeep(id: "m14"),
        .coachUndo(id: "m14"),
        .coachModel(model: "claude-haiku-4-5-20251001"),
        .coachBack,
        .coachCancelIntake,
        .coachRestorePrevious,
        .coachRegenerate,
        .coachOpenSettings,
        .coachImage(key: "share-1"),
        .coachClearImage,
        .coachDraftTaken(nonce: "d3"),
        .confirm(id: "c1", yes: true),
        .toastUndo(id: "t1"),
        .screensOff(screen: "coach", why: "failures", draft: "Swap my squat for"),
        .tabsSelect(tab: "progress", seq: 4, again: false),
        .tabsBar(BarMetrics(h: 83, safe: 34, rev: 2)),
        .coachHomeSnapshot,
        .coachHomeOpenChat,
        .coachHomeSetKey(secret: "sk-ant-test-abcdefghijklmnopqrstuvwx"),
        .coachHomeDisconnect,
        .coachHomeClearChat,
        .coachHomeStartIntake,
        .coachHomeOpenStarter,
        .settingsSnapshot,
        .settingsAct(id: "workout.weight", value: "kg"),
        .settingsOpen(id: "about.how"),
        .settingsPage(path: ["schedule", "day.wed"]),
        .settingsSetKey(secret: "sk-ant-test-abcdefghijklmnopqrstuvwx"),
        .settingsRestore(text: #"{"kt_sessions":[]}"#),
        .progressSnapshot,
        .progressRead(what: "page", key: "day:2026-12-24"),
        .progressAct(id: "goal.bench", value: "102.5"),
        .progressOpen(id: "compare", args: ["kind": "session", "a": "1734", "b": "1741"]),
        .progressShare(what: "month", key: "2026-12"),
        .logSnapshot,
        .logAt(place: "workout", day: "2026-12-26", path: ["lift:Bench Press"], form: "run"),
        .logRead(what: "check", key: "activity:CrossFit", fields: ["minutes": "45", "moves": [["name": "Thruster", "reps": "21-15-9", "load": "75"]]], text: "Fran in 6:40"),
        .logAct(id: "start", value: "Push"),
        .logSave(key: "run", fields: ["km": "5.2", "time": "28:30"], nonce: "n5"),
        .logOpen(id: "build:Arms", args: ["at": "top"]),
        .logShare(what: "week", key: "2026-12-21"),
        .workoutSnapshot,
        .workoutAt(size: "small"),
        .workoutRead(what: "picture", key: "workout:1797874925000"),
        .workoutAct(id: "skip:Cable Fly", value: "yes"),
        .workoutSet(id: "fix", lift: "Bench Press", set: 1, seen: 2, load: "190", count: "5", value: "8", nonce: "n6"),
        .workoutOpen(id: "cues:Bench Press", args: ["at": "note"]),
        .workoutShare(what: "workout", key: "1797874925000"),
        .programmeAt(key: "pg:plan:3/Push"),
        .programmeRead(what: "lift", key: "3/Push/Bench Press", fields: ["load": "190", "same": "on"], text: "press"),
        .programmeAct(id: "save:3/Push/Bench Press", value: "0", fields: ["load": "190", "for": "week"], nonce: "n7"),
        .programmeOpen(id: "coach:Arms"),
    ]

    /// Build 61's nine, after `screens.off`, in contract 4.1's order.
    static let build61 = ["tabs.select", "tabs.bar", "coachHome.snapshot", "coachHome.openChat", "coachHome.setKey", "coachHome.disconnect",
                          "coachHome.clearChat", "coachHome.startIntake", "coachHome.openStarter"]

    /// Build 65's six, after them.
    static let build65 = ["settings.snapshot", "settings.act", "settings.open", "settings.page", "settings.setKey", "settings.restore"]

    /// Build 66's five, after them.
    static let build66 = ["progress.snapshot", "progress.read", "progress.act", "progress.open", "progress.share"]

    /// Build 67's seven, after them.
    static let build67 = ["log.snapshot", "log.at", "log.read", "log.act", "log.save", "log.open", "log.share"]

    /// Build 68's seven, after them.
    static let build68 = ["workout.snapshot", "workout.at", "workout.read", "workout.act", "workout.set", "workout.open", "workout.share"]

    /// Build 69's four, last.
    static let build69 = ["programme.at", "programme.read", "programme.act", "programme.open"]

    /// The acceptance check of C4: intent names and arguments equal intents.json.
    func testIntentNamesAndArgumentsEqualIntentsJSON() throws {
        let file = try Self.contractFile()
        XCTAssertEqual(file["contract"]?.int, 1, "contract v1")
        let listed = try XCTUnwrap(file["intents"]?.array)
        XCTAssertEqual(listed.compactMap { $0["name"]?.string }, IntentSignature.all.map(\.name), "names, in the same order")
        XCTAssertEqual(IntentSignature.all.count, 60)
        XCTAssertEqual(Array(IntentSignature.all.map(\.name).suffix(39)), ["screens.off"] + Self.build61 + Self.build65 + Self.build66 + Self.build67 + Self.build68 + Self.build69)
        XCTAssertEqual(Self.build65.map { IntentSignature.named($0)?.timeout }, [5, 2, 2, 2, 2, 15])
        XCTAssertEqual(IntentSignature.named("settings.act")?.args.map(\.spec), ["string", "string?"])
        XCTAssertEqual(IntentSignature.named("settings.page")?.args.map(\.spec), ["[string]"])
        XCTAssertEqual(IntentSignature.named("settings.setKey")?.args.map(\.name), ["secret"], "never key, id or nonce, which PageLink records")
        XCTAssertEqual(IntentSignature.named("settings.restore")?.args.map(\.name), ["text"])
        XCTAssertEqual(Self.build66.map { IntentSignature.named($0)?.timeout }, [5, 5, 2, 2, 2], "a picture is read, and drawn by the page meanwhile")
        XCTAssertEqual(Self.build66.map { IntentSignature.named($0)?.args.map(\.name) }, [[], ["what", "key"], ["id", "value"], ["id", "args"], ["what", "key"]])
        XCTAssertEqual(IntentSignature.named("progress.act")?.args.map(\.spec), ["string", "string?"])
        XCTAssertEqual(IntentSignature.named("progress.open")?.args.map(\.spec), ["string", "{string}?"])
        XCTAssertEqual(Self.build67.map { IntentSignature.named($0)?.timeout }, [5, 2, 5, 2, 5, 2, 2], "a save is checked and written before it is answered")
        XCTAssertEqual(Self.build67.map { IntentSignature.named($0)?.args.map { $0.name + " " + $0.spec } },
                       [[], ["place string", "day string?", "path [string]?", "form string?"], ["what string", "key string", "fields {field}?", "text string?"],
                        ["id string", "value string?"], ["key string", "fields {field}", "nonce string"], ["id string", "args {string}?"], ["what string", "key string"]])
        XCTAssertEqual(Self.build68.map { IntentSignature.named($0)?.timeout }, [5, 2, 5, 5, 5, 2, 2], "a set and a finish are written before they are answered")
        XCTAssertEqual(Self.build68.map { IntentSignature.named($0)?.args.map { $0.name + " " + $0.spec } },
                       [[], ["size string"], ["what string", "key string"], ["id string", "value string?"],
                        ["id string", "lift string", "set int", "seen int?", "load string?", "count string?", "value string?", "nonce string?"],
                        ["id string", "args {string}?"], ["what string", "key string"]])
        XCTAssertEqual(Self.build69.map { IntentSignature.named($0)?.timeout }, [2, 5, 5, 2], "a press is done and written before it is answered")
        XCTAssertEqual(Self.build69.map { IntentSignature.named($0)?.args.map { $0.name + " " + $0.spec } },
                       [["key string"], ["what string", "key string", "fields {string}?", "text string?"], ["id string", "value string?", "fields {string}?", "nonce string"], ["id string"]])
        XCTAssertEqual(IntentSignature.named("coachHome.snapshot")?.timeout, 5)
        for n in Self.build61 where n != "coachHome.snapshot" { XCTAssertEqual(IntentSignature.named(n)?.timeout, 2, n) }
        XCTAssertEqual(IntentSignature.named("tabs.select")?.args.map(\.spec), ["string", "int", "bool?"])
        XCTAssertEqual(IntentSignature.named("tabs.bar")?.args.map(\.name), ["h", "safe", "rev"])
        XCTAssertEqual(IntentSignature.named("coachHome.setKey")?.args.map(\.name), ["secret"], "never key, id or nonce (contract 5 K3)")
        XCTAssertEqual(IntentSignature.named("screens.off")?.args.map(\.name), ["screen", "why", "draft"])
        for entry in listed {
            let name = try XCTUnwrap(entry["name"]?.string)
            let sig = try XCTUnwrap(IntentSignature.named(name), name)
            let args = try XCTUnwrap(entry["args"]?.object, name)
            XCTAssertEqual(args.mapValues { $0.string ?? "?" }, Dictionary(uniqueKeysWithValues: sig.args.map { ($0.name, $0.spec) }), name)
            for spec in args.values { XCTAssertNotNil(IntentSignature.Arg(name: "x", spec: spec.string ?? ""), "\(name): unknown type \(spec)") }
            XCTAssertEqual(entry["timeout"]?.double, sig.timeout, name)
            XCTAssertNotNil(entry["does"]?.string, "\(name) says what it does")
        }
    }

    func testEveryIntentRoundTripsThroughItsNameAndArguments() throws {
        XCTAssertEqual(Set(Self.samples.map(\.name)), Set(IntentSignature.all.map(\.name)), "a sample of every intent")
        XCTAssertEqual(Self.samples.count, IntentSignature.all.count)
        for intent in Self.samples {
            let sig = try XCTUnwrap(IntentSignature.named(intent.name))
            XCTAssertEqual(sig.problems(with: intent.arguments), [], intent.name)
            XCTAssertEqual(try Intent(name: intent.name, arguments: intent.arguments), intent)
            // what callAsyncJavaScript receives survives a JSON trip (plain Foundation values only)
            let call = intent.callArguments
            XCTAssertEqual(call["name"] as? String, intent.name)
            let data = try JSONSerialization.data(withJSONObject: call)
            let back = try JSONText.parse(utf8: data)
            XCTAssertEqual(back["args"], .object(intent.arguments), intent.name)
        }
        // optional arguments are left out when unset
        XCTAssertEqual(Intent.coachSend(text: "hi", image: nil, usePending: nil, nonce: "n").arguments, ["text": "hi", "nonce": "n"])
        XCTAssertEqual(Intent.screensOff(screen: "coach", why: nil).arguments, ["screen": "coach"])
        XCTAssertEqual(Intent.screensOff(screen: "coach", why: "needs", draft: "half a thought").arguments,
                       ["screen": "coach", "why": "needs", "draft": "half a thought"])
        XCTAssertEqual(try Intent(name: "screens.off", arguments: ["screen": "tabs", "why": "policy"]), .screensOff(screen: "tabs", why: "policy", draft: nil))
        XCTAssertEqual(Intent.tabsSelect(tab: "log", seq: 1, again: nil).arguments, ["tab": "log", "seq": 1])
        XCTAssertEqual(Intent.settingsAct(id: "data.export", value: nil).arguments, ["id": "data.export"])
        XCTAssertEqual(Intent.settingsAct(id: "name.first", value: "").arguments, ["id": "name.first", "value": ""], "an emptied field is a value")
        XCTAssertEqual(Intent.settingsPage(path: []).arguments, ["path": []], "back on the list")
        XCTAssertEqual(Intent.progressAct(id: "delete:run:17", value: nil).arguments, ["id": "delete:run:17"])
        XCTAssertEqual(Intent.progressAct(id: "goal.bench", value: "").arguments, ["id": "goal.bench", "value": ""], "an emptied goal is a value")
        XCTAssertEqual(Intent.progressOpen(id: "edit:run:17", args: nil).arguments, ["id": "edit:run:17"])
        XCTAssertEqual(Intent.logAt(place: "run", day: nil, path: nil, form: nil).arguments, ["place": "run"])
        XCTAssertEqual(Intent.logRead(what: "page", key: "else", fields: nil, text: nil).arguments, ["what": "page", "key": "else"])
        XCTAssertEqual(Intent.logSave(key: "weight", fields: [:], nonce: "n").arguments, ["key": "weight", "fields": [:], "nonce": "n"])
        // a number nobody touched is left out, never sent as what stood on the glass
        XCTAssertEqual(Intent.workoutSet(id: "log", lift: "Plank", set: 0, seen: nil, load: nil, count: nil, value: nil, nonce: "n").arguments,
                       ["id": "log", "lift": "Plank", "set": 0, "nonce": "n"])
        XCTAssertEqual(Intent.workoutSet(id: "numbers", lift: "Bench Press", set: 2, seen: nil, load: "", count: nil, value: nil, nonce: nil).arguments,
                       ["id": "numbers", "lift": "Bench Press", "set": 2, "load": ""], "an emptied field is a value")
        XCTAssertThrowsError(try Intent(name: "workout.set", arguments: ["id": "log", "lift": "Plank"])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("set")) }
        XCTAssertThrowsError(try Intent(name: "workout.set", arguments: ["id": "log", "lift": "Plank", "set": "0"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("set")) }
        XCTAssertThrowsError(try Intent(name: "workout.at", arguments: [:])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("size")) }
        XCTAssertEqual(Intent.callSource, "return await window.FPScreens.call(name, args);")
    }

    func testParseErrors() {
        XCTAssertThrowsError(try Intent(name: "coach.dance", arguments: [:])) { XCTAssertEqual($0 as? Intent.ParseError, .unknownName("coach.dance")) }
        XCTAssertThrowsError(try Intent(name: "coach.keep", arguments: [:])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("id")) }
        XCTAssertThrowsError(try Intent(name: "confirm", arguments: ["id": "c", "yes": "yes"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("yes")) }
        XCTAssertThrowsError(try Intent(name: "coach.send", arguments: ["text": "x", "nonce": "n", "image": "data:"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("image")) }
        XCTAssertEqual(try Intent(name: "coach.send", arguments: ["text": "x", "nonce": "n", "image": nil, "usePending": nil]),
                       .coachSend(text: "x", image: nil, usePending: nil, nonce: "n"))
        // build 61's: setKey only with its secret (never under another name), ints that are whole numbers
        XCTAssertThrowsError(try Intent(name: "coachHome.setKey", arguments: [:])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("secret")) }
        XCTAssertThrowsError(try Intent(name: "coachHome.setKey", arguments: ["key": "sk-ant-test-x"])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("secret")) }
        XCTAssertThrowsError(try Intent(name: "tabs.select", arguments: ["tab": "log"])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("seq")) }
        XCTAssertThrowsError(try Intent(name: "tabs.select", arguments: ["tab": "log", "seq": 1.5])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("seq")) }
        XCTAssertThrowsError(try Intent(name: "tabs.select", arguments: ["tab": "log", "seq": 1, "again": "yes"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("again")) }
        XCTAssertThrowsError(try Intent(name: "tabs.bar", arguments: ["h": 83, "safe": 34])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("rev")) }
        XCTAssertEqual(IntentSignature.named("coachHome.setKey")!.problems(with: ["key": "sk-ant-test-x"]),
                       ["coachHome.setKey: missing secret", "coachHome.setKey: extra key"])
        // build 65's: a path of texts only, a value of text only
        XCTAssertThrowsError(try Intent(name: "settings.page", arguments: [:])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("path")) }
        XCTAssertThrowsError(try Intent(name: "settings.page", arguments: ["path": "schedule"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("path")) }
        XCTAssertThrowsError(try Intent(name: "settings.page", arguments: ["path": ["schedule", 3]])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("path")) }
        XCTAssertThrowsError(try Intent(name: "settings.act", arguments: ["id": "workout.reminder", "value": true])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("value")) }
        XCTAssertThrowsError(try Intent(name: "settings.setKey", arguments: ["key": "sk-ant-test-x"])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("secret")) }
        // build 66's: open's args hold texts only
        XCTAssertThrowsError(try Intent(name: "progress.open", arguments: ["id": "compare", "args": ["a": 1734]])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("args")) }
        XCTAssertThrowsError(try Intent(name: "progress.open", arguments: ["id": "compare", "args": "a"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("args")) }
        XCTAssertThrowsError(try Intent(name: "progress.read", arguments: ["what": "day"])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("key")) }
        XCTAssertThrowsError(try Intent(name: "progress.act", arguments: ["id": "week", "value": 5])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("value")) }
        // build 67's: a path of texts, a form's fields as texts or rows of texts
        XCTAssertThrowsError(try Intent(name: "log.at", arguments: [:])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("place")) }
        XCTAssertThrowsError(try Intent(name: "log.at", arguments: ["place": "run", "path": "week"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("path")) }
        XCTAssertThrowsError(try Intent(name: "log.save", arguments: ["key": "run", "nonce": "n"])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("fields")) }
        XCTAssertThrowsError(try Intent(name: "log.save", arguments: ["key": "run", "fields": ["km"], "nonce": "n"])) { XCTAssertEqual($0 as? Intent.ParseError, .wrongType("fields")) }
        XCTAssertThrowsError(try Intent(name: "log.save", arguments: ["key": "run", "fields": [:]])) { XCTAssertEqual($0 as? Intent.ParseError, .missing("nonce")) }
        XCTAssertEqual(IntentSignature.named("log.save")!.problems(with: ["key": "run", "fields": "km", "nonce": "n"]), ["log.save: fields is not {field}"])
        let moves: JSONValue = .array([["name": "Row", "reps": "8", "load": ""]])
        XCTAssertEqual(IntentSignature.named("log.save")!.problems(with: ["key": "workout", "fields": ["name": "Gym", "moves": moves], "nonce": "n"]), [])
        XCTAssertEqual(IntentSignature.named("log.save")!.problems(with: ["key": "run", "fields": ["km": 5], "nonce": "n"]), ["log.save: fields is not {field}"], "a figure goes as it was typed")
        let sig = IntentSignature.named("coach.action")!
        XCTAssertEqual(sig.problems(with: ["id": 3, "extra": true]), ["coach.action: id is not string", "coach.action: missing text", "coach.action: extra extra"])
    }

    func testTimeoutsScreensAndNonces() {
        XCTAssertEqual(Intent.coachSnapshot.timeout, 5)
        XCTAssertEqual(Intent.ping.timeout, 2)
        XCTAssertEqual(Intent.coachStop.timeout, 2)
        XCTAssertEqual(Intent.coachUndo(id: "m").screen, "coach")
        XCTAssertNil(Intent.confirm(id: "c", yes: false).screen)
        XCTAssertNil(Intent.ping.screen)
        // attribution by prefix (contract 4.4): "coachHome." does not start with "coach."
        XCTAssertEqual(Intent.coachSend(text: "x", image: nil, usePending: nil, nonce: "n").screen, "coach")
        XCTAssertEqual(Intent.coachHomeOpenChat.screen, "coachHome")
        XCTAssertEqual(Intent.coachHomeSetKey(secret: "s").screen, "coachHome")
        XCTAssertEqual(Intent.tabsSelect(tab: "log", seq: 1, again: nil).screen, "tabs")
        XCTAssertEqual(Intent.tabsBar(BarMetrics(h: 49, safe: 0, rev: 1)).screen, "tabs")
        for i in Self.samples.dropLast(23).suffix(6) { XCTAssertEqual(i.screen, "settings", "\(i.name) counts for settings alone") }
        for i in Self.samples.dropLast(18).suffix(5) { XCTAssertEqual(i.screen, "progress", "\(i.name) counts for progress alone") }
        for i in Self.samples.dropLast(11).suffix(7) { XCTAssertEqual(i.screen, "log", "\(i.name) counts for the log alone") }
        for i in Self.samples.dropLast(4).suffix(7) { XCTAssertEqual(i.screen, "workout", "\(i.name) counts for the workout alone") }
        for i in Self.samples.suffix(4) { XCTAssertEqual(i.screen, "programme", "\(i.name) counts for the programme alone, never for the tab it stands in") }
        // the one intent that takes as long as the Coach does; every other waits its turn
        for i in Self.samples { XCTAssertFalse(i.waits, i.name) }
        let fill = Intent.logRead(what: "fill", key: "activity:CrossFit", fields: nil, text: "Fran in 6:40")
        XCTAssertTrue(fill.waits)
        XCTAssertEqual(fill.timeout, 40, "the page gives up after 35 s and says so")
        XCTAssertNil(Intent.shellCovered(on: true).screen)
        XCTAssertNil(Intent.screensOff(screen: "coach", why: nil).screen)
        XCTAssertNil(Intent.screensOff(screen: "tabs", why: "policy").screen)
        XCTAssertNil(Intent.toastUndo(id: "t").screen)
        XCTAssertEqual(Intent.coachHomeSnapshot.timeout, 5)
        XCTAssertEqual(Intent.coachHomeSetKey(secret: "s").timeout, 2)
        let a = Intent.nonce(), b = Intent.nonce()
        XCTAssertNotEqual(a, b)
        XCTAssertTrue(a.hasPrefix("n"))
        XCTAssertEqual(a.count, 17)
    }

    func testOutcomesTellTheBridgeFromThePage() {
        XCTAssertEqual(IntentOutcome.classify(result: ["ok": true, "v": 1], error: nil), .done(IntentReply(json: ["ok": true, "v": 1])))
        XCTAssertEqual(IntentOutcome.classify(result: ["ok": false, "error": "stale"], error: nil), .refused("stale"))
        XCTAssertEqual(IntentOutcome.classify(result: ["ok": false, "error": "busy"], error: nil), .refused("busy"))
        XCTAssertEqual(IntentOutcome.classify(result: ["ok": false], error: nil), .refused(""))
        XCTAssertEqual(IntentOutcome.classify(result: ["ok": false, "error": "unknown-intent"], error: nil), .failed(.page("unknown-intent")))
        XCTAssertEqual(IntentOutcome.classify(result: ["ok": false, "error": "exception"], error: nil), .failed(.page("exception")))
        XCTAssertEqual(IntentOutcome.classify(result: ["v": 1], error: nil), .failed(.malformedReply("no ok")))
        XCTAssertEqual(IntentOutcome.classify(result: "ok", error: nil), .failed(.malformedReply("String")))
        XCTAssertEqual(IntentOutcome.classify(result: nil, error: nil), .failed(.malformedReply("nothing")))
        XCTAssertEqual(IntentOutcome.classify(result: nil, error: nil, timedOut: true), .failed(.timeout))
        let js = NSError(domain: "WKErrorDomain", code: 4, userInfo: [NSLocalizedDescriptionKey: "A JavaScript exception occurred"])
        XCTAssertEqual(IntentOutcome.classify(result: nil, error: js), .failed(.javascript("A JavaScript exception occurred")))
        XCTAssertTrue(IntentOutcome.failed(.timeout).countsAsFailure)
        XCTAssertFalse(IntentOutcome.refused("stale").countsAsFailure)
        XCTAssertFalse(IntentOutcome.done(IntentReply(json: ["ok": true])).countsAsFailure)
    }

    /// Contract 5 K4: the key never prints. With a canary as the secret, no 6-character piece of it shows in the printed
    /// forms, string interpolation, `dump`, or a failing XCTAssertEqual's message.
    func testTheSecretIsNeverPrinted() {
        assertNeverPrinted("coachHome.setKey", "secret") { .coachHomeSetKey(secret: $0) }
        // another intent prints its arguments as they are
        XCTAssertEqual(Intent.coachKeep(id: "m14").description, #"coach.keep {"id":"m14"}"#)
        XCTAssertEqual(Intent.ping.description, "ping")
    }

    /// Settings' two (build 65): the key, and the text of the file to import, which is a whole backup.
    func testSettingsKeyAndImportAreNeverPrinted() {
        assertNeverPrinted("settings.setKey", "secret") { .settingsSetKey(secret: $0) }
        assertNeverPrinted("settings.restore", "text") { .settingsRestore(text: $0) }
        XCTAssertEqual(Intent.settingsRestore(text: "{}").description, #"settings.restore {"text":"•••"}"#)
        XCTAssertEqual(Intent.settingsAct(id: "workout.weight", value: "kg").description, #"settings.act {"id":"workout.weight","value":"kg"}"#)
        // `text` is held back for the import alone
        XCTAssertEqual(Intent.coachAction(id: "m1", text: "Swap it").description, #"coach.action {"id":"m1","text":"Swap it"}"#)
    }

    /// What is typed in a form (build 67): its fields, and the words the Coach is to read.
    func testTheFormsWordsAreNeverPrinted() {
        assertNeverPrinted("log.read", "text") { .logRead(what: "fill", key: "activity:CrossFit", fields: nil, text: $0) }
        let save = Intent.logSave(key: "run", fields: ["notes": "knee again"], nonce: "n1")
        XCTAssertEqual(save.description, #"log.save {"fields":"•••","key":"run","nonce":"n1"}"#)
        // what is typed about a lift, too: its load, its name in a search
        assertNeverPrinted("programme.read", "text") { .programmeRead(what: "choose", key: "add:3/Push", fields: nil, text: $0) }
        XCTAssertEqual(Intent.programmeAct(id: "add:3/Push", value: "Dips", fields: ["load": "45"], nonce: "n1").description,
                       #"programme.act {"fields":"•••","id":"add:3/Push","nonce":"n1","value":"Dips"}"#)
        XCTAssertEqual(save.arguments["fields"], ["notes": "knee again"])
    }

    /// An intent built on a canary prints no 6-character piece of it, in any printed form, and hands it to the page whole.
    private func assertNeverPrinted(_ name: String, _ argument: String, _ make: (String) -> Intent) {
        let letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
        let canary = "sk-ant-test-" + String((0..<24).map { _ in letters.randomElement()! })
        let intent = make(canary)
        func pieces(_ s: String) -> [String] {
            let c = Array(s)
            return (0...(c.count - 6)).map { String(c[$0..<$0 + 6]) }
        }
        let secretPart = String(canary.dropFirst("sk-ant-test-".count))
        func leaks(_ text: String) -> [String] { pieces(secretPart).filter { text.contains($0) } }
        var dumped = ""
        dump(intent, to: &dumped)
        let printed = [intent.description, intent.debugDescription, "\(intent)", String(describing: intent), String(reflecting: intent), dumped,
                       "\([intent])", "\(Optional(intent) as Any)"]
        for p in printed { XCTAssertEqual(leaks(p), [], p) }
        XCTAssertTrue(intent.description.contains("•••"), intent.description)
        XCTAssertTrue(intent.description.hasPrefix(name), intent.description)
        XCTAssertEqual(intent.arguments[argument], .string(canary), "the page still receives it whole")
        // a failing assertion built from it
        var messages: [String] = []
        let options = XCTExpectedFailure.Options()
        options.issueMatcher = { issue in
            messages.append(issue.compactDescription + " " + (issue.detailedDescription ?? ""))
            return true
        }
        XCTExpectFailure("an assertion comparing two keys fails on purpose", options: options) {
            XCTAssertEqual(intent, make(canary + "x"))
        }
        XCTAssertEqual(messages.count, 1)
        for m in messages {
            XCTAssertEqual(leaks(m), [], m)
            XCTAssertTrue(m.contains("•••"), m)
        }
    }
}
