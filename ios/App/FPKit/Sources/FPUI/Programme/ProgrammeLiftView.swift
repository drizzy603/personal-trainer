#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// An exercise of the programme, open to be changed (build 69): its weight, how many sets of how many, how hard, the picture of
// its weeks, what has to be known besides, and over the button what the change will do. What stands in the fields is the
// desk's (`ProgrammeDesk.Lift`), every word is the page's; what holds it, a sheet or the row's own place, comes with it.

struct ProgrammeLiftActions {
    /// − or +.
    var step: (ProgrammeDesk.Field, Int) -> Void = { _, _ in }
    var type: (String, ProgrammeDesk.Field) -> Void = { _, _ in }
    /// The effort's, or that of a question, by its id.
    var answer: (_ value: String, _ id: String) -> Void = { _, _ in }
    var tap: (ProgressTap) -> Void = { _ in }
    var save: () -> Void = {}
}

struct ProgrammeLiftFields: View {
    let lift: ProgrammeDesk.Lift
    let read: ProgrammeLift
    /// The weeks and the week it is.
    let plan: ProgrammePlan
    /// How high all of it is to be: the picture takes what the rest leaves, so nothing over it moves when a question comes.
    var place: CGFloat?
    /// The picture's own height where there is no place to fill, and the least of it in one.
    var climb: CGFloat = 150, least: CGFloat = 84
    /// A small phone's glass.
    var low = false
    /// What it stands on; nil: the room's own ground.
    var ground: Color?
    /// A touch this near to the screen's left edge is the way back's.
    var edge: CGFloat = 0
    let keys: LogFormKeys
    let actions: ProgrammeLiftActions
    /// The effort's answers are open.
    @State private var hard = false
    @Environment(\.roomTheme) private var t

    private var typed: Bool { !lift.fields.isEmpty }
    private var asks: [ProgrammeLift.Ask] { typed && read.edit != nil ? read.asks : [] }

    var body: some View {
        WorkoutColumn(place: place) {
            if let e = read.edit {
                weight(e)
                ProgrammeCounters(edit: e, sets: lift.text(.sets), count: lift.text(.count), wrong: lift.bad.flatMap { ProgrammeDesk.Field(rawValue: $0.field) }, keys: keys, step: actions.step)
                if let effort = e.effort { asked(effort) }
            } else {
                past
            }
            picture
            ForEach(asks, id: \.id, content: question)
            if !typed, let c = read.coach { coach(c) }
            if let over = read.over { said(over.text) }
        }
        .padding(.horizontal, t.px(13))
        .onChange(of: lift.key) { hard = false }
    }

    // MARK: Its numbers

    private func weight(_ e: ProgrammeLift.Edit) -> some View {
        let text = lift.text(.load), numbers = WorkoutModel.Numbers(load: e.load, count: e.count)
        // it stands alone in its row: the other one has no say in its size
        let figures = WorkoutFigures(load: .init(text: text, unit: e.load.unit, word: e.load.stands(for: text)), count: .init(text: "", unit: "", word: ""))
        let size: CGFloat = t.flavor == .paper ? (low ? 84 : 104) : (low ? 72 : 90)
        return WorkoutFigure(.load, numbers, figures, size: size, height: low ? 80 : 100, wrong: lift.bad?.field == "load", keys: keys) { actions.step(.load, $0) }
            .logPlace("load")
    }

