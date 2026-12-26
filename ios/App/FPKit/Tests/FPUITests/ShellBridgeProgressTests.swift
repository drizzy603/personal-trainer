#if os(iOS)
import Foundation
import UIKit
import WebKit
import XCTest
import FPCore
@testable import FPUI

/// The native Progress tab through ShellBridge (build 66), beside native Settings, on TabBridgeCase's window and stand-in
/// page. What a native tab does in the shell is ShellBridgeSettingsTests' to hold; here is that Progress is one, that each
/// of the two stands and falls on its own, and what is Progress' alone: the pages behind it, read from the page.
@available(iOS 26.0, *)
@MainActor
final class ShellBridgeProgressTests: TabBridgeCase {
    nonisolated private static let names = all + ["progress"]

    private func bridge() -> ShellBridge { makeBridge(binary: ["coach", "coachHome", "progress", "settings", "tabs"], shell: "66") }

    private func progress(_ s: Scene) throws -> ProgressHost { try XCTUnwrap(s.bridge.binding?.progress) }

    private func modelJSON(boot: String = "b1", rev: Int, route: JSONValue? = nil) -> String {
        ProgressStoreTests.json(rev: rev, boot: boot) { if let route { $0["route"] = route } }.jsonText
    }

    private func push(_ s: Scene, boot: String = "b1", rev: Int, json: String? = nil, route: JSONValue? = nil) throws {
        try say(s, "model", ["screen": "progress", "rev": rev, "json": json ?? modelJSON(boot: boot, rev: rev, route: route)])
    }

    /// A scene whose Progress is native, `tab` selected, the page's record empty.
    private func native(_ tab: String = "progress") async throws -> Scene {
        let s = try await scene(first: tab, hello: Self.names, bridge: bridge())
        try push(s, rev: 1)
        try say(s, "present", ["screen": "progress"])
        XCTAssertEqual(s.root.mode(of: "progress"), .native)
        try await idle(s)
        await forget(s)
        return s
    }

    private func deck(_ s: Scene) throws -> ProgressDeck { try XCTUnwrap(s.root.native["progress"]?.slot.content as? ProgressDeck) }

