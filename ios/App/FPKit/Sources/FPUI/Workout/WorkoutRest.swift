#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The resting workout (build 68): all of the screen is the clock. What is left of the rest stands as water from the edge
// down, and goes as the time does. The screen is drawn twice for that, dry in the room's colours and over it in the water's,
// cut off where the water ends; only the dry one is pressed and read.

/// What stands between the way and the slot while a rest runs, and for the second in which it ends.
struct WorkoutRestFace: View {
    /// The model with the rest.
    let model: WorkoutModel
    let rest: WorkoutModel.Rest
    let go: Bool
    let desk: WorkoutDesk
    let press: (WorkoutDesk.Press) -> Void
    let step: (WorkoutDesk.Field, Int) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    var body: some View {
        // too low for all of it: the line under the weight goes first, then the sets
        ViewThatFits(in: .vertical) {
            column(line: true, sets: true)
            column(line: false, sets: true)
            column(line: false, sets: false)
        }
    }

    private func column(line: Bool, sets: Bool) -> some View {
        VStack(spacing: 0) {
            if let r = model.record {
                WorkoutRecordPlate(record: r)
            } else if sets, let l = model.rested {
                before(l)
            }
            WorkoutClockZone(rest: rest, go: go) { press(.tap($0)) }
            if let at = model.at { next(at, line: line) }
            WorkoutQuestion(model: model, desk: desk, press: press).modifier(WorkoutGone(gone: go))
        }
    }

    /// The sets of the exercise it follows; its name over them where another one comes next.
    @ViewBuilder private func before(_ l: WorkoutModel.Lift) -> some View {
        let at = l.key == model.at?.lift ? model.at : nil
        if at == nil {
            Text(verbatim: l.name).settingsText(15, line: room.low ? 18 : 20, weight: 600, em: t.rowTracking, t).foregroundStyle(t.color(.text)).lineLimit(1)
                .padding(.horizontal, t.px(20)).padding(.top, t.px(room.low ? 2 : 4)).frame(maxWidth: .infinity, alignment: .leading)
        }
        WorkoutSets(lift: l, next: at.map { .init($0, desk) },
                    fresh: Date().timeIntervalSince(rest.ends.addingTimeInterval(-rest.total)) < 1.5 ? l.sets.lastIndex { $0.state == .done } : nil) { press(.open(lift: l.key, set: $0)) }
    }

    /// The next set's numbers in the page's words, or in the iPhone's once somebody has changed them.
    static func numbers(_ rest: WorkoutModel.Rest, _ at: WorkoutModel.At, _ desk: WorkoutDesk) -> String {
        guard WorkoutDesk.Field.allCases.contains(where: { desk.kept.fields.sent($0)?.isEmpty == false }) else { return rest.text }
        return WorkoutWords.line(at.numbers, load: desk.text(.load), count: desk.text(.count))
    }

    @ViewBuilder private func next(_ at: WorkoutModel.At, line: Bool) -> some View {
        let load = desk.text(.load), count = desk.text(.count), n = at.numbers, field = WorkoutWords.first(load: load), by = WorkoutFigure.step(field, n)
        WorkoutNextLine(text: rest.head, lift: model.lift) { press(.menu($0)) }
        HStack(spacing: t.px(8)) {
            WorkoutRound(up: false, spoken: by + " less") { step(field, -1) }.modifier(WorkoutGone(gone: go))
            Spacer(minLength: 0)
            Button { press(.numbers) } label: {
                let paper = t.flavor == .paper, size: CGFloat = paper ? room.low ? 32 : 38 : room.low ? 29 : 34
                Text(verbatim: Self.numbers(rest, at, desk)).font(Font(t.figure(size, 800))).tracking(paper ? 0 : t.tracking(em: -0.045, of: size))
                    .foregroundStyle(t.color(.text)).lineLimit(1).minimumScaleFactor(0.5)
                    .padding(.horizontal, t.px(12)).frame(height: t.px(room.low ? 48 : 52)).contentShape(Capsule())
            }
            .buttonStyle(WorkoutDim(id: "numbers"))
            .accessibilityLabel(Text(verbatim: WorkoutWords.spoken(n, load: load, count: count)))
            .accessibilityHint(Text(verbatim: "Changes the numbers"))
            Spacer(minLength: 0)
            WorkoutRound(up: true, spoken: by + " more") { step(field, 1) }.modifier(WorkoutGone(gone: go))
        }
        .padding(.horizontal, t.px(16)).padding(.top, t.px(room.low ? -3 : -5))
        if line, let under = at.load.under(load) {
            Text(verbatim: under).settingsText(room.low ? 15.5 : 16, line: room.low ? 20 : 22, weight: 400, em: t.rowTracking, t).foregroundStyle(t.color(.lite)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, t.px(20))
        }
    }
}

