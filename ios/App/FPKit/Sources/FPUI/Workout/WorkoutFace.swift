#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// What stands between the way and the big button while no rest runs (build 68): the next set with its two large numbers, an
// exercise that is only looked at, and the end of it all.

private struct WorkoutUnscrolledKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Nothing scrolls (a test's: in a scroll view its window hands VoiceOver nothing).
    var workoutUnscrolled: Bool {
        get { self[WorkoutUnscrolledKey.self] }
        set { self[WorkoutUnscrolledKey.self] = newValue }
    }
}

/// An exercise: its name, which set it is, the two numbers in all the room there is, and its sets.
struct WorkoutLiftFace: View {
    let model: WorkoutModel
    let lift: WorkoutModel.Lift
    let desk: WorkoutDesk
    let keys: LogFormKeys
    /// Behind all of it: a finger that goes to the side has the exercise beside this one.
    let aside: ProgressSideways
    let press: (WorkoutDesk.Press) -> Void
    let step: (WorkoutDesk.Field, Int) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room
    @Environment(\.workoutUnscrolled) private var unscrolled

    /// The set to do, where this is the exercise it is of.
    private var at: WorkoutModel.At? { lift.key == model.at?.lift ? model.at : nil }
    private var typing: Bool { keys.editing != nil }

    var body: some View {
        GeometryReader { g in
            let column = WorkoutColumn(place: g.size.height) { parts }
            if unscrolled { column } else { ScrollView { column.background(aside) }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden) }
        }
    }

    @ViewBuilder private var parts: some View {
        WorkoutName(lift: lift) { press(.menu($0)) }
        if let pair = lift.pair, !typing {
            Text(verbatim: pair.text).settingsText(room.low ? 15.5 : 16, line: room.low ? 20 : 21, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, t.px(20)).padding(.top, room.low ? 0 : 1).frame(maxWidth: .infinity, alignment: .leading)
        }
        WorkoutMeta(title: at.map(WorkoutWords.title) ?? (lift.state == .out ? lift.row.sub : nil) ?? "\(lift.done) \(lift.done == 1 ? "set" : "sets") done", last: lift.last)
        if at != nil, !lift.warm.isEmpty, !typing { WorkoutWarm(steps: lift.warm) }
        if let hint = at?.hint, !typing { WorkoutHintLine(hint: hint) { press(.tap($0)) } }
        if let at {
            WorkoutNumbers(at: at, load: desk.text(.load), count: desk.text(.count), wrong: { desk.refusal($0) }, keys: keys, step: step)
                .id(at.set)   // another set has fields of its own: the keys go with the one they were in
                .layoutValue(key: WorkoutColumn.Least.self, value: t.px(WorkoutNumbers.least(low: room.low)))
        } else {
            WorkoutLooked(lift: lift) { press(.tap($0)) }.layoutValue(key: WorkoutColumn.Least.self, value: t.px(210))
        }
        if !typing {
            WorkoutSets(lift: lift, next: at.map { .init($0, desk) }) { press(.open(lift: lift.key, set: $0)) }
        }
    }
}

/// The next set's two numbers, as large as the place lets them, and between them the line under the weight.
struct WorkoutNumbers: View {
    let at: WorkoutModel.At
    let load: String, count: String
    let wrong: (WorkoutDesk.Field) -> String?
    let keys: LogFormKeys
    let step: (WorkoutDesk.Field, Int) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    /// The least a row is high: a finger's.
    static let row: CGFloat = 56

    static func plates(low: Bool) -> CGFloat { low ? 22 : 32 }

    static func least(low: Bool) -> CGFloat { 2 * row + plates(low: low) }

    /// How large a figure is and how high its row, in this much height. A figure is not as high as its size: Anton's stand
    /// taller in theirs than Inter's.
    static func fit(_ zone: CGFloat, paper: Bool, low: Bool) -> (size: CGFloat, row: CGFloat) {
        let high: CGFloat = paper ? 0.9 : 0.76, each = (zone - plates(low: low) - 8) / 2
        let size = max(40, min(paper ? 138 : 112, (each - (low ? 20 : 12)) / high))
        return (size, max(row, min(size * high + (low ? 20 : 24), 170, max(row, (zone - plates(low: low)) / 2))))
    }

