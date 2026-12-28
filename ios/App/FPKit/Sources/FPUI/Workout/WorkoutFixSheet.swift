#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The sheet on which a set that is done is put right (build 68): its two numbers, how hard it was, and the way to take it
// out. What stands on it is the desk's (`WorkoutFix`); nothing is told to the page before Save.

/// What the sheet tells.
struct WorkoutFixActions {
    var step: (WorkoutDesk.Field, Int) -> Void = { _, _ in }
    var begin: (WorkoutDesk.Field) -> Void = { _ in }
    var type: (String, WorkoutDesk.Field) -> Void = { _, _ in }
    var leave: (WorkoutDesk.Field) -> Void = { _ in }
    var choose: (String) -> Void = { _ in }
    var save: () -> Void = {}
    var cancel: () -> Void = {}
    var remove: () -> Void = {}
    /// How high all of it is without the safe area under it.
    var tall: (CGFloat) -> Void = { _ in }
}

struct WorkoutFixView: View {
    let model: WorkoutModel
    let fix: WorkoutFix
    /// It is on its way to the page.
    let asking: Bool
    let actions: WorkoutFixActions
    /// As high as it is, without a scroll view (a test's pictures and elements).
    var unscrolled = false

    @Environment(\.dynamicTypeSize) private var system
    /// The field with the keys, and the one that is to take them.
    @State private var editing: String?
    @State private var asked: (field: String, n: Int) = ("", 0)
    @State private var high = High()

    private struct High: Equatable { var head: CGFloat = 0, body: CGFloat = 0, foot: CGFloat = 0 }

    private var wrong: [String?] { WorkoutDesk.Field.allCases.map { fix.fields.refusal($0) } }

