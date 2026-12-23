#if os(iOS)
import SwiftUI
import UIKit
import XCTest
import FPCore
@testable import FPUI

/// The native Settings' screens (build 65) in a window: the stack and the store's path following each other, models that
/// arrive while a page is open, half swiped away or typed in, what VoiceOver meets, the sizes of the approved look, and
/// (with FPUI_SHOTS, which xcodebuild passes from TEST_RUNNER_FPUI_SHOTS) every screen as a picture.
///
/// A test host has no window scene: no glass is drawn and no keyboard comes up. SwiftUI gives a test no accessibility
/// elements inside a scroll view (CoachHomeViewTests' notes), so the walks lay the column out without one.
@MainActor
final class SettingsViewTests: XCTestCase {
    // MARK: The accessibility runtime (as CoachHomeViewTests)

    private nonisolated static let axSwitches = [("_AXSSetAutomationEnabled", "_AXSAutomationEnabled"),
                                                 ("_AXSApplicationAccessibilitySetEnabled", "_AXSApplicationAccessibilityEnabled")]
    private nonisolated(unsafe) static var axWas: [(setter: String, value: Int32)] = []

    private nonisolated static func axSet(_ setter: String, _ value: Int32) {
        typealias Set = @convention(c) (Int32) -> Void
        guard let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW), let f = dlsym(lib, setter) else { return }
        unsafeBitCast(f, to: Set.self)(value)
    }

    nonisolated override class func setUp() {
        super.setUp()
        typealias Get = @convention(c) () -> Int32
        guard let lib = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW) else { return }
        axWas = axSwitches.compactMap { setter, getter in dlsym(lib, getter).map { (setter, unsafeBitCast($0, to: Get.self)()) } }
        for (setter, _) in axSwitches { axSet(setter, 1) }
    }

    nonisolated override class func tearDown() {
        for (setter, value) in axWas { axSet(setter, value) }
        axWas = []
        super.tearDown()
    }

    private var rigs: [Rig] = []

    override func setUp() async throws {
        try await super.setUp()
        try XCTSkipUnless(ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)),
                          "native Settings needs the tab root, iOS 26")
        FPFonts.register()
    }

    override func tearDown() async throws {
        rigs.forEach { $0.close() }
        rigs = []
        try await super.tearDown()
    }

    // MARK: The stack in a window

    @MainActor
    final class Rig {
        let store = SettingsStore()
        let nav: SettingsNavigationController
        let window: UIWindow
        var state: SettingsFixtures.State
        var intents: [Intent] = []
        /// The answers still owed, in order.
        var owed: [(PageLink.Outcome) -> Void] = []
        /// What VoiceOver was sent to, by its words.
        var focused: [String] = []

        init(_ state: SettingsFixtures.State, size: CGSize, model: Bool = true) {
            self.state = state
            nav = SettingsNavigationController(store: store, room: Room(id: state.room), paper: state.room != "dark")
            window = UIWindow(frame: CGRect(origin: .zero, size: size))
            store.hooks.ask = { [unowned self] intent, done in
                self.intents.append(intent)
                self.owed.append(done)
            }
            nav.focusScreen = { [unowned self] v in self.focused.append((v as? UILabel)?.text ?? "?") }
            window.rootViewController = nav
            window.isHidden = false
            if model { store.apply(SettingsFixtures.model(state)) }
            settle()
        }

        /// The page answers everything asked so far.
        func answer(_ outcome: PageLink.Outcome = .answered(.done(IntentReply(json: .object([:]))))) {
            let now = owed
            owed = []
            now.forEach { $0(outcome) }
        }

        /// A newer model.
        func push(_ change: (inout SettingsFixtures.State) -> Void = { _ in }) {
            state.rev += 1
            change(&state)
            store.apply(SettingsFixtures.model(state))
            settle()
        }

        func settle(_ turns: Int = 5) {
            for _ in 0..<turns {
                window.layoutIfNeeded()
                nav.topViewController?.view.setNeedsLayout()
                nav.topViewController?.view.layoutIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
        }

        func wait(_ what: String, _ ok: () -> Bool) {
            let end = Date().addingTimeInterval(10)
            while !ok(), Date() < end { settle(1) }
            XCTAssertTrue(ok(), what)
        }

        var stack: [String?] { nav.viewControllers.map { ($0 as? SettingsScreenController)?.page } }
        var titles: [String?] { nav.viewControllers.map { ($0 as? SettingsScreenController)?.titleLabel.text } }
        func find<T: UIView>(_ type: T.Type, in root: UIView? = nil) -> [T] {
            var out: [T] = []
            func walk(_ v: UIView) {
                if let t = v as? T { out.append(t) }
                v.subviews.forEach(walk)
            }
            walk(root ?? nav.topViewController!.view)
            return out
        }
        var scroll: UIScrollView { find(UIScrollView.self)[0] }

        func close() {
            store.tearDown()
            window.isHidden = true
            window.rootViewController = nil
        }
    }

    private func rig(size: CGSize = CGSize(width: 402, height: 874), model: Bool = true,
                     _ change: (inout SettingsFixtures.State) -> Void = { _ in }) -> Rig {
        var s = SettingsFixtures.State()
        change(&s)
        let r = Rig(s, size: size, model: model)
        rigs.append(r)
        return r
    }

    func testAPressPushesItsPageAndTheBackButtonTakesItAway() {
        let r = rig()
        XCTAssertEqual(r.stack, [nil])
        r.store.press("programme.schedule", value: nil)
        r.wait("the page is there") { r.stack == [nil, "schedule"] && r.nav.transitionCoordinator == nil && r.focused.count == 1 }
        XCTAssertEqual(r.titles, ["Settings", "Weekly schedule"])
        r.store.press("schedule.mon", value: nil)
        r.wait("the day is there") { r.stack == [nil, "schedule", "day.mon"] && r.nav.transitionCoordinator == nil && r.focused.count == 2 }
        XCTAssertEqual(r.focused, ["Weekly schedule", "Monday"], "a page that came is read from its title")
        r.nav.popViewController(animated: true)
        r.settle(1)
        XCTAssertNotNil(r.nav.transitionCoordinator, "still sliding")
        XCTAssertEqual(r.store.path, ["schedule"], "the path is there first: the row's light goes with the page")
        let said = r.store.focus
        XCTAssertEqual(said?.id, "schedule.mon")
        r.wait("back") { r.store.path == ["schedule"] && r.nav.transitionCoordinator == nil }
        r.settle()
        XCTAssertEqual(r.store.focus?.id, "schedule.mon")
        XCTAssertNotEqual(r.store.focus?.seq, said?.seq, "the row is said again once the list stands still")
        XCTAssertEqual(r.intents.last, .settingsPage(path: ["schedule"]))
        r.nav.popToRootViewController(animated: false)
        r.wait("the list") { r.store.path == [] }
        XCTAssertEqual(r.intents.last, .settingsPage(path: []))
    }

    func testPathsAskedForWhileAPageIsStillComingAreReachedOnceItHas() {
        let r = rig()
        r.store.press("programme.schedule", value: nil)
        r.store.press("schedule.mon", value: nil)
        r.store.retap()
        r.store.press("about.theme", value: nil)
        r.wait("the last one asked for") { r.stack == [nil, "theme"] && r.nav.transitionCoordinator == nil }
        r.settle()
        XCTAssertEqual(r.store.path, ["theme"])
        XCTAssertEqual(r.stack, [nil, "theme"])
    }

    func testAModelOfTheSameRowsMovesNothing() {
        let r = rig()
        r.scroll.contentOffset.y = 700
        r.settle()
        let list = r.nav.topViewController, scroll = r.scroll, y = scroll.contentOffset.y, height = scroll.contentSize.height
        XCTAssertEqual(y, 700, accuracy: 1)
        r.push { $0.weight = "kg" }
        XCTAssertTrue(r.scroll === scroll)
        XCTAssertEqual(scroll.contentOffset.y, y)
        XCTAssertEqual(scroll.contentSize.height, height)
        r.store.press("programme.schedule", value: nil)
        r.wait("the page") { r.stack == [nil, "schedule"] && r.nav.transitionCoordinator == nil }
        let page = r.nav.topViewController
        r.push { $0.monday = "Rest" }
        XCTAssertTrue(r.nav.topViewController === page)
        XCTAssertTrue(r.nav.viewControllers.first === list)
        XCTAssertEqual(r.focused, ["Weekly schedule"], "VoiceOver is sent nowhere")
    }

    func testARowOrAPageTheModelNoLongerHasGoes() {
        let r = rig()
        let height = r.scroll.contentSize.height
        r.push { $0.without = ["programme.library"] }
        XCTAssertEqual(r.scroll.contentSize.height, height - 54, accuracy: 0.5)
        r.store.press("programme.schedule", value: nil)
        r.wait("the page") { r.stack == [nil, "schedule"] && r.nav.transitionCoordinator == nil }
        r.intents = []
        r.push { $0.without = ["schedule"] }
        XCTAssertEqual(r.store.path, [])
        r.wait("back on the list") { r.stack == [nil] && r.nav.transitionCoordinator == nil }
        r.settle()
        XCTAssertEqual(r.store.path, [])
        XCTAssertEqual(r.intents, [.settingsPage(path: [])], "said once")
    }

    func testAnotherRoomsColoursComeWithoutLosingThePage() {
        let r = rig()
        XCTAssertEqual(r.nav.preferredStatusBarStyle, .darkContent)
        r.store.press("about.theme", value: nil)
        r.wait("the page") { r.stack == [nil, "theme"] && r.nav.transitionCoordinator == nil }
        let page = r.nav.topViewController
        r.push { $0.room = "dark" }
        XCTAssertTrue(r.nav.topViewController === page)
        XCTAssertEqual(r.nav.preferredStatusBarStyle, .lightContent)
        XCTAssertEqual(r.nav.overrideUserInterfaceStyle, .dark)
        XCTAssertEqual(r.nav.view.backgroundColor, UIColor(rgba: Tokens.defaults(for: .lime, paper: false).color(.bg)))
        XCTAssertNil(r.nav.childForStatusBarStyle)
        XCTAssertTrue(r.nav.traitCollection.userInterfaceStyle == .dark)
    }

    func testBeforeTheFirstModelTheGroundIsTheFirstFramesRoom() {
        for (room, style) in [("heavyweight", UIStatusBarStyle.darkContent), ("dark", .lightContent)] {
            let r = rig(model: false) { $0.room = room }
            XCTAssertEqual(r.nav.preferredStatusBarStyle, style)
            XCTAssertEqual(r.nav.view.backgroundColor, UIColor(rgba: Tokens.defaults(for: Room(id: room), paper: room != "dark").color(.bg)))
        }
    }

    // MARK: A swipe back

    /// Stands in for the finger: the stack's own delegate behind one that gives every pop an interactive transition.
    final class Swipe: NSObject, UINavigationControllerDelegate, UIViewControllerAnimatedTransitioning {
        let nav: SettingsNavigationController
        let drive = UIPercentDrivenInteractiveTransition()
        init(_ nav: SettingsNavigationController) {
            self.nav = nav
            super.init()
            nav.delegate = self
        }
        func navigationController(_ n: UINavigationController, willShow vc: UIViewController, animated: Bool) { nav.navigationController(n, willShow: vc, animated: animated) }
        func navigationController(_ n: UINavigationController, didShow vc: UIViewController, animated: Bool) { nav.navigationController(n, didShow: vc, animated: animated) }
        func navigationController(_ n: UINavigationController, animationControllerFor op: UINavigationController.Operation, from: UIViewController, to: UIViewController) -> UIViewControllerAnimatedTransitioning? { op == .pop ? self : nil }
        func navigationController(_ n: UINavigationController, interactionControllerFor a: UIViewControllerAnimatedTransitioning) -> UIViewControllerInteractiveTransitioning? { drive }
        func transitionDuration(using c: UIViewControllerContextTransitioning?) -> TimeInterval { 0.2 }
        func animateTransition(using c: UIViewControllerContextTransitioning) {
            let from = c.view(forKey: .from)!, to = c.view(forKey: .to)!
            c.containerView.insertSubview(to, belowSubview: from)
            UIView.animate(withDuration: 0.2) { from.frame.origin.x = c.containerView.bounds.width } completion: { _ in
                c.completeTransition(!c.transitionWasCancelled)
            }
        }
    }

    func testThePathFollowsASwipeThatFinishesAndStaysAtOneLetGoHalfway() {
        for finishes in [false, true] {
            let r = rig()
            r.store.press("programme.schedule", value: nil)
            r.wait("the page") { r.stack == [nil, "schedule"] && r.nav.transitionCoordinator == nil }
            let page = r.nav.topViewController, swipe = Swipe(r.nav), sent = r.intents.count
            r.nav.popViewController(animated: true)
            swipe.drive.update(0.4)
            r.settle()
            XCTAssertEqual(r.nav.transitionCoordinator?.isInteractive, true, "the case is what it says")
            XCTAssertEqual(r.store.path, ["schedule"], "nothing is decided while the finger is down")
            // a model halfway: another value, another room, and nothing moves
            r.push { $0.monday = "Rest"; $0.room = "dark" }
            XCTAssertEqual(r.store.path, ["schedule"])
            XCTAssertEqual(r.intents.count, sent)
            if finishes { swipe.drive.finish() } else { swipe.drive.cancel() }
            r.wait("the swipe is over") { r.nav.transitionCoordinator == nil }
            r.settle()
            XCTAssertEqual(r.store.path, finishes ? [] : ["schedule"])
            XCTAssertEqual(r.stack, finishes ? [nil] : [nil, "schedule"])
            XCTAssertEqual(r.nav.topViewController === page, !finishes)
            XCTAssertEqual(Array(r.intents.dropFirst(sent)), finishes ? [.settingsPage(path: [])] : [])
            r.nav.delegate = r.nav
        }
    }

    /// The page being swiped away leaves the model under the finger: whichever way the finger goes, the list is where
    /// the stack ends.
    func testAPageThatLeavesTheModelUnderASwipeIsGoneWhenItEnds() {
        for finishes in [false, true] {
            let r = rig()
            r.store.press("programme.schedule", value: nil)
            r.wait("the page") { r.stack == [nil, "schedule"] && r.nav.transitionCoordinator == nil }
            let swipe = Swipe(r.nav)
            r.nav.popViewController(animated: true)
            swipe.drive.update(0.4)
            r.settle()
            r.push { $0.without = ["schedule"] }
            if finishes { swipe.drive.finish() } else { swipe.drive.cancel() }
            r.nav.delegate = r.nav
            r.wait("the list") { r.stack == [nil] && r.nav.transitionCoordinator == nil }
            XCTAssertEqual(r.store.path, [])
        }
    }

    // MARK: Fields

    /// The control's actions as a touch or a key sends them (`sendActions` goes through UIApplication, which reaches no
    /// target in this host).
    private func fire(_ c: UIControl, _ event: UIControl.Event) {
        for target in c.allTargets {
            for name in c.actions(forTarget: target, forControlEvent: event) ?? [] {
                _ = (target as NSObject).perform(NSSelectorFromString(name), with: c)
            }
        }
    }

    private func open(_ r: Rig, _ rows: [String]) {
        for id in rows {
            let n = r.nav.viewControllers.count
            r.store.press(id, value: nil)
            r.wait("\(id)'s page") { r.nav.viewControllers.count == n + 1 && r.nav.transitionCoordinator == nil }
        }
    }

    func testAModelLeavesAFieldThatIsTypedInAlone() throws {
        let r = rig()
        open(r, ["name"])
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        XCTAssertEqual(field.text, "Alex")
        try XCTSkipUnless(field.becomeFirstResponder(), "this host gives the field no keys")
        field.text = "Alexandr"
        fire(field, .editingChanged)
        r.push { $0.week = "Week 4 of 12"; $0.room = "dark" }
        XCTAssertTrue(r.find(UITextField.self).first === field)
        XCTAssertEqual(field.text, "Alexandr")
        XCTAssertTrue(field.isFirstResponder)
        XCTAssertFalse(r.intents.contains { $0.name == "settings.act" })
        r.nav.popViewController(animated: true)
        r.wait("back") { r.stack == [nil] && r.nav.transitionCoordinator == nil }
        XCTAssertEqual(r.intents.filter { $0.name == "settings.act" }, [.settingsAct(id: "name.first", value: "Alexandr")])
    }

    func testAFieldTakesNoMoreThanItsRowSays() throws {
        XCTAssertEqual(SettingsTextRowField.cut("Heavy", to: 24), "Heavy")
        XCTAssertEqual(SettingsTextRowField.cut("Heavy", to: nil), "Heavy")
        let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"   // 8 units
        XCTAssertEqual(SettingsTextRowField.cut("ab" + family, to: 9), "ab", "never half a character")
        let r = rig()
        open(r, ["programme.schedule", "schedule.mon"])
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        XCTAssertEqual(field.attributedPlaceholder?.string, "Push")
        try XCTSkipUnless(field.becomeFirstResponder(), "this host gives the field no keys")
        field.text = String(repeating: "x", count: 30)
        fire(field, .editingChanged)
        XCTAssertEqual(field.text?.count, 24)
    }

    /// Monday's name field with the keys on it and `saved` in it.
    private func nameField(_ saved: String) throws -> (Rig, UITextField) {
        let r = rig { $0.pushName = saved }
        open(r, ["programme.schedule", "schedule.mon"])
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        XCTAssertEqual(field.text, saved)
        try XCTSkipUnless(field.becomeFirstResponder(), "this host gives the field no keys")
        return (r, field)
    }
    private func acts(_ r: Rig) -> [Intent] { r.intents.filter { $0.name == "settings.act" } }

    /// The suggestion under a name field is tapped while the field has the keys, untouched or with half a name in it: the
    /// keys go and the field shows the name that is saved, not the one it was left with.
    func testAFieldShowsTheSuggestionThatWasTakenWhileItHadTheKeys() throws {
        for half in [nil, "Ch"] {
            let (r, field) = try nameField("Heavy")
            if let half {
                field.text = half
                fire(field, .editingChanged)
            }
            r.store.press("day.mon.autoname.push", value: nil)
            XCTAssertFalse(field.isFirstResponder, "\(half ?? "untouched"): a suggestion taken ends the typing")
            r.answer()
            if half != nil { r.push { $0.pushName = "Ch" } }
            r.push { $0.pushName = "Chest + Back"; $0.without = ["day.mon.autoname.push"] }
            r.wait("\(half ?? "untouched"): the field shows what is saved") { r.find(UITextField.self).first?.text == "Chest + Back" }
            XCTAssertEqual(acts(r), (half == nil ? [] : [.settingsAct(id: "day.mon.name.push", value: "Ch")])
                                    + [.settingsAct(id: "day.mon.autoname.push", value: nil)])
        }
    }

    /// A name the page did not take, handed over when the app went away while the field kept the keys: back in the app the
    /// field is left, and shows the name that is saved.
    func testAFieldThatIsLeftShowsWhatItsRowHolds() throws {
        let (r, field) = try nameField("Chest")
        field.text = "Pull"
        fire(field, .editingChanged)
        r.store.away()
        r.answer()
        r.push()
        XCTAssertEqual(field.text, "Pull", "while it is typed in, no model touches it")
        field.resignFirstResponder()
        r.wait("the field shows what is saved") { r.find(UITextField.self).first?.text == "Chest" }
        XCTAssertEqual(acts(r), [.settingsAct(id: "day.mon.name.push", value: "Pull")])
    }

    /// The Coach may have given a day a name longer than the field takes (the page counts characters, a field of the
    /// page's own counts as this one does): entering and leaving the field changes nothing, and typing in it takes nothing
    /// of the name away.
    func testALongerNameThatIsSavedStaysWhole() throws {
        let long = "Chest " + String(repeating: "\u{1F4AA}", count: 12)   // 18 characters, 30 units
        let (r, field) = try nameField(long)
        field.resignFirstResponder()
        r.settle()
        XCTAssertEqual(acts(r), [])
        XCTAssertEqual(field.text, long)
        XCTAssertTrue(field.becomeFirstResponder())
        func type(_ new: String, at: Int, over: Int = 0) -> Bool {
            let range = NSRange(location: at, length: over)
            guard field.delegate?.textField?(field, shouldChangeCharactersIn: range, replacementString: new) ?? true else { return false }
            field.text = ((field.text ?? "") as NSString).replacingCharacters(in: range, with: new)
            fire(field, .editingChanged)
            return true
        }
        XCTAssertFalse(type("s", at: 5), "no room: nothing goes in")
        XCTAssertEqual(field.text, long, "and nothing makes way")
        XCTAssertTrue(type("", at: 28, over: 2), "a character may always go")
        XCTAssertEqual(field.text, String(long.dropLast()))
        XCTAssertTrue(type("B", at: 0, over: 1), "or be another")
        XCTAssertEqual(field.text, "B" + long.dropFirst().dropLast())
    }

    /// What has no room is not taken, wherever it is typed, and of a longer paste what fits: never the end of the name in
    /// its place.
    func testANameThatIsFullGivesNothingUpForWhatIsTypedInIt() throws {
        let (r, field) = try nameField("Shoulders, Back and Core")   // 24
        func asks(_ new: String, _ at: Int, _ over: Int = 0) -> Bool {
            field.delegate?.textField?(field, shouldChangeCharactersIn: NSRange(location: at, length: over), replacementString: new) ?? true
        }
        XCTAssertFalse(asks("x", 9))
        XCTAssertEqual(field.text, "Shoulders, Back and Core")
        XCTAssertTrue(asks("", 0, 11))
        XCTAssertTrue(asks("Arms", 11, 4))
        field.text = "Back and Core"   // 13
        fire(field, .editingChanged)
        XCTAssertTrue(asks("Shoulders, ", 0))
        XCTAssertFalse(asks("Shoulders and Arms, ", 0), "what fits of it went in by itself")
        XCTAssertEqual(field.text, "Shoulders aBack and Core")
        field.resignFirstResponder()
        r.settle()
        XCTAssertEqual(acts(r), [.settingsAct(id: "day.mon.name.push", value: "Shoulders aBack and Core")])
    }

    func testTheKeyFieldIsSecureAndANewOneEachTimeTheListIsLeft() throws {
        let r = rig { $0.key = false }
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        XCTAssertTrue(field.isSecureTextEntry)
        XCTAssertNil(field.textContentType)
        field.text = "sk-ant-canary"
        fire(field, .editingChanged)
        r.push()
        XCTAssertTrue(r.find(UITextField.self).first === field, "a model of the same rows leaves it")
        r.store.left()
        r.settle()
        let next = try XCTUnwrap(r.find(UITextField.self).first)
        XCTAssertFalse(next === field)
        XCTAssertEqual(next.text, "")
        XCTAssertEqual(field.text ?? "", "", "the old one is empty too")
        XCTAssertFalse(r.intents.contains { $0.name == "settings.setKey" })
    }

    /// The keys and the bar of passwords over them take the lowest 328 points of an 874 point screen (read on iOS 27.0).
    /// No animated scroll moves in an iPhone's test host, UIKit's own `setContentOffset(_:animated:)` included (iOS 27.2
    /// and 27.3, watched for 3 s): this holds what the field asks for, and where the list stands once it is sent there. The
    /// move itself is seen by real taps in the app (iOS 26.5, 27.0 and 27.3).
    func testTheKeysButtonStandsAboveTheKeys() throws {
        let r = rig { $0.key = false }
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        func button() -> CGFloat { field.convert(field.bounds, to: nil).maxY + 10 + 48 }
        XCTAssertGreaterThan(button(), 874 - 328, "further down at first")
        field.delegate?.textFieldDidBeginEditing?(field)
        let asked = try XCTUnwrap(r.store.place, "the field asks for its row")
        XCTAssertNil(asked.page)
        XCTAssertEqual(asked.at, "coach.setkey")
        XCTAssertTrue(asked.animated)
        rest(r)
        XCTAssertNil(r.store.place, "asked for once")
        r.push { $0.route = ["path": [], "at": "coach.setkey", "n": 1] }
        rest(r)
        XCTAssertLessThan(button(), 874 - 328, "above the keys")
        // the row's name stands over the field in a row of 54
        XCTAssertEqual(field.convert(field.bounds, to: nil).minY - 54, underTheTitle(r), accuracy: 1, "its name is in sight")
    }

    /// Sent to a group, the list comes to rest with the group's heading 12 under the title, not behind it.
    func testTheHeadingOfTheGroupTheListIsSentToIsInSight() throws {
        let toTheField: CGFloat = try column(store { $0.key = false }) { c in
            let head = try XCTUnwrap(CoachHomeViewTests.walk(c.host.view).first { $0.label == "AI Coach" })
            var views: [UIView] = [c.host.view]
            while let v = views.popLast() {
                if v is UITextField { return v.convert(v.bounds, to: nil).minY - head.frame.minY }
                views += v.subviews
            }
            return try XCTUnwrap(nil, "no key field")
        }
        let r = rig { $0.key = false }
        r.push { $0.route = ["path": [], "at": "coach", "n": 1] }
        rest(r)
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        // its letters start 2 points into their line
        XCTAssertEqual(field.convert(field.bounds, to: nil).minY - toTheField - 2, underTheTitle(r), accuracy: 1)
    }

    /// The list's scroll is over.
    private func rest(_ r: Rig) {
        var at = CGFloat.nan, turns = 0
        r.wait("the list at rest") {
            let y = r.scroll.contentOffset.y
            turns = y == at && r.store.place == nil ? turns + 1 : 0
            at = y
            return turns > 12
        }
    }

    private func underTheTitle(_ r: Rig) -> CGFloat { r.nav.navigationBar.convert(r.nav.navigationBar.bounds, to: nil).maxY + 12 }

    func testReturnAndTheButtonHandTheKeyOverOnce() throws {
        let r = rig { $0.key = false }
        let field = try XCTUnwrap(r.find(UITextField.self).first)
        field.text = "sk-ant-canary"
        fire(field, .editingChanged)
        XCTAssertEqual(field.delegate?.textFieldShouldReturn?(field), false)
        XCTAssertEqual(field.delegate?.textFieldShouldReturn?(field), false)
        XCTAssertEqual(r.intents, [.settingsSetKey(secret: "sk-ant-canary")])
    }

    // MARK: Controls

    func testASwitchThatIsNotTakenGoesBackToWhatTheRowShows() throws {
        let r = rig()
        let row = try XCTUnwrap(r.find(UISwitch.self).first)
        XCTAssertTrue(row.isOn)
        XCTAssertEqual(row.onTintColor, UIColor(rgba: Tokens.defaults(for: .heavyweight, paper: true).color(.accent)))
        row.setOn(false, animated: false)
        fire(row, .valueChanged)
        XCTAssertEqual(r.intents, [.settingsAct(id: "workout.textsize", value: "off")])
        XCTAssertFalse(row.isOn)
        row.setOn(true, animated: false)
        fire(row, .valueChanged)
        XCTAssertEqual(r.intents.count, 1, "one is out")
        XCTAssertFalse(row.isOn, "it shows what was asked for first")
    }

    func testTheUnitsControlSendsItsChoiceAndIsNamed() throws {
        let r = rig()
        let units = r.find(UISegmentedControl.self)
        XCTAssertEqual(units.map(\.accessibilityLabel), ["Weight unit", "Distance unit"])
        XCTAssertEqual(units.map(\.bounds.width), [116, 116])
        units[0].selectedSegmentIndex = 1
        fire(units[0], .valueChanged)
        XCTAssertEqual(r.intents, [.settingsAct(id: "workout.weight", value: "kg")])
        units[0].selectedSegmentIndex = 0
        fire(units[0], .valueChanged)
        XCTAssertEqual(units[0].selectedSegmentIndex, 1, "one is out")
        XCTAssertEqual(r.intents.count, 1)
    }

    // MARK: VoiceOver

    /// A whole screen laid out without its scroll view.
    @MainActor
    final class Column {
        let host: UIHostingController<AnyView>
        let window: UIWindow

        init(_ store: SettingsStore, page: String?, width: CGFloat, size: DynamicTypeSize = .large) {
            var screen = SettingsScreen(store: store, page: page, room: .heavyweight, paper: true)
            screen.unscrolled = true
            host = UIHostingController(rootView: AnyView(screen.environment(\.dynamicTypeSize, size)))
            host.safeAreaRegions = []
            let fit = host.sizeThatFits(in: CGSize(width: width, height: 20000))
            window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: ceil(fit.height)))
            window.rootViewController = host
            window.makeKeyAndVisible()
            host.view.frame = window.bounds
            for _ in 0..<10 {
                host.view.setNeedsLayout()
                host.view.layoutIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
        }

        func close() {
            window.isHidden = true
            window.rootViewController = nil
        }
    }

    private func column<T>(_ s: SettingsStore, page: String? = nil, width: CGFloat = 402, size: DynamicTypeSize = .large, _ body: (Column) throws -> T) rethrows -> T {
        let c = Column(s, page: page, width: width, size: size)
        defer { c.close() }
        return try body(c)
    }

    private func store(_ change: (inout SettingsFixtures.State) -> Void = { _ in }) -> SettingsStore {
        let s = SettingsStore()
        s.hooks.ask = { _, _ in }
        s.apply(SettingsFixtures.model(change))
        return s
    }

    private func heard(_ c: Column) -> [String] {
        CoachHomeViewTests.walk(c.host.view).map { e in
            let t = e.traits
            let traits = [t.contains(.header) ? "header" : nil, t.contains(.button) ? "button" : nil,
                          t.contains(.selected) ? "selected" : nil, t.contains(.notEnabled) ? "dimmed" : nil].compactMap { $0 }
            return e.label + (e.value.map { $0.isEmpty ? "" : " | " + $0 } ?? "") + (traits.isEmpty ? "" : " [" + traits.joined(separator: " ") + "]")
        }
    }

    func testVoiceOverReadsTitleValueAndLineAndEachNoteAfterItsCard() {
        let s = store { $0.busy = ["data.backupnow"]; $0.backupValue = "Last \u{00B7} Dec 13, 2026" }
        let list = column(s, heard)
        XCTAssertEqual(Array(list.prefix(9)), [
            "Settings [header]", "Alex | Week 3 of 12 [button]", "Programme [header]", "Weekly schedule | 5 days [button]",
            "Routines | Week 3 of 12 [button]", "New programme | Archive current and generate fresh [button]",
            "Programme history | 2 archived [button]", "Restore previous programme | Swaps back the version before the last change [button]",
            "Exercise library | 264 exercises [button]",
        ])
        func after(_ line: String) -> String? { list.firstIndex { $0.hasPrefix(line) }.flatMap { list.indices.contains($0 + 1) ? list[$0 + 1] : nil } }
        XCTAssertEqual(after("Default rest"), "Used when your programme does not specify a rest period.")
        XCTAssertEqual(after("Your key so far"), "Reset [button]")
        XCTAssertTrue(list.contains("Auto-backup | Last \u{00B7} Dec 13, 2026, Backed up today \u{00B7} iCloud \u{2713}"), "\(list)")
        XCTAssertTrue(list.contains("Back up now [button dimmed]"), "a row that runs says so: \(list)")
        XCTAssertTrue(list.contains { $0.hasPrefix("Follow iOS text size, Up to 125%") }, "\(list)")
    }

    func testVoiceOverHearsAChoiceByItsOwnNameAndWhichIsChosen() {
        let s = store()
        s.press("workout.rest", value: nil)
        XCTAssertEqual(column(s, page: "rest", heard).prefix(3), ["1 min [button]", "1 min 30 s [button selected]", "2 min [button]"])
        XCTAssertEqual(column(s, page: "theme", heard), ["Heavyweight [button selected]", "Lime [button]"])
    }

    func testEveryPageOfEveryFixtureIsHeardWhole() throws {
        for name in try SettingsFixtures.names() {
            let s = SettingsStore(), m = try SettingsFixtures.model(name)
            s.hooks.ask = { _, _ in }
            s.apply(m)
            for page in [nil] + m.pages.map({ Optional($0.id) }) {
                let sections = page.map { m.page($0)!.sections } ?? m.sections
                let lines = column(s, page: page, heard)
                for row in sections.flatMap(\.rows) {
                    let words: [String]
                    switch row.kind {
                    case .note: words = [row.text ?? ""] + (row.act.map { [$0.label] } ?? [])
                    case .choice where row.style != .segmented: words = row.choices.map(\.label)
                    // UIKit's own elements name these; a test host loads no accessibility of theirs
                    case .choice, .text, .secret: words = []
                    default: words = [row.spoken ?? row.title]
                    }
                    for w in words where !w.isEmpty { XCTAssertTrue(lines.contains { $0.contains(w) }, "\(name) \(page ?? "list"): \(w) in \(lines)") }
                }
            }
        }
    }

    // MARK: Sizes

    /// The approved look's measures, read from where VoiceOver's elements stand.
    func testRowsAndCardsHaveTheMeasuresOfTheLook() {
        let s = store()
        column(s) { c in
            let all = CoachHomeViewTests.walk(c.host.view)
            func frame(_ label: String) -> CGRect { all.first { $0.label == label }?.frame ?? .null }
            XCTAssertEqual(frame("Alex").height, 88, accuracy: 0.5)
            XCTAssertEqual(frame("Weekly schedule").height, 54, accuracy: 0.5)
            XCTAssertEqual(frame("New programme").height, 66, accuracy: 0.5)
            XCTAssertEqual(frame("Alex").minX, 16, accuracy: 0.5)
            XCTAssertEqual(frame("Alex").width, 370, accuracy: 0.5)
            let head = frame("Programme"), first = frame("Weekly schedule")
            // a line of text stands in the middle of its line's height (20 the head's, 18 the note's)
            XCTAssertEqual(head.midY - frame("Alex").maxY, 26 + 10, accuracy: 0.5)
            XCTAssertEqual(first.minY - head.midY, 9 + 10, accuracy: 0.5)
            let rest = frame("Default rest"), note = frame("Used when your programme does not specify a rest period.")
            XCTAssertEqual(note.midY - rest.maxY, 9 + 9, accuracy: 0.5)
        }
    }

    /// A row at work (its question open, a file being written) moves nothing: its spinner takes no room from the words.
    func testRowsAtWorkKeepEveryRowWhereItWas() {
        for key in [true, false] {
            let rest = store { $0.key = key; $0.backupValue = "Last \u{00B7} Dec 13, 2026" }
            let rows = (rest.model?.sections ?? []).flatMap(\.rows).filter { $0.icon != nil }
            let work = store { $0.key = key; $0.backupValue = "Last \u{00B7} Dec 13, 2026"; $0.busy = Set(rows.map(\.id)) }
            XCTAssertEqual((work.model?.sections ?? []).flatMap(\.rows).filter(\.busy).count, rows.count)
            for (width, size) in [(CGFloat(402), DynamicTypeSize.large), (402, .accessibility5), (320, .large), (320, .accessibility5)] {
                func seen(_ s: SettingsStore) -> [(String, CGRect)] {
                    column(s, width: width, size: size) { CoachHomeViewTests.walk($0.host.view).map { ($0.label, $0.frame) } }
                }
                let still = seen(rest), now = seen(work)
                XCTAssertEqual(now.map(\.0), still.map(\.0), "\(width) \(size)")
                let moved = zip(still, now).first { abs($0.1.minY - $1.1.minY) > 0.5 || abs($0.1.height - $1.1.height) > 0.5 }
                XCTAssertNil(moved.map { "\($0.0.0): \($0.0.1) -> \($0.1.1)" }, "\(width) \(size), the first row that moved")
            }
        }
    }

    /// Side by side with room between them on the narrowest phone at the largest text size too.
    func testTheTwoPicturesOfTheThemePageNeverTouch() {
        for (width, size, phone) in [(CGFloat(402), DynamicTypeSize.large, CGFloat(104)), (320, .large, 104), (402, .accessibility5, 104 * 1.24), (320, .accessibility5, 114.4)] {
            column(store(), page: "theme", width: width, size: size) { c in
                let f = CoachHomeViewTests.walk(c.host.view).map(\.frame)
                guard f.count == 2 else { return XCTFail("\(f)") }
                XCTAssertGreaterThan(f[1].minX - f[0].maxX, 12, "\(width) \(size): \(f)")
                XCTAssertGreaterThan(f[0].minX, 16 + 12, "\(width) \(size): \(f)")
                XCTAssertLessThan(f[1].maxX, width - 16 - 12, "\(width) \(size): \(f)")
                XCTAssertGreaterThanOrEqual(f[0].width, phone - 0.5, "\(width) \(size): \(f)")
                XCTAssertEqual(f[0].height, f[1].height, accuracy: 0.5, "one line under each: \(width) \(size): \(f)")
            }
        }
    }

    func testASwitchEndsWhereTheRowsWordsDo() throws {
        let r = rig()
        let row = try XCTUnwrap(r.find(UISwitch.self).first)
        XCTAssertEqual(row.convert(row.bounds, to: nil).maxX, 402 - 16 - 16, accuracy: 0.5)
    }

    func testTheTextSizeIsThePhonesUpToOneAndAQuarterAndOnlyWhenTheOwnerFollowsIt() {
        for (on, size, wanted) in [(true, DynamicTypeSize.large, 54.0), (true, .accessibility5, 54 * 1.24), (false, .accessibility5, 54)] {
            let s = store { $0.dynTypeOn = on }
            column(s, size: size) { c in
                let row = CoachHomeViewTests.walk(c.host.view).first { $0.label == "Privacy policy" }
                XCTAssertEqual(row?.frame.height ?? 0, wanted, accuracy: 1, "\(on) \(size)")
            }
        }
    }

    /// The longest words the owner and the page can put in a row, on the narrowest phone, at both ends of the text size,
    /// read back from the picture: whole, and none over another.
    func testTheLongestWordsAreDrawnWhole() throws {
        // 32 and 24 letters: as many as their fields take
        let name = "Maximiliana Konstantinopolitan W", day = "Shoulders, Back and Core"
        for room in ["heavyweight", "dark"] {
            for size in [DynamicTypeSize.large, .xxLarge] {
                let s = store {
                    $0.room = room
                    $0.name = name
                    $0.pushName = day
                    $0.backupValue = "Last \u{00B7} Dec 13, 2026"
                    $0.only = ["name", "programme.schedule", "programme.restore", "data.backup"]
                }
                let what = "\(room) \(size)"
                try drawn(s, nil, 320, size, [name, "Auto-backup", "Last \u{00B7} Dec 13, 2026", "Backed up today", "Restore previous programme"], what)
                s.press("programme.schedule", value: nil)
                try drawn(s, "schedule", 320, size, ["Monday", day, "Tuesday"], what)
                s.press("schedule.mon", value: nil)
                try drawn(s, "day.mon", 320, size, [day, "Name this day", "Use Chest + Back"], what)
            }
        }
    }

    /// `piece` stands in `read`, with one letter too many at most (the recognizer's, where a long word breaks).
    private static func reads(_ read: String, _ piece: String) -> Bool {
        let all = Array(read), letters = Array(piece)
        return all.indices.contains { i in
            var n = 0
            for c in all[i..<min(all.count, i + letters.count + 1)] where n < letters.count && c == letters[n] { n += 1 }
            return n == letters.count
        }
    }

    private func drawn(_ s: SettingsStore, _ page: String?, _ width: CGFloat, _ size: DynamicTypeSize, _ words: [String], _ what: String) throws {
        let image = Self.picture(s, page: page, width: width, size: size)
        typealias Text = CoachHomeRenderTests.DrawnText
        let read = String(try Text.read(image).flatMap { Text.normalize($0.text).map(Text.fold) })
        // letters alone, so a word broken over two lines is one
        for w in words {
            // a word at a time: a value may stand between a title's two lines
            for piece in w.split(separator: " ").map({ String(Text.normalize(String($0)).map(Text.fold)) }) where piece.count > 3 {
                XCTAssertTrue(Self.reads(read, piece), "\(what) \(page ?? "list"): \(piece) of \(w) is not drawn: \(read)")
            }
        }
    }

    // MARK: Pictures

    /// The whole of a screen, as long as it is.
    static func picture(_ s: SettingsStore, page: String?, width: CGFloat, size: DynamicTypeSize = .large) -> UIImage {
        var screen = SettingsScreen(store: s, page: page, room: .heavyweight, paper: true)
        screen.unscrolled = true
        return CoachRenderTests.render(screen.environment(\.dynamicTypeSize, size), size: nil,
                                       phone: s.model?.paper == false ? .dark : .light, width: width, passes: 6)
    }

    private static var shots: URL? {
        ProcessInfo.processInfo.environment["FPUI_SHOTS"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// Every fixture's list and pages, both rooms' own, as pictures (only with FPUI_SHOTS).
    func testPictures() throws {
        guard let dir = Self.shots else { throw XCTSkip("no FPUI_SHOTS") }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for name in try SettingsFixtures.names() {
            let s = SettingsStore(), m = try SettingsFixtures.model(name)
            s.hooks.ask = { _, _ in }
            s.apply(m)
            for page in [nil] + m.pages.map({ Optional($0.id) }) {
                let file = dir.appendingPathComponent("\(name)-\(page ?? "list").png")
                try XCTUnwrap(Self.picture(s, page: page, width: 402).pngData()).write(to: file)
            }
        }
    }
}
#endif
