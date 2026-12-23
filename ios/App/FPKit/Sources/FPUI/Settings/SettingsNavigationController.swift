#if os(iOS)
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import FPCore

/// The native Settings tab's stack (build 65): the list at its root and a screen for each page open over it, all drawn
/// from the store's newest model, under the system's own bar with its back button and its swipe. Until the page's first
/// model it is the first frame's room (`room`, `paper`: what the shell read before any model) edge to edge.
///
/// The store's `path` and the stack follow each other: a press, a route or a page that leaves the model changes the path
/// and the stack goes after it; a back button, a swipe that finished or the back button's menu changes the stack and the
/// path goes after that. A swipe let go halfway changes nothing. While a move is under way nothing else touches the
/// stack: what the path asks then is done once it has ended.
@MainActor
public final class SettingsNavigationController: UINavigationController, UINavigationControllerDelegate, UIDocumentPickerDelegate, SettingsStage {
    /// The page's newest model and where the presses go.
    let store: SettingsStore
    private let firstRoom: Room
    private let firstPaper: Bool
    private let list: SettingsScreenController
    /// The path changed while a move was under way.
    private var behind = false
    /// A move this side asked for is under way: UIKit may still answer the stack before it, which says nothing.
    private var following = false
    /// The row whose file picker is up, and the picker.
    private var picking: String?
    private weak var picker: UIDocumentPickerViewController?
    /// VoiceOver goes to this once a page is there (a test's own).
    var focusScreen: (UIView) -> Void = { UIAccessibility.post(notification: .screenChanged, argument: $0) }

    public init(store: SettingsStore, room: Room, paper: Bool) {
        self.store = store
        firstRoom = room
        firstPaper = paper
        list = SettingsScreenController(store: store, page: nil, room: room, paper: paper)
        super.init(nibName: nil, bundle: nil)
        setViewControllers([list], animated: false)
        delegate = self
        store.stage = self
        modelChanged()
        if !store.path.isEmpty { pathChanged(animated: false) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        navigationBar.prefersLargeTitles = false
        dress()
        NotificationCenter.default.addObserver(self, selector: #selector(keysAreUp), name: UIResponder.keyboardDidShowNotification, object: nil)
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // the list's own title stands beside the clock's edge, where the empty bar would be
        list.standUnder(bar: navigationBar.frame.maxY - view.safeAreaInsets.top)
    }

    /// The tab was left, or something covers the stack: no field keeps the keys.
    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        endEditing()
    }

    // MARK: The room

    private var paper: Bool { store.model?.paper ?? firstPaper }
    private var tokens: Tokens { store.model?.tokens ?? Tokens.defaults(for: firstRoom, paper: firstPaper) }

    public override var preferredStatusBarStyle: UIStatusBarStyle { paper ? .darkContent : .lightContent }
    public override var childForStatusBarStyle: UIViewController? { nil }

    func modelChanged() {
        if isViewLoaded { dress() }
        for screen in screens { screen.titled() }
    }

    private func dress() {
        let style: UIUserInterfaceStyle = paper ? .light : .dark
        if overrideUserInterfaceStyle != style {
            overrideUserInterfaceStyle = style
            setNeedsStatusBarAppearanceUpdate()
        }
        view.backgroundColor = UIColor(rgba: tokens.color(.bg))
        navigationBar.tintColor = UIColor(rgba: tokens.color(.text))
    }

    // MARK: The stack

    private var screens: [SettingsScreenController] { viewControllers.compactMap { $0 as? SettingsScreenController } }
    private var shown: [String] { pages(in: viewControllers[...]) }
    private func pages(in stack: ArraySlice<UIViewController>) -> [String] { stack.compactMap { ($0 as? SettingsScreenController)?.page } }

    func pathChanged(animated: Bool) {
        guard transitionCoordinator == nil else {
            behind = true
            return
        }
        behind = false
        let path = store.path
        guard path != shown else { return }
        endEditing()
        let open = Dictionary(screens.map { ($0.page ?? "", $0) }, uniquingKeysWith: { a, _ in a })
        let pages = path.map { open[$0] ?? SettingsScreenController(store: store, page: $0, room: firstRoom, paper: firstPaper) }
        following = true
        setViewControllers([list] + pages, animated: animated && viewIfLoaded?.window != nil)
        if transitionCoordinator == nil { following = false }
    }

    public func navigationController(_ nc: UINavigationController, willShow vc: UIViewController, animated: Bool) {
        guard let move = transitionCoordinator else { return stackMoved() }
        // the stack read here may be the old one or the new one: what it will be ends in the screen that comes
        let coming = viewControllers.firstIndex(of: vc).map { pages(in: viewControllers[...$0]) }
        if move.isInteractive {
            // a swipe back: nothing is decided until the finger lifts
            move.notifyWhenInteractionChanges { [weak self] context in
                if !context.isCancelled { self?.stackMoved(to: coming) }
            }
        } else {
            stackMoved(to: coming)
        }
        move.animate(alongsideTransition: nil) { [weak self] _ in
            // at once, or a back button in the same moment is taken for this move's own; the rest after it, since UIKit
            // still counts the move as under way in here
            self?.following = false
            DispatchQueue.main.async { self?.moveEnded() }
        }
    }

    public func navigationController(_ nc: UINavigationController, didShow vc: UIViewController, animated: Bool) {
        if transitionCoordinator == nil { moveEnded() }
        // a page that has come is read from its title on
        if let screen = vc as? SettingsScreenController, screen !== list, screen !== announced { focusScreen(screen.titleLabel) }
        announced = vc
    }

    private weak var announced: UIViewController?

    /// UIKit changed the stack by itself: the path is what stands.
    private func stackMoved(to pages: [String]? = nil) {
        guard !behind, !following else { return }
        store.stackIs(pages ?? shown)
    }

    private func moveEnded() {
        guard transitionCoordinator == nil else { return }
        following = false
        if behind { return pathChanged(animated: true) }
        stackMoved()
        store.landed()
    }

    func endEditing() { viewIfLoaded?.endEditing(true) }

    @objc private func keysAreUp() { store.keysAreUp() }

    func readTitle() {
        if let screen = screens.last, screen !== list { focusScreen(screen.titleLabel) }
    }

    // MARK: A file

    func pickFile(for id: String) {
        guard picking == nil, viewIfLoaded?.window != nil, presentedViewController == nil else { return store.picked(id, nil) }
        picking = id
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: SettingsImport.types, asCopy: true)
        picker.delegate = self
        picker.overrideUserInterfaceStyle = overrideUserInterfaceStyle   // the room's, whatever the phone's
        self.picker = picker
        present(picker, animated: true)
    }