    var body: some View {
        GeometryReader { g in
            let fit = Self.fit(g.size.height / t.scale, paper: t.flavor == .paper, low: room.low), figures = WorkoutFigures(at.numbers, load: load, count: count)
            let bad = WorkoutDesk.Field.allCases.compactMap(wrong).first, line = bad ?? at.load.under(load)
            VStack(spacing: 0) {
                WorkoutFigure(.load, at.numbers, figures, size: fit.size, height: fit.row, wrong: wrong(.load) != nil, keys: keys) { step(.load, $0) }
                // its room stays, so that nothing moves as the weight does
                Text(verbatim: line ?? " ").settingsText(room.low ? 16 : 17, line: room.low ? 22 : 24, weight: bad == nil ? 400 : 640, em: t.rowTracking, t)
                    .foregroundStyle(bad == nil ? t.color(.lite) : ProgressPaint(t).red)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(height: t.px(Self.plates(low: room.low)), alignment: .top)
                    .accessibilityHidden(line == nil).accessibilityAddTraits(.updatesFrequently)
                WorkoutFigure(.count, at.numbers, figures, size: fit.size, height: fit.row, wrong: wrong(.count) != nil, keys: keys) { step(.count, $0) }
            }
            .padding(.horizontal, t.px(room.narrow ? 10 : 16))
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// What was done of an exercise that has no set to come, and the one thing that can be done with it.
struct WorkoutLooked: View {
    let lift: WorkoutModel.Lift
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t

    var body: some View {
        VStack(spacing: 0) {
            if lift.state == .done { LogTick(size: 56) }
            Text(verbatim: lift.did ?? lift.plan).settingsText(26, line: 32, weight: 680, em: -0.025, t).foregroundStyle(t.color(.text)).multilineTextAlignment(.center)
                .minimumScaleFactor(0.6).padding(.top, t.px(14))
            if let up = lift.row.up {
                Text(verbatim: up.prefix(1).uppercased() + up.dropFirst()).settingsText(17, line: 23, weight: lift.row.gain ? 580 : 400, em: t.rowTracking, t)
                    .foregroundStyle(t.color(lift.row.gain ? .earnedInk : .muted)).padding(.top, t.px(3))
            }
            if let again = lift.again {
                WorkoutQuiet(title: again.title, id: "again") { press(again.tap) }.padding(.top, t.px(20))
            }
        }
        .padding(.horizontal, t.px(20))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A quiet button in a pill.
struct WorkoutQuiet: View {
    let title: String
    var spoken: String?
    let id: String
    /// nil: as wide as its words.
    var width: CGFloat?
    var height: CGFloat = 44
    var size: CGFloat = 17
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint

    var body: some View {
        Button(action: act) {
            Text(verbatim: title).settingsText(size, line: size + 5, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text)).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, width == nil ? t.px(20) : 4)
                .frame(width: width.map { t.px($0) }).frame(minHeight: max(44, t.px(height)))
                .background(Capsule().fill((paint ?? WorkoutPaint(t)).button))
                .contentShape(Capsule())
        }
        .buttonStyle(WorkoutDim(id: id))
        .accessibilityLabel(Text(verbatim: spoken ?? title))
    }
}

/// The question about the last set, or what was answered, folded. Both take the same room, so that nothing moves.
struct WorkoutQuestion: View {
    let model: WorkoutModel
    let desk: WorkoutDesk
    let press: (WorkoutDesk.Press) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    var body: some View {
        if let ask = model.ask, let effort = model.effort {
            Group {
                if desk.kept.asks(model) {
                    WorkoutEffortRow(effort: effort, text: ask.text, chosen: ask.chosen) { press(.effort($0)) }
                } else if let said = ask.said {
                    Button { press(.unfold) } label: {
                        HStack(spacing: t.px(8)) {
                            Text(verbatim: said).settingsText(17, line: 22, weight: 600, em: t.rowTracking, t).lineLimit(1).minimumScaleFactor(0.7)
                            Image(systemName: "pencil").font(.system(size: t.px(15), weight: .semibold)).opacity(0.75)
                        }
                        .foregroundStyle(t.color(.text)).padding(.horizontal, t.px(18)).frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(WorkoutDim(id: "unfold"))
                    .accessibilityLabel(Text(verbatim: said))
                    .accessibilityHint(Text(verbatim: "Asks again"))
                }
            }
            .padding(.horizontal, t.px(room.narrow ? 12 : 16))
            .frame(maxWidth: .infinity, minHeight: t.px(room.low ? 76 : 80))
            .padding(.top, t.px(room.low ? 12 : 20))
        }
    }
}

/// Nothing is left to do: the last set's record and question, and every exercise as it went.
struct WorkoutAllDone: View {
    let model: WorkoutModel
    let desk: WorkoutDesk
    let press: (WorkoutDesk.Press) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room
    @Environment(\.workoutUnscrolled) private var unscrolled

    var body: some View {
        let paper = t.flavor == .paper, size: CGFloat = paper ? room.low ? 38 : 46 : room.low ? 33 : 36
        let rows = WorkoutRows(lifts: model.lifts) { press(.pick($0)) }.padding(.bottom, t.px(14))
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: paper ? "ALL DONE" : "All done").font(Font(t.figure(size, 830))).tracking(paper ? 0 : t.px(-1.5)).foregroundStyle(t.color(.text))
                .frame(height: t.px(size * 1.15)).padding(.horizontal, t.px(20)).padding(.top, t.px(8))
                .accessibilityLabel(Text(verbatim: "All done")).accessibilityAddTraits(.isHeader)
            Text(verbatim: "Nothing left to do.").settingsText(18, line: 24, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite)).padding(.horizontal, t.px(20)).padding(.top, t.px(3))
            if let r = model.record { WorkoutRecordPlate(record: r).padding(.top, t.px(room.low ? 6 : 12)) }
            WorkoutQuestion(model: model, desk: desk, press: press)
            Group { if unscrolled { rows } else { ScrollView { rows }.scrollBounceBehavior(.basedOnSize) } }
                .frame(maxHeight: .infinity, alignment: .top)
                .mask { VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: t.px(22)) } }
                .padding(.top, t.px(8))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Another exercise comes in from the side it lies on.
struct WorkoutSlide<Content: View>: View {
    @ViewBuilder let content: Content
    /// How far away it starts: 0 for one that is just there.
    @State private var from: CGFloat
    @State private var there: Bool

    init(side: Int, width: CGFloat, @ViewBuilder content: () -> Content) {
        self.content = content()
        let from = LogScroll.moves ? width * 0.34 * CGFloat(side) : 0
        _from = State(initialValue: from)
        _there = State(initialValue: from == 0)
    }

    var body: some View {
        content.offset(x: there ? 0 : from).opacity(there ? 1 : 0)
            .onAppear { if !there { withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.3)) { there = true } } }
    }
}
#endif
