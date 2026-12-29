#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The one sheet over a page of the programme (build 69): the exercise that is open, the list to choose from, a set of a filed
// workout. One takes the other's place on it, so nothing slides down to come up again.

/// What stands on it. What the page has not answered yet has nothing to draw: what stood there before stays until then, and the
/// last of all while the sheet slides away.
struct ProgrammeSheetHolder: View {
    @ObservedObject var store: ProgrammeStore
    let look: () -> (any NativeTabModel)?
    var tall: (CGFloat) -> Void = { _ in }
    /// Another thing stands there than before.
    var turned: () -> Void = {}
    @State private var last: Drawn?
    @Environment(\.dynamicTypeSize) private var system

    enum Drawn: Equatable {
        case list(ProgrammeDesk.List)
        case set(ProgrammeDesk.Set)
        case lift(ProgrammeDesk.Lift, ProgrammeLift, ProgrammePlan)

        /// The top one, once there is something to draw.
        init?(_ desk: ProgrammeDesk) {
            if let list = desk.list {
                guard list.read != nil else { return nil }
                self = .list(list)
            } else if let set = desk.set {
                guard set.numbers != nil else { return nil }
                self = .set(set)
            } else {
                // of one picked a moment ago the numbers are still the other one's
                guard ProgrammeDesk.liftOnSheet, let lift = desk.lift, lift.settled, let read = lift.read, let plan = desk.plan else { return nil }
                self = .lift(lift, read, plan)
            }
        }

        fileprivate var kind: String {
            switch self {
            case .list(let l): return "list " + l.key
            case .set: return "set"
            case .lift(let l, _, _): return "lift " + l.key
            }
        }
    }

    var body: some View {
        let now = Drawn(store.desk), shown = now ?? last, m = look()
        let t = m.map { RoomTheme(tokens: $0.tokens, paper: $0.paper, textSize: ChatType.clamp(system, dynTypeOn: $0.dynTypeOn).size) } ?? .defaults(.heavyweight, paper: true)
        ZStack(alignment: .top) {
            switch shown {
            case .list(let list)?:
                ProgrammeChoiceView(list: list, look: { store.look($0) }, pick: { store.press(.pick($0)) }, close: { store.press(.close) })
                    // as high as a sheet can be: what is typed in does not move once its keys come
                    .onAppear { tall(Self.most) }
                    .transition(.opacity)
            case .set(let set)?:
                ProgrammeSetView(room: .init(tokens: t.tokens, paper: t.flavor == .paper, dynTypeOn: m?.dynTypeOn ?? true), set: set, saving: store.desk.working != nil, actions: setActions)
                    .transition(.opacity)
            case .lift(let lift, let read, let plan)?:
                ProgrammeLiftSheet(lift: lift, read: read, plan: plan, saving: store.desk.working != nil, actions: liftActions, close: { store.press(.close) }, tall: tall)
                    .transition(.opacity)
            case nil: EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.easeInOut(duration: 0.18), value: shown?.kind)
        .background(ProgressPaint.sheet(t).ignoresSafeArea())
        .onChange(of: now, initial: true) { _, n in if let n { last = n } }
        .onChange(of: shown?.kind) { a, b in if a != nil, b != nil { turned() } }
        .environment(\.roomTheme, t)
        .environment(\.progressRaised, true)
        .dynamicTypeSize(ChatType.range(dynTypeOn: m?.dynTypeOn ?? true))
    }

    private static let most: CGFloat = 4000

    private var liftActions: ProgrammeLiftActions {
        ProgrammeLiftActions(step: { store.step($0, $1) }, type: { store.type($0, $1) }, answer: { store.answer($0, $1) }, tap: { store.press(.tap($0)) }, save: { store.press(.save) })
    }

    private var setActions: WorkoutSheetActions {
        WorkoutSheetActions(step: { store.step($0 == .load ? .load : .count, $1) }, type: { store.type($0, $1 == .load ? .load : .count) }, choose: { store.answer($0, "effort") },
                            save: { store.press(.save) }, close: { store.press(.close) }, remove: { store.press(.less) }, tall: tall)
    }
}

/// An exercise of the programme on the sheet. Its numbers fill the place between the head and Save whatever is asked, so that
/// − and + stay under the finger; while something is typed that place is the keys', and the head has the button.
struct ProgrammeLiftSheet: View {
    let lift: ProgrammeDesk.Lift
    let read: ProgrammeLift
    let plan: ProgrammePlan
    let saving: Bool
    let actions: ProgrammeLiftActions
    let close: () -> Void
    /// How high all of it is without the safe area under it.
    let tall: (CGFloat) -> Void

