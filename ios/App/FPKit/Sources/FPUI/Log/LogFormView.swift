#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// A form of the native Log (`log.read {what: 'form'}`): its head, its fields in cards, its button. It draws the form and
// what stands in it (`LogDraft`) and tells what is typed at every key; checking, saving and its sheet are its holder's.

/// What a form tells.
struct LogFormActions {
    /// Something was typed into this field, or chosen in it.
    var type: (_ value: LogForm.Value, _ field: String) -> Void = { _, _ in }
    var save: () -> Void = {}
    var cancel: () -> Void = {}
    /// These words are to be read into the fields.
    var fill: (_ text: String) -> Void = { _ in }
    /// A link was pressed.
    var open: (ProgressTap) -> Void = { _ in }
    /// How high the whole form is without the safe area under it: the sheet's own height, up to the glass'.
    var tall: (CGFloat) -> Void = { _ in }
}

/// What is known of a form beside its words.
struct LogFormState: Equatable {
    /// The line under the figures.
    var live: String?
    var fault: Fault?
    /// It is on its way to the page.
    var saving = false
    /// The words of a `describe` are being read, half a minute at most.
    var filling = false

    /// What was wrong, said at its field (none: over the button), once a number.
    struct Fault: Equatable {
        var field: String?
        var text: String
        var n: Int
    }
}

struct LogFormView: View {
    /// The room, the size of the words, and today.
    let model: LogModel
    let form: LogForm
    let draft: LogDraft
    let state: LogFormState
    let actions: LogFormActions
    /// As high as it is, without a scroll view: in one, a test's window hands VoiceOver nothing.
    var unscrolled = false

    @Environment(\.dynamicTypeSize) private var system
    /// The field with the keys: "km", "moves.0.reps".
    @State private var editing: String?
    /// The field that is to take the keys, and how often one was.
    @State private var asked = LogFormWish()
    @State private var more = false
    /// The calendar is open.
    @State private var days: String?
    /// The last fault whose field was typed in since.
    @State private var mended = 0
    /// Something came or went under the finger: its next touch presses nothing.
    @State private var resting = false
    @State private var high = High()
    /// A line stood under the stepper: its room stays while it has no words.
    @State private var lived = false

    private struct High: Equatable { var head: CGFloat = 0, body: CGFloat = 0, foot: CGFloat = 0 }

    private var theme: RoomTheme { RoomTheme(tokens: model.tokens, paper: model.paper, textSize: ChatType.clamp(system, dynTypeOn: model.dynTypeOn).size) }

    var body: some View {
        let t = theme
        VStack(spacing: 0) {
            LogFormHead(title: form.title, save: editing != nil, saving: state.saving, cancel: actions.cancel) { actions.save() }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.head = $0 }
            // what was wrong at no field stands over the button: while the keys have its place, under the head
            if editing != nil, let text = nowhere { LogFormFault(text: text, centred: true).padding(.top, t.px(-6)).padding(.bottom, t.px(10)) }
            ScrollViewReader { scroller in
                Group {
                    let column = column(t).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { high.body = $0 }
                    if unscrolled { column } else { ScrollView { column }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively) }
                }
                .onChange(of: editing) { _, id in show(id, scroller) }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in show(editing, scroller) }
                .onChange(of: state.fault, initial: true) { _, fault in wrong(fault, scroller) }
                .onChange(of: state.live, initial: true) { _, line in if line != nil { lived = true } }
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

    // MARK: Its parts

    enum Part: Equatable {
        /// The large ones, side by side in one card over the line that follows from them.
        case figures([LogForm.Field])
        case stepper(LogForm.Field), faces(LogForm.Field), chips(LogForm.Field), moves(LogForm.Field), describe(LogForm.Field)
        /// Rows of a card, and under them the one that brings the rest.
        case rows([LogForm.Field], more: Bool)

        var id: String {
            switch self {
            case .figures(let f), .rows(let f, _): return f.first?.id ?? "more"
            case .stepper(let f), .faces(let f), .chips(let f), .moves(let f), .describe(let f): return f.id
            }
        }
    }

    /// The fields in the order they came, those that belong together in one part. `all`: with what stands behind "More".
    static func parts(_ fields: [LogForm.Field], all: Bool) -> [Part] {
        var out: [Part] = []
        for f in fields where all || !f.more {
            switch f.kind {
            case .number(_, _, true, _), .time(_, true):
                if case .figures(let was) = out.last, was.count < 2 { out[out.count - 1] = .figures(was + [f]) } else { out.append(.figures([f])) }
            case .stepper: out.append(.stepper(f))
            case .faces: out.append(.faces(f))
            case .choice(_, _, true): out.append(.chips(f))
            case .moves: out.append(.moves(f))
            case .describe: out.append(.describe(f))
            default:
                if case .rows(let was, _) = out.last { out[out.count - 1] = .rows(was + [f], more: false) } else { out.append(.rows([f], more: false)) }
            }
        }
        if !all, fields.contains(where: { $0.more }) {
            if case .rows(let was, _) = out.last { out[out.count - 1] = .rows(was, more: true) } else { out.append(.rows([], more: true)) }
        }
        return out
    }

