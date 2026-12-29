#if os(iOS)
import SwiftUI
import UIKit

/// Stands behind a part of a list, as large as it, and hangs a gesture of UIKit's on the list itself for the fingers that come
/// down on that part, as the list's own scrolling hangs there. SwiftUI's own way (`.gesture`) has two holes: it hears only of
/// fingers that come down where something is drawn, and one that rests on a button as wide as the screen is the button's for
/// good.
final class ListFinger: UIView {
    private let gesture: UIGestureRecognizer

    init(_ gesture: UIGestureRecognizer) {
        self.gesture = gesture
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        hang()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        hang()
    }

    private func hang() {
        var list = window == nil ? nil : superview
        while let v = list, !(v is UIScrollView) { list = v.superview }
        guard gesture.view !== list else { return }
        gesture.view?.removeGestureRecognizer(gesture)
        list?.addGestureRecognizer(gesture)
    }

    /// It comes down on that part.
    static func on(_ part: UIView?, _ touch: UITouch) -> Bool { part.map { $0.bounds.contains(touch.location(in: $0)) } ?? true }
}

/// Behind whatever a finger that goes to the side turns: a month, an exercise, a day of the programme.
struct ProgressSideways: UIViewRepresentable {
    /// The finger may be taken that way: +1 towards the next page, -1 towards the one before. Where it may not it is somebody
    /// else's.
    var may: (Int) -> Bool = { _ in true }
    /// A finger that comes down this near the screen's left edge is the way back's.
    var edge: CGFloat = 0
    /// Turns the page that way, where there is one.
    let go: (Int) -> Void

    func makeCoordinator() -> ProgressMonthSwipe { ProgressMonthSwipe(may: may, edge: edge, go: go) }

    func makeUIView(context: Context) -> ListFinger {
        let c = context.coordinator, g = UIPanGestureRecognizer(target: c, action: #selector(ProgressMonthSwipe.felt)), v = ListFinger(g)
        g.maximumNumberOfTouches = 1
        g.delegate = c
        c.over = v
        return v
    }

    func updateUIView(_ v: ListFinger, context: Context) { (context.coordinator.may, context.coordinator.go) = (may, go) }
}

/// Of a finger's ways only the one to the side is a page's: up and down it is the list's. SwiftUI's drag takes the finger after
/// a few points whichever way they went, and the list then stands still under it; so this is UIKit's pan, which does not begin
/// for a finger that goes up or down.
@MainActor
final class ProgressMonthSwipe: NSObject, UIGestureRecognizerDelegate {
    var may: (Int) -> Bool
    var go: (Int) -> Void
    /// What it is over; nil: all of what it hangs on.
    weak var over: UIView?
    private let edge: CGFloat
    /// The finger it goes by, and where it came down in the window. Others that come down beside it do not count.
    private weak var finger: UITouch?
    private var down = CGPoint.zero

    init(may: @escaping (Int) -> Bool = { _ in true }, edge: CGFloat = 0, go: @escaping (Int) -> Void = { _ in }) {
        (self.may, self.edge, self.go) = (may, edge, go)
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let at = touch.location(in: nil)
        guard edge == 0 || at.x >= edge, ListFinger.on(over, touch) else { return false }
        if let finger, finger !== touch, finger.phase != .ended, finger.phase != .cancelled { return false }
        (finger, down) = (touch, at)
        return true
    }

    /// How far it has gone since. That says where it goes better than its speed of this moment does, which is one step's and
    /// shakes with the finger, and is none at all where the app got the way in one piece.
    private func way(_ g: UIGestureRecognizer) -> CGPoint {
        let at = g.location(in: nil)
        return CGPoint(x: at.x - down.x, y: at.y - down.y)
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        let d = way(g)
        return abs(d.x) > 1.5 * abs(d.y) && may(d.x < 0 ? 1 : -1)
    }

    @objc func felt(_ g: UIPanGestureRecognizer) {
        if g.state == .ended, let step = Self.step(way(g)) { go(step) }
    }

    /// On a page of a stack iOS 26 takes a drag to the right anywhere as the way back: only where this one does not take it.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        guard #available(iOS 26.0, *) else { return false }
        var up: UIResponder? = g.view
        while let u = up { if let stack = u as? UINavigationController { return other === stack.interactiveContentPopGestureRecognizer }; up = u.next }
        return false
    }

    /// A row under the finger that goes to the side itself has the first word.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        guard let list = other.view as? UIScrollView, other === list.panGestureRecognizer else { return false }
        return list.contentSize.width > list.bounds.width
    }

    /// The pages to go, for a finger that has gone this far: nil after a nudge, and for one that turned up or down.
    static func step(_ d: CGPoint) -> Int? { abs(d.x) > 44 && abs(d.x) > abs(d.y) ? (d.x < 0 ? 1 : -1) : nil }
}
#endif
