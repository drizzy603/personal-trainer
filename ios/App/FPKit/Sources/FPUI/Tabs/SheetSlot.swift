#if os(iOS)
import SwiftUI
import UIKit

// A sheet of the iPhone's over a native screen, over the tab bar too: the Log's forms, and those of the open workout.

/// What brings a sheet up and takes it down: UIKit (a test's own stand-in: with no app around the tests UIKit never ends a
/// sheet's way up and takes no dismissal of one, animated or not).
@MainActor
protocol FormSheets: AnyObject {
    func bring(_ sheet: UIViewController, over host: UIViewController, done: @escaping () -> Void)
    func send(_ sheet: UIViewController, done: @escaping () -> Void)
    /// The sheet is over its host still, on its way up, standing or on its way down.
    func stands(_ sheet: UIViewController) -> Bool
}

/// The iPhone's own: the sheet slides up and down.
@MainActor
final class UIKitFormSheets: FormSheets {
    func bring(_ sheet: UIViewController, over host: UIViewController, done: @escaping () -> Void) {
        host.present(sheet, animated: true, completion: done)
    }

    func send(_ sheet: UIViewController, done: @escaping () -> Void) { sheet.dismiss(animated: true, completion: done) }

    func stands(_ sheet: UIViewController) -> Bool { sheet.presentingViewController != nil }
}

/// A sheet that is told when it stands.
@MainActor
protocol RisingSheet: UIViewController {
    /// UIKit has brought it up, and takes a dismissal.
    var up: Bool { get set }
    /// How far it reaches up from the screen's bottom edge (0: not on the glass yet), and who hears that it changed.
    var reach: CGFloat { get }
    var moved: () -> Void { get set }
}

/// The one sheet a controller has over it: up while something is wanted there, gone when nothing is. What is wanted has a
/// kind: another one of the same kind is drawn by the sheet that is up, and one of another kind takes its place once that
/// one has gone. UIKit takes no dismissal while it still brings a sheet up, and no other sheet while one is on its way:
/// whatever comes meanwhile waits.
@MainActor
final class SheetSlot<Sheet: RisingSheet> {
    /// The sheet that is up, or on its way up.
    private(set) weak var sheet: Sheet? { didSet { if sheet !== oldValue { moved() } } }
    private var kind: String?
    /// The one that slides away, or waits to stand before it can.
    private var leaving: Sheet?
    var sheets: FormSheets = UIKitFormSheets()
    /// How long it waits for whatever else of the iPhone's is up: where a menu's row asks for a sheet, the menu may still be on
    /// its way out once there is something to show.
    var patience: TimeInterval = 0
    /// Since when it has waited.
    private var waits: TimeInterval?

    private unowned let host: UIViewController
    private let wanted: () -> String?
    private let make: (_ kind: String, _ gone: @escaping () -> Void) -> Sheet
    /// Something else of the iPhone's is up and stays (`patience`): no sheet comes over it, and what was wanted is given up.
    private let refused: () -> Void
    /// `reach` changed.
    private let moved: () -> Void

    /// How far the sheet that is up reaches from the screen's bottom edge: the shell's messages go over it. 0 with none, and
    /// from the moment it is to go.
    var reach: CGFloat { sheet?.reach ?? 0 }

    /// wanted: the kind of the sheet there is to be; nil: none. make: a new one, which calls `gone` when a finger has dragged
    /// it away.
    init(over host: UIViewController, wanted: @escaping () -> String?, make: @escaping (_ kind: String, _ gone: @escaping () -> Void) -> Sheet, refused: @escaping () -> Void, moved: @escaping () -> Void) {
        self.host = host
        self.wanted = wanted
        self.make = make
        self.refused = refused
        self.moved = moved
    }

    /// Something is wanted there, another thing, or nothing any more.
    func follow() {
        let want = wanted()
        if let old = sheet, want != kind {
            sheet = nil
            leaving = old
            return close(old)
        }
        guard let want else { return waits = nil }
        // one that is still on its way out brings the next one up when it has gone (`close`)
        if let old = leaving, !sheets.stands(old) { leaving = nil }
        guard sheet == nil, leaving == nil, host.viewIfLoaded?.window != nil else { return }
        guard host.presentedViewController == nil else { return wait() }
        waits = nil
        let new = make(want) { [weak self] in self?.sheet = nil }
        new.moved = { [weak self, weak new] in if let self, self.sheet === new { self.moved() } }
        sheet = new
        kind = want
        sheets.bring(new, over: host) { [weak self, weak new] in
            guard let self, let new else { return }
            new.up = true
            if self.leaving === new { self.close(new) }
        }
    }