    func dropPicker() {
        picking = nil
        picker?.dismiss(animated: true)
    }

    public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { picked(urls.first) }
    public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { picked(nil) }

    private func picked(_ url: URL?) {
        guard let id = picking else { return }
        picking = nil
        store.picked(id, url)
    }
}

/// What the bar centres: as large as the one label in it, which it lets fade and slide on its own.
private final class SettingsTitleBox: UIView {
    override var intrinsicContentSize: CGSize { subviews.first?.intrinsicContentSize ?? .zero }
    override func sizeThatFits(_ size: CGSize) -> CGSize { subviews.first?.sizeThatFits(size) ?? .zero }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let label = subviews.first else { return }
        // never `frame`: the label may stand moved by its transform
        label.bounds.size = bounds.size
        label.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }
}

/// One screen of the stack: the list, or a page. Its title in the bar is a label of its own, in the room's face: the
/// list's comes only once its large title has scrolled away.
final class SettingsScreenController: UIHostingController<SettingsScreen> {
    /// nil: the list.
    let page: String?
    let titleLabel = UILabel()
    private let titleBox = SettingsTitleBox()
    private let store: SettingsStore
    private let firstTokens: Tokens
    private var titleShown: Bool

    init(store: SettingsStore, page: String?, room: Room, paper: Bool) {
        self.store = store
        self.page = page
        firstTokens = Tokens.defaults(for: room, paper: paper)
        titleShown = page != nil
        super.init(rootView: SettingsScreen(store: store, page: page, room: room, paper: paper))
        if page == nil { rootView.titleGone = { [weak self] in self?.showTitle($0) } }
        titleLabel.textAlignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.accessibilityTraits = .header
        // UIKit sets the title view's own alpha when it lays the bar out: the label inside it keeps its own
        titleBox.addSubview(titleLabel)
        navigationItem.titleView = titleBox
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.backButtonDisplayMode = .minimal
        titled()
        placeTitle()
    }

    @available(*, unavailable)
    @MainActor required dynamic init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    /// The title's words and colour, from the newest model (a page that left it keeps what it had while it slides away).
    func titled() {
        let tokens = store.model?.tokens ?? firstTokens
        let title = page.map { store.page($0)?.title } ?? store.model?.title
        titleLabel.textColor = UIColor(rgba: tokens.color(.text))
        titleLabel.font = FPFonts.uiFont(family: tokens.font(.body), weight: 600, size: 17)
        if let title, titleLabel.text != title {
            titleLabel.text = title
            // what the back button's menu and VoiceOver call this screen
            navigationItem.title = title
        }
        titleBox.invalidateIntrinsicContentSize()
        titleBox.sizeToFit()
    }

    private func showTitle(_ on: Bool) {
        guard on != titleShown else { return }
        titleShown = on
        UIView.animate(withDuration: 0.2) { self.placeTitle() }
    }

    private func placeTitle() {
        titleLabel.alpha = titleShown ? 1 : 0
        titleLabel.transform = titleShown ? .identity : CGAffineTransform(translationX: 0, y: 5)
        titleLabel.isAccessibilityElement = titleShown
    }

    /// The list begins at the status bar's edge, `bar` points higher than UIKit's safe area for it.
    func standUnder(bar: CGFloat) {
        guard bar > 0, abs(additionalSafeAreaInsets.top + bar) > 0.5 else { return }
        additionalSafeAreaInsets.top = -bar
        rootView.bar = bar
    }
}
#endif
