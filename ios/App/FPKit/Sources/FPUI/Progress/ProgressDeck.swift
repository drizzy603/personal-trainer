#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The two moves of a form's sheet, each with its end.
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

/// A stand-in's own answer to "which view is in front" (VoiceOver goes to it).
@MainActor
protocol NativeTabFront: UIViewController {
    var front: UIView? { get }
}

/// What stands in the slot of a tab drawn from blocks: the stack, and over it, while a day is open, the layer with the
/// dimmed list, the day's card and a log's question. Never a UIKit sheet: one of the page's editors has to come up over the
/// card, and the web view it comes in lies over this whole controller in a visit. The layer is out of the tree while
/// nothing is up.
@MainActor
final class ProgressDeck: UIViewController, NativeTabFront {
    let nav: ProgressNavigationController
    let layer: UIHostingController<ProgressLayer>
    private let store: ProgressStore
    /// What VoiceOver was on when the card came up.
    private weak var before: NSObject?
    /// Bumped as the card comes or goes: only the last way down takes the layer out.
    private var turn = 0
    /// The sheet of the Log's form, while one is up.
    private(set) weak var formSheet: LogFormSheet?
    /// The form's sheet while it slides away, or waits to stand before it can.
    private var leaving: LogFormSheet?
    /// What brings the form's sheet up and takes it down: UIKit (a test's own stand-in: with no app around the tests UIKit
    /// never ends a sheet's way up and takes no dismissal of one, animated or not).
    var sheets: FormSheets = UIKitFormSheets()
    /// Where VoiceOver goes (a test's own).
    var focusScreen: (Any?) -> Void = { UIAccessibility.post(notification: .screenChanged, argument: $0) }

    init(store: ProgressStore, room: Room, paper: Bool) {
        self.store = store
        nav = ProgressNavigationController(store: store, room: room, paper: paper)
        layer = UIHostingController(rootView: ProgressLayer(store: store, room: room, paper: paper))
        super.init(nibName: nil, bundle: nil)
        // the card's own margins are from the glass' edges, whatever the bar takes
        layer.safeAreaRegions = []
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        layer.view.backgroundColor = .clear
        for c in [nav, layer] as [UIViewController] {
            addChild(c)
            c.view.frame = view.bounds
            c.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(c.view)
            c.didMove(toParent: self)
        }
        reach(layer: store.card != nil)
        layer.view.isHidden = store.card == nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let i = view.window?.safeAreaInsets ?? view.safeAreaInsets
        let edge = max(i.top, i.bottom)
        if layer.rootView.edge != edge { layer.rootView.edge = edge }
    }

    override var childForStatusBarStyle: UIViewController? { nav }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // a form that came while the tab was not on screen
        formChanged()
    }

    /// The Log's form came up, became another or went (`ProgressStore.form`): its sheet follows. One sheet draws whatever
    /// form the store has; it is the iPhone's own, over the tab bar, and a finger that drags it away is told to the store.
    func formChanged() {
        guard store.form != nil else {
            guard let sheet = formSheet else { return }
            formSheet = nil
            leaving = sheet
            return close(sheet)
        }
        // one that is still on its way out brings the next one up when it has gone (`close`)
        if let old = leaving, !sheets.stands(old) { leaving = nil }
        guard formSheet == nil, leaving == nil, viewIfLoaded?.window != nil else { return }
        // under the share sheet no form comes up: its words wait
        guard presentedViewController == nil else { return store.putFormAway() }
        let sheet = LogFormSheet(store: store) { [weak self] in
            self?.formSheet = nil
            self?.store.formDragged()
        }
        formSheet = sheet
        sheets.bring(sheet, over: self) { [weak self, weak sheet] in
            guard let self, let sheet else { return }
            sheet.up = true
            if self.leaving === sheet { self.close(sheet) }
        }
    }

    /// The sheet goes. UIKit takes no dismissal while it still brings a sheet up, so one that is closed on its way up
    /// goes once it stands.
    private func close(_ sheet: LogFormSheet) {
        guard sheet.up else { return }
        sheets.send(sheet) { [weak self] in
            guard let self, self.leaving === sheet else { return }
            self.leaving = nil
            if self.store.form != nil { self.formChanged() }
        }
    }

    var front: UIView? { store.card == nil ? nav.topViewController?.view : layer.view }

    /// Which of the two VoiceOver has: the layer alone, or, from the moment the card goes, what is behind it.
    private func reach(layer on: Bool) {
        layer.view.accessibilityViewIsModal = on
        layer.view.accessibilityElementsHidden = !on
    }

    /// The day's card came up, or went.
    func raised(_ on: Bool) {
        loadViewIfNeeded()
        turn += 1
        reach(layer: on)
        if on {
            before = UIAccessibility.focusedElement(using: .notificationVoiceOver) as? NSObject
            layer.view.isHidden = false
            focusScreen(layer.view)
        } else {
            let n = turn
            DispatchQueue.main.asyncAfter(deadline: .now() + ProgressLayer.down) { [weak self] in
                guard let self, self.turn == n else { return }
                self.layer.view.isHidden = true
            }
            focusScreen(before ?? nav.topViewController?.view)
            before = nil
        }
    }

    /// The iPhone's share sheet with this picture, as a file of this name for as long as the sheet is up.
    func share(_ png: Data, as name: String) {
        guard presentedViewController == nil, viewIfLoaded?.window != nil else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share-\(UUID().uuidString)", isDirectory: true)
        let file = folder.appendingPathComponent(Self.fileName(name, of: store.tab.id))
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try png.write(to: file, options: [.atomic, .completeFileProtection])
        } catch {
            try? FileManager.default.removeItem(at: folder)
            return store.hooks.toast(ToastRequest(text: ProgressStore.noPicture, style: "err", undo: nil))
        }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        // the room's look, whatever the phone's
        if let m = store.model { sheet.overrideUserInterfaceStyle = m.paper ? .light : .dark }
        sheet.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: folder) }
        // iOS 26 grows the sheet out of its source: the edge it rises from
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 1, width: 1, height: 1)
        present(sheet, animated: true)
    }

    /// The page's name for it, as one file's name.
    static func fileName(_ name: String, of tab: String = BlockTab.progress.id) -> String {
        let bare = name.components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)).joined(separator: "-")
        return bare.isEmpty || bare.hasPrefix(".") ? "\(tab).png" : String(bare.prefix(80))
    }
}

