#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// The workout made small (build 68): what stands in UIKit's own bar over the tab bar, on every tab. Left the exercise and its
/// set; right the clock while resting, else the one button by its short name. A press anywhere else opens the workout.
@MainActor
final class WorkoutBarView: UIView {
    private let content: UIView

    init(store: WorkoutStore) {
        content = UIHostingConfiguration { WorkoutBar(store: store) }.margins(.all, 0).makeContentView()
        super.init(frame: CGRect(x: 0, y: 0, width: 360, height: 48))
        content.frame = bounds
        content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        content.backgroundColor = .clear
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// What the store has now, drawn before this returns; in no window nothing is.
    func draw() {
        content.setNeedsLayout()
        layoutIfNeeded()
    }
}

struct WorkoutBar: View {
    @ObservedObject var store: WorkoutStore

    var body: some View {
        if let m = store.model {
            // as the tab bar under it: its words keep their size, whatever the text size
            let t = RoomTheme(tokens: m.tokens, paper: m.paper, textSize: .large)
            WorkoutBarContent(model: m, over: store.over, open: store.larger, press: { store.press(.button) })
                .environment(\.roomTheme, t)
                .dynamicTypeSize(.large)
        }
    }
}

struct WorkoutBarContent: View {
    let model: WorkoutModel
    /// A rest has just ended (`WorkoutStore.over`).
    var over = false
    let open: () -> Void
    let press: () -> Void
    @Environment(\.roomTheme) private var t

    /// The first line: the exercise to be done next, else the day.
    private var name: String { model.lift?.name ?? model.title }

    /// The second: the set, and its numbers while there is room for them (the clock takes it).
    private var line: String {
        guard let at = model.at, let lift = model.lift, model.state == .open else { return model.count.text }
        let set = lift.sets.indices.contains(at.set) ? lift.sets[at.set].text : ""
        return model.rest != nil || over || set.isEmpty ? at.title : at.title + ", " + set
    }

    /// What stands at the right. The clock is a part of the bar, which opens the workout; from its end on the place is the
    /// button's.
    enum Right: Equatable { case clock, go, button }

    static func right(_ rest: WorkoutModel.Rest?, over: Bool, clock: WorkoutClock) -> Right {
        if rest != nil, clock.seconds > 0 { return .clock }
        return rest != nil || over ? .go : .button
    }

    private var face: UIFont {
        let paper = t.flavor == .paper
        return FPFonts.uiFont(family: t.family(.display), weight: paper ? 400 : 800, size: paper ? 27 : 23)
    }

    static let edge: CGFloat = 20, gap: CGFloat = 12, inside: CGFloat = 16, margin: CGFloat = 6

    /// How wide the words' own room ends before the right edge: they do not move as the seconds pass.
    private var taken: CGFloat {
        if let r = model.rest { return Self.edge + ProgressWords.width(r.total < 600 ? "8:88" : "88:88", face) + Self.gap }
        return over ? Self.edge + ProgressWords.width("8:88", face) + Self.gap : Self.margin + max(72, ProgressWords.width(model.button.short, t.uiFont(.body, 15, 660)) + 2 * Self.inside) + Self.gap
    }

    var body: some View {
        // all of it goes by the clock: what VoiceOver reads there is the time that is left now
        WorkoutTime(ends: model.rest?.ends ?? .distantPast) { c in
            ZStack(alignment: .trailing) {
                Button(action: open) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: name).settingsText(15, line: 19, weight: 640, em: -0.012, t).foregroundStyle(t.color(.text))
                        Text(verbatim: line).settingsText(13, line: 16, weight: 400, em: -0.006, t).foregroundStyle(t.color(.muted))
                    }
                    .lineLimit(1)
                    .padding(.leading, Self.edge).padding(.trailing, taken)
                    .padding(.bottom, model.rest == nil ? 0 : 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressDim(opacity: 0.6))
                switch Self.right(model.rest, over: over, clock: c) {
                case .clock: clock(c.text).padding(.trailing, Self.edge).allowsHitTesting(false)
                case .go: go
                case .button: button
                }
                if let r = model.rest {
                    VStack { Spacer(); WorkoutRestLine(rest: r) }.padding(.horizontal, Self.edge).padding(.bottom, 3).allowsHitTesting(false)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: name + ", " + line))
            .accessibilityValue(Text(verbatim: model.rest == nil ? "" : c.spoken))
            .accessibilityHint(Text(verbatim: model.word("open", "Opens the workout")))
            .accessibilityAddTraits(model.rest == nil ? .isButton : [.isButton, .updatesFrequently])
            .accessibilityAction { open() }
            .accessibilityAction(named: Text(verbatim: model.button.title)) { press() }
        }
    }

    private func clock(_ text: String) -> some View {
        Text(verbatim: text).font(Font(face)).monospacedDigit().foregroundStyle(t.color(.accent)).lineLimit(1).fixedSize()
    }

    /// The end of the rest, on the button's place.
    private var go: some View {
        Button(action: press) {
            clock(WorkoutClock.over).padding(.trailing, Self.edge).frame(minWidth: 96, maxHeight: .infinity, alignment: .trailing).contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.7))
    }

    /// As high as the bar to a finger.
    private var button: some View {
        Button(action: press) {
            Text(verbatim: model.button.short)
                .settingsText(15, line: 20, weight: 660, em: -0.012, t)
                .foregroundStyle(t.color(.onAccent))
                .lineLimit(1)
                .padding(.horizontal, Self.inside)
                .frame(minWidth: 72, minHeight: 36)
                .background(Capsule().fill(t.color(.accent)))
                .padding(.horizontal, Self.margin)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.7))
    }
}

/// What is left of a rest, as a line that empties from the left.
struct WorkoutRestLine: View {
    let rest: WorkoutModel.Rest
    var height: CGFloat = 3
    @Environment(\.roomTheme) private var t

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25)) { c in
            let part = WorkoutClock.part(ends: rest.ends, total: rest.total, now: c.date)
            GeometryReader { g in
                ZStack(alignment: .trailing) {
                    Capsule().fill(ProgressPaint(t).button)
                    Capsule().fill(t.color(.accent)).frame(width: max(0, g.size.width * part))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
#endif
