#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The exercises of a day of the programme (build 69). A press opens one; one that is held comes loose and goes with the
/// finger to another place, a superset's two together, while the others make room.
struct ProgrammeRows: View {
    let day: ProgrammePlan.Day
    let week: Int
    /// They can be taken to other places.
    let movable: Bool
    let press: (ProgrammeDesk.Press) -> Void
    @StateObject private var hold: ProgrammeHold
    @Environment(\.roomTheme) private var t
    @Environment(\.accessibilityReduceMotion) private var still

    init(day: ProgrammePlan.Day, week: Int, movable: Bool, hold: ProgrammeHold? = nil, press: @escaping (ProgrammeDesk.Press) -> Void) {
        (self.day, self.week, self.movable, self.press) = (day, week, movable, press)
        _hold = StateObject(wrappedValue: hold ?? ProgrammeHold())
    }

    var body: some View {
        let places = day.places, names = ProgressWords.keys(places.map { day.rows[$0.lowerBound].exercise.id })
        VStack(spacing: 0) {
            ForEach(Array(zip(names, places.indices)), id: \.0) { name, p in place(p, places[p], name, of: places.count) }
        }
        // from one week to another the numbers of the same exercises roll
        .animation(still ? nil : .easeOut(duration: LogScreen.turn), value: week)
        .contentShape(Rectangle())
        .onChange(of: movable ? names : [], initial: true) { hold.names = $1 }
        .background(ProgrammeLongPress(hold: hold) { from, to in press(.place(from: from, to: to)) })
        .sensoryFeedback(.selection, trigger: hold.drag?.to) { a, b in a != nil && b != nil }
        // whatever else comes to stand here is not what the finger has
        .onChange(of: [String(week)] + day.rows.map(\.exercise.id)) { hold.lost() }
        .onDisappear { hold.lost() }
    }

    private func place(_ p: Int, _ rows: Range<Int>, _ name: String, of all: Int) -> some View {
        let held = hold.drag?.from == p, at = hold.drag?.place(p) ?? p
        return VStack(spacing: 0) { ForEach(rows, id: \.self) { i in row(day.rows[i], leads: rows.count > 1 && i == rows.lowerBound, p, of: all) } }
            .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { hold.heights[name] = $0 }
            .background { if held { plate.opacity(hold.landing ? 0 : 1) } }
            // the two halves of a superset are one thing: no line between them, and none round the one that is held
            .overlay(alignment: .top) { if at > 0, !held, hold.drag.map({ $0.to != at - 1 || hold.landing }) ?? true { LogHairline().padding(.horizontal, t.px(20)) } }
            .scaleEffect(held && !hold.landing && !still ? 1.02 : 1)
            .offset(y: hold.drag?.shift(p) ?? 0)
            .animation(held || still ? nil : .snappy(duration: ProgrammeHold.turn), value: at)
            .zIndex(held ? 1 : 0)
    }

    /// What a loose row stands on.
    private var plate: some View {
        RoundedRectangle(cornerRadius: t.px(20), style: .continuous).fill(ProgressPaint(t, raised: true).card)
            .shadow(color: .black.opacity(t.flavor == .paper ? 0.2 : 0.55), radius: 18, y: 9)
            .padding(.horizontal, t.px(7)).padding(.vertical, t.px(2))
    }

    private func row(_ r: ProgrammePlan.Row, leads: Bool, _ p: Int, of all: Int) -> some View {
        let look = LogExerciseRow(row: r.exercise, leads: leads, main: true, yours: r.yours)
        let open = { if hold.free { press(.lift(ProgrammePlan.key(week, r))) } }
        return Button(action: open) {
            HStack(spacing: 0) {
                look.padding(.trailing, t.px(-8))
                SettingsChevron().padding(.trailing, t.px(20))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowPress(lit: false, loose: hold.drag != nil))
        .settingsSpoken(look.spoken, enabled: true, act: open)
        .accessibilityActions {
            if movable, p > 0 { Button("Move up") { press(.place(from: p, to: p - 1)) } }
            if movable, p + 1 < all { Button("Move down") { press(.place(from: p, to: p + 1)) } }
        }
    }
}

/// What a finger has of a day, and where it has got to.
@MainActor
final class ProgrammeHold: ObservableObject {
    static let turn = 0.22

    @Published private(set) var drag: ProgrammeDrag?
    /// It was let go and is on its way to its place.
    @Published private(set) var landing = false
    /// The places, from the top; none: they stay where they are.
    var names: [String] = []
    /// How high each place is, by its name: after a move it stands elsewhere, as high as it was.
    var heights: [String: Double] = [:]
    private var count = 0
    /// When the last one was home, or the finger gone.
    private var home = -TimeInterval.infinity
    /// The finger that has rested here has not gone yet, whatever became of the row it had.
    private var resting = false

    /// A press on a row is one: no finger has any, none that rested is down still, and none let go in this very moment. (The
    /// finger that lets go of a row presses none, also where nothing moves and it is home at once.)
    var free: Bool { !resting && drag == nil && ProcessInfo.processInfo.systemUptime - home > 0.1 }

    /// The finger has rested this far down the places; false: there is nothing to take.
    func took(_ y: Double) -> Bool {
        resting = true
        guard drag == nil, let d = ProgrammeDrag(at: y, heights: names.map { heights[$0] ?? 0 }) else { return false }
        count += 1
        landing = false
        drag = d
        return true
    }

    /// That finger is gone.
    func lifted() { (resting, home) = (false, ProcessInfo.processInfo.systemUptime) }

