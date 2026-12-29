#if os(iOS)
import SwiftUI
import UIKit
import FPCore

/// All of the full workout: the one under way, and the summary once it is filed. It draws the store's model in the model's
/// room; nothing stands here that the page has not said, but the clock, the minutes, the words for the plates and those of
/// the next set's numbers while a finger changes them.
struct WorkoutScreen: View {
    @ObservedObject var store: WorkoutStore
    /// How far what stands at the bottom reaches up from the screen's edge.
    var reached: (CGFloat) -> Void = { _ in }
    /// The iPhone's own clock stands on water, which is dark in either room.
    var sunk: (Bool) -> Void = { _ in }

    @Environment(\.dynamicTypeSize) private var system

    var body: some View {
        if let m = store.model {
            let t = RoomTheme(tokens: m.tokens, paper: m.paper, textSize: ChatType.clamp(system, dynTypeOn: m.dynTypeOn).size)
            Group {
                if let end = m.end {
                    WorkoutEnd(end: end, press: { store.press(.tap($0)) }, done: { store.press(.button) }, reached: reached)
                } else {
                    WorkoutLive(store: store, model: m, reached: reached, sunk: sunk)
                }
            }
            .environment(\.roomTheme, t)
            .dynamicTypeSize(ChatType.range(dynTypeOn: m.dynTypeOn))
        }
    }
}

/// The workout under way, one exercise at a time. The row at the top, the way through it and the one big button stay where
/// they are; between them stands the next set, an exercise that is looked at, the end of it all, or, while a rest runs, the
/// clock, for which the whole screen is drawn once more in the water that stands for the time that is left.
struct WorkoutLive: View {
    @ObservedObject var store: WorkoutStore
    let model: WorkoutModel
    let reached: (CGFloat) -> Void
    let sunk: (Bool) -> Void
    /// The room at the text size the owner has.
    @Environment(\.roomTheme) private var whole

    /// The field with the keys, and the one that is to take them.
    @State private var editing: String?
    @State private var asked = LogFormWish()
    /// What is under the finger: both drawings of it show that.
    @State private var pressed: String?
    /// How far a row with more sets than fit has been moved to the side: both drawings of it show that.
    @State private var slid: CGFloat = 0
    /// The big button has just become another one.
    @State private var dim = false
    /// The place of the exercise that was on the glass last.
    @State private var last: Int?

    private var desk: WorkoutDesk { store.desk }

    /// The model whose rest is on the glass, unless another exercise is looked at: the present one, or for a second the one
    /// it ended with.
    private var resting: (model: WorkoutModel, rest: WorkoutModel.Rest)? {
        let m = store.ended ?? model
        guard !desk.leadsBack, let rest = m.rest else { return nil }
        return (m, rest)
    }

    /// The big button, and what it does: another meaning is another button.
    struct Big: Equatable {
        let title: String
        let strong: Bool
        let what: String

        init(_ model: WorkoutModel, leadsBack: Bool) {
            if leadsBack {
                title = model.rest != nil ? "Back to your rest" : model.lift.map { "Next: " + $0.name } ?? "Back"
                (strong, what) = (false, "back")
            } else {
                title = model.button.title
                strong = model.rest == nil
                what = "\(model.button.tap)" + (model.logs ? model.at.map { " \($0.lift) \($0.set)" } ?? "" : "")
            }
        }
    }

