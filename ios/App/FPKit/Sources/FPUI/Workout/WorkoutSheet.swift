#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The sheets over the open workout (build 68), one at a time: all its exercises, the next set's two numbers while the clock
// runs, and a set that is done, to be put right. What stands on them is the desk's. On the last nothing is told to the page
// before Save; on the other two a press counts at once.

/// What a sheet tells.
struct WorkoutSheetActions {
    var step: (WorkoutDesk.Field, Int) -> Void = { _, _ in }
    var begin: (WorkoutDesk.Field) -> Void = { _ in }
    var type: (String, WorkoutDesk.Field) -> Void = { _, _ in }
    var leave: (WorkoutDesk.Field) -> Void = { _ in }
    var choose: (String) -> Void = { _ in }
    var pick: (String) -> Void = { _ in }
    var save: () -> Void = {}
    /// It is put away: Cancel, or Done.
    var close: () -> Void = {}
    var remove: () -> Void = {}
    /// How high all of it is without the safe area under it.
    var tall: (CGFloat) -> Void = { _ in }
}

// MARK: - A set's two numbers

/// The next set's two numbers, or those of one that is done, with how hard it was and the way to take it out. A set of a filed
/// workout is put right on it too.
struct WorkoutNumbersView: View {
    /// What it is drawn in.
    struct Room: Equatable {
        let tokens: Tokens
        let paper: Bool
        let dynTypeOn: Bool
    }

    /// What stands on it.
    struct Shown: Equatable {
        let title: String
        /// The exercise's.
        let name: String
        let numbers: WorkoutModel.Numbers
        let load: String, count: String
        /// What is wrong with either of them.
        var wrong: [WorkoutDesk.Field: String] = [:]
        /// Of a set that is done; nil: it is the next one.
        var fix: Fix?

        struct Fix: Equatable {
            /// nil: nobody asks.
            let effort: String?
            /// It is on its way to the page.
            let asking: Bool
            /// The page did not hear of it.
            let failed: Bool
            /// It can be taken out: one that is not filed yet cannot.
            var goes = true
            /// There is something to save.
            var can = true
        }
    }

    let room: Room
    /// How the effort of a set that is done is asked.
    let effort: WorkoutModel.Effort?
    let shown: Shown
    let actions: WorkoutSheetActions

    @Environment(\.dynamicTypeSize) private var system
    @Environment(\.workoutUnscrolled) private var unscrolled
    /// The field with the keys, and the one that is to take them.
    @State private var editing: String?
    @State private var asked = LogFormWish()
    @State private var high = High()

    private struct High: Equatable { var head: CGFloat = 0, body: CGFloat = 0, foot: CGFloat = 0 }