/// The layer over the stack: the dim, the day's card at the bottom, and the question of one of its logs over both.
struct ProgressLayer: View {
    @ObservedObject var store: ProgressStore
    /// The first frame's room, until the page's first model.
    let room: Room
    let paper: Bool
    /// The most the screen's edges take, top or bottom.
    var edge: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var system
    @Environment(\.accessibilityReduceMotion) private var still

    /// How long the card is on its way down.
    static let down: TimeInterval = 0.4

    private var theme: RoomTheme {
        guard let m = store.model else { return .defaults(room, paper: paper) }
        return RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
    }

    var body: some View {
        let t = theme
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                if let card = store.card {
                    Color(rgba: OverlayPaint(t.flavor).dim)
                        .contentShape(Rectangle())
                        .onTapGesture { store.closeCard() }
                        .accessibilityHidden(true)
                        .transition(.opacity.animation(.easeInOut(duration: 0.25)))
                    ProgressDayCard(store: store, card: card, most: (g.size.height * 0.88).rounded(.down))
                        .id(store.cards)
                        .padding([.horizontal, .bottom], ProgressDayCard.margin)
                        .accessibilityHidden(card.kept.ask != nil)
                        .transition(still ? .opacity : .move(edge: .bottom))
                    ProgressAskView(kept: Self.kept(store, card), edge: edge, actions: store.actions(on: card.key))
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottom)
            .animation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.35), value: store.card == nil)
        }
        .environment(\.roomTheme, t)
        .dynamicTypeSize(ChatType.range(dynTypeOn: store.model?.dynTypeOn ?? true))
    }

    /// What only the glass knows of a card: on its way down, as it last was.
    static func kept(_ store: ProgressStore, _ card: ProgressStore.Opened) -> Binding<ProgressKept> {
        Binding { store.card?.key == card.key ? store.card!.kept : card.kept } set: { store.keep($0, on: card.key) }
    }
}

/// A day's card: its head, which a finger drags down, and its blocks, as tall as they are and at most `most`, then they
/// scroll.
struct ProgressDayCard: View {
    let store: ProgressStore
    let card: ProgressStore.Opened
    let most: CGFloat
    @Environment(\.roomTheme) private var t
    /// How far a finger has pulled it down.
    @State private var pull: CGFloat = 0
    /// The blocks' height, and the least the card keeps while the owner goes from day to day: ‹ and › stay under the finger.
    @State private var tall: CGFloat = 0
    @State private var least: CGFloat = 0
    @State private var top: CGFloat = 71

    /// Between the card and the glass' edges.
    static let margin: CGFloat = 7
    /// A finger that lets go of it further down than this closes it.
    static let far: CGFloat = 70

    static func ground(_ t: RoomTheme) -> Color { Color(rgba: RGBA(css: t.flavor == .paper ? "#f7f5ef" : "#17171a")!) }

    private var room: CGFloat { max(tall, least) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 44, style: .continuous), actions = store.actions(on: card.key)
        VStack(spacing: 0) {
            head.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { top = $0 }
            ScrollView {
                ProgressBlocksView(blocks: card.page?.blocks ?? [], kept: ProgressLayer.kept(store, card), today: store.model?.today, actions: actions)
                    .padding(.top, t.px(4)).padding(.bottom, 28)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
            }
            .id(card.key)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(room, max(0, most - top)))
        }
        .background(Self.ground(t))
        .clipShape(shape)
        .overlay(shape.strokeBorder(t.color(.border), lineWidth: 0.5).allowsHitTesting(false))
        .environment(\.progressRaised, true)
        .offset(y: pull)
        .onChange(of: card.key) { least = room }
        .accessibilityElement(children: .contain)
        // no modal trait of its own (the layer is modal): with it VoiceOver would not get at the question over the card
        .accessibilityAction(.escape) { store.closeCard() }
    }

    private var head: some View {
        HStack(spacing: 0) {
            step("chevron.left", "Previous day", card.page?.prev)
            Text(verbatim: card.title)
                .settingsText(17, line: 22, weight: 600, em: -0.012, t)
                .foregroundStyle(t.color(.text))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            step("chevron.right", "Next day", card.page?.next)
            ProgressRoundButton(symbol: "xmark", spoken: "Close") { store.closeCard() }
        }
        .frame(minHeight: 44)
        .padding(EdgeInsets(top: 17, leading: 12, bottom: 10, trailing: 12))
        .overlay(alignment: .top) {
            Capsule().fill(t.chevron).frame(width: 36, height: 5).padding(.top, 6)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { pull = max(0, $0.translation.height) }
            .onEnded { d in
                if d.translation.height > Self.far { return store.closeCard() }
                withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.35)) { pull = 0 }
            })
    }

    private func step(_ symbol: String, _ spoken: String, _ key: String?) -> some View {
        ProgressRoundButton(symbol: symbol, spoken: spoken, enabled: key != nil) {
            if let key { store.press(.page(key), on: card.key) }
        }
    }
}
#endif