    var body: some View {
        GeometryReader { g in
            // whatever the keys take of it
            let strip = g.safeAreaInsets, typing = editing != nil, high = g.size.height + strip.bottom, t = whole.fitting(high)
            let room = WorkoutRoom(CGSize(width: g.size.width, height: high), strip: strip.bottom, scale: t.scale)
            ZStack(alignment: .topLeading) {
                pane(t, room, wet: false, bottom: strip.bottom).frame(width: g.size.width, height: g.size.height)
                    .environment(\.workoutPaint, WorkoutPaint(t)).environment(\.roomTheme, t)
                if let r = resting {
                    pane(t, room, wet: true, bottom: 0).frame(width: g.size.width, height: g.size.height)
                        .padding(.top, strip.top).padding(.bottom, strip.bottom)
                        .background(t.water.color(.bg))
                        .environment(\.workoutPaint, WorkoutPaint(t, wet: true)).environment(\.roomTheme, t.water)
                        .mask { WorkoutWater(rest: r.rest, go: store.over, seen: store.size == .full, strip: strip.top, sunk: sunk) }
                        .offset(y: -strip.top)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .environment(\.workoutRoom, room).environment(\.workoutPressed, $pressed).environment(\.workoutSlid, $slid)
            .onChange(of: typing ? nil : shown, initial: true) { _, i in last = i }
        }
        // the keys of a sheet over it are no concern of what stands under it
        .ignoresSafeArea(editing == nil ? .keyboard : [], edges: .bottom)
        .background(whole.color(.bg).ignoresSafeArea())
        .onChange(of: Big(model, leadsBack: desk.leadsBack).what, initial: true) { _, _ in changed() }
        .onChange(of: wrong) { _, f in if let f { ask(f) } }
    }

    /// The field the page found wrong gets the keys (the desk has its words said), once this is all of the screen: behind the
    /// small bar all of it is only hidden, and on the way back up it is drawn once before it is there.
    private var wrong: String? { store.size == .full ? WorkoutDesk.Field.allCases.first { desk.refusal($0) != nil }?.rawValue : nil }

    /// The place of the exercise that is on the glass.
    private var shown: Int? { resting != nil ? nil : desk.lift.flatMap { l in model.lifts.firstIndex { $0.key == l.key } } }

    private func changed() {
        guard LogScroll.moves else { return }
        dim = true
        withAnimation(.linear(duration: WorkoutDesk.longRest * 0.4).delay(WorkoutDesk.longRest * 0.6)) { dim = false }
    }

    // MARK: All of it, once

    private func pane(_ t: RoomTheme, _ room: WorkoutRoom, wet: Bool, bottom: CGFloat) -> some View {
        let typing = editing != nil, big = Big(model, leadsBack: desk.leadsBack), r = resting, press = { (p: WorkoutDesk.Press) in store.press(p) }
        // one that was left and waits is only there to be seen: the button goes on with it, and the row at the top puts it away
        let waits = model.state == .waiting
        return VStack(spacing: 0) {
            WorkoutTop(model: model, smaller: store.smaller) { press(.menu($0)) }
            if !typing {
                WorkoutWay(model: model, on: r.map { $0.model.rested?.key } ?? desk.lift?.key, line: r == nil && !desk.leadsBack ? model.then : nil) { press(.list) }
                    .modifier(WorkoutStill(on: waits))
            }
            Group {
                if let r {
                    WorkoutRestFace(model: r.model, rest: r.rest, go: store.over, desk: desk, press: press) { store.step($0, $1) }
                } else if let l = desk.lift {
                    WorkoutSlide(side: Self.side(of: shown, after: last), width: room.width) { WorkoutLiftFace(model: model, lift: l, desk: desk, keys: keys, press: press) { store.step($0, $1) } }
                        .id(l.key)
                        .modifier(WorkoutSideways { beside($0) })
                } else {
                    WorkoutAllDone(model: model, desk: desk, press: press)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(WorkoutStill(on: waits))
            if !typing { slot(t, room, r) }
            let foot = WorkoutGo(title: big.title, strong: big.strong, dim: dim) { press(.button) }.padding(.bottom, typing ? 8 : room.bare ? 14 : 0)
            if wet { foot } else { foot.onGeometryChange(for: CGFloat.self) { $0.size.height + bottom } action: { reached($0) } }
        }
        .allowsHitTesting(!wet)
    }

    /// The place over the big button: the shell's toasts stand there, and what the watch or the first rest have to say.
    @ViewBuilder private func slot(_ t: RoomTheme, _ room: WorkoutRoom, _ r: (model: WorkoutModel, rest: WorkoutModel.Rest)?) -> some View {
        let high = t.px(room.low ? 48 : 52)
        if let r, let offer = r.model.offer {
            TimelineView(WorkoutOnce(at: r.rest.ends.addingTimeInterval(WorkoutOfferLine.wait - r.rest.total))) { c in
                WorkoutOfferLine(offer: offer) { store.press(.tap($0)) }
                    .modifier(WorkoutGone(gone: store.over || c.date < r.rest.ends.addingTimeInterval(WorkoutOfferLine.wait - r.rest.total)))
            }
            .frame(maxWidth: .infinity, minHeight: max(high, t.px(room.narrow ? 86 : room.low ? 56 : 64)))
        } else {
            Text(verbatim: model.watch ?? "").settingsText(15, line: 20, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.muted)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, t.px(20)).frame(maxWidth: .infinity).frame(height: high).accessibilityHidden(model.watch == nil)
        }
    }

    // MARK: To the side

    /// The exercise before or after the one on the glass; nil: there is none on that side.
    static func beside(_ way: Int, of key: String?, in model: WorkoutModel) -> String? {
        guard let i = model.lifts.firstIndex(where: { $0.key == key }), model.lifts.indices.contains(i + way) else { return nil }
        return model.lifts[i + way].key
    }

    /// As if it had been pressed in the list.
    private func beside(_ way: Int) {
        guard editing == nil, resting == nil, let key = Self.beside(way, of: desk.lift?.key, in: model) else { return }
        store.press(.pick(key))
    }

    /// The side an exercise comes from: that of its place after the last one's; 0: it was there, or a rest was.
    static func side(of now: Int?, after last: Int?) -> Int {
        guard let last, let now, now != last else { return 0 }
        return now > last ? 1 : -1
    }

    // MARK: Typing

    private var keys: LogFormKeys {
        LogFormKeys(editing: editing, asked: asked, ask: ask, began: { id in
            editing = id
            asked.met()
            WorkoutDesk.Field(rawValue: id).map { store.begin($0) }
        }, ended: { id in
            WorkoutDesk.Field(rawValue: id).map { store.leave($0) }
            // the other field may take the keys at once: the rest does not come back between the two
            DispatchQueue.main.async { if editing == id { editing = nil } }
        }, type: { text, id in WorkoutDesk.Field(rawValue: id).map { store.type(text, into: $0) } })
    }

    private func ask(_ id: String) { if id != editing { asked.ask(id) } }
}

/// Now, and once more at that moment.
struct WorkoutOnce: TimelineSchedule {
    let at: Date
    func entries(from start: Date, mode: Mode) -> WorkoutMoments { WorkoutMoments(from: start) { $0 < at ? at : nil } }
}

/// It can be seen and read, and takes no press.
struct WorkoutStill: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View { content.disabled(on).allowsHitTesting(!on).opacity(on ? 0.4 : 1) }
}

/// A finger that goes to the side (`ProgressMonthPan`'s rule: one that goes up or down is the list's).
private struct WorkoutSideways: ViewModifier {
    let go: (Int) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) { content.gesture(ProgressMonthPan(go: go)) } else { content }
    }
}
#endif