/// It is not there, and its place is kept.
struct WorkoutGone: ViewModifier {
    let gone: Bool
    func body(content: Content) -> some View { content.opacity(gone ? 0 : 1).allowsHitTesting(!gone).accessibilityHidden(gone) }
}

/// "Record", and what it was before.
struct WorkoutRecordPlate: View {
    let record: WorkoutModel.Record
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    /// What stands large and the lines beside it: "195 lb × 4." and "Your best was 190 lb."; where the page names the exercise
    /// ("Record, Cable Fly") its name, and both sentences under it. In the large type a long name was cut off.
    static func parts(_ r: WorkoutModel.Record) -> (head: String, lines: [String]) {
        if let name = r.title.range(of: ", ") { return (String(r.title[..<name.lowerBound]), [String(r.title[name.upperBound...]), r.text]) }
        guard let first = r.text.range(of: ". ") else { return (r.title, [r.text]) }
        return (r.title, [String(r.text[..<first.lowerBound]) + ".", String(r.text[first.upperBound...])])
    }

    var body: some View {
        let paper = t.flavor == .paper, ink = ProgressPaint(t).tagInk, says = Self.parts(record)
        HStack(spacing: t.px(room.narrow ? 10 : 14)) {
            Text(verbatim: says.head).font(Font(t.figure(paper ? 31 : 26, 830))).tracking(paper ? 0 : t.tracking(em: -0.04, of: 26)).lineLimit(1).minimumScaleFactor(0.5)
                .frame(height: t.px(38))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(says.lines, id: \.self) { l in
                    Text(verbatim: l).settingsText(room.narrow ? 14.5 : 16, line: room.narrow ? 19 : 21, weight: 560, em: t.rowTracking, t).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, t.px(room.narrow ? 14 : 18)).padding(.top, t.px(room.low ? 5 : 9)).padding(.bottom, t.px(room.low ? 6 : 10))
        .background(RoundedRectangle(cornerRadius: t.px(22), style: .continuous).fill(t.color(.earned)))
        .padding(.horizontal, t.px(16)).padding(.top, t.px(room.low ? 2 : 6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: record.title + ", " + record.text))
    }
}

/// The time that is left, as large as the place lets it, with a step to either side.
struct WorkoutClockZone: View {
    let rest: WorkoutModel.Rest
    let go: Bool
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    /// How large the digits are, with this much room in the text's own points. long: ten minutes or more.
    static func size(_ place: CGSize, paper: Bool, low: Bool, long: Bool) -> CGFloat {
        let high: CGFloat = paper ? 0.9 : 0.76, zone = place.height - (low ? 0 : 44)
        let wide = WorkoutDigits.wide(long ? "88:88" : "8:88", paper: paper)
        return max(48, min(paper ? 210 : 160, min(zone * 0.84, zone - 28) / high, (place.width - (low ? 140 : 52)) / wide))
    }

