#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The full workout in the Log's slot, over its list and under the web view (build 68): the workout under way, and its
/// summary once it is filed. The tab root says when it is there; it draws the store's model, whatever that is.
@MainActor
final class WorkoutFullController: UIViewController, NativeTabFront {
    let store: WorkoutStore
    let host: UIHostingController<WorkoutScreen>
    /// How far what stands at the bottom reaches up from the screen's edge: the shell's toasts go over it.
    private(set) var over: CGFloat = 0 { didSet { if over != oldValue { store.hooks.floated() } } }
    /// The water of a rest stands under the iPhone's clock.
    private(set) var darkAtTheTop = false { didSet { if darkAtTheTop != oldValue { setNeedsStatusBarAppearanceUpdate() } } }
    /// The sheet over it: all the exercises, the next set's numbers, or a set that is put right.
    private(set) lazy var sheets = SheetSlot<WorkoutSheet>(over: self, wanted: { [store] in store.desk.sheet?.rawValue }, make: { [store] _, gone in
        WorkoutSheet(store: store) {
            gone()
            store.sheetGone()
        }
    }, refused: { [store] in store.sheetGone() }, moved: { [store] in store.hooks.floated() })

    init(store: WorkoutStore) {
        self.store = store
        let ear = Ear()
        host = UIHostingController(rootView: WorkoutScreen(store: store, reached: { ear.reached($0) }, sunk: { ear.sunk($0) }))
        super.init(nibName: nil, bundle: nil)
        ear.reached = { [weak self] h in self?.over = h }
        ear.sunk = { [weak self] on in self?.darkAtTheTop = on }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Hands the screen's words on, which is made before the controller is.
    @MainActor private final class Ear {
        var reached: (CGFloat) -> Void = { _ in }
        var sunk: (Bool) -> Void = { _ in }
    }

    var front: UIView? { host.view }

    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        host.didMove(toParent: self)
        let ear = TouchEar(target: nil, action: nil)
        ear.cancelsTouchesInView = false
        ear.delaysTouchesEnded = false
        ear.heard = { [weak self] in self?.store.touched() }
        view.addGestureRecognizer(ear)
    }

    /// The iPhone's share sheet with the finished workout's picture.
    func share(_ png: Data, as name: String) {
        PictureSheet.show(png, as: ProgressDeck.fileName(name, of: "workout"), over: self, paper: store.model?.paper) { [store] in
            store.hooks.toast(ToastRequest(text: ProgressStore.noPicture, style: "err", undo: nil))
        }
    }
}

/// Hears of every finger that comes down on the view it is on, and takes none.
final class TouchEar: UIGestureRecognizer {
    var heard: () -> Void = {}

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        heard()
        state = .failed
    }
}
#endif