    var body: some View {
        let t = RoomTheme(tokens: model.tokens, paper: model.paper, textSize: ChatType.clamp(system, dynTypeOn: model.dynTypeOn).size)
        VStack(spacing: 0) {
            LogFormHead(title: "Set \(fix.set + 1)", save: editing != nil, saving: asking, cancel: actions.cancel, done: actions.save)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.head = $0 }
            ScrollViewReader { scroller in
                Group {
                    let column = column(t).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.body = $0 }
                    if unscrolled { column } else { ScrollView { column }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively) }
                }
                .onChange(of: editing) { _, id in show(id, scroller) }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in show(editing, scroller) }
                // the page said what is wrong: its field has the keys (the desk has it said)
                .onChange(of: wrong) { _, now in
                    if let i = now.firstIndex(where: { $0 != nil }) { ask(WorkoutDesk.Field.allCases[i].rawValue) }
                }
            }
            // while something is typed its place is the keys', and the head has the button
            if editing == nil {
                foot(t).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.foot = $0 }
            }
        }
        .background(ProgressPaint.sheet(t).ignoresSafeArea())
        .onChange(of: high) { _, h in actions.tall(h.head + h.body + h.foot) }
        .environment(\.roomTheme, t)
        .environment(\.progressRaised, true)
        .dynamicTypeSize(ChatType.range(dynTypeOn: model.dynTypeOn))
    }

    private func column(_ t: RoomTheme) -> some View {
        let n = fix.numbers, load = fix.text(.load), count = fix.text(.count), figures = WorkoutFigures(n, load: load, count: count)
        let size: CGFloat = t.flavor == .paper ? 84 : 68
        return VStack(spacing: 0) {
            Text(verbatim: model.lifts.first { $0.key == fix.lift }?.name ?? fix.lift).multilineTextAlignment(.center)
                .settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, t.px(4))
            WorkoutFigure(field: .load, figures: figures, size: size, label: "Weight, \(n.load.unit)", step: "\(LogFormStepper.words(n.load.step)) \(n.load.unit)",
                          wrong: fix.fields.refusal(.load) != nil, keys: keys) { actions.step(.load, $0) }
                .logPlace("load")
            WorkoutUnder(text: n.load.under(load), wrong: fix.fields.refusal(.load), room: n.load.plates != nil || n.load.each != nil || n.load.plus)
            let by = LogFormStepper.words(n.count.step)
            WorkoutFigure(field: .count, figures: figures, size: size, label: n.count.named, step: [by, n.count.unit(by)].filter { !$0.isEmpty }.joined(separator: " "),
                          wrong: fix.fields.refusal(.count) != nil, keys: keys) { actions.step(.count, $0) }
                .logPlace("count")
            WorkoutUnder(text: nil, wrong: fix.fields.refusal(.count), room: false)
            if let effort = model.effort, let now = fix.effort {
                WorkoutEffortRow(effort: effort, chosen: now, choose: actions.choose).padding(.top, t.px(6)).padding(.bottom, t.px(2))
            }
        }
        .padding(.horizontal, t.px(18)).padding(.top, t.px(2)).padding(.bottom, t.px(14))
        .frame(maxWidth: .infinity)
    }

    private func foot(_ t: RoomTheme) -> some View {
        VStack(spacing: 0) {
            // a toast would lie under the sheet
            if fix.failed { LogFormFault(text: WorkoutStore.notThrough, centred: true).padding(.bottom, t.px(9)) }
            LogFormSave(title: "Save", saving: asking, act: actions.save).padding(.horizontal, t.px(14))
            Button(action: actions.remove) {
                Text(verbatim: "Remove this set").settingsText(17, line: 22, weight: 580, em: t.rowTracking, t).foregroundStyle(ProgressPaint(t).red)
                    .padding(.horizontal, t.px(18)).frame(minHeight: max(44, t.px(46))).contentShape(Rectangle())
            }
            .buttonStyle(PressDim(opacity: 0.6))
            .disabled(asking)
            .padding(.top, t.px(4))
        }
        .padding(.top, t.px(6)).padding(.bottom, t.px(8))
        .frame(maxWidth: .infinity)
    }

    // MARK: Typing

    private var keys: LogFormKeys {
        LogFormKeys(editing: editing, asked: asked, ask: ask, began: { id in
            editing = id
            WorkoutDesk.Field(rawValue: id).map(actions.begin)
        }, ended: { id in
            WorkoutDesk.Field(rawValue: id).map(actions.leave)
            // the other field may take the keys at once: the button does not come and go between the two
            DispatchQueue.main.async { if editing == id { editing = nil } }
        }, type: { text, id in WorkoutDesk.Field(rawValue: id).map { actions.type(text, $0) } })
    }

    private func ask(_ id: String) { asked = (id, asked.n + 1) }

    private func show(_ id: String?, _ scroller: ScrollViewProxy) {
        guard let id else { return }
        withAnimation(LogScroll.moves ? .easeOut(duration: 0.25) : nil) { scroller.scrollTo(LogFormPlace.name(id)) }
    }
}

/// The sheet's view on its store; it keeps the last of a set while the sheet slides away.
struct WorkoutFixHolder: View {
    @ObservedObject var store: WorkoutStore
    var tall: (CGFloat) -> Void = { _ in }
    @State private var last: Drawn?

    struct Drawn: Equatable {
        let model: WorkoutModel
        let fix: WorkoutFix
        let asking: Bool
    }

    private var now: Drawn? {
        guard let m = store.model, let fix = store.desk.fix else { return nil }
        return Drawn(model: m, fix: fix, asking: store.desk.asking)
    }

    var body: some View {
        let d = now ?? last
        Group {
            if let d { WorkoutFixView(model: d.model, fix: d.fix, asking: d.asking, actions: store.fixActions(tall)) }
        }
        .onChange(of: now, initial: true) { _, n in if let n { last = n } }
    }
}

/// The sheet itself: the iPhone's own, as tall as what stands on it.
final class WorkoutFixSheet: FittedSheet<WorkoutFixHolder> {
    init(store: WorkoutStore, dragged: @escaping () -> Void) {
        super.init(WorkoutFixHolder(store: store), paper: store.model?.paper, rest: store.sheetRest, dragged: dragged)
        form.rootView.tall = { [weak self] in self?.grow($0) }
    }
}
#endif
