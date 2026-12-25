#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The native Progress' stack in a window (build 66): pages of the store come and go as screens, titled from their row
/// until their answer, and a block the store is sent to ends under the bar. What the stack itself does with a swipe, a move
/// under way or VoiceOver is SettingsViewTests' to hold: it is the same class.
@available(iOS 26.0, *)
@MainActor
final class ProgressStackTests: XCTestCase {
    private var window: UIWindow!
    private var store: ProgressStore!
    private var deck: ProgressDeck!
    private var nav: ProgressNavigationController!
    private var owed: [(PageLink.Outcome) -> Void] = []

    override func setUp() async throws {
        try await super.setUp()
        try XCTSkipUnless(ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
                          "native Progress needs the tab root, iOS 26")
        FPFonts.register()
        owed = []
        store = ProgressStore()
        store.hooks.ask = { [unowned self] _, done in owed.append(done) }
        store.native(true)
        deck = ProgressDeck(store: store, room: Room(id: "heavyweight"), paper: true)
        nav = deck.nav
        store.hooks.raised = { [unowned self] in deck.raised($0) }
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = deck
        window.isHidden = false
        store.apply(ProgressStoreTests.model())
        settle()
    }

    override func tearDown() async throws {
        store?.tearDown()
        window?.isHidden = true
        window?.rootViewController = nil
        (window, store, nav, deck) = (nil, nil, nil, nil)
        try await super.tearDown()
    }