    /// The rest stands open once it was asked for, holds something typed, or has something wrong in it.
    private var all: Bool { more || form.fields.contains { $0.more && (draft.touched.contains($0.id) || $0.id == state.fault?.field) } }

    private func column(_ t: RoomTheme) -> some View {
        let parts = Self.parts(form.fields, all: all)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, part in
                view(part, live: i == parts.firstIndex(where: Self.measures)).padding(.top, i == 0 ? 0 : t.px(Self.gap(part, after: parts[i - 1])))
            }
            if !parts.contains(where: Self.measures), let live = state.live { LogFormLive(text: live).padding(.top, t.px(12)) }
        }
        .padding(.top, t.px(4)).padding(.bottom, t.px(16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .allowsHitTesting(!resting)
    }

    /// The line under the figures belongs to it.
    private static func measures(_ p: Part) -> Bool {
        switch p {
        case .figures, .stepper: return true
        default: return false
        }
    }

    private static func gap(_ p: Part, after: Part) -> CGFloat {
        switch (p, after) {
        case (.stepper, _): return 10
        case (.faces, _), (.moves, _), (.describe, _): return 20
        default: return 16
        }
    }

    @ViewBuilder private func view(_ part: Part, live: Bool) -> some View {
        switch part {
        case .figures(let fields):
            VStack(alignment: .leading, spacing: 0) {
                ProgressCard { LogFormFigures(fields: fields, words: { draft[$0].text }, live: live ? state.live : nil, room: live, keys: keys) }
                faults(fields)
            }
            .logPlace(fields.first?.id ?? "")
        case .stepper(let f):
            VStack(spacing: 0) {
                LogFormStepper(field: f, text: draft[f.id].text, keys: keys)
                if live, state.live != nil || lived { LogFormLive(text: state.live ?? " ").padding(.top, theme.px(2)).accessibilityHidden(state.live == nil) }
                fault(f.id, centred: true)
            }
            .logPlace(f.id)
        case .faces(let f):
            VStack(alignment: .leading, spacing: 0) {
                ProgressHead(text: f.label)
                LogFormFaces(field: f, chosen: draft[f.id].text) { type(.text($0), f.id) }
                fault(f.id)
            }
            .logPlace(f.id)
        case .chips(let f):
            VStack(alignment: .leading, spacing: 0) {
                LogFormChips(field: f, chosen: draft[f.id].text) { type(.text($0), f.id); rest() }
                fault(f.id)
            }
            .logPlace(f.id)
        case .moves(let f):
            VStack(alignment: .leading, spacing: 0) {
                ProgressHead(text: f.label)
                ProgressCard { LogFormMoves(field: f, moves: draft[f.id].moves, editing: editing, keys: keys, type: { type(.moves($0), f.id) }, rest: rest) }
                fault(f.id)
            }
            .logPlace(f.id)
        case .describe(let f):
            VStack(alignment: .leading, spacing: 0) {
                ProgressHead(text: f.label)
                ProgressCard { LogFormDescribe(field: f, text: draft[f.id].text, busy: state.filling, keys: keys, fill: actions.fill) }
                fault(f.id)
            }
            .logPlace(f.id)
        case .rows(let fields, let brings):
            ProgressCard {
                ForEach(Array(fields.enumerated()), id: \.element.id) { i, f in
                    VStack(alignment: .leading, spacing: 0) {
                        row(f, first: i == 0, last: i == fields.count - 1 && !brings)
                        fault(f.id, inside: true)
                    }
                    .settingsSeparator(i > 0, from: 16)
                    .logPlace(f.id)
                }
                if brings {
                    LogFormWord(text: "More") { more = true; rest() }.settingsSeparator(!fields.isEmpty, from: 16)
                }
            }
        }
    }

    @ViewBuilder private func row(_ f: LogForm.Field, first: Bool, last: Bool) -> some View {
        let text = draft[f.id].text
        switch f.kind {
        case .choice(let options, let none, _): LogFormChoice(label: f.label, options: options, none: none, chosen: text) { type(.text($0), f.id) }
        case .date(let max, let words):
            // the page's word ("Today") was for the day the form was read on: a day chosen then is not today the morning
            // after (one left alone is saved as today, and says so)
            LogFormDate(field: f, text: text, max: Swift.max(max, model.today ?? max), words: draft.touched.contains(f.id) && model.today.map { $0 > max } == true ? nil : words, today: model.today, open: days == f.id) {
                ask("")
                withAnimation(.easeOut(duration: 0.2)) { days = days == f.id ? nil : f.id }
            } choose: { type(.text($0.iso), f.id) }
        case .link(let tap): LogFormWord(text: f.label) { actions.open(tap) }
        default: LogFormRow(field: f, text: text, first: first, last: last, keys: keys)
        }
    }

    // MARK: Typing

    private var keys: LogFormKeys {
        LogFormKeys(editing: editing, asked: asked, ask: ask, began: { editing = $0; asked.met(); days = nil }, ended: { id in
            // the next field may take the keys at once: the button does not come and go between the two
            DispatchQueue.main.async { if editing == id { editing = nil } }
        }, type: { type(.text($0), $1) })
    }

    /// Gives a field the keys; "": takes them away.
    private func ask(_ id: String) {
        if id.isEmpty {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        } else if id != editing {
            asked.ask(id)
        }
    }

    private func type(_ value: LogForm.Value, _ field: String) {
        if let fault = state.fault, fault.field == field { mended = fault.n }
        actions.type(value, field)
    }

    private func rest() {
        resting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { resting = false }
    }

    private func show(_ id: String?, _ scroller: ScrollViewProxy) {
        guard let id, let f = form.fields.first(where: { id == $0.id || id.hasPrefix($0.id + ".") }) else { return }
        // two large figures are one place
        let at = Self.parts(form.fields, all: true).first { if case .figures(let g) = $0 { return g.contains(f) } else { return false } }?.id ?? f.id
        withAnimation(LogScroll.moves ? .easeOut(duration: 0.25) : nil) { scroller.scrollTo(LogFormPlace.name(id == f.id ? at : id)) }
    }

    // MARK: What was wrong

    private func wrong(_ fault: LogFormState.Fault?, _ scroller: ScrollViewProxy) {
        guard let fault else { return }
        UIAccessibility.post(notification: .announcement, argument: fault.text)
        guard let id = fault.field, let f = form.field(id) else {
            // it comes in under the head: the field with the keys stays in sight
            if let editing { DispatchQueue.main.async { show(editing, scroller) } }
            return
        }
        // a row behind "More" stands there from the next turn on
        DispatchQueue.main.async {
            show(id, scroller)
            switch f.kind {
            case .number, .time, .stepper, .text: ask(id)
            default: break
            }
        }
    }

    private func said(_ id: String) -> String? {
        guard let fault = state.fault, fault.field == id, fault.n != mended else { return nil }
        return fault.text
    }

    @ViewBuilder private func fault(_ id: String, inside: Bool = false, centred: Bool = false) -> some View {
        if let text = said(id) { LogFormFault(text: text, inside: inside, centred: centred) }
    }

    @ViewBuilder private func faults(_ fields: [LogForm.Field]) -> some View { ForEach(fields, id: \.id) { fault($0.id) } }

    /// What was wrong at no field, or at one this build does not draw.
    private var nowhere: String? {
        guard let fault = state.fault, fault.field.flatMap(form.field) == nil else { return nil }
        return fault.text
    }

    // MARK: Its button

    private func foot(_ t: RoomTheme) -> some View {
        VStack(spacing: 0) {
            if let text = nowhere { LogFormFault(text: text, centred: true).padding(.bottom, t.px(9)) }
            LogFormSave(title: form.save, saving: state.saving, act: actions.save).padding(.horizontal, t.px(16))
        }
        .padding(.top, t.px(6)).padding(.bottom, t.px(14))
        .background(alignment: .top) {
            // what goes on under it fades out
            LinearGradient(colors: [ProgressPaint.sheet(t).opacity(0), ProgressPaint.sheet(t)], startPoint: .top, endPoint: .bottom)
                .frame(height: t.px(24)).offset(y: t.px(-24)).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// What a scroll to a field goes to, as large as the field. The id stands on a view of its own: `scrollTo` does not find
/// one on a card or a row (`TabAnchor`).
struct LogFormPlace: ViewModifier {
    let id: String

    static func name(_ id: String) -> String { "field:" + id }

    func body(content: Content) -> some View {
        content.background { GeometryReader { _ in Color.clear.id(Self.name(id)) }.accessibilityHidden(true) }
    }
}

extension View {
    func logPlace(_ id: String) -> some View { modifier(LogFormPlace(id: id)) }
}

/// The field that is to take the keys, made already or not, until one has them: a field that is made anew later has not been
/// asked for.
struct LogFormWish {
    private(set) var field = "", n = 0
    mutating func ask(_ id: String) { (field, n) = (id, n + 1) }
    mutating func met() { field = "" }
}

/// Which field has the keys, and how one gets them.
struct LogFormKeys {
    var editing: String?
    var asked: LogFormWish
    var ask: (String) -> Void
    var began: (String) -> Void
    var ended: (String) -> Void
    var type: (_ text: String, _ field: String) -> Void

    func take(_ id: String) -> Int { asked.field == id ? asked.n : 0 }
}

/// Cancel, the form's name, and while something is typed the button in one word. The name goes under the two where it does
/// not fit between them.
struct LogFormHead: View {
    let title: String
    let save: Bool
    let saving: Bool
    /// The button's word.
    var says = "Save"
    /// In the button's place while it is not there: what else can be done with it, and what a press on one does.
    var menu: [WorkoutModel.Row] = []
    var pick: (ProgressTap) -> Void = { _ in }
    /// nil: there is nothing to cancel.
    let cancel: (() -> Void)?
    let done: () -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        let side = max(cancel == nil ? 0 : word("Cancel", 520), word(says, 700)) + t.px(24)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                left.frame(width: side, alignment: .leading)
                name.fixedSize().frame(maxWidth: .infinity)
                right.frame(width: side, alignment: .trailing)
            }
            VStack(spacing: 0) {
                HStack(spacing: 0) { left.fixedSize(horizontal: cancel != nil, vertical: true); right }
                name.multilineTextAlignment(.center).padding(.horizontal, t.px(12)).padding(.bottom, t.px(8))
            }
        }
        .padding(.horizontal, t.px(10)).padding(.top, t.px(16)).padding(.bottom, t.px(8))
    }

    private func word(_ s: String, _ weight: Int) -> CGFloat { ProgressWords.width(s, t.uiFont(.body, 17, weight)) }

    private var name: some View {
        Text(verbatim: title).settingsText(17, line: 22, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text)).accessibilityAddTraits(.isHeader)
    }

    private var left: some View { ZStack(alignment: .leading) { Color.clear.frame(height: 1); if let cancel { button("Cancel", 520, cancel) } } }

    /// Its place is kept while it is not there, so that the name stays in the middle.
    private var right: some View {
        ZStack(alignment: .trailing) {
            Color.clear.frame(height: 1)
            if save { button(says, 700, done).disabled(saving).opacity(saving ? 0.4 : 1) }
            else if !menu.isEmpty { WorkoutMenu(rows: menu, spoken: title + ", more", press: pick).padding(.trailing, 4) }
        }
    }

    private func button(_ s: String, _ weight: Int, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(verbatim: s).settingsText(17, line: 22, weight: weight, em: t.rowTracking, t).foregroundStyle(t.color(.accent)).lineLimit(1).fixedSize()
                .padding(.horizontal, t.px(12)).frame(minHeight: max(44, t.px(44))).contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.6))
    }
}

