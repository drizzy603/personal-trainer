#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The stack of a native tab whose pages a store keeps (Settings, build 65; Progress, build 66): a first screen and a
// screen for each page open over it, under the system's own bar with its back button and its swipe.

/// What a store asks of the stack that draws it. Every call comes on the main thread, after the store has changed.
@MainActor
protocol TabStage: AnyObject {
    /// `path` changed: the stack follows it.
    func pathChanged(animated: Bool)
    /// A newer model, or none: the room, the titles.
    func modelChanged()
    /// Whatever field is being typed in lets go of the keys.
    func endEditing()
    /// VoiceOver goes to the title of the page on top.
    func readTitle()
}

/// What a stack follows and tells.
@MainActor
protocol TabPages: AnyObject {
    /// The pages open over the first screen, outermost first; each stands there once.
    var path: [String] { get }
    /// The newest model's room (nil before the first).
    var look: (any NativeTabModel)? { get }
    /// UIKit's own way back (the back button, a swipe that finished, its long press menu) left these pages open.
    func stackIs(_ now: [String])
    /// A screen has come to rest.
    func landed()
}

/// One screen's content, in a scroll view of its own.
@MainActor
protocol TabScreenContent: View {
    /// The first screen only: its large title has scrolled away under the bar, or is back.
    var titleGone: (Bool) -> Void { get set }
    /// The bar's height, which the first screen's own title stands in (a page's words start under it).
    var bar: CGFloat { get set }
}

/// One screen of the stack.
@MainActor
protocol TabScreen: UIViewController {
    /// nil: the first screen.
    var page: String? { get }
    /// Its title in the bar.
    var titleLabel: UILabel { get }
    /// It is in sight there.
    var titleShown: Bool { get }
    /// The title's words and colour, from the newest model.
    func titled()
    /// The first screen begins at the status bar's edge, `bar` points higher than UIKit's safe area for it.
    func standUnder(bar: CGFloat)
}

/// The pages' `path` and the stack follow each other: a press, a route or a page that goes changes the path and the stack
/// goes after it; a back button, a swipe that finished or the back button's menu changes the stack and the path goes after
/// that. A swipe let go halfway changes nothing. While a move is under way nothing else touches the stack: what the path
/// asks then is done once it has ended. Until the page's first model it is the first frame's room (`room`, `paper`: what
/// the shell read before any model) edge to edge.
@MainActor
class TabStackController: UINavigationController, UINavigationControllerDelegate, TabStage {
    private let pages: any TabPages
    private let firstRoom: Room
    private let firstPaper: Bool
    private let first: any TabScreen
    private let make: (_ page: String?) -> any TabScreen
    /// The path changed while a move was under way.
    private var behind = false
    /// A move this side asked for is under way: UIKit may still answer the stack before it, which says nothing.
    private var following = false
    /// The first screen has a control of its own beside its large title (Progress' week). It stands under the empty bar, which
    /// swallowed every touch on it: the bar takes none until the title is in it, or a page is open.
    var barLetsThrough = false { didSet { letThrough() } }
    /// VoiceOver goes to this once a page is there (a test's own).
    var focusScreen: (UIView) -> Void = { UIAccessibility.post(notification: .screenChanged, argument: $0) }

    init(pages: any TabPages, room: Room, paper: Bool, make: @escaping (_ page: String?) -> any TabScreen) {
        self.pages = pages
        self.make = make
        firstRoom = room
        firstPaper = paper
        first = make(nil)
        super.init(nibName: nil, bundle: nil)
        setViewControllers([first], animated: false)
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationBar.prefersLargeTitles = false
        dress()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // the first screen's own title stands beside the clock's edge, where the empty bar would be
        first.standUnder(bar: navigationBar.frame.maxY - view.safeAreaInsets.top)
        letThrough()
    }

    fileprivate func letThrough() {
        guard barLetsThrough else { return }
        navigationBar.isUserInteractionEnabled = topViewController !== first || transitionCoordinator != nil || first.titleShown
    }

    /// The tab was left, or something covers the stack: no field keeps the keys.
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        endEditing()
    }

    func endEditing() { viewIfLoaded?.endEditing(true) }

    // MARK: The room

    private var paper: Bool { pages.look?.paper ?? firstPaper }
    private var tokens: Tokens { pages.look?.tokens ?? Tokens.defaults(for: firstRoom, paper: firstPaper) }

    override var preferredStatusBarStyle: UIStatusBarStyle { paper ? .darkContent : .lightContent }
    override var childForStatusBarStyle: UIViewController? { nil }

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

    private var screens: [any TabScreen] { viewControllers.compactMap { $0 as? any TabScreen } }
    private var shown: [String] { names(in: viewControllers[...]) }
    private func names(in stack: ArraySlice<UIViewController>) -> [String] { stack.compactMap { ($0 as? any TabScreen)?.page } }

    func pathChanged(animated: Bool) {
        guard transitionCoordinator == nil else {
            behind = true
            return
        }
        behind = false
        let path = pages.path
        guard path != shown else { return }
        endEditing()
        let open = Dictionary(screens.map { ($0.page ?? "", $0) }, uniquingKeysWith: { a, _ in a })
        let next = path.map { open[$0] ?? make($0) }
        following = true
        setViewControllers([first] + next, animated: animated && viewIfLoaded?.window != nil)
        if transitionCoordinator == nil { following = false }
    }

    func navigationController(_ nc: UINavigationController, willShow vc: UIViewController, animated: Bool) {
        letThrough()
        guard let move = transitionCoordinator else { return stackMoved() }
        // the stack read here may be the old one or the new one: what it will be ends in the screen that comes
        let coming = viewControllers.firstIndex(of: vc).map { names(in: viewControllers[...$0]) }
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

    func navigationController(_ nc: UINavigationController, didShow vc: UIViewController, animated: Bool) {
        if transitionCoordinator == nil { moveEnded() }
        // a page that has come is read from its title on
        if let screen = vc as? any TabScreen, screen !== first, screen !== announced { focusScreen(screen.titleLabel) }
        announced = vc
    }

    private weak var announced: UIViewController?

    /// UIKit changed the stack by itself: the path is what stands.
    private func stackMoved(to names: [String]? = nil) {
        guard !behind, !following else { return }
        pages.stackIs(names ?? shown)
    }

    private func moveEnded() {
        guard transitionCoordinator == nil else { return }
        following = false
        letThrough()
        if behind { return pathChanged(animated: true) }
        stackMoved()
        pages.landed()
    }

    func readTitle() {
        if let screen = screens.last, screen !== first { focusScreen(screen.titleLabel) }
    }
}