    /// Another one comes down: whatever became of the one before (its list may have gone with it, and nobody said so).
    func fresh() { resting = false }

    /// It has gone this far from there.
    func moved(_ way: Double) { if !landing { drag?.move(way) } }

    /// It lets go: the row goes to its place, and only then the day has another order.
    func letGo(_ done: @escaping (Int, Int) -> Void) {
        guard let d = drag, !landing else { return }
        let n = count
        settle { [weak self] in
            guard let self, count == n, drag != nil else { return }
            var at = Transaction()
            at.disablesAnimations = true
            withTransaction(at) {
                self.end()
                if d.to != d.from { done(d.from, d.to) }
            }
        }
    }

    /// The finger was taken away, or what it had is gone.
    func lost() { if drag != nil { end() } }

    private func end() { (drag, landing, home) = (nil, false, ProcessInfo.processInfo.systemUptime) }

    private func settle(_ then: @escaping () -> Void) {
        let go = { self.landing = true; self.drag?.land() }
        guard LogScroll.moves else { go(); return then() }
        withAnimation(.snappy(duration: Self.turn), go, completion: then)
    }
}

/// A finger that rests on the rows takes the one under it: until this long press begins the finger is the list's or the row's,
/// and from then on nobody else's.
struct ProgrammeLongPress: UIViewRepresentable {
    /// SwiftUI's own press begins with the touch, and what has begun stops every other gesture of that finger. This one is stopped
    /// by a finger that has set out alone, down the list or to the side.
    final class Finger: UILongPressGestureRecognizer {
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { other is UIPanGestureRecognizer && super.canBePrevented(by: other) }
    }

    let hold: ProgrammeHold
    let done: (Int, Int) -> Void

    func makeCoordinator() -> ProgrammeCarrier { ProgrammeCarrier(hold) }

    func makeUIView(context: Context) -> ListFinger {
        let c = context.coordinator, g = Finger(target: c, action: #selector(ProgrammeCarrier.felt)), v = ListFinger(g)
        g.minimumPressDuration = ProgrammeCarrier.wait
        g.delegate = c
        c.rows = v
        return v
    }

    func updateUIView(_ v: ListFinger, context: Context) { context.coordinator.done = done }
}

/// Carries the row that is held (`ProgrammeLongPress`): with the finger, and with the list, which goes on by itself while the
/// finger rests near the end of what is seen of it.
@MainActor
final class ProgrammeCarrier: NSObject, UIGestureRecognizerDelegate {
    static let wait = 0.38
    /// What stands behind the rows, as large as they are.
    weak var rows: UIView?
    var done: (Int, Int) -> Void = { _, _ in }
    private let hold: ProgrammeHold
    private weak var list: UIScrollView?
    private var finger: CGFloat = 0, start: CGFloat = 0
    private var link: CADisplayLink?

    init(_ hold: ProgrammeHold) { self.hold = hold }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if g.numberOfTouches == 0 { hold.fresh() }
        return ListFinger.on(rows, touch)
    }

    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { hold.names.count > 1 }

    @objc func felt(_ g: UILongPressGestureRecognizer) { changed(g.state, finger: g.location(in: nil), y: g.location(in: rows).y, window: g.view?.window, done) }

    /// finger: in the window; y: down the rows.
    func changed(_ state: UIGestureRecognizer.State, finger p: CGPoint, y: CGFloat, window: UIView?, _ done: @escaping (Int, Int) -> Void) {
        switch state {
        case .began:
            guard hold.took(Double(y)) else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            list = Self.list(under: p, window)
            (finger, start) = (p.y, p.y + gone)
            if list != nil {
                link = CADisplayLink(target: self, selector: #selector(tick))
                link?.add(to: .main, forMode: .common)
            }
        case .changed:
            finger = p.y
            carry()
        case .ended:
            stop()
            hold.lifted()
            hold.letGo(done)
        default:
            stop()
            hold.lifted()
            hold.lost()
        }
    }

    private var gone: CGFloat { list?.contentOffset.y ?? 0 }

    private func carry() { hold.moved(Double(finger + gone - start)) }

    private func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ l: CADisplayLink) {
        guard let list, list.window != nil, hold.drag != nil, !hold.landing else { return stop() }
        scroll(list, l.targetTimestamp - l.timestamp)
    }

    /// One step of the list on its way, for a finger near one of its ends.
    func scroll(_ list: UIScrollView, _ seconds: Double) {
        let band = list.convert(list.bounds, to: nil).inset(by: list.adjustedContentInset), edge = list.adjustedContentInset
        let least = -edge.top, most = max(least, list.contentSize.height + edge.bottom - list.bounds.height)
        let to = min(max(list.contentOffset.y + Self.speed(finger, band.minY, band.maxY) * seconds, least), most)
        guard abs(to - list.contentOffset.y) > 0.01 else { return }
        list.contentOffset.y = to
        carry()
    }

    /// Points in a second: none in the middle, the more the nearer the end.
    static func speed(_ y: CGFloat, _ top: CGFloat, _ foot: CGFloat) -> CGFloat {
        let near: CGFloat = 64, most: CGFloat = 560
        return most * (y > foot - near ? min(1, (y - foot + near) / near) : y < top + near ? -min(1, (top + near - y) / near) : 0)
    }

    private static func list(under p: CGPoint, _ window: UIView?) -> UIScrollView? {
        var v = window?.hitTest(p, with: nil)
        while let u = v { if let s = u as? UIScrollView { return s }; v = u.superview }
        return nil
    }
}
#endif
