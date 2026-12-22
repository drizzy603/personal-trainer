#if os(iOS)
import UIKit
import FPCore

/// The native Settings tab's stack (build 65): the list at its root and a pushed screen for each of its pages, all drawn
/// from the store's newest model. So far it is the first frame's room (`room`, `paper`: what the shell read before any
/// model) edge to edge, as the native Coach tab's root is until its first model.
@MainActor
public final class SettingsNavigationController: UINavigationController {
    /// The page's newest model and where the presses go.
    let store: SettingsStore

    public init(store: SettingsStore, room: Room, paper: Bool) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
        let root = UIViewController()
        root.view.backgroundColor = UIColor(rgba: Tokens.defaults(for: room, paper: paper).color(.bg))
        setViewControllers([root], animated: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
#endif