    var body: some View {
        let t = RoomTheme(tokens: room.tokens, paper: room.paper, textSize: ChatType.clamp(system, dynTypeOn: room.dynTypeOn).size)
        VStack(spacing: 0) {
            LogFormHead(title: shown.title, save: shown.fix == nil || editing != nil, saving: shown.fix?.asking == true, says: shown.fix == nil ? "Done" : "Save",
                        cancel: shown.fix == nil ? nil : actions.close, done: shown.fix == nil ? actions.close : actions.save)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.head = $0 }
            ScrollViewReader { scroller in
                Group {
                    let column = column(t).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.body = $0 }
                    if unscrolled { column } else { ScrollView { column }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively) }
                }
                .onChange(of: editing) { _, id in show(id, scroller) }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in show(editing, scroller) }
                // the page said what is wrong: its field has the keys (the desk has it said)
                .onChange(of: shown.wrong) { _, now in
                    if let f = WorkoutDesk.Field.allCases.first(where: { now[$0] != nil }) { ask(f.rawValue) }
                }
            }
            // while something is typed its place is the keys', and the head has the button
            if editing == nil, let fix = shown.fix {
                foot(fix, t).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.foot = $0 }
            }
        }
        .background(ProgressPaint.sheet(t).ignoresSafeArea())
        .onChange(of: high) { _, h in actions.tall(h.head + h.body + h.foot) }
        .environment(\.roomTheme, t)
        .environment(\.progressRaised, true)
        .dynamicTypeSize(ChatType.range(dynTypeOn: room.dynTypeOn))
    }

    private func column(_ t: RoomTheme) -> some View {
        let n = shown.numbers, figures = WorkoutFigures(n, load: shown.load, count: shown.count)
        let size: CGFloat = t.flavor == .paper ? 84 : 68
        return VStack(spacing: 0) {
            Text(verbatim: shown.name).multilineTextAlignment(.center)
                .settingsText(17, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, t.px(4))
            WorkoutFigure(.load, n, figures, size: size, wrong: shown.wrong[.load] != nil, keys: keys) { actions.step(.load, $0) }
                .logPlace("load")
            WorkoutUnder(text: n.load.under(shown.load), wrong: shown.wrong[.load], room: n.load.plates != nil || n.load.each != nil || n.load.plus)
            WorkoutFigure(.count, n, figures, size: size, wrong: shown.wrong[.count] != nil, keys: keys) { actions.step(.count, $0) }
                .logPlace("count")
            WorkoutUnder(text: nil, wrong: shown.wrong[.count], room: false)
            if let effort, let now = shown.fix?.effort {
                WorkoutEffortRow(effort: effort, chosen: now, choose: actions.choose).padding(.top, t.px(6)).padding(.bottom, t.px(2))
            }
        }
        .padding(.horizontal, t.px(18)).padding(.top, t.px(2)).padding(.bottom, t.px(14))
        .frame(maxWidth: .infinity)
    }

    private func foot(_ fix: Shown.Fix, _ t: RoomTheme) -> some View {
        VStack(spacing: 0) {
            // a toast would lie under the sheet
            if fix.failed { LogFormFault(text: WorkoutStore.notThrough, centred: true).padding(.bottom, t.px(9)) }
            LogFormSave(title: "Save", saving: fix.asking, off: !fix.can, act: actions.save).padding(.horizontal, t.px(14))
            if fix.goes {
                Button(action: actions.remove) {
                    Text(verbatim: "Remove this set").settingsText(17, line: 22, weight: 580, em: t.rowTracking, t).foregroundStyle(ProgressPaint(t).red)
                        .padding(.horizontal, t.px(18)).frame(minHeight: max(44, t.px(46))).contentShape(Rectangle())
                }
                .buttonStyle(PressDim(opacity: 0.6))
                .padding(.top, t.px(4))
            }
        }
        .padding(.top, t.px(6)).padding(.bottom, t.px(8))
        .frame(maxWidth: .infinity)
    }

    // MARK: Typing

    private var keys: LogFormKeys {
        LogFormKeys(editing: editing, asked: asked, ask: ask, began: { id in
            editing = id
            asked.met()
            WorkoutDesk.Field(rawValue: id).map(actions.begin)
        }, ended: { id in
            WorkoutDesk.Field(rawValue: id).map(actions.leave)
            // the other field may take the keys at once: the button does not come and go between the two
            DispatchQueue.main.async { if editing == id { editing = nil } }
        }, type: { text, id in WorkoutDesk.Field(rawValue: id).map { actions.type(text, $0) } })
    }

    private func ask(_ id: String) { if id != editing { asked.ask(id) } }

    private func show(_ id: String?, _ scroller: ScrollViewProxy) {
        guard let id else { return }
        withAnimation(LogScroll.moves ? .easeOut(duration: 0.25) : nil) { scroller.scrollTo(LogFormPlace.name(id)) }
    }
}

extension WorkoutNumbersView.Shown {
    /// Of the set on the correction's sheet.
    init(_ model: WorkoutModel, fix: WorkoutFix, asking: Bool) {
        self.init(title: "Set \(fix.set + 1)", name: model.lifts.first { $0.key == fix.lift }?.name ?? fix.lift, numbers: fix.numbers, load: fix.text(.load), count: fix.text(.count),
                  wrong: Self.wrong { fix.fields.refusal($0) }, fix: Fix(effort: fix.effort, asking: asking, failed: fix.failed))
    }

    /// Of the next set.
    init(_ model: WorkoutModel, at: WorkoutModel.At, desk: WorkoutDesk) {
        self.init(title: WorkoutWords.title(at), name: model.lift?.name ?? at.lift, numbers: at.numbers, load: desk.text(.load), count: desk.text(.count), wrong: Self.wrong { desk.refusal($0) })
    }