    private func wait() {
        let now = ProcessInfo.processInfo.systemUptime, since = waits ?? now
        guard now - since < patience else {
            waits = nil
            return refused()
        }
        guard waits == nil else { return }
        waits = now
        look()
    }

    /// Again and again until it has gone, or the time is up.
    private func look() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.waits != nil else { return }
                self.follow()
                if self.waits != nil { self.look() }
            }
        }
    }

    private func close(_ old: Sheet) {
        guard old.up else { return }
        sheets.send(old) { [weak self] in
            guard let self, self.leaving === old else { return }
            self.leaving = nil
            self.follow()
        }
    }
}

/// A sheet as tall as what it draws, then large. It closes nothing by itself but under a finger, which it tells (`dragged`).
/// What it draws has a hosting controller of its own inside it (`form`), so that what rests (`restView`) lies beside that
/// one's view and never in it: SwiftUI reports a view of ours in a hosting controller's view as a fault ("may result in a
/// broken view hierarchy").
@MainActor
class FittedSheet<Content: View>: UIViewController, UISheetPresentationControllerDelegate, RisingSheet {
    let form: UIHostingController<Content>
    private let dragged: () -> Void
    /// How high its content is without the safe area under it (0: not laid out yet).
    private(set) var tall: CGFloat = 0
    var up = false { didSet { if up, !oldValue { stood() } } }
    private(set) var reach: CGFloat = 0 { didSet { if reach != oldValue { moved() } } }
    var moved: () -> Void = {}
    /// How long it takes no touch once it stands: it comes up under the finger that pressed its button, and its Save stands
    /// where that button was. The second of two taps, 0.7 s after the first, pressed it and filed a weigh-in nobody meant
    /// (27 Dec: the weight form is whole with nothing typed); one above the sheet took it down again on its way up, and
    /// until it has rested no finger does.
    private let rest: TimeInterval
    /// Over its content from the moment the view is made until it has stood for `rest`: a touch that begins on it is lost.
    private let restView = RestView()
    private var standing = false
    private var resting = true
    /// Which rest is the last one: only its own end takes the view away.
    private var rests = 0

    /// paper: the room's look, whatever the phone's (nil: not known).
    init(_ content: Content, paper: Bool?, rest: TimeInterval, dragged: @escaping () -> Void) {
        self.dragged = dragged
        self.rest = rest
        form = UIHostingController(rootView: content)
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        isModalInPresentation = rest > 0
        if let paper { overrideUserInterfaceStyle = paper ? .light : .dark }
        guard let sheet = sheetPresentationController else { return }
        sheet.detents = [.custom(identifier: .init("fits")) { [weak self] context in
            let most = context.maximumDetentValue
            return min(self.map { $0.tall > 0 ? $0.tall : most * 0.6 } ?? most, most)
        }, .large()]
        sheet.prefersGrabberVisible = true
        sheet.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(form)
        form.view.frame = view.bounds
        form.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(form.view)
        form.didMove(toParent: self)
        if rest > 0, resting { lay() }
    }

    private func lay() {
        restView.takes = { _ in true }
        restView.frame = view.bounds
        restView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(restView)
    }

    /// Something else stands on it now, under the finger that put it there: that takes no touch for as long, either.
    func restAgain() {
        guard standing, rest > 0 else { return }
        (resting, rests) = (true, rests + 1)
        lay()
        endRest(after: rest)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        measure()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        measure()
        stood()
    }

    private func measure() {
        reach = view.window.map { max(0, $0.bounds.maxY - view.convert(view.bounds, to: $0).minY) } ?? 0
    }

    /// Once, at whichever comes first: its slot's word that UIKit has brought it up (`up`), or UIKit's own.
    private func stood() {
        guard !standing else { return }
        standing = true
        guard rest > 0 else { return resting = false }
        endRest(after: rest)
    }

    private func endRest(after seconds: TimeInterval) {
        let n = rests
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.rests == n else { return }
                self.resting = false
                self.restView.removeFromSuperview()
                self.isModalInPresentation = false
            }
        }
    }

    /// Its content is as high as this now.
    func grow(_ height: CGFloat) {
        guard abs(height - tall) > 0.5 else { return }
        let first = tall == 0
        tall = height
        guard let sheet = sheetPresentationController else { return }
        if first { sheet.invalidateDetents() } else { sheet.animateChanges { sheet.invalidateDetents() } }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { dragged() }
}
#endif