    /// Of a week gone by: what it was.
    private var past: some View {
        let load = read.was.indices.contains(read.week - 1) ? read.was[read.week - 1] : nil
        return VStack(spacing: 0) {
            if let load {
                HStack(alignment: .firstTextBaseline, spacing: t.px(8)) {
                    Text(verbatim: WorkoutNumber.text(load)).font(Font(t.figure(t.flavor == .paper ? 84 : 74, 830))).tracking(t.flavor == .paper ? 0 : t.tracking(em: -0.055, of: 74)).foregroundStyle(t.color(.text))
                    Text(verbatim: plan.unit).settingsText(20, line: 26, weight: 500, em: t.rowTracking, t).foregroundStyle(t.color(.muted))
                }
                .lineLimit(1).minimumScaleFactor(0.5)
            }
            said(read.sets).padding(.top, t.px(load == nil ? 10 : -14))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [load.map { "\(WorkoutNumber.text($0)) \(plan.unit)" }, read.sets].compactMap { $0 }.joined(separator: ", ")))
    }

    private func said(_ text: String) -> some View {
        Text(verbatim: text).multilineTextAlignment(.center).settingsText(17, line: 23, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite))
            .fixedSize(horizontal: false, vertical: true)
            .padding(EdgeInsets(top: t.px(14), leading: t.px(8), bottom: t.px(6), trailing: t.px(8)))
            .frame(maxWidth: .infinity)
    }

    // MARK: How hard

    @ViewBuilder private func asked(_ e: ProgrammeLift.Effort) -> some View {
        if hard {
            WorkoutEffortRow(effort: e.asked, chosen: lift.answer("effort")) { v in
                hard = false
                actions.answer(v, "effort")
            }
            .padding(.top, t.px(6)).padding(.bottom, t.px(8))
            .frame(maxWidth: .infinity)
        } else {
            Button { hard = true } label: {
                HStack(spacing: t.px(8)) {
                    Text(verbatim: e.line).multilineTextAlignment(.center).settingsText(16.5, line: 22, weight: 580, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: t.px(13), weight: .semibold)).foregroundStyle(t.color(.accent)).accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: max(44, t.px(44)))
                .contentShape(Rectangle())
            }
            .buttonStyle(PressDim(opacity: 0.6))
            .accessibilityLabel(Text(verbatim: e.line))
            .accessibilityHint(Text(verbatim: "Changes it"))
        }
    }

    // MARK: Its weeks

    /// What the picture has over and under it takes from its place too; with nothing to draw the place stays empty.
    private var picture: some View {
        let names = asks.count < 2 && !low, more = t.px(6 + 24 + (names && read.foot != nil ? 20 : 0))
        let part = { (h: CGFloat) in
            ProgrammeClimb(lift: read, light: plan.weeks.map(\.light), now: plan.now, height: h, ground: ground, edge: edge, names: names).padding(.top, t.px(6))
        }
        return Group {
            if place == nil {
                part(climb)
            } else {
                GeometryReader { g in part(min(330, max(least, (g.size.height - more) / t.scale))) }
                    .layoutValue(key: WorkoutColumn.Least.self, value: read.climbs ? t.px(least) + more : read.none == nil ? 0 : t.px(60))
            }
        }
    }

    // MARK: What has to be known besides

    private func question(_ a: ProgrammeLift.Ask) -> some View {
        VStack(alignment: .leading, spacing: t.px(4)) {
            Text(verbatim: a.text).settingsText(13, line: 18, weight: 400, em: 0, t).foregroundStyle(t.color(.lite)).lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, t.px(4))
                .accessibilityHidden(true)
            ProgressSegments(choices: a.options.map { .init(id: $0.value, title: $0.title, short: $0.short) }, chosen: lift.answer(a.id), label: a.text) { actions.answer($0, a.id) }
                .frame(maxWidth: .infinity)
        }
        .padding(.top, t.px(7))
    }

    private func coach(_ c: ProgrammeLift.Coach) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LogHairline()
            Text(verbatim: c.text).settingsText(15.5, line: 21, weight: 400, em: -0.01, t).foregroundStyle(t.color(.lite))
                .fixedSize(horizontal: false, vertical: true)
                .padding(EdgeInsets(top: t.px(12), leading: t.px(4), bottom: 0, trailing: t.px(4)))
            Button { actions.tap(c.button.tap) } label: {
                Text(verbatim: c.button.title).settingsText(16.5, line: 22, weight: 560, em: t.rowTracking, t).foregroundStyle(t.color(.accent))
                    .padding(.horizontal, t.px(4)).frame(minHeight: max(44, t.px(44))).contentShape(Rectangle())
            }
            .buttonStyle(PressDim(opacity: 0.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, t.px(10))
    }
}

/// How many sets, and how many in each: two small numbers side by side, each between its − and + with its word under it.
struct ProgrammeCounters: View {
    let edit: ProgrammeLift.Edit
    let sets: String, count: String
    let wrong: ProgrammeDesk.Field?
    let keys: LogFormKeys
    let step: (ProgrammeDesk.Field, Int) -> Void
    @Environment(\.roomTheme) private var t

    private static let most: CGFloat = 160, high: CGFloat = 78
    private var size: CGFloat { t.flavor == .paper ? 50 : 42 }
    private func kern(_ s: CGFloat) -> CGFloat { t.flavor == .paper ? 0 : t.tracking(em: -0.05, of: s) }
    private func width(_ text: String, _ s: CGFloat) -> CGFloat { ProgressWords.width(text.isEmpty ? "0" : text, t.figure(s, 830), tracking: kern(s)) }