    private var marker: String? {
        (try? String(contentsOf: base.appendingPathComponent("presenting.progress.marker"), encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: The piece

    /// The flag offers it with the block kinds this binary draws; a page from before it gets build 65's answer and keeps its
    /// own Progress, native Settings as there.
    func test01ThisBinaryOffersProgressAndAPageThatDoesNotNameItKeepsItsOwn() async throws {
        let s = try await scene(first: "progress", hello: nil, bridge: bridge())
        XCTAssertEqual(s.installed, ShellInstall(screens: ["coach", "coachHome", "progress", "settings", "tabs"], tabsRoot: true))
        let h = try await hello(s)
        XCTAssertEqual(h["screens"] as? [String], ["coach", "coachHome", "settings", "tabs"])
        try push(s, rev: 1)
        XCTAssertEqual(refusal(s, "present", ["screen": "progress"]), "off: progress is not on for this document")
        assertSees(s, list: false, bar: true, "the page's own Progress")
        let row = try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["progress"] as? [String: Any])
        XCTAssertEqual(row["on"] as? Bool, true)
        XCTAssertEqual(row["live"] as? Bool, false, "this document does not have it")
        let n = try await scene(hello: nil, bridge: bridge())
        let named = try await hello(n, Self.names)
        XCTAssertEqual(named["screens"] as? [String], ["coach", "coachHome", "progress", "settings", "tabs"])
        XCTAssertEqual(Set(named.keys), Set(h.keys), "the reply gains nothing but the name")
    }

    func test02ItIsNativeOnceThePageSentAModelAndThePagesAgainAtADismiss() async throws {
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        XCTAssertEqual(refusal(s, "present", ["screen": "progress"]), "no-model: no progress model to open on")
        assertSees(s, list: false, bar: true, "refused")
        try push(s, rev: 1)
        try say(s, "present", ["screen": "progress"])
        assertSees(s, list: true, bar: true, "native")
        XCTAssertTrue(s.clear)
        XCTAssertEqual(marker, CrashMarker(piece: .screen("progress"), pageBuild: "P1", shellBuild: "66").line)
        XCTAssertEqual(s.root.mode(of: "settings"), .web, "the other tab's own")
        try say(s, "dismiss", ["screen": "progress"])
        assertSees(s, list: false, bar: true, "the page's again")
        XCTAssertNil(marker)
        try await expect("the page's own ground back") { s.ownGround }
    }

    /// Three models that do not read, or the policy file: Progress is the page's, and Settings stays native.
    func test03ItsTripLeavesSettingsNative() async throws { try await turnsOff("models") }
    func test03ItsPolicyLeavesSettingsNative() async throws { try await turnsOff("policy") }

    private func turnsOff(_ how: String) async throws {
        var off = false
        let b = bridge()
        b.environment.policy = { Policy(screens: off ? ["progress": .off] : [:]) }
        let s = try await scene(first: "progress", hello: Self.names, bridge: b)
        try push(s, rev: 1)
        try say(s, "model", ["screen": "settings", "rev": 1, "json": #"{"v":1,"rev":1,"boot":"b1","room":"heavyweight","title":"Settings","sections":[]}"#])
        for id in ["progress", "settings"] { try say(s, "present", ["screen": id]) }
        try await idle(s)
        await forget(s)
        if how == "models" {
            for rev in 2...4 { try push(s, rev: rev, json: "{\"v\":9}") }
        } else {
            off = true
            b.policyChanged(screens: ["progress"])
        }
        XCTAssertEqual(s.root.mode(of: "progress"), .web, how)
        XCTAssertEqual(s.root.mode(of: "settings"), .native, how)
        XCTAssertNil(s.root.fellBack, how)
        assertSees(s, list: false, bar: true, how)
        try await idle(s)
        let h = await heard(s, ["screens.off"])
        XCTAssertEqual(h, ["screens.off progress \(how == "models" ? "failures" : "withdrawn")"])
    }

    /// A death while it covered the page turns Progress off for the pair, Settings not, and Try again gives it back.
    func test04AMarkerLeftBehindTurnsItOffAloneAndResetClearsIt() async throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try Data((CrashMarker(piece: .screen("progress"), pageBuild: "P1", shellBuild: "66").line + "\n").utf8)
            .write(to: base.appendingPathComponent("presenting.progress.marker"))
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        XCTAssertEqual(s.installed.screens, ["coach", "coachHome", "settings", "tabs"], "only it")
        func row() throws -> [String: Any] {
            try XCTUnwrap((try say(s, "status", [:])["screens"] as? [String: Any])?["progress"] as? [String: Any])
        }
        XCTAssertEqual(try row()["off"] as? String, "crash")
        try say(s, "reset", ["screen": "progress"])
        XCTAssertEqual(try row()["on"] as? Bool, true)
        try await reload(s)
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["screens"] as? [String], ["coach", "coachHome", "progress", "settings", "tabs"])
    }

    // MARK: What the shell tells it

    func test05TheMarkerAndTheStoreFollowTheTabTheVisitAndTheApp() async throws {
        let s = try await native("log")
        let host = try progress(s)
        host.told = []
        XCTAssertNil(marker, "on Log")
        tap(s, "progress")
        XCTAssertNotNil(marker)
        tap(s, "progress")
        XCTAssertEqual(host.told, ["retap"])
        try say(s, "sheets", ["open": true])
        XCTAssertTrue(host.store.visiting)
        XCTAssertNil(marker, "in a visit the page is what is on screen")
        try say(s, "sheets", ["open": false])
        XCTAssertNotNil(marker)
        s.inUse = false
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertNil(marker, "the app is not in use")
        s.inUse = true
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertNotNil(marker)
        tap(s, "settings")
        XCTAssertNil(marker)
        XCTAssertEqual(host.told, ["retap", "visit on", "visit off", "left"])
    }

    func test06AReloadKeepsItAndTheNextDocumentTakesItOver() async throws {
        let s = try await native()
        let host = try progress(s)
        s.webView.reload()
        try await expect("the next document") { host.told.contains("gone keep") }
        assertSees(s, list: true, bar: true, "between two documents")
        XCTAssertEqual(host.store.model?.boot, "b1", "it stays drawn")
        try await pageUp(s)
        let json = modelJSON(boot: "b2", rev: 1)
        _ = await js(s, "window.__json['progress.snapshot'] = \(String(decoding: try JSONSerialization.data(withJSONObject: [json]), as: UTF8.self))[0]; 0")
        let r = try await hello(s, Self.names, boot: "b2")
        XCTAssertEqual(r["up"] as? [String], ["progress"])
        try await expect("the new document's model") { host.store.model?.boot == "b2" && host.told.last == "linked" }
        assertSees(s, list: true, bar: true, "taken over")
    }

    func test07TheTeardownFreesTheStackAndTheStore() async throws {
        weak var content: UIViewController?
        weak var store: ProgressStore?
        do {
            let s = try await native()
            content = s.root.native["progress"]?.slot.content
            store = try progress(s).store
            XCTAssertNotNil(content)
            s.bridge.sceneDisconnected(webView: s.webView)
            XCTAssertNil(marker)
            s.window.isHidden = true
            s.window.rootViewController = nil
            s.root = nil
            scenes = []
        }
        try await expect("the stack and the store freed", within: 10) { content == nil && store == nil }
    }

    // MARK: The pages behind it

    private func answers(_ s: Scene, _ name: String) async throws {
        let file = try ProgressViewTests.json(name).jsonText
        _ = await js(s, """
            (function () {
              var call = window.FPScreens.call, page = \(file);
              window.FPScreens.call = function (name, args) {
                var plain = call.call(window.FPScreens, name, args);
                return name === 'progress.read' && plain && typeof plain.then === 'function' && !window.__no ? plain.then(function (r) {
                  return r && r.ok ? page : r; }) : plain;
              };
            })(); 0
            """)
    }

    /// The whole way: a press asks the page over the link, its answer comes up in the stack, the tab goes back, and no
    /// record of the link holds the lift's name.
    func test08APageIsReadFromThePageAndComesUpInTheStack() async throws {
        let s = try await native()
        let host = try progress(s)
        try await answers(s, "page-lift")
        let key = "lift:Bench Press"
        host.store.press(.page(key), on: nil)
        try await expect("the page read") { host.store.opened(key)?.page != nil }
        let nav = try deck(s).nav
        try await expect("on the stack") { nav.viewControllers.count == 2 && nav.transitionCoordinator == nil }
        XCTAssertEqual((nav.topViewController as? any TabScreen)?.titleLabel.text, "Bench Press")
        let h = await heard(s, ["progress.read"])
        XCTAssertEqual(h.count, 1)
        let record = try XCTUnwrap(s.bridge.binding?.pageLink.records.last { $0.name == "progress.read" })
        XCTAssertEqual(record.key, "lift", "its kind, never the owner's words after it")
        try push(s, rev: 2)
        try await expect("read again at the new model") { await self.heard(s, ["progress.read"]).count == 2 }
        tap(s, "progress")
        try await expect("back at the main screen") { nav.viewControllers.count == 1 }
        XCTAssertEqual(host.store.path, [])
    }

    func test09APageRefusedDoesNotComeUpAndALostTabTakesTheOneOnItsWay() async throws {
        let s = try await native()
        let host = try progress(s)
        host.store.pushSeconds = 60
        await how(s, "progress.read", "refuse:stale")
        host.store.press(.page("lift:Gone"), on: nil)
        try await expect("said") { host.store.toasts == ["Could not open it"] }
        XCTAssertEqual(host.store.path, [])
        host.store.pushSeconds = 0.05
        await how(s, "progress.read", "never")
        host.store.press(.page("goals"), on: nil)
        tap(s, "log")
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(host.store.path, [], "nothing comes up behind the owner's back")
    }

    /// A route in the model that comes before `present`: the page answers no read until it has asked for the native screen.
    func test10APlaceInTheFirstModelIsReadOnceItIsNative() async throws {
        let s = try await scene(first: "progress", hello: Self.names, bridge: bridge())
        try await answers(s, "page-goals")
        try push(s, rev: 1, route: ProgressStoreTests.route(["goals"], n: 1))
        try await idle(s)
        let before = await heard(s, ["progress.read"])
        XCTAssertEqual(before, [])
        try say(s, "present", ["screen": "progress"])
        let host = try progress(s)
        try await expect("the place") { host.store.opened("goals")?.page != nil }
        XCTAssertEqual(host.store.path, ["goals"])
        try say(s, "dismiss", ["screen": "progress"])
        try push(s, rev: 2)
        try await idle(s)
        let after = await heard(s, ["progress.read"])
        XCTAssertEqual(after.count, 1, "the page's own again: it is asked nothing")
    }

    // MARK: The day's card

    private func hit(_ s: Scene, y: CGFloat = 400) -> UIView? { s.root.view.hitTest(CGPoint(x: 195, y: y), with: nil) }

    /// A day comes up over the list with the bar down, one of the page's editors comes over it and goes back to it, the day is
    /// read again then, and when it goes nothing behind it takes a touch for a moment.
    func test11ADayIsACardOverTheListAndAnEditorComesOverIt() async throws {
        let s = try await native()
        let host = try progress(s), deck = try deck(s), day = "day:2026-12-17"
        try await answers(s, "page-day")
        s.root.rest = 0.5
        assertSees(s, list: true, bar: true, "the list")
        XCTAssertTrue(deck.layer.view.isHidden, "nothing over the list until a day is open")
        host.store.press(.page(day), on: nil)
        try await expect("the card") { host.store.card?.page != nil }
        XCTAssertEqual(host.store.path, [])
        XCTAssertFalse(deck.layer.view.isHidden)
        XCTAssertTrue(s.root.isTabBarHidden)
        XCTAssertTrue(hit(s) is RestView)
        try await expect("the card's touch") { self.hit(s)?.isDescendant(of: deck.layer.view) == true }
        XCTAssertTrue(hit(s, y: 100)?.isDescendant(of: deck.layer.view) == true, "and the dimmed list is the card's")
        XCTAssertTrue(deck.front === deck.layer.view)
        await forget(s)
        try say(s, "sheets", ["open": true])
        assertSees(s, list: false, bar: false, "the editor over it")
        try say(s, "sheets", ["open": false])
        XCTAssertTrue(s.root.isTabBarHidden, "the card is still up")
        XCTAssertTrue(s.webView.isHidden)
        try await expect("read again") { await self.heard(s, ["progress.read"]) == ["progress.read"] }
        host.store.closeCard()
        XCTAssertFalse(s.root.isTabBarHidden)
        XCTAssertTrue(hit(s) is RestView, "the second of two quick taps on the cross")
        XCTAssertTrue(s.root.view.hitTest(CGPoint(x: 150, y: s.root.view.bounds.maxY - 50), with: nil) is RestView, "nor the bar")
        try await expect("the list's again") { deck.layer.view.isHidden && self.hit(s)?.isDescendant(of: deck.nav.view) == true }
        host.store.press(.page(day), on: nil)
        try await expect("up again") { host.store.card != nil }
        tap(s, "log")
        XCTAssertNil(host.store.card, "it goes with its tab")
        assertSees(s, list: false, bar: true, "Log")
    }

    /// A day is drawn before the bar's own section begins, at the first card, at a later one and while the bar still fades in
    /// after the last: a death in there is Progress' alone at the next launch, and the bar, the Coach and Settings stay
    /// native.
    func test14ADeathWhileADayIsDrawnTurnsOnlyProgressOff() async throws {
        let s = try await native()
        let host = try progress(s), deck = try deck(s), day = "day:2026-12-17", fm = FileManager.default
        try await answers(s, "page-day")
        func scroll(_ v: UIView) -> UIScrollView? { (v as? UIScrollView) ?? v.subviews.lazy.compactMap(scroll).first }
        /// The card's height on the glass: nil before it is drawn.
        func drawn() -> CGFloat? { scroll(deck.layer.view).map { $0.bounds.height } }
        let plain = s.root.hooks.section
        var seen: [(on: Bool, height: CGFloat?)] = []
        s.root.hooks.section = { seen.append(($0, drawn())); plain($0) }
        defer { s.root.hooks.section = plain }
        for round in ["the first", "a later one"] {
            seen = []
            host.store.press(.page(day), on: nil)
            try await expect("the card") { host.store.card?.page != nil }
            // a bar still fading in after the last card ends its own section first
            seen = Array(seen.drop { !$0.on })
            XCTAssertEqual(seen.map(\.on), [true, false], round)
            XCTAssertGreaterThan(seen.first?.height ?? 0, 100, "\(round): drawn before the bar's section")
            XCTAssertEqual(seen.first?.height, seen.last?.height, "\(round): and not again in it")
            XCTAssertNotNil(marker, "Progress' own")
            host.store.closeCard()
            try await expect("out of the way") { drawn() == nil && deck.layer.view.isHidden }
        }
        // the folder as a death in the drawing leaves it
        let then = base.appendingPathExtension("then"), now = base
        defer { base = now; try? fm.removeItem(at: then) }
        s.root.hooks.section = { on in
            if on, drawn() == nil { try? plain(on); try? fm.copyItem(at: now!, to: then) } else { if on { try? fm.copyItem(at: now!, to: then) }; plain(on) }
        }
        host.store.press(.page(day), on: nil)
        try await expect("the folder kept") { fm.fileExists(atPath: then.path) }
        base = then
        let next = try await scene(first: "progress", hello: nil, bridge: bridge())
        XCTAssertTrue(next.installed.tabsRoot)
        XCTAssertEqual(next.installed.screens, ["coach", "coachHome", "settings", "tabs"])
    }

    /// The app left while a picture is drawn, for longer than one is waited for: the sheet comes up once it is back.
    func test15APictureAskedForBeforeTheAppWasLeft() async throws {
        let s = try await native()
        let host = try progress(s)
        var shared: [String] = []
        host.store.hooks.share = { _, name in shared.append(name) }
        host.store.drawSeconds = 0.3
        _ = await js(s, """
            (function () {
              var call = window.FPScreens.call;
              window.FPScreens.call = function (name, args) {
                var plain = call.call(window.FPScreens, name, args);
                return name === 'progress.read' && args.what === 'picture' ? {ok: true, png: 'AQID', name: 'a.png'} : plain;
              };
            })(); 0
            """)
        host.store.press(.share(what: .month, key: "2026-12"), on: nil)
        try await expect("asked for") { await self.heard(s, ["progress.share"]).count == 1 }
        try await idle(s)
        host.appActive(false)
        host.appLeft()
        try await Task.sleep(nanoseconds: 500_000_000)
        try push(s, rev: 2, json: ProgressStoreTests.json(rev: 2) { $0["picture"] = .object(["what": "month", "key": "2026-12", "state": "ready"]) }.jsonText)
        XCTAssertEqual(shared, [])
        host.appActive(true)
        try await expect("the picture") { shared == ["a.png"] }
    }

    /// The button that leads into another tab: the funnel's own way there, and for a moment nothing on that tab takes a touch.
    func test12AButtonThatLeadsToAnotherTab() async throws {
        let s = try await native()
        s.root.rest = 0.3
        try progress(s).store.press(.tab("log"), on: nil)
        XCTAssertEqual(s.root.selected, "log")
        XCTAssertTrue(hit(s) is RestView)
        try await expect("the page is told") { await self.heard(s, ["tabs.select"]) == ["tabs.select log"] }
        try await expect("Log's touch") { self.hit(s)?.isDescendant(of: s.webView) == true }
    }

    /// A picture goes to the iPhone's share sheet as a file under the page's name, and the file goes with the sheet.
    func test13APictureGoesToTheShareSheetUnderThePagesName() async throws {
        let s = try await native()
        let host = try progress(s), deck = try deck(s)
        let png = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
        _ = await js(s, """
            (function () {
              var call = window.FPScreens.call;
              window.FPScreens.call = function (name, args) {
                var plain = call.call(window.FPScreens, name, args);
                return name === 'progress.read' && args.what === 'picture' ? {ok: true, png: '\(png.base64EncodedString())', name: 'a/b.png'} : plain;
              };
            })(); 0
            """)
        host.store.press(.share(what: .month, key: "2026-12"), on: nil)
        try await expect("asked for") { await self.heard(s, ["progress.share"]).count == 1 }
        try await idle(s)
        try push(s, rev: 2, json: ProgressStoreTests.json(rev: 2) { $0["picture"] = .object(["what": "month", "key": "2026-12", "state": "ready"]) }.jsonText)
        try await expect("the share sheet", within: 20) { deck.presentedViewController is UIActivityViewController }
        let shared = FileManager.default.temporaryDirectory
        func files() -> [String] {
            ((try? FileManager.default.contentsOfDirectory(atPath: shared.path)) ?? []).filter { $0.hasPrefix("share-") }
                .flatMap { (try? FileManager.default.contentsOfDirectory(atPath: shared.appendingPathComponent($0).path)) ?? [] }
        }
        XCTAssertEqual(files(), ["a-b.png"])
        let sheet = try XCTUnwrap(deck.presentedViewController as? UIActivityViewController)
        sheet.completionWithItemsHandler?(nil, false, nil, nil)
        XCTAssertEqual(files(), [])
        // no completion is waited for: with no app around the test, UIKit may keep the sheet's own way up for good
        deck.dismiss(animated: false)
        XCTAssertEqual(ProgressDeck.fileName(".."), "progress.png")
        XCTAssertEqual(ProgressDeck.fileName("../x:y.png").contains("/"), false)
    }
}
#endif