/// The big button of a sheet; while it is on its way it says so and takes nothing.
struct LogFormSave: View {
    let title: String
    let saving: Bool
    /// There is nothing to save, or it cannot be.
    var off = false
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.progressRaised) private var raised

    var body: some View {
        Button(action: act) {
            LogWords(parts: [.init(text: title, ink: off ? .muted : .onAccent, weight: 700)], size: 20, line: 26, em: -0.02, centred: true)
                .opacity(saving ? 0 : 1)
                .overlay { if saving { ProgressView().tint(t.color(.onAccent)) } }
                .padding(.horizontal, t.px(18)).padding(.vertical, t.px(8))
                .frame(maxWidth: .infinity, minHeight: t.px(58))
                .background(RoundedRectangle(cornerRadius: t.px(29), style: .circular).fill(off ? ProgressPaint(t, raised: raised).button : t.color(.accent)))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDim(opacity: 0.8))
        .disabled(saving || off)
        .accessibilityLabel(Text(verbatim: title))
    }
}

/// What was wrong, in red.
struct LogFormFault: View {
    let text: String
    /// Under a row of a card.
    var inside = false
    var centred = false
    @Environment(\.roomTheme) private var t

    var body: some View {
        Text(verbatim: text).multilineTextAlignment(centred ? .center : .leading)
            .settingsText(15, line: 20, weight: 560, em: -0.006, t).foregroundStyle(ProgressPaint(t).red)
            .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
            .padding(.horizontal, t.px(inside ? 16 : 26))
            .padding(.top, inside ? 0 : t.px(8)).padding(.bottom, inside ? t.px(12) : 0)
    }
}

/// The line that follows from the figures, on the ground.
struct LogFormLive: View {
    let text: String
    @Environment(\.roomTheme) private var t

    var body: some View {
        Text(verbatim: text).multilineTextAlignment(.center)
            .settingsText(16, line: 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
            .frame(maxWidth: .infinity).padding(.horizontal, t.px(20))
            .accessibilityAddTraits(.updatesFrequently)
    }
}
#endif