    private func settle(_ turns: Int = 5) {
        for _ in 0..<turns {
            window.layoutIfNeeded()
            nav.topViewController?.view.setNeedsLayout()
            nav.topViewController?.view.layoutIfNeeded()
            deck.layer.view.setNeedsLayout()
            deck.layer.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
    }

    private func wait(_ what: String, line: UInt = #line, _ ok: () -> Bool) {
        let end = Date().addingTimeInterval(10)
        while !ok(), Date() < end { settle(1) }
        XCTAssertTrue(ok(), what, line: line)
    }

    private var titles: [String?] { nav.viewControllers.map { ($0 as? any TabScreen)?.titleLabel.text } }
    private var still: Bool { nav.transitionCoordinator == nil }

    private func fixture(_ name: String) throws -> PageLink.Outcome {
        .answered(.done(IntentReply(json: try ProgressViewTests.json(name))))
    }

    func testAPageComesUpUnderItsRowsNameAndTheBackButtonTakesItAway() throws {
        XCTAssertEqual(titles, ["Progress"])
        store.pushSeconds = 0.02
        store.press(.page("pace"), on: nil)
        wait("up without its answer") { self.nav.viewControllers.count == 2 && self.still }
        XCTAssertEqual(titles.last, "Average pace")
        owed.removeFirst()(try fixture("page-pace"))
        let title = try ProgressPage(answer: ProgressViewTests.json("page-pace")).title
        XCTAssertEqual(titles.last, title, "its own name, in the bar at once")
        nav.popViewController(animated: true)
        wait("back") { self.store.path == [] && self.still && self.nav.viewControllers.count == 1 }
        settle()
        XCTAssertNil(store.opened("pace"))
    }

    /// In sight in the bar: as wide as its words, and nothing from it up to the bar hidden or faded out.
    private func seen(_ label: UILabel) -> Bool {
        let bar = nav.navigationBar
        guard label.isDescendant(of: bar), label.bounds.width > 0, label.bounds.width + 0.5 >= label.intrinsicContentSize.width else { return false }
        var view: UIView = label
        while view !== bar, let over = view.superview {
            if view.isHidden || view.alpha < 0.99 { return false }
            view = over
        }
        return bar.bounds.contains(label.convert(label.bounds, to: bar))
    }

    /// The week's button and a route name no row: such a page has no name until its answer. iOS 26 leaves a title of no size out
    /// of the bar, and the words that came with the answer were never seen.
    func testATitleThatComesWithTheAnswerIsSeenInTheBar() throws {
        store.pushSeconds = 0.02
        store.press(.page("week"), on: nil)
        wait("up without its answer") { self.nav.viewControllers.count == 2 && self.still }
        XCTAssertEqual(titles.last, "")
        settle(30)
        owed.removeFirst()(try fixture("page-week"))
        let label = try XCTUnwrap((nav.topViewController as? any TabScreen)?.titleLabel)
        XCTAssertEqual(label.text, try ProgressPage(answer: ProgressViewTests.json("page-week")).title)
        wait("in the bar") { self.seen(label) }
        // a route: nothing slides
        store.retap()
        wait("back") { self.nav.viewControllers.count == 1 && self.still }
        store.apply(ProgressStoreTests.model(rev: 2) { $0["route"] = ProgressStoreTests.route(["week"], n: 1) })
        wait("there without its answer") { self.nav.viewControllers.count == 2 && self.still }
        settle(30)
        owed.removeLast()(try fixture("page-week"))
        let again = try XCTUnwrap((nav.topViewController as? any TabScreen)?.titleLabel)
        wait("in the bar") { self.seen(again) }
    }

    /// The week stands beside the large title, under the empty bar: every point of it is the screen's own.
    func testTheBarTakesNoTouchOfTheWeeksButtonBesideTheTitle() throws {
        let screen = try XCTUnwrap(nav.topViewController?.view)
        func bar(_ x: CGFloat, _ y: CGFloat) -> Bool {
            let hit = window.hitTest(CGPoint(x: x, y: y), with: nil)
            return hit.map { !$0.isDescendant(of: screen) } ?? false
        }
        let under = nav.navigationBar.convert(nav.navigationBar.bounds, to: nil)
        XCTAssertGreaterThan(under.height, 40)
        nav.barLetsThrough = false
        nav.navigationBar.isUserInteractionEnabled = true
        XCTAssertTrue(bar(322, under.midY), "it does lie there")
        nav.barLetsThrough = true
        XCTAssertEqual(stride(from: under.minY + 1, to: under.maxY + 14, by: 6).filter { bar(322, $0) }, [], "the bar over the button")
        store.press(.page("pace"), on: nil)
        owed.removeFirst()(try fixture("page-pace"))
        wait("a page") { self.nav.viewControllers.count == 2 && self.still }
        settle()
        XCTAssertTrue(nav.navigationBar.isUserInteractionEnabled, "its back button")
        nav.popViewController(animated: true)
        wait("back") { self.nav.viewControllers.count == 1 && self.still }
        settle()
        XCTAssertFalse(bar(322, under.midY))
        (nav.topViewController as? TabScreenController<ProgressScreen>)?.rootView.titleGone(true)
        XCTAssertTrue(nav.navigationBar.isUserInteractionEnabled, "with the title in it the rows behind it take no touch")
    }

    // MARK: The card

    /// The card's scroll view, in the window.
    private var card: CGRect? {
        find(UIScrollView.self, in: deck.layer.view).map { $0.convert($0.bounds, to: nil) }
    }

    private func day(_ n: Int, _ lines: Int) -> PageLink.Outcome {
        let notes = (0..<lines).map { JSONValue.object(["kind": "note", "id": .string("n\($0)"), "text": "A line"]) }
        return .answered(.done(IntentReply(json: .object(["ok": true, "page": .object([
            "key": .string("day:2026-12-\(n)"), "title": "Day", "card": true, "prev": "day:2026-12-10", "next": "day:2026-12-12", "blocks": .array(notes)])]))))
    }

    /// As tall as the day, 7 points from the glass' edges, and at most 88 % of it; from a long day to a short one it keeps its
    /// height, so that the arrows stay under the finger.
    func testTheCardIsAsTallAsItsDayAndNeverMoreThanMostOfTheScreen() throws {
        XCTAssertTrue(deck.layer.view.isHidden)
        store.press(.page("day:2026-12-10"), on: nil)
        owed.removeFirst()(day(10, 4))
        wait("up") { (self.card?.height ?? 0) > 60 }
        settle(30)
        let small = try XCTUnwrap(card)
        XCTAssertEqual(small.maxY, 874 - 7, accuracy: 0.5)
        XCTAssertEqual(small.minX, 7, accuracy: 0.5)
        XCTAssertEqual(small.width, 402 - 14, accuracy: 0.5)
        XCTAssertLessThan(small.height, 220)
        store.press(.page("day:2026-12-11"), on: "day:2026-12-10")
        owed.removeFirst()(day(11, 80))
        settle(30)
        let tall = try XCTUnwrap(card)
        XCTAssertEqual(tall.maxY, 874 - 7, accuracy: 0.5)
        XCTAssertEqual(tall.minY - 71, 874 - 7 - (874 * 0.88).rounded(.down), accuracy: 2, "the head over it is 71 high")
        store.press(.page("day:2026-12-12"), on: "day:2026-12-11")
        owed.removeFirst()(day(12, 4))
        settle(30)
        XCTAssertEqual(store.card?.key, "day:2026-12-12")
        XCTAssertEqual(try XCTUnwrap(card).minY, tall.minY, accuracy: 1)
        // once it has gone, and while it is still on its way down
        for gone in [true, false] {
            store.closeCard()
            if gone { wait("out of the way") { self.deck.layer.view.isHidden } } else { settle(5) }
            store.press(.page("day:2026-12-10"), on: nil)
            owed.removeFirst()(day(10, 4))
            settle(30)
            XCTAssertEqual(try XCTUnwrap(card).height, small.height, accuracy: 1, "a card that comes up anew is its own height (gone: \(gone))")
            store.press(.page("day:2026-12-11"), on: "day:2026-12-10")
            owed.removeFirst()(day(11, 80))
            settle(30)
        }
    }

    /// As the card goes VoiceOver is sent to what was behind it, which it can reach only once the layer is no modal any more.
    func testVoiceOverCanReachTheListAsTheCardGoes() {
        var sent: [(modal: Bool, hidden: Bool)] = []
        deck.focusScreen = { [unowned self] _ in sent.append((deck.layer.view.accessibilityViewIsModal, deck.layer.view.accessibilityElementsHidden)) }
        for _ in 0..<2 {
            sent = []
            store.press(.page("day:2026-12-10"), on: nil)
            owed.removeFirst()(day(10, 4))
            XCTAssertEqual(sent.map(\.modal), [true])
            XCTAssertEqual(sent.map(\.hidden), [false])
            store.closeCard()
            XCTAssertEqual(sent.map(\.modal), [true, false], "while it slides away")
            XCTAssertEqual(sent.map(\.hidden), [false, true])
        }
    }

    /// The iPhone's own sheet wears the room, not the phone.
    func testTheShareSheetWearsHeavyweight() throws { try shareSheet("main", .light) }
    func testTheShareSheetWearsLime() throws { try shareSheet("main-lime", .dark) }

    private func shareSheet(_ model: String, _ style: UIUserInterfaceStyle) throws {
        var json = try XCTUnwrap(ProgressViewTests.json(model).object)
        json["rev"] = 50
        XCTAssertTrue(store.apply(try ProgressModel(json: .object(json))))
        deck.share(Data([1]), as: "a.png")
        wait("up") { self.deck.presentedViewController is UIActivityViewController }
        let sheet = try XCTUnwrap(deck.presentedViewController as? UIActivityViewController)
        XCTAssertEqual(sheet.overrideUserInterfaceStyle, style)
        // its file goes with it
        sheet.completionWithItemsHandler?(nil, false, nil, nil)
        deck.dismiss(animated: false)
    }

    /// Sent to a block, the screen comes to rest with it 12 points under the bar.
    func testTheBlockItIsSentToIsInSight() throws {
        let scroll = try XCTUnwrap(find(UIScrollView.self, in: nav.topViewController!.view))
        let top = scroll.contentOffset.y
        store.apply(ProgressStoreTests.model(rev: 8) { $0["route"] = ProgressStoreTests.route([], at: "weeks", n: 1) })
        wait("gone there") { self.store.place == nil && scroll.contentOffset.y > top + 100 }
        settle(10)
        let bar = nav.navigationBar.convert(nav.navigationBar.bounds, to: nil).maxY
        // the block's switch stands under its heading
        let sides = try XCTUnwrap(find(UISegmentedControl.self, in: nav.topViewController!.view))
        let y = sides.convert(sides.bounds, to: nil).minY
        XCTAssertGreaterThan(y, bar + 12 + 16, "its heading is not behind the bar")
        XCTAssertLessThan(y, bar + 100, "at the top of what shows")
        // the test host never moves an animated scroll: that the tap is taken is all there is to see here
        store.retap()
        wait("the way to the top is taken") { self.store.place == nil }
    }

    private func find<T: UIView>(_ type: T.Type, in root: UIView) -> T? {
        if let t = root as? T { return t }
        for v in root.subviews { if let t = find(type, in: v) { return t } }
        return nil
    }
}
#endif
