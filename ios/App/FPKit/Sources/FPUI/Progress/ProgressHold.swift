#if os(iOS)
import SwiftUI
import UIKit

/// A finger on a chart: it holds the chart from the first touch, a move up or down gives it back to the scroll, a move
/// to the side takes it from the scroll for good.
struct ProgressHold: Equatable {
    enum Does: Equatable {
        case hold(CGFloat)
        /// The finger scrolls: nothing is held any more.
        case scroll
        case nothing
    }

    /// A finger that has gone this far has said which way.
    static let slack: CGFloat = 10

    private var start: CGPoint?
    /// The finger went sideways: the scroll view has no part in it.
    private(set) var locked = false
    private var over = false

    mutating func began(_ p: CGPoint) -> Does {
        self = ProgressHold()
        start = p
        return .hold(p.x)
    }

    mutating func moved(_ p: CGPoint) -> Does {
        guard let start, !over else { return .nothing }
        if !locked {
            let dx = abs(p.x - start.x), dy = abs(p.y - start.y)
            if dy > Self.slack, dy > dx {
                over = true
                return .scroll
            }
            locked = dx > Self.slack
        }
        return .hold(p.x)
    }
}

/// Lays a finger's place over a chart. UIKit's recogniser: SwiftUI's drag would take every scroll that starts on the
/// chart, or see the finger only after it has moved.
struct ProgressFinger: UIViewRepresentable {
    /// A touch that begins this near the screen's left edge is the way back's.
    var edge: CGFloat = 0
    /// Where the finger is; nil when it is gone.
    let at: (CGFloat?) -> Void

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.isAccessibilityElement = false
        let g = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        g.minimumPressDuration = 0
        g.allowableMovement = .greatestFiniteMagnitude
        g.delegate = context.coordinator
        v.addGestureRecognizer(g)
        return v
    }

    func updateUIView(_ v: UIView, context: Context) { context.coordinator.parent = self }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: ProgressFinger
        private var hold = ProgressHold()
        private weak var stilled: UIPanGestureRecognizer?
        init(parent: ProgressFinger) { self.parent = parent }

        @objc func changed(_ g: UIGestureRecognizer) {
            guard let v = g.view else { return }
            switch g.state {
            case .began: tell(hold.began(g.location(in: v)), v)
            case .changed: tell(hold.moved(g.location(in: v)), v)
            default:
                stilled?.isEnabled = true
                stilled = nil
                parent.at(nil)
            }
        }

        private func tell(_ does: ProgressHold.Does, _ v: UIView) {
            switch does {
            case .hold(let x):
                if hold.locked, stilled == nil, let pan = Self.scroll(over: v)?.panGestureRecognizer {
                    // off and on again ends what it has begun; it stays off while the finger reads the chart
                    pan.isEnabled = false
                    stilled = pan
                }
                parent.at(x)
            case .scroll: parent.at(nil)
            case .nothing: break
            }
        }

        private static func scroll(over v: UIView) -> UIScrollView? {
            var up = v.superview
            while let u = up { if let s = u as? UIScrollView { return s }; up = u.superview }
            return nil
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            touch.location(in: nil).x >= parent.edge
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            (other.view as? UIScrollView)?.panGestureRecognizer === other
        }
    }

    /// Taken away under a finger: the scroll view gets its own back.
    static func dismantleUIView(_ v: UIView, coordinator: Coordinator) { coordinator.release() }
}

extension ProgressFinger.Coordinator {
    func release() {
        stilled?.isEnabled = true
        stilled = nil
    }
}

/// The iPhone's segmented control over a card's whole width: a card's two sides, a chart's ranges. (Settings' own is a
/// row's: as wide as its two words, and made of the Settings model's choices.)
struct ProgressSegments: UIViewRepresentable {
    struct Choice: Equatable {
        let id: String
        let title: String
        /// The same in fewer words, where `title` would be cut.
        var short: String?
    }

    let choices: [Choice]
    let chosen: String?
    let label: String
    let change: (String) -> Void
    @Environment(\.roomTheme) private var t