    private static func wrong(_ words: (WorkoutDesk.Field) -> String?) -> [WorkoutDesk.Field: String] {
        Dictionary(uniqueKeysWithValues: WorkoutDesk.Field.allCases.compactMap { f in words(f).map { (f, $0) } })
    }
}

// MARK: - All its exercises

/// Every exercise as the Log has it, with a tick where it is done. A press goes there.
struct WorkoutListView: View {
    let model: WorkoutModel
    let actions: WorkoutSheetActions

    @Environment(\.dynamicTypeSize) private var system
    @Environment(\.workoutUnscrolled) private var unscrolled
    @State private var high = High()

    private struct High: Equatable { var head: CGFloat = 0, body: CGFloat = 0 }

    var body: some View {
        let t = RoomTheme(tokens: model.tokens, paper: model.paper, textSize: ChatType.clamp(system, dynTypeOn: model.dynTypeOn).size)
        let rows = WorkoutRows(lifts: model.lifts, pick: actions.pick).padding(.bottom, t.px(10)).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.body = $0 }
        VStack(spacing: 0) {
            LogFormHead(title: model.title, save: true, saving: false, says: "Done", cancel: nil, done: actions.close)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.head = $0 }
            if unscrolled { rows } else { ScrollView { rows }.scrollBounceBehavior(.basedOnSize) }
        }
        .background(ProgressPaint.sheet(t).ignoresSafeArea())
        .onChange(of: high) { _, h in actions.tall(h.head + h.body) }
        .environment(\.roomTheme, t)
        .environment(\.progressRaised, true)
        .dynamicTypeSize(ChatType.range(dynTypeOn: model.dynTypeOn))
    }
}

/// The exercises one under the other, a line between two that are no pair.
struct WorkoutRows: View {
    let lifts: [WorkoutModel.Lift]
    let pick: (String) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(lifts.enumerated()), id: \.element.key) { i, l in
                let look = LogExerciseRow(row: l.row, leads: i + 1 < lifts.count && lifts[i + 1].row.joined, main: true)
                Button { pick(l.key) } label: { look }
                    .buttonStyle(SettingsRowPress(lit: false))
                    .settingsSpoken(look.spoken, value: l.state == .done ? "Done" : "", enabled: true, act: { pick(l.key) })
                    .overlay(alignment: .top) { if i > 0, !l.row.joined { LogHairline().padding(.horizontal, t.px(20)) } }
            }
        }
    }
}

// MARK: - The sheet itself

/// What the sheet draws; it keeps the last of that while the sheet slides away.
struct WorkoutSheetHolder: View {
    @ObservedObject var store: WorkoutStore
    var tall: (CGFloat) -> Void = { _ in }
    @State private var last: Drawn?

    enum Drawn: Equatable {
        case list(WorkoutModel)
        case numbers(WorkoutModel, WorkoutNumbersView.Shown)

        init?(_ desk: WorkoutDesk) {
            guard let m = desk.model, let sheet = desk.sheet else { return nil }
            switch sheet {
            case .list: self = .list(m)
            case .next:
                guard let at = m.at else { return nil }
                self = .numbers(m, .init(m, at: at, desk: desk))
            case .fix:
                guard let fix = desk.fix else { return nil }
                self = .numbers(m, .init(m, fix: fix, asking: desk.asking))
            }
        }
    }

    var body: some View {
        let now = Drawn(store.desk)
        Group {
            switch now ?? last {
            case .list(let m)?: WorkoutListView(model: m, actions: store.sheetActions(.next, tall))
            case .numbers(let m, let shown)?: WorkoutNumbersView(room: .init(tokens: m.tokens, paper: m.paper, dynTypeOn: m.dynTypeOn), effort: m.effort, shown: shown, actions: store.sheetActions(shown.fix == nil ? .next : .fix, tall))
            case nil: EmptyView()
            }
        }
        .onChange(of: now, initial: true) { _, n in if let n { last = n } }
    }
}

/// The iPhone's own sheet, as tall as what stands on it.
final class WorkoutSheet: FittedSheet<WorkoutSheetHolder> {
    init(store: WorkoutStore, dragged: @escaping () -> Void) {
        super.init(WorkoutSheetHolder(store: store), paper: store.model?.paper, rest: store.sheetRest, dragged: dragged)
        form.rootView.tall = { [weak self] in self?.grow($0) }
    }
}
#endif