/// What the bar centres: as large as the one label in it, which it lets fade and slide on its own. Never of no size, as a
/// label without words is (a page before its answer): iOS 26 leaves such a title out of the bar, and leaves it out for good.
private final class TabTitleBox: UIView {
    override var intrinsicContentSize: CGSize { some(subviews.first?.intrinsicContentSize) }
    override func sizeThatFits(_ size: CGSize) -> CGSize { some(subviews.first?.sizeThatFits(size)) }
    private func some(_ size: CGSize?) -> CGSize { CGSize(width: max(1, size?.width ?? 0), height: max(1, size?.height ?? 0)) }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let label = subviews.first else { return }
        // never `frame`: the label may stand moved by its transform
        label.bounds.size = bounds.size
        label.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }
}

/// One screen of the stack: the first, or a page. Its title in the bar is a label of its own, in the room's face: the
/// first screen's comes only once its large title has scrolled away.
final class TabScreenController<Content: TabScreenContent>: UIHostingController<Content>, TabScreen {
    let page: String?
    let titleLabel = UILabel()
    private let titleBox = TabTitleBox()
    private let words: () -> (title: String?, tokens: Tokens)
    private(set) var titleShown: Bool

    /// `words`: the title and the room of the newest model; no title keeps the one there is.
    init(page: String?, content: Content, words: @escaping () -> (title: String?, tokens: Tokens)) {
        self.page = page
        self.words = words
        titleShown = page != nil
        super.init(rootView: content)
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

    /// A page that is gone keeps what it had while it slides away.
    func titled() {
        let (title, tokens) = words()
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
        (navigationController as? TabStackController)?.letThrough()
        UIView.animate(withDuration: 0.2) { self.placeTitle() }
    }

    private func placeTitle() {
        titleLabel.alpha = titleShown ? 1 : 0
        titleLabel.transform = titleShown ? .identity : CGAffineTransform(translationX: 0, y: 5)
        titleLabel.isAccessibilityElement = titleShown
    }

    func standUnder(bar: CGFloat) {
        guard bar > 0, abs(additionalSafeAreaInsets.top + bar) > 0.5 else { return }
        additionalSafeAreaInsets.top = -bar
        rootView.bar = bar
    }
}

/// Where a scroll to a block ends: above it, by `over`. `scrollTo` goes by the frame of the view that carries the id. An
/// alignment guide or an offset on that very view does not move it (the block then stopped behind the bar): it stands in one
/// that is moved.
struct TabAnchor: View {
    let id: String
    let over: CGFloat

    var body: some View {
        GeometryReader { _ in Color.clear.frame(width: 1, height: 1).id(id) }
            .frame(width: 1, height: 1)
            .offset(y: -over)
            .accessibilityHidden(true)
    }
}

/// A screen's scroll view: whether its first words have gone under the bar, and what its content passes under. The
/// system's own soft edge is off at the top: under a bar with no ground of its own it draws a pale band with a hard end,
/// in no colour of the room. The room's ground stands there instead, solid behind the clock and the title and gone 16
/// points under the bar, once something has scrolled under it; until then the first screen's large title slides away sharp under
/// the clock. At the bottom the content fades towards the ground under the glass tab bar.
struct TabScroll: ViewModifier {
    let first: Bool
    let ground: Color
    @Binding var gone: Bool
    let threshold: CGFloat
    /// What of the bar the safe area leaves out (the first screen's).
    let bar: CGFloat
    var rested: (CGFloat) -> Void = { _ in }
    var movedByHand: () -> Void = {}

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > threshold } action: { _, now in
                    gone = now
                }
                .onScrollPhaseChange { _, now, context in
                    if now == .idle { rested(context.geometry.contentOffset.y) }
                    if now == .tracking || now == .interacting { movedByHand() }
                }
                .scrollEdgeEffectHidden(true, for: .top)
                .overlay {
                    GeometryReader { geo in
                        let height = geo.safeAreaInsets.top + bar + 16
                        let solid = max(0, (height - 32) / height), edge = max(0, (height - 16) / height)
                        ZStack(alignment: .top) {
                            if first { ground.frame(height: geo.safeAreaInsets.top) }
                            LinearGradient(stops: [.init(color: ground, location: solid), .init(color: ground.opacity(0.84), location: edge),
                                                   .init(color: ground.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                                .frame(height: height)
                                .opacity(gone ? 1 : 0)
                                .animation(.easeInOut(duration: 0.2), value: gone)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .ignoresSafeArea()
                        LinearGradient(colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom)
                            .frame(height: 96)
                            .opacity(0.75)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            .ignoresSafeArea()
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
        } else {
            content
        }
    }
}
#endif