    @Environment(\.workoutUnscrolled) private var unscrolled
    @Environment(\.roomTheme) private var t
    /// The field with the keys, and the one that is to take them.
    @State private var editing: String?
    @State private var asked = LogFormWish()
    @State private var high = High()
    /// The home bar's: the least there ever was under it. The keys make it more.
    @State private var home = CGFloat.infinity

    private struct High: Equatable { var head: CGFloat = 0, foot: CGFloat = 0, more: CGFloat = 0 }

    /// What the numbers, their picture and the questions stand in where the screen has it.
    private static let place: CGFloat = 500

    var body: some View {
        GeometryReader { g in
            let all = g.size.height + g.safeAreaInsets.bottom - min(home, g.safeAreaInsets.bottom)
            VStack(spacing: 0) {
                LogFormHead(title: read.title, save: read.edit == nil || editing != nil, saving: saving || read.edit != nil && !lift.can, says: read.edit == nil ? "Done" : "Save",
                            menu: read.menu, pick: actions.tap, cancel: read.edit == nil ? nil : close, done: read.edit == nil ? close : actions.save)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.head = $0 }
                ScrollViewReader { scroller in
                    let column = ProgrammeLiftFields(lift: lift, read: read, plan: plan, place: max(0, all - high.head - high.foot), low: all < 640, ground: ProgressPaint.sheet(t), keys: keys, actions: actions)
                    Group {
                        if unscrolled { column } else { ScrollView { column }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively) }
                    }
                    .onChange(of: editing) { _, id in show(id, scroller) }
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in show(editing, scroller) }
                }
                if editing == nil {
                    ProgrammeLiftFoot(lift: lift, read: read, saving: saving, longer: { high.more = $0 }, actions: actions).padding(.bottom, t.px(8))
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.foot = $0 }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onChange(of: g.safeAreaInsets.bottom, initial: true) { _, b in home = min(home, b) }
        }
        // a longer sentence has its room from the picture: whatever is said, − and + stay under the finger
        .onChange(of: high, initial: true) { _, h in if h.head > 0, h.foot > 0 { tall(h.head + t.px(Self.place) + h.foot - h.more) } }
        .onChange(of: lift.key) { editing = nil }
    }

    private var keys: LogFormKeys {
        LogFormKeys(editing: editing, asked: asked, ask: { if $0 != editing { asked.ask($0) } }, began: { editing = $0; asked.met() }, ended: { id in
            // the next field may take the keys at once: the foot does not come and go between the two
            DispatchQueue.main.async { if editing == id { editing = nil } }
        }, type: { text, id in ProgrammeDesk.Field(rawValue: id).map { actions.type(text, $0) } })
    }

    private func show(_ id: String?, _ scroller: ScrollViewProxy) {
        guard let id else { return }
        withAnimation(LogScroll.moves ? .easeOut(duration: 0.25) : nil) { scroller.scrollTo(LogFormPlace.name(id)) }
    }
}

/// The iPhone's own sheet, as tall as what stands on it.
final class ProgrammeSheet: FittedSheet<ProgrammeSheetHolder> {
    /// VoiceOver goes to the first thing on it, as when the sheet came.
    var focusScreen: () -> Void = { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    init(store: ProgrammeStore, look: @escaping () -> (any NativeTabModel)?, rest: TimeInterval, dragged: @escaping () -> Void) {
        super.init(ProgrammeSheetHolder(store: store, look: look), paper: look()?.paper, rest: rest, dragged: dragged)
        form.rootView.tall = { [weak self] in self?.grow($0) }
        form.rootView.turned = { [weak self] in
            self?.restAgain()
            self?.focusScreen()
        }
    }
}
#endif
