#if os(iOS)
import FPCore
import SwiftUI
import UIKit
import XCTest
@testable import FPUI

/// The page's toasts and questions over the native Settings (build 65), in ShellOverlay's own window: a pill above the
/// bar and a card in the middle of the screen. Over the Coach they stay as they were (ScreenHostTests holds those).
@MainActor
final class ShellOverlayTests: XCTestCase {
    /// A phone's screen, with its safe area.
    private final class PhoneWindow: OverlayWindow {
        var insets = UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0)
        override var safeAreaInsets: UIEdgeInsets { insets }
    }

    private static let long = String(repeating: "Your sessions, runs, weights and programme are replaced by the ones in this backup. ", count: 14)
    private static let rooms: [Room] = [.heavyweight, .lime]

    private var overlay: ShellOverlay!
    private var window: PhoneWindow!
    private var over = true
    private var bar: CGFloat = 83
    private var answers: [String] = []

    override func setUp() async throws {
        FPFonts.register()
        ShellProbe.enableAccessibility()
        make()
    }

    override func tearDown() async throws {
        overlay?.show(confirm: nil)
        overlay?.show(toast: nil)
        window?.isHidden = true
        window = nil
        overlay = nil
    }

    private func make(room: Room = .heavyweight) {
        window?.isHidden = true
        window = nil
        overlay = ShellOverlay()
        overlay.setRoom(RoomTheme.defaults(room))
        overlay.overNativeTab = { [weak self] in self?.over ?? false }
        overlay.barHeight = { [weak self] in self?.bar ?? 0 }
        overlay.answer = { [weak self] c, yes in self?.answers.append("\(c.id) \(yes)") }
        overlay.undo = { [weak self] id in self?.answers.append("undo \(id)") }
        overlay.makeWindow = { [weak self] in
            let w = PhoneWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
            if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { w.windowScene = scene }
            self?.window = w
            return w
        }
    }

    private func ask(_ title: String = "Disconnect API key?", _ body: String? = "Your chat history stays.", _ yes: String = "Disconnect",
                     cancel: String? = nil, tone: String? = nil) -> ConfirmRequest {
        ConfirmRequest(id: "c1", title: title, body: body, confirm: yes, cancel: cancel, tone: tone)
    }

    private func toast(_ s: String, style: String? = nil, undo: String? = nil) -> ToastRequest { ToastRequest(text: s, style: style, undo: undo) }

    /// The window's elements once it has settled (its entrance is 0.25 s).
    private func elements(_ min: Int, _ what: String, file: StaticString = #filePath, line: UInt = #line) async throws -> [CoachHomeViewTests.AXElement] {
        var last: [CoachHomeViewTests.AXElement] = [], same = 0
        for _ in 0 ..< 200 {
            window.layoutIfNeeded()
            try await Task.sleep(nanoseconds: 50_000_000)
            let now = CoachHomeViewTests.walk(window)
            same = now.count >= min && now.map(\.frame) == last.map(\.frame) ? same + 1 : 0
            last = now
            if same >= 8 { return now }
        }
        XCTFail("\(what): never settled: \(last)", file: file, line: line)
        return last
    }

    /// The window's picture, kept under FPUI_SHOTS (with the room's ground behind it) when that is set.
    @discardableResult
    private func shot(_ file: String, _ room: Room) throws -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 2
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: f).image { ctx in
            RoomTheme.defaults(room).uiColor(.bg).setFill()
            ctx.fill(window.bounds)
            if !window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) { window.layer.render(in: ctx.cgContext) }
        }
        if let dir = ProcessInfo.processInfo.environment["FPUI_SHOTS"], !dir.isEmpty {
            let url = URL(fileURLWithPath: dir).appendingPathComponent("native/overlay/\(room)-\(file).png")
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try image.pngData()?.write(to: url)
        }
        return image
    }

    // MARK: The question

    /// The card: 308 wide in the middle of the screen, the two buttons of 48 on one line, Cancel first, and the colours of
    /// both rooms: the card, the quiet button, a deletion's (the room's card), the accent.
    func testTheQuestionIsACardInTheMiddle() async throws {
        for room in Self.rooms {
            for tone in ["danger", "accent"] {
                make(room: room)
                let what = "\(room) \(tone)"
                overlay.show(confirm: ask(tone: tone))
                XCTAssertEqual(overlay.confirmStyle, .tab)
                let screen = CGRect(x: 0, y: 0, width: window.bounds.width, height: window.bounds.height)
                let els = try await elements(4, what)
                XCTAssertEqual(els.map(\.label), ["Disconnect API key?", "Your chat history stays.", "Cancel", "Disconnect"], what)
                guard els.count == 4 else { continue }
                XCTAssertTrue(els[0].traits.contains(.header), what)
                let (no, yes) = (els[2].frame, els[3].frame)
                XCTAssertEqual(no.height, 48, accuracy: 0.6, what)
                XCTAssertEqual(yes.height, 48, accuracy: 0.6, what)
                XCTAssertEqual(no.minY, yes.minY, accuracy: 0.6, "\(what): on one line")
                XCTAssertEqual(no.width, yes.width, accuracy: 0.6, "\(what): the same width")
                XCTAssertEqual(yes.minX - no.maxX, 8, accuracy: 0.6, what)
                XCTAssertEqual(yes.maxX - no.minX, 308 - 32, accuracy: 0.6, "\(what): the card less 16 at each side")
                XCTAssertEqual((no.minX + yes.maxX) / 2, screen.midX, accuracy: 0.6, what)
                let card = CGRect(x: no.minX - 16, y: els[0].frame.minY - 22, width: 308, height: no.maxY + 16 - els[0].frame.minY + 22)
                XCTAssertEqual(card.midY, screen.midY, accuracy: 2, "\(what): in the middle")
                let theme = RoomTheme.defaults(room), paint = OverlayPaint(theme.flavor), image = try shot("question-\(tone)", room)
                func is_(_ p: CGPoint, _ c: RGBA, _ why: String) {
                    XCTAssertTrue(CoachHomeStoreTests.isColour(image, p, c), "\(what), \(why): \(CoachHomeStoreTests.pixel(image, p)) for \(c)")
                }
                is_(CGPoint(x: card.midX, y: card.minY + 8), paint.card, "the card")
                is_(CGPoint(x: yes.minX + 10, y: yes.midY), theme.rgba(tone == "accent" ? .accent : .card), "the action's ground")
                is_(CGPoint(x: no.minX + 10, y: no.midY), Self.over(paint.quiet, paint.card), "Cancel's")
                overlay.show(confirm: nil)
            }
        }
    }

    private static func over(_ a: RGBA, _ b: RGBA) -> RGBA {
        func m(_ x: Double, _ y: Double) -> Double { x * a.alpha + y * (1 - a.alpha) }
        return RGBA(red: m(a.red, b.red), green: m(a.green, b.green), blue: m(a.blue, b.blue))
    }

    /// A label too long for its half stacks the buttons, the action on top.
    func testALongLabelStacksTheButtons() async throws {
        overlay.show(confirm: ask("Quit after the next save?", nil, "Quit after my next save", cancel: "Not now"))
        let els = try await elements(3, "stacked")
        XCTAssertEqual(els.map(\.label), ["Quit after the next save?", "Quit after my next save", "Not now"])
        guard els.count == 3 else { return }
        XCTAssertEqual(els[1].frame.width, 308 - 32, accuracy: 0.6)
        XCTAssertEqual(els[2].frame.minY - els[1].frame.maxY, 8, accuracy: 0.6, "the action on top")
        XCTAssertEqual(els[1].frame.height, 48, accuracy: 0.6, "on one line")
        try shot("question-stacked", .heavyweight)
    }

    /// The smallest phone at the largest text the app draws, a body longer than the screen: the card keeps to the safe
    /// area, its buttons stand, and its words scroll.
    func testALongBodyNeverPushesTheButtonsOffTheScreen() async throws {
        for room in Self.rooms {
            let small = PhoneWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 568))   // ShellOverlay's own is the screen's size
            if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first { small.windowScene = scene }
            let theme = RoomTheme.defaults(room, textSize: .xxLarge)
            XCTAssertEqual(theme.scale, 1.24, accuracy: 0.02, "the largest the app draws")
            let host = UIHostingController(rootView: SettingsQuestionView(confirm: ask("Restore this backup?", Self.long, "Restore", tone: "accent"), edge: 47) { _ in }
                .environment(\.roomTheme, theme))
            host.safeAreaRegions = []
            small.rootViewController = host
            small.isHidden = false
            window = small
            // the test host gives a SwiftUI ScrollView's words to no accessibility walk (a plain ScrollView's neither), so
            // the words are held by where their scroll view stands
            let els = try await elements(2, "\(room)")
            let buttons = els.filter { $0.traits.contains(.button) }
            XCTAssertEqual(buttons.map(\.label), ["Cancel", "Restore"], "\(room): \(els)")
            for b in buttons {
                XCTAssertTrue(small.bounds.insetBy(dx: 16, dy: 47).contains(b.frame), "\(room): \(b) \(b.frame)")
            }
            func scroll(_ v: UIView) -> UIScrollView? { (v as? UIScrollView) ?? v.subviews.lazy.compactMap(scroll).first }
            let s = try XCTUnwrap(scroll(small), "\(room): the words scroll")
            XCTAssertGreaterThan(s.contentSize.height, s.bounds.height + 40, "\(room)")
            let f = s.convert(s.bounds, to: small)
            XCTAssertGreaterThanOrEqual(f.minY, 47, "\(room): clear of the status bar")
            XCTAssertLessThanOrEqual(f.maxY, try XCTUnwrap(buttons.map(\.frame.minY).min()), "\(room): above the buttons")
            try shot("question-long", room)
            small.isHidden = true
            small.rootViewController = nil
        }
    }

    /// Its buttons answer, and VoiceOver's escape says no.
    func testTheQuestionsAnswers() async throws {
        overlay.show(confirm: ask())
        var els = try await elements(4, "open")
        XCTAssertTrue(try XCTUnwrap(els.last).object.accessibilityActivate())
        els = try await elements(4, "answered")
        XCTAssertTrue(els[2].object.accessibilityActivate())
        XCTAssertEqual(answers, ["c1 true", "c1 false"])
    }

    /// The question goes with the press of its button, and the second tap of a double tap on "Restore" pressed the row that
    /// stood behind it: its window keeps the screen a moment longer and takes every touch. The answer's toast stands in its
    /// own place meanwhile, and the next question answers at once.
    func testTheSecondTapOnAnAnsweredQuestionReachesNothingBehindIt() async throws {
        overlay.answer = { [weak self] _, _ in self?.overlay.show(confirm: nil) }
        overlay.linger = 60
        overlay.show(confirm: ask())
        let first = try await elements(4, "open"), screen = window.frame
        let yes = try XCTUnwrap(first.last).frame
        func taken(_ f: CGRect) -> Bool { window.hitTest(CGPoint(x: f.midX, y: f.midY), with: nil) === window }
        XCTAssertFalse(taken(yes), "the button's own")
        XCTAssertTrue(overlay.tapConfirm(true))
        XCTAssertNil(overlay.confirm)
        XCTAssertTrue(overlay.windowView === window, "its window stays")
        XCTAssertTrue(taken(yes), "and takes the second tap")
        overlay.show(toast: toast("Previous programme restored", undo: "u1"))   // with Undo it stays 6 s, longer than a slow machine needs here
        XCTAssertEqual(window.frame, screen, "under the answer's toast too")
        XCTAssertTrue(taken(yes))
        let meanwhile = try await elements(1, "the toast meanwhile")
        let held = try XCTUnwrap(meanwhile.first).frame
        overlay.show(confirm: ask("Clear chat history?", nil, "Clear"))
        let next = try await elements(3, "the next one")
        let clear = try XCTUnwrap(next.first { $0.label == "Clear" }).frame
        XCTAssertFalse(taken(clear), "the next question answers at once")
        overlay.linger = 0.05
        XCTAssertTrue(overlay.tapConfirm(false))
        for _ in 0 ..< 200 where window.frame.height > 100 { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertLessThan(window.frame.height, 100, "then the window is the pill again")
        let pill = try await elements(1, "the toast alone")
        let alone = try XCTUnwrap(pill.first).frame
        XCTAssertFalse(taken(alone))
        XCTAssertEqual(window.frame.minY + alone.minY, held.minY, accuracy: 0.6, "which has not moved")
        XCTAssertEqual(window.frame.minX + alone.minX, held.minX, accuracy: 0.6)
        overlay.show(toast: nil)
        XCTAssertNil(overlay.windowView)
        overlay.show(confirm: ask())
        XCTAssertTrue(overlay.tapConfirm(false))
        for _ in 0 ..< 200 where overlay.windowView != nil { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertNil(overlay.windowView, "and gone with nothing to show")
    }

    /// The Coach's own question (its sheet at the screen's bottom, over the composer and the tab bar) holds the second tap
    /// off as a card over Settings does: not the answer's toast in its place, not the next question, not the keys of what
    /// is under it, not VoiceOver, and not a binding that is going.
    func testTheSecondTapOnTheCoachsOwnQuestionReachesNothingBehindIt() async throws {
        over = false
        overlay.answer = { [weak self] _, _ in self?.overlay.show(confirm: nil) }
        overlay.linger = 60
        overlay.setAnchor(170)
        overlay.show(confirm: ask("Restore previous programme?", nil, "Restore"))
        XCTAssertEqual(overlay.confirmStyle, .coach)
        let first = try await elements(3, "open"), screen = window.frame
        let yes = try XCTUnwrap(first.first { $0.label == "Restore" }).frame
        func taken(_ f: CGRect) -> Bool { window.hitTest(CGPoint(x: f.midX, y: f.midY), with: nil) === window }
        XCTAssertFalse(taken(yes), "the button's own")
        XCTAssertTrue(window.canBecomeKey)
        XCTAssertTrue(overlay.tapConfirm(true))
        XCTAssertNil(overlay.confirm)
        XCTAssertTrue(overlay.windowView === window, "its window stays")
        XCTAssertTrue(taken(yes), "and takes the second tap")
        XCTAssertFalse(window.canBecomeKey, "without taking the keys from the composer")
        // a message at once, in its place under the header
        overlay.show(toast: toast("Previous programme restored", undo: "u1"))
        XCTAssertEqual(window.frame, screen)
        XCTAssertTrue(taken(yes))
        let toastUp = try await elements(1, "the toast meanwhile")
        let held = try XCTUnwrap(toastUp.first).frame
        // a second question answers at once
        overlay.show(confirm: ask("Clear chat history?", nil, "Clear"))
        let next = try await elements(3, "the next one")
        XCTAssertFalse(taken(try XCTUnwrap(next.first { $0.label == "Clear" }).frame))
        XCTAssertTrue(window.canBecomeKey)
        overlay.linger = 0.05
        XCTAssertTrue(overlay.tapConfirm(false))
        for _ in 0 ..< 200 where window.frame.height > 200 { try await Task.sleep(nanoseconds: 50_000_000) }
        let strip = try await elements(1, "the toast alone")
        let alone = try XCTUnwrap(strip.first).frame
        XCTAssertLessThan(window.frame.height, 200, "then the window is the toast's strip")
        XCTAssertFalse(taken(alone))
        XCTAssertEqual(window.frame.minY + alone.minY, held.minY, accuracy: 0.6, "which has not moved")
        overlay.show(toast: nil)
        XCTAssertNil(overlay.windowView)
        overlay.show(confirm: ask())
        XCTAssertTrue(overlay.tapConfirm(false))
        XCTAssertNotNil(overlay.windowView)
        for _ in 0 ..< 200 where overlay.windowView != nil { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertNil(overlay.windowView, "and gone with nothing to show")
    }

    /// VoiceOver goes on to what stands behind at once, and a binding that goes leaves no window over the next one's.
    func testNothingIsHeldForVoiceOverOrOnceTheBindingGoes() {
        overlay.linger = 60
        for settings in [true, false] {
            over = settings
            overlay.voiceOver = { true }
            overlay.show(confirm: ask())
            overlay.show(confirm: nil)
            XCTAssertNil(overlay.windowView, "VoiceOver, over Settings: \(settings)")
            overlay.voiceOver = { false }
            overlay.show(confirm: ask())
            overlay.close()
            XCTAssertNil(overlay.windowView, "open at the end, over Settings: \(settings)")
            overlay.show(confirm: ask())
            overlay.show(confirm: nil)
            XCTAssertNotNil(overlay.windowView)
            overlay.close()
            XCTAssertNil(overlay.windowView, "just answered, over Settings: \(settings)")
        }
    }

    /// Said after the row that asked was, "another screen" would take VoiceOver from it to the top of the list.
    func testAQuestionsEndLeavesVoiceOverToTheRowThatAsked() throws {
        var said: [String] = [], returns = true
        overlay.postScreen = { said.append($0 == nil ? "top" : "question") }
        overlay.returnsFocus = { returns }
        overlay.show(confirm: ask())
        overlay.show(confirm: nil)
        XCTAssertEqual(said, ["question"], "the native Settings says its row itself")
        returns = false
        overlay.show(confirm: ask())
        overlay.show(confirm: nil)
        XCTAssertEqual(said, ["question", "question", "top"], "no row asked: the screen from its top")
        // over the Coach nothing changed, whatever the native Settings would say
        said = []
        returns = true
        over = false
        overlay.show(confirm: ask())
        overlay.show(confirm: nil)
        XCTAssertEqual(said, ["question", "top"])
    }

    /// The pill's own window is whole points wide and high and the pill is not: over a question, in the window that is the
    /// screen, and in its own it stands on the same place to the pixel, whatever its words and the text's size.
    func testThePillStandsOnOnePlaceInBothWindows() async throws {
        for room in Self.rooms {
            for (size, words, undo) in [(TextSize.large, "Previous programme restored", nil), (.large, "Name saved", "u1"), (.xLarge, "Chat history cleared", nil),
                                        (.xxLarge, "Programme reset", "u1"), (.xxLarge, String(repeating: "That did not go through. ", count: 5), nil)] {
                make(room: room)
                overlay.setRoom(RoomTheme.defaults(room, textSize: size))
                let what = "\(room) \(size) \(words)"
                overlay.linger = 60
                overlay.show(confirm: ask())
                overlay.show(confirm: nil)
                overlay.show(toast: toast(words, undo: undo))
                let screen = window.frame
                let held = try await elements(1, "\(what): over the question's window").map(\.frame)
                overlay.linger = 0.05
                overlay.show(confirm: ask())
                overlay.show(confirm: nil)
                overlay.show(toast: toast(words, undo: undo))   // its time anew
                for _ in 0 ..< 200 where window.frame.height == screen.height { try await Task.sleep(nanoseconds: 50_000_000) }
                XCTAssertLessThan(window.frame.height, 200, "\(what): its own window")
                let alone = try await elements(1, "\(what): alone").map { $0.frame.offsetBy(dx: self.window.frame.minX, dy: self.window.frame.minY) }
                XCTAssertEqual(alone.count, held.count, what)
                for (a, h) in zip(alone, held) {
                    XCTAssertEqual(a.minX, h.minX, accuracy: 0.05, "\(what): x")
                    XCTAssertEqual(a.minY, h.minY, accuracy: 0.05, "\(what): y")
                }
                overlay.show(toast: nil)
            }
        }
    }

    // MARK: The toast

    /// The pill ends 16 above the bar, in the middle, no wider than its words need; above the home indicator with the bar
    /// away, above the keyboard while that is up; and it moves as they do.
    func testThePillStandsAboveTheBar() async throws {
        for room in Self.rooms {
            make(room: room)
            overlay.show(toast: toast("Chat history cleared"))
            XCTAssertEqual(overlay.toastStyle, .tab)
            let screen = window.windowScene?.screen.bounds ?? UIScreen.main.bounds
            var f = window.frame
            XCTAssertEqual(f.height, 44, accuracy: 1, "\(room): 20 and 12 above and below")
            XCTAssertEqual(f.maxY, screen.maxY - 83 - 16, accuracy: 0.6, "\(room)")
            XCTAssertEqual(f.midX, screen.midX, accuracy: 0.6, "\(room)")
            XCTAssertTrue((120 ... 240).contains(f.width), "\(room): \(f)")
            _ = try await elements(1, "\(room)")
            let theme = RoomTheme.defaults(room), image = try shot("toast", room)
            XCTAssertTrue(CoachHomeStoreTests.isColour(image, CGPoint(x: 12, y: f.height / 2), OverlayPaint(theme.flavor).pill), "\(room): \(CoachHomeStoreTests.pixel(image, CGPoint(x: 12, y: f.height / 2)))")
            bar = 0
            overlay.barMoved()
            f = window.frame
            XCTAssertEqual(f.maxY, screen.maxY - overlay.bottomInset - 16, accuracy: 0.6, "\(room): above the home indicator")
            bar = 83
            overlay.barMoved()
            XCTAssertEqual(window.frame.maxY, screen.maxY - 83 - 16, accuracy: 0.6, "\(room): the bar is back")
            let keys = CGRect(x: 0, y: screen.maxY - 336, width: screen.width, height: 336)
            NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil, userInfo: [UIResponder.keyboardFrameEndUserInfoKey: keys])
            XCTAssertEqual(window.frame.maxY, screen.maxY - 336 - 16, accuracy: 0.6, "\(room): above the keyboard")
            NotificationCenter.default.post(name: UIResponder.keyboardWillHideNotification, object: nil, userInfo: [UIResponder.keyboardFrameEndUserInfoKey: keys])
            XCTAssertEqual(window.frame.maxY, screen.maxY - 83 - 16, accuracy: 0.6, "\(room): the keyboard is down")
            overlay.show(toast: nil)
        }
    }

    /// Over a sheet as tall as the screen there is no room for it: it stands under the iPhone's clock then, where it covers a
    /// title and not the button at the sheet's foot; under a question's scrim too.
    func testThePillStandsUnderTheClockWhereThereIsNoRoom() async throws {
        bar = 800
        overlay.show(toast: toast("Chat history cleared"))
        XCTAssertEqual(window.frame.minY, overlay.topInset + 8, accuracy: 0.6)
        XCTAssertEqual(window.frame.height, 44, accuracy: 1)
        let wide = window.frame.width
        overlay.show(confirm: ask())
        _ = try await elements(3, "a question under it")
        let image = try shot("toast-clock", .heavyweight), pill = OverlayPaint(overlay.theme.flavor).pill
        let x = window.frame.width / 2 - wide / 2 + 12, top = overlay.topInset + 8
        XCTAssertTrue(CoachHomeStoreTests.isColour(image, CGPoint(x: x, y: top + 22), pill), "\(CoachHomeStoreTests.pixel(image, CGPoint(x: x, y: top + 22)))")
        XCTAssertFalse(CoachHomeStoreTests.isColour(image, CGPoint(x: x, y: top - 4), pill))
    }

    /// A failure is on the room's red; one with Undo keeps the pill, whose Undo is pressed over the pill's whole height.
    func testAFailureIsRedAndUndoAnswers() async throws {
        for room in Self.rooms {
            let theme = RoomTheme.defaults(room)
            XCTAssertEqual(SettingsToastView.colors(toast("No", style: "err"), theme).fill, theme.rgba(.red))
            XCTAssertEqual(SettingsToastView.colors(toast("No", style: "pr"), theme).fill, OverlayPaint(theme.flavor).pill)
        }
        overlay.show(toast: toast("Programme reset", undo: "u1"))
        let plain = SettingsToastView.size(toast("Programme reset"), theme: overlay.theme, width: 390).width
        XCTAssertGreaterThan(window.frame.width, plain + 40, "Undo beside the words")
        _ = try await elements(1, "undo")
        try shot("toast-undo", .heavyweight)
        XCTAssertTrue(overlay.tapUndo())
        XCTAssertEqual(answers, ["undo u1"])
        XCTAssertNil(overlay.toast)
    }

    /// Long words wrap inside the screen less 24 at each side.
    func testLongWordsWrap() {
        let s = SettingsToastView.size(toast(String(repeating: "That did not go through. ", count: 5)), theme: overlay.theme, width: 320)
        XCTAssertLessThanOrEqual(s.width, 320 - 48)
        XCTAssertEqual((s.height - 24).truncatingRemainder(dividingBy: 20), 0, accuracy: 1, "whole lines: \(s)")
        XCTAssertGreaterThan(s.height, 60)
    }

    /// A toast of the Coach's kind with no header to hang from stands 8 px under the status bar, on whatever phone: alone,
    /// over an open question (whose window is the key one then) and in the moment after its answer.
    func testACoachToastStandsUnderTheStatusBarInEveryWindow() async throws {
        let app = PhoneWindow(frame: CGRect(x: 0, y: 0, width: 430, height: 932))
        app.insets = UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)   // a 14 Pro Max; the fallback with no window is 47
        var keyed = false   // the overlay's window is the key one, as from a question's coming until after its answer
        overlay.beside = { _ in keyed ? nil : app }
        over = false
        overlay.show(toast: toast("Disconnected", undo: "u0"))
        overlay.hideToast?.cancel()   // it stays: a slow machine takes longer over what follows than any toast stands
        func top(_ what: String) async throws -> CGFloat {
            let e = try await elements(1, what)
            return window.frame.minY + (try XCTUnwrap(e.first { $0.label.contains("Disconnected") }, "\(what): \(e)")).frame.minY
        }
        XCTAssertEqual(window.frame.minY, 67, accuracy: 0.1)
        let alone = try await top("alone")
        over = true
        overlay.linger = 60
        overlay.show(confirm: ask())
        keyed = true
        overlay.setRoom(RoomTheme.defaults(.lime))
        XCTAssertEqual(overlay.topInset, 59, "under an open question")
        overlay.setRoom(RoomTheme.defaults(.heavyweight))
        overlay.show(confirm: nil)
        keyed = false
        var y = try await top("after its answer")
        XCTAssertEqual(y, alone, accuracy: 0.1, "after its answer")
        over = false
        overlay.show(toast: toast("Disconnected", undo: "u1"))
        y = try await top("one that comes then")
        XCTAssertEqual(y, alone, accuracy: 0.1, "one that comes then")
    }

    // MARK: Whose look

    /// Over the Coach both are as they were; one shown over Settings keeps its look when the tab changes under it, and one
    /// shown over the Coach its own.
    func testEachKeepsTheLookOfTheTabItWasShownOver() {
        over = false
        overlay.show(toast: toast("Saved"))
        XCTAssertEqual(overlay.toastStyle, .coach)
        XCTAssertEqual(window.frame.width, (window.windowScene?.screen.bounds ?? UIScreen.main.bounds).width, "the strip under the header")
        over = true
        overlay.barMoved()
        XCTAssertEqual(overlay.toastStyle, .coach)
        overlay.show(confirm: ask())
        XCTAssertEqual(overlay.confirmStyle, .tab)
        XCTAssertEqual(overlay.toastStyle, .coach, "each its own")
        over = false
        overlay.setAnchor(120)
        XCTAssertEqual(overlay.confirmStyle, .tab)
        XCTAssertEqual(overlay.describe()["style"] as? String, "settings")
    }
}
#endif