    var body: some View {
        GeometryReader { g in
            let slim = g.size.width < 330, gap: CGFloat = slim ? 17 : 33, half = min(Self.most, (g.size.width - gap) / 2)
            let side: CGFloat = slim ? 44 : 46, air: CGFloat = slim ? 1 : 6, room = max(1, half - 2 * (side + air))
            // both have one size: that of the one with the least room
            let k = min(1, [sets, edit.fixed ? "" : count].map { (room - 2) / width($0, size) }.min() ?? 1)
            HStack(spacing: 0) {
                one(.sets, sets, edit.many.unit(sets), "Sets", by: step(edit.many.step, edit.many.unit), side: side, air: air, room: room, k: k).frame(width: half)
                t.color(.border).frame(width: 1, height: t.px(40)).frame(width: gap)
                Group {
                    if edit.fixed { span } else {
                        one(.count, count, edit.count.unit(count), edit.count.named, by: step(edit.count.step, edit.count.unit), side: side, air: air, room: room, k: k)
                    }
                }
                .frame(width: half)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .frame(height: t.px(Self.high))
    }

    /// "1 set", "5 seconds".
    private func step(_ by: Double, _ unit: (String) -> String) -> String {
        let n = LogFormStepper.words(by)
        return [n, unit(n)].filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func one(_ f: ProgrammeDesk.Field, _ text: String, _ unit: String, _ label: String, by: String, side: CGFloat, air: CGFloat, room: CGFloat, k: CGFloat) -> some View {
        let id = f.rawValue, look = LogFieldLook(t, t.figure(size * k, 830), kern: kern(size * k), align: .center)
        return HStack(spacing: air) {
            LogStepButton(up: false, side: side, spoken: by + " less") { step(f, -1) }
            VStack(spacing: t.px(-2)) {
                LogFigureField(text: text, typing: .number, label: label, hint: "0", id: id, look: look,
                               take: keys.take(id), began: { keys.began(id) }, typed: { keys.type($0, id) }, ended: { keys.ended(id) })
                    .frame(width: room, height: max(44, t.px(54)))
                word(unit)
            }
            .frame(width: room, height: t.px(Self.high))
            .contentShape(Rectangle())
            .onTapGesture { keys.ask(id) }
            .modifier(LogFormRing(on: keys.editing == id, top: 18, bottom: 18, wrong: wrong == f))
            LogStepButton(up: true, side: side, spoken: by + " more") { step(f, 1) }
        }
        .logPlace(id)
    }

    private func word(_ s: String) -> some View {
        Text(verbatim: s).settingsText(15.5, line: 19, weight: 540, em: -0.02, t).foregroundStyle(t.color(.muted)).lineLimit(1).minimumScaleFactor(0.6)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// "12 to 15": it is read, and changed only by what the page's own words change.
    private var span: some View {
        VStack(spacing: 0) {
            Text(verbatim: count).font(Font(t.figure(size * 0.72, 830))).tracking(kern(size * 0.72)).foregroundStyle(t.color(.text)).lineLimit(1).minimumScaleFactor(0.5)
                .frame(height: t.px(52))
            word(edit.count.unit(count))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [count, edit.count.unit(count)].filter { !$0.isEmpty }.joined(separator: " ")))
    }
}

/// What the change will do, or what cannot be, over the button; before there is one, what is to be known of its numbers.
struct ProgrammeLiftFoot: View {
    let lift: ProgrammeDesk.Lift
    let read: ProgrammeLift
    let saving: Bool
    /// The way out where nothing else on the glass has one.
    var cancel: (() -> Void)?
    /// How far the sentence goes beyond the two lines it has room for.
    var longer: ((CGFloat) -> Void)?
    let actions: ProgrammeLiftActions
    @Environment(\.roomTheme) private var t

    /// Two lines have their room from the first: the button under them stays where it is.
    private var lines: CGFloat { t.px(59) }

    var body: some View {
        VStack(spacing: 0) {
            if let over = read.over {
                if let b = over.button { LogFormSave(title: b.title, saving: false) { actions.tap(b.tap) }.padding(.top, t.px(10)) }
            } else {
                sentence
                HStack(spacing: t.px(8)) {
                    if let cancel { LogButton(title: "Cancel", height: 58, size: 17, act: cancel).frame(maxWidth: t.px(112)) }
                    LogFormSave(title: "Save", saving: saving, off: !lift.can, act: actions.save)
                }
            }
        }
        .padding(.horizontal, t.px(13))
        .frame(maxWidth: .infinity)
    }

    private var sentence: some View {
        let bad = lift.bad?.text, quiet = bad == nil && lift.fields.isEmpty, text = bad ?? (quiet ? read.hint : read.say)
        return Text(verbatim: text ?? " ").multilineTextAlignment(.center)
            .settingsText(t.flavor == .paper ? 16 : 15, line: 21, weight: quiet ? 400 : bad == nil ? 560 : 640, em: -0.016, t)
            .foregroundStyle(quiet ? t.color(.lite) : bad == nil ? t.color(.text) : ProgressPaint(t).red)
            .fixedSize(horizontal: false, vertical: true)
            .padding(EdgeInsets(top: t.px(9), leading: t.px(4), bottom: t.px(8), trailing: t.px(4)))
            .frame(maxWidth: .infinity, minHeight: lines)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { longer?(max(0, $0 - lines)) }
            .onDisappear { longer?(0) }
            .accessibilityHidden(text == nil)
            .accessibilityAddTraits(.updatesFrequently)
    }
}
#endif