    var body: some View {
        GeometryReader { g in
            let size = Self.size(CGSize(width: g.size.width / t.scale, height: g.size.height / t.scale), paper: t.flavor == .paper, low: room.low, long: rest.total >= 600)
            let clock = Group {
                if go { WorkoutDigits(text: WorkoutClock.over, size: size) } else { WorkoutTime(ends: rest.ends) { WorkoutDigits(text: $0.text, size: size, spoken: $0.spoken) } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if room.low {
                HStack(spacing: t.px(4)) { one(rest.less, "less", true); clock; one(rest.more, "more", true) }.padding(.horizontal, t.px(12))
            } else {
                VStack(spacing: 0) { clock; HStack(spacing: t.px(10)) { one(rest.less, "less", false); one(rest.more, "more", false) } }
            }
        }
        .frame(minHeight: t.px(room.low ? 72 : 116), idealHeight: t.px(room.low ? 80 : 130), maxHeight: .infinity)
    }

    private func one(_ s: WorkoutModel.Step, _ id: String, _ round: Bool) -> some View {
        WorkoutQuiet(title: s.title, spoken: s.spoken, id: id, width: round ? 52 : 120, height: round ? 52 : 44, size: round ? 15 : 17) { press(s.tap) }
            .modifier(WorkoutGone(gone: go))
    }
}

/// "1:48" with a place for each digit, so that nothing moves as they change; "Go" is a word.
struct WorkoutDigits: View {
    let text: String
    let size: CGFloat
    var spoken: String?
    @Environment(\.roomTheme) private var t

    /// How wide a character's place is, at a size of 1.
    static func place(_ c: Character, paper: Bool) -> CGFloat { c == ":" ? paper ? 0.26 : 0.3 : paper ? 0.49 : 0.63 }
    static func wide(_ text: String, paper: Bool) -> CGFloat { text.reduce(0) { $0 + place($1, paper: paper) } }

    var body: some View {
        let paper = t.flavor == .paper, font = t.figure(size, 830), word = !text.contains(":")
        HStack(spacing: 0) {
            if word {
                Text(verbatim: text).font(Font(font)).tracking(paper ? 0 : t.tracking(em: -0.02, of: size)).fixedSize()
            } else {
                ForEach(Array(text.enumerated()), id: \.offset) { _, c in
                    Text(verbatim: String(c)).font(Font(font)).fixedSize()
                        .offset(y: c == ":" && !paper ? -t.px(size) * 0.05 : 0)
                        .frame(width: t.px(size) * Self.place(c, paper: paper))
                }
            }
        }
        .foregroundStyle(t.color(.accent)).lineLimit(1)
        .frame(height: t.px(size) * 0.95)
        // a face's own box is half as high again, and would lie over the buttons for VoiceOver's finger
        .contentShape(.accessibility, Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken ?? text))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// "Next: Bench Press, set 3 of 4" with that exercise's menu: smaller where it is long, then on two lines.
struct WorkoutNextLine: View {
    let text: String
    let lift: WorkoutModel.Lift?
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    var body: some View {
        let font = t.uiFont(.body, 100, 560), place = room.width - 2 * t.px(20) - 44, full = ProgressWords.width(text, font, tracking: t.tracking(em: t.rowTracking, of: 100)) / 100
        let size = min(17, place / max(1, full)), one = size >= 14.5
        HStack(spacing: 0) {
            Text(verbatim: text).settingsText(one ? size : 15, line: one ? 20 : 18, weight: 560, em: t.rowTracking, t).foregroundStyle(t.color(.text))
                .multilineTextAlignment(.center).lineLimit(one ? 1 : 2).minimumScaleFactor(0.7)
                .frame(maxWidth: place).fixedSize(horizontal: one, vertical: false)
            if let lift { WorkoutMenu(rows: lift.menu ?? [], spoken: lift.name + ", more", raised: t.px(room.low ? 7 : 5), press: press).padding(.horizontal, -4) }
        }
        .padding(.leading, t.px(20))
        .frame(maxWidth: .infinity).frame(height: max(36, t.px(room.low ? 36 : 44)))
        .padding(.top, t.px(room.low ? 0 : 4))
    }
}

/// − or + beside the next set's numbers. Held down it goes on.
struct WorkoutRound: View {
    let up: Bool
    let spoken: String
    let act: () -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutPaint) private var paint
    @Environment(\.workoutRoom) private var room

    var body: some View {
        let side: CGFloat = max(44, t.px(room.low ? 48 : 52))
        Button(action: act) {
            Image(systemName: up ? "plus" : "minus").font(.system(size: 19, weight: .bold)).foregroundStyle(t.color(.text))
                .frame(width: side, height: side).background(Circle().fill((paint ?? WorkoutPaint(t)).button)).contentShape(Circle())
        }
        .buttonStyle(WorkoutDim(id: up ? "up" : "down"))
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(Text(verbatim: spoken))
    }
}

/// "A buzz when your rest is over, even with the screen off?" It waits until the Undo that stands there has gone.
struct WorkoutOfferLine: View {
    let offer: WorkoutModel.Offer
    let press: (ProgressTap) -> Void
    @Environment(\.roomTheme) private var t
    @Environment(\.workoutRoom) private var room

    /// Seconds from the beginning of the rest.
    static let wait: TimeInterval = 6

    var body: some View {
        let words = Text(verbatim: offer.text).settingsText(room.narrow ? 15 : 14.5, line: 19, weight: 400, em: -0.006, t).foregroundStyle(t.color(.lite)).fixedSize(horizontal: false, vertical: true)
        let both = HStack(spacing: 0) { button(offer.yes, .accent, 640); button(offer.no, .lite, 540) }
        Group {
            if room.narrow {
                VStack(alignment: .leading, spacing: t.px(-4)) { words; both.padding(.leading, t.px(-9)) }.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: t.px(10)) { words.frame(maxWidth: .infinity, alignment: .leading); both.padding(.trailing, t.px(-10)) }
            }
        }
        .padding(.horizontal, t.px(20))
    }

    private func button(_ b: ProgressButton, _ ink: ColorToken, _ weight: Int) -> some View {
        Button { press(b.tap) } label: {
            Text(verbatim: b.title).settingsText(room.slim ? 15 : 15.5, line: 20, weight: weight, em: -0.006, t).foregroundStyle(t.color(ink)).lineLimit(1).fixedSize()
                .padding(.horizontal, t.px(9)).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(WorkoutDim(id: b.title))
    }
}

// MARK: - The water

/// The moments the water is drawn anew: many a second while it can be seen to fall, or each second where nothing is to move.
struct WorkoutTide: TimelineSchedule {
    let ends: Date
    let still: Bool
    /// Hidden behind the small bar it is not drawn anew at all.
    var seen = true

    func entries(from start: Date, mode: Mode) -> WorkoutMoments {
        guard seen else { return WorkoutMoments(from: start) { _ in nil } }
        let by: TimeInterval = still || mode == .lowFrequency ? 1 : 1.0 / 15
        return WorkoutMoments(from: start) { now in now < ends ? min(ends, now.addingTimeInterval(by)) : nil }
    }
}

/// What is left of the rest, from the glass' lower edge up. For "Go" it is full once more.
struct WorkoutWater: View {
    let rest: WorkoutModel.Rest
    let go: Bool
    var seen = true
    /// How high the strip with the iPhone's own clock is.
    let strip: CGFloat
    /// The water stands over that strip, or no longer.
    let sunk: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { g in
            TimelineView(WorkoutTide(ends: rest.ends, still: still, seen: seen)) { c in
                let edge = go ? 0 : g.size.height * (1 - WorkoutClock.part(ends: rest.ends, total: rest.total, now: c.date))
                Rectangle().padding(.top, min(g.size.height, edge))
                    .onChange(of: edge < strip / 2, initial: true) { _, on in sunk(on) }
            }
        }
        .onDisappear { sunk(false) }
    }
}
#endif