    func makeUIView(context: Context) -> UISegmentedControl {
        let c = Control()
        c.laid = { [weak coordinator = context.coordinator] c in coordinator?.parent.dress(c, coordinator) }
        c.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        c.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return c
    }

    func updateUIView(_ c: UISegmentedControl, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.made != choices {
            c.removeAllSegments()
            for (i, choice) in choices.enumerated() { c.insertSegment(withTitle: choice.title, at: i, animated: false) }
            context.coordinator.made = choices
            context.coordinator.wears = nil
        }
        if c.overrideUserInterfaceStyle != t.interfaceStyle { c.overrideUserInterfaceStyle = t.interfaceStyle }
        c.accessibilityLabel = label
        dress(c, context.coordinator)
        let i = choices.firstIndex { $0.id == chosen } ?? UISegmentedControl.noSegment
        if c.selectedSegmentIndex != i { c.selectedSegmentIndex = i }
    }

    /// The control, telling when it has got another width.
    private final class Control: UISegmentedControl {
        var laid: (UISegmentedControl) -> Void = { _ in }
        private var width: CGFloat = 0

        override func layoutSubviews() {
            if bounds.width != width { width = bounds.width; laid(self) }
            super.layoutSubviews()
        }
    }

    /// The titles as large as the room's text size, or as a segment can hold. Set only when they change, and for the width
    /// the control has, never for one it is only measured at: setting them asks for another layout, and a page that measures
    /// at two widths in turn was laid out without end.
    private func dress(_ c: UISegmentedControl, _ coordinator: Coordinator?) {
        let width = c.bounds.width, whole = choices.map(\.title), titles = Self.hold(whole, width: width, theme: t) ? whole : choices.map { $0.short ?? $0.title }
        let size = Self.size(titles, width: width, theme: t), wears = Coordinator.Dress(titles: titles, size: size, theme: t)
        guard let coordinator, coordinator.wears != wears else { return }
        coordinator.wears = wears
        for (i, title) in titles.enumerated() where c.titleForSegment(at: i) != title { c.setTitle(title, forSegmentAt: i) }
        // titles too long even so share the width by their length
        c.apportionsSegmentWidthsByContent = size <= Self.least
        c.setTitleTextAttributes([.font: t.uiFont(.body, size / t.scale, 500), .foregroundColor: t.uiColor(.lite)], for: .normal)
        c.setTitleTextAttributes([.font: t.uiFont(.body, size / t.scale, 600), .foregroundColor: t.uiColor(.text)], for: .selected)
    }

    static let least: CGFloat = 12

    /// They stand side by side in this width without being cut, at their smallest if need be.
    static func hold(_ titles: [String], width: CGFloat, theme t: RoomTheme) -> Bool {
        let font = t.uiFont(.body, least / t.scale, 600)
        return width <= 0 || titles.reduce(0) { $0 + ProgressWords.width($1, font) + 14 } <= width
    }

    /// The titles' size in points.
    static func size(_ titles: [String], width: CGFloat, theme t: RoomTheme) -> CGFloat {
        let full = t.px(15), room = width / CGFloat(max(1, titles.count)) - 14
        guard width > 0, let widest = titles.map({ ProgressWords.width($0, t.uiFont(.body, 15, 600)) }).max(), widest > room else { return full }
        return max(least, (full * room / widest).rounded(.down))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        CGSize(width: proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 320, height: max(44, t.px(40)))
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject {
        struct Dress: Equatable { let titles: [String]; let size: CGFloat; let theme: RoomTheme }
        var parent: ProgressSegments
        var made: [Choice] = []
        var wears: Dress?
        init(parent: ProgressSegments) { self.parent = parent }

        @objc func changed(_ c: UISegmentedControl) {
            guard parent.choices.indices.contains(c.selectedSegmentIndex) else { return }
            parent.change(parent.choices[c.selectedSegmentIndex].id)
        }
    }
}
#endif
