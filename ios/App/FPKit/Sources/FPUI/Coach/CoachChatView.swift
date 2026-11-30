#if os(iOS)
import Combine
import SwiftUI
import UIKit
import FPCore

/// What the chat needs from whoever hosts it (plan tasks C6 and C7): where its intents go, the
/// photos it can show, the owner's initial for the header, and the composer when the host keeps it.
/// C7's CoachStore fills it from the page link; previews and tests fill it from fixtures.
public struct CoachHost {
    /// Every tap the chat turns into a call to the page (FPCore's Intent): sends, chips, Stop,
    /// Undo/Keep by message id, the model switch, Back, Cancel, the empty chat's buttons, the
    /// composer's photo and draft, confirm answers, toast Undo.
    public var send: (Intent) -> Void
    /// A photo by key, if the host holds it: a message's (one Swift sent) or the page's pending
    /// photo (fetched with `coach.image {key}`). Without it the chat says Photo, as the web does
    /// after a relaunch.
    public var image: (String) -> UIImage?
    /// The owner's initial over the header (decorative). Nil draws none.
    public var avatar: String?
    /// The composer's words and photo when the host keeps them (CoachStore: across presents, the
    /// words in fpDraft.coach), and then the host takes the page's drafts too. Nil: the chat keeps its
    /// own, from the page's draft (previews, contact sheets).
    public var draft: CoachComposerDraft?
    /// The reply being written, when the host has one (build 63, CoachStore's `live`): the conversation's live row
    /// observes it alone, and the chat reads its `lastID` where a reply lands. Nil: no reply is ever drawn live.
    public var live: CoachLiveReply?

    public init(send: @escaping (Intent) -> Void, image: @escaping (String) -> UIImage? = { _ in nil }, avatar: String? = nil,
                draft: CoachComposerDraft? = nil, live: CoachLiveReply? = nil) {
        self.send = send
        self.image = image
        self.avatar = avatar
        self.draft = draft
        self.live = live
    }

    /// A host that does nothing (previews).
    public static let inert = CoachHost(send: { _ in })
}

/// How the chat lays out.
public struct CoachChatOptions: Equatable, Sendable {
    /// When set, the whole conversation at its natural height and this width, no scroll view
    /// (contact sheets, snapshots of a long chat).
    public var unscrolledWidth: CGFloat?
    /// The host draws the toast and the confirm (ScreenHost's window above every screen, plan task
    /// C5): the chat still sets its bindings (a photo that came to nothing) but draws neither, and
    /// reports where its header ends (`CoachHeaderBottomKey`) so the host's toast sits under it.
    public var hostDrawsOverlays: Bool

    public init(unscrolledWidth: CGFloat? = nil, hostDrawsOverlays: Bool = false) {
        self.unscrolledWidth = unscrolledWidth
        self.hostDrawsOverlays = hostDrawsOverlays
    }

    public var unscrolled: Bool { unscrolledWidth != nil }
}

/// Where the chat's header ends, in global (window) coordinates: the host's toast goes 8 px under
/// it, as the web chat's does (`--toast-head`).
public struct CoachHeaderBottomKey: PreferenceKey {
    public static let defaultValue: CGFloat = 0
    public static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// The native Coach chat (plan task C6): FPCore's CoachModel drawn as the web chat draws it, in the
/// model's room (its tokens, compiled defaults under the page's overrides), at the system text size
/// clamped as the app's toggle says, in the room's appearance whatever the phone's setting. Every
/// control sends an Intent through the host; nothing here parses markdown, builds a label or decides
/// what a message says: the page does, and the model carries it.
///
/// One column: the header stays, the conversation is the only thing that scrolls (opening at its
/// newest message, a short chat hugging the composer), the photo waiting to be sent and the
/// composer sit below it. A forwarded toast shows 8 pt under the header; a forwarded confirm is a
/// sheet over everything.
public struct CoachChatView: View {
    let model: CoachModel
    let host: CoachHost
    @Binding var toast: ToastRequest?
    @Binding var confirm: ConfirmRequest?
    let options: CoachChatOptions

    @Environment(\.dynamicTypeSize) private var systemSize
    @State private var text: String
    @State private var picked: PickedPhoto?
    @State private var takenDraft: String?
    @State private var spoken: String?
    @State private var stopGuard: Date = .distantPast
    @State private var atEnd = true
    /// Until when the owner's own action (Send, Stop, a chip, Try again) asks for the conversation's end.
    @State private var pinnedUntil: Date = .distantPast
    /// Where the scroll view stood at its last measure (build 63): what a change of the conversation's height is judged
    /// against. A reference, so a measure never draws the chat again.
    @State private var watch = ScrollWatch()
    /// The room under the reply while it was being written, held where it lands (build 63).
    @State private var held = ChatColumn.Box()
    @FocusState private var focused: Bool

    public init(model: CoachModel, host: CoachHost, toast: Binding<ToastRequest?> = .constant(nil),
                confirm: Binding<ConfirmRequest?> = .constant(nil), options: CoachChatOptions = .init()) {
        self.model = model
        self.host = host
        _toast = toast
        _confirm = confirm
        self.options = options
        // the page's prefill (a shared photo's comment, Build day's question) is in the box from the
        // first frame; takeDraft() tells the page it was taken
        _text = State(initialValue: model.composer.draft?.text ?? "")
    }

    public var body: some View {
        let theme = RoomTheme(model: model, system: systemSize)
        Group {
            if let width = options.unscrolledWidth {
                screen(theme, width: width, height: nil)
            } else {
                GeometryReader { geo in screen(theme, width: geo.size.width, height: geo.size.height) }
            }
        }
        .background(theme.color(.bg).ignoresSafeArea())
        .overlay { if !options.hostDrawsOverlays { confirmView(theme) } }
        // outermost, so the confirm sheet (an overlay) is in the room too
        .environment(\.roomTheme, theme)
        .environment(\.colorScheme, theme.colorScheme)
        .dynamicTypeSize(ChatType.range(dynTypeOn: model.dynTypeOn))
        .onAppear {
            spoken = model.speech?.id
            takeDraft()
        }
        .onChange(of: model.composer.draft) { takeDraft() }
        .onChange(of: model.speech) { announce() }
        .onChange(of: model.loading) { _, now in
            if now { stopGuard = Date().addingTimeInterval(0.5) }
        }
        // a hardware keyboard's Cmd+Return, which the screen's controller takes: Send, as the chat's own button
        .onReceive(host.draft?.sendAsked.eraseToAnyPublisher() ?? Empty<Void, Never>().eraseToAnyPublisher()) { _ in send() }
    }

    /// The column: header, conversation, composer.
    private func screen(_ theme: RoomTheme, width: CGFloat, height: CGFloat?) -> some View {
        // the web's narrow-screen rules are media queries, which its Dynamic Type zoom does not
        // change: they read the screen's own width (a 320 pt Display Zoom phone), while the gutter
        // they pick scales with the text like every other length
        let gutter = theme.px(width <= 360 ? 16 : 20)
        let column = max(0, width - 2 * gutter)
        return VStack(spacing: 0) {
            // the page's own initial (header.avatar), else the host's (previews)
            CoachHeaderView(header: model.header, avatar: model.header.avatar ?? host.avatar, narrow: width <= 345, gutter: gutter, send: host.send)
                .background(GeometryReader { g in
                    Color.clear.preference(key: CoachHeaderBottomKey.self, value: g.frame(in: .global).maxY)
                })
            conversation(theme: theme, gutter: gutter, column: column)
                .overlay(alignment: .top) { if !options.hostDrawsOverlays { toastView(theme) } }
            Group {
                if let d = host.draft {
                    HostDraftComposer(draft: d) { text, picked in composer(text: text, picked: picked) }
                } else {
                    composer(text: $text, picked: $picked)
                }
            }
            .padding(.horizontal, theme.flavor == .studio ? gutter - theme.px(6) : gutter)
            .padding(.bottom, theme.px(8))
        }
        .frame(width: width, height: height, alignment: .top)
    }

    private func composer(text: Binding<String>, picked: Binding<PickedPhoto?>) -> CoachComposer {
        CoachComposer(composer: model.composer, loading: model.loading, text: text, picked: picked,
                      pagePhoto: model.composer.image.flatMap { host.image($0.key) }, focused: $focused,
                      onSend: send, onStop: stop, onRemovePagePhoto: { host.send(.coachClearImage) },
                      onPhotoFailed: { toast = Self.photoFailedToast })
    }

    // MARK: The conversation

    @ViewBuilder private func conversation(theme t: RoomTheme, gutter: CGFloat, column: CGFloat) -> some View {
        let owner = ownerHost
        // a reply that was being written has just landed (build 63): the column keeps the room it had with the dots
        // under the reply until the conversation's next change, so the dots going moves nothing for a reader at the end
        let holding = Self.holds(model: model, lastLive: host.live?.lastID)
        // the landing key of the model this body draws, reported with the conversation's height (F3, round E)
        let key = landingKey
        let content = VStack(spacing: 0) {
            if model.messages.isEmpty, let empty = model.empty, !model.intake {
                CoachEmptyStateView(empty: empty, send: owner.send)
            } else {
                MessageColumn(model: model, columnWidth: column, host: owner, held: held, holding: holding)
            }
        }
        .padding(.horizontal, gutter)
        .padding(.top, t.px(16))
        if options.unscrolled {
            VStack(spacing: 0) {
                content
                Color.clear.frame(height: t.px(16))
            }
        } else {
            GeometryReader { g in
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        VStack(spacing: 0) {
                            content
                            // the conversation's own 16 px end, the only gap above the composer
                            Color.clear.frame(height: t.px(16)).id(Self.endID)
                                .background(GeometryReader { e in
                                    Color.clear.preference(key: ChatScrollKey.self, value: ChatScroll(end: e.frame(in: .named(Self.space)).maxY))
                                })
                        }
                        // the conversation's height, and the landing key of the model it was laid out for: read in the
                        // same layout, so the measure that first carries a new key is that model's own (F3, round E)
                        .background(GeometryReader { c in
                            Color.clear.preference(key: ChatScrollKey.self, value: ChatScroll(height: c.size.height, key: key))
                        })
                        .frame(maxWidth: .infinity, minHeight: g.size.height, alignment: .bottom)
                        .contentShape(Rectangle())
                        .onTapGesture { focused = false }
                    }
                    .coordinateSpace(name: Self.space)
                    .modifier(ConversationAnchor(own: model.loading || holding))
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .onPreferenceChange(ChatScrollKey.self) { m in
                        MainActor.assumeIsolated { measured(m, viewport: g.size.height, proxy: proxy) }
                    }
                    .onChange(of: landingKey) { old, new in land(proxy, from: old, to: new, viewport: g.size.height) }
                    // the keys coming up (or going), the composer's lines or photo, Larger Text, a turn of an iPad (the
                    // iPhone app is portrait only) change the scroll view's height: a reader at the end stays there, as
                    // the web's _chatAnchor holds the distance from the bottom (the default anchor sets only the first
                    // offset, so a chat a little taller than the space above the keys showed its top, the newest message
                    // under the composer). `carry` (round F), which the measure
                    // laid out with the new height runs too: whichever comes first carries the reader's place
                    .onChange(of: g.size.height) { _, height in carry(to: height, proxy: proxy) }
                }
            }
        }
    }

    static let space = "fp.coach.scroll"

    static let endID = "end"

    /// What decides where the conversation lands: the newest message and whether a reply is in flight.
    private var landingKey: String { (model.messages.last?.id ?? "") + (model.loading ? "+thinking" : "") }

    /// Where the conversation goes when its landing key changes.
    enum Landing: Equatable {
        /// The reader scrolled up: they keep their place.
        case stay
        /// The end in view (a new question, Thinking, a note).
        case end
        /// A reply landed: it opens at its question, this scroll mark 12 pt under the header.
        case turn(String)
        /// The reply that was written in view landed (build 63): its mark, the reply's top, stays where it stood on
        /// screen, whatever the same change did to the rows above it (F3).
        case hold(String)
    }

    /// A reply that lands while the reader is at the end opens at its start: the owner's question
    /// 12 pt under the header, the answer below it; one that fits still ends above the composer. A
    /// new question or Thinking keeps the end in view. A reader who scrolled up keeps their place,
    /// unless the change is the owner's own doing (`pinned`: Send, Stop, a chip, Try again), which
    /// brings the end into view as the web chat's coachSend, coachStop and coachRetryLast scroll to
    /// it: a message sent while scrolled up stayed out of view, and so did its reply.
    ///
    /// A reply that was being written in view (build 63: `lastLive`, the live id that had words this turn, is the landed
    /// reply's) stays where the reader has it, at the end or not: the conversation followed its words or pinned its
    /// start as they came (`growth`), so its words do not move when it lands; what lands under them (PLAN CHANGES, the
    /// newest chip) is the growth rule's to bring into view (F-H). Its top stays where it stood on screen even when the
    /// model that lands it changes the rows above it (F3: the page's cap drops the oldest message as the reply comes in,
    /// the earlier reply's PLAN CHANGES card goes, a day's divider comes or goes), which a kept offset would move it by.
    /// One whose words were taken back or never shown lands as a reply always has; a Stop's note or an error brings the
    /// end, as before.
    static func landing(atEnd: Bool, pinned: Bool, from old: String, model: CoachModel, unscrolled: Bool, lastLive: String? = nil) -> Landing {
        guard !unscrolled else { return .stay }
        let replyLanded = old.hasSuffix("+thinking") && !model.loading && model.messages.last?.look == .reply
        if replyLanded, let id = lastLive, !id.isEmpty, model.messages.last?.id == id { return .hold("mark-reply-" + id) }
        guard atEnd || pinned else { return .stay }
        if replyLanded, let turn = ChatPart.parts(model).last(where: \.isTurn) { return .turn("mark-" + turn.id) }
        return .end
    }

    // MARK: The reply being written (build 63)

    /// What a change of the conversation's height does while a reply is in flight.
    enum Growth: Equatable {
        /// Nothing moves: the reader scrolled, or reads on past the reply's start.
        case stay
        /// The conversation's end stays in view (no words show yet: Thinking, a tool's pill).
        case end
        /// The reply being written: its mark goes to the top as far as the conversation's end allows, which keeps the
        /// end in view while the reply fits under the header and pins the reply's start once it does not.
        case reply
    }

    /// How close to a place counts as being there, in points, for the growth rule.
    ///
    /// "At the end" has two widths here (chatui-12, deliberate since round F): the growth rule follows only a reader
    /// within this slack (2 pt) of the end, which is where its own follow leaves them, so a reader who has scrolled even
    /// a little is not followed while a reply grows; `atEnd` (within 80 pt, the web's _chatAtEnd) is what the carry into a
    /// new height and the landing read. A reader 3 to 79 pt from the end is carried and landed as at the end, and not
    /// followed while a reply is written.
    static let growthSlack: CGFloat = 2

    /// The growth rule (DESIGN section 3): follow while the reply's top is below the header; once it would pass it, pin
    /// the reply's start; never move a reader who scrolled. It runs while a reply is in flight and, from its landing, while
    /// the reply that was written in view is held (`holds`, DESIGN section 8 F-H): what lands under it (PLAN CHANGES with
    /// its Undo, the newest chip) is shown to a reader who was at the end as far as the reply's start stays at or under
    /// the header; a reader who scrolled is never moved. `before` is where the scroll view stood before the
    /// conversation changed height, `now` where it stands after (the same offset, a taller or shorter conversation).
    /// Only a reader who was at the conversation's end is followed: anyone else scrolled there, or is at the pin already.
    /// With words showing (`now.mark`), the end is followed only while the reply's start is not above the header: a
    /// reader at the end of a reply longer than the screen reads on and is left alone.
    /// The reply's start is judged where it stood before the change: on iOS 17, whose scroll view keeps its own end in view
    /// (`ConversationAnchor`), the words that came have already pushed it up by their height.
    static func growth(loading: Bool, unscrolled: Bool, before: ChatScroll, now: ChatScroll) -> Growth {
        guard loading, !unscrolled, let viewport = before.viewport, let was = before.end, let h0 = before.height,
              let h1 = now.height, abs(h1 - h0) > 0.5 else { return .stay }
        guard was - viewport <= growthSlack else { return .stay }
        guard now.mark != nil, let mark = before.mark ?? now.mark else { return .end }
        return mark >= -growthSlack ? .reply : .stay
    }

    /// Where the scroll view stands once `move` is made: the next change is judged against it, whether or not the scroll
    /// view has reported it by then (a second change can come before the first move's own measure).
    static func after(_ move: Growth, now: ChatScroll) -> ChatScroll {
        guard move != .stay, let end = now.end, let viewport = now.viewport else { return now }
        let over = end - viewport
        let up = move == .end ? over : min(now.mark ?? over, over)
        var out = now
        out.end = end - up
        out.mark = now.mark.map { $0 - up }
        return out
    }

    /// Whether the conversation holds the room under the reply (DESIGN section 3: the dots that go at landing must not
    /// move the reply's text; `ChatColumn`): from the landing of a reply that was being written until the conversation's
    /// next change (a new message, the next turn), while that reply is the newest message.
    static func holds(model: CoachModel, lastLive: String?) -> Bool {
        guard !model.loading, let id = lastLive, !id.isEmpty else { return false }
        return model.messages.last?.id == id
    }

    /// Whether the growth rule runs: a reply is in flight, or the one that was written in view has landed and is held
    /// (F-H: what lands under it comes into view for a reader who was at the end).
    static func grows(model: CoachModel, lastLive: String?) -> Bool {
        model.loading || holds(model: model, lastLive: lastLive)
    }

    /// The landing of the reply that was written in view, as the first measure after it found it (F3). `before` is where
    /// the scroll view stood before the change (the live reply's mark on screen), `now` where it stands after it, the
    /// offset the same or already moved by the chat's own scroll. The reply's mark is where its top is: `kept` is the
    /// scroll view once that mark stands where it stood, `by` how far it stands from there now (0 once it does), `above`
    /// what the rows above the reply gained (or, below 0, lost), read from the mark's place in the conversation, which no
    /// scroll changes, and `judged` is `before` with those rows as they are now (its height moved by `above`), so the
    /// growth rule judges only what changed under the reply's top. Nil when either measure lacks the reply's mark.
    static func keep(before: ChatScroll, now: ChatScroll) -> (kept: ChatScroll, judged: ChatScroll, by: CGFloat, above: CGFloat)? {
        guard let was = before.mark, let wasIn = before.markInContent, let h0 = before.height,
              let mark = now.mark, let isIn = now.markInContent, let end = now.end else { return nil }
        let by = mark - was, above = isIn - wasIn
        var kept = now
        kept.mark = was
        kept.end = end - by
        var judged = before
        judged.height = h0 + above
        return (kept, judged, by, above)
    }

    /// What the measure `now` holds of the reply written in view (F3): when it is the landing's own measure (it carries a
    /// new landing key, `key`, against `old`, the key the measure before carried, and the model lands that reply) and the
    /// rows above the reply changed with it, the reply's mark, how far its top stands from where it stood (`by`), and the
    /// conversation the growth rule judges (`keep`). Nil for every other measure: one under the key the measure before
    /// carried (a scroll, a change above the reply after its landing: the scroll view's, round E), and a landing's own in
    /// which nothing above the reply changed (a quiet landing; a scroll that comes in that measure is the reader's).
    static func landingHold(old: String?, key: String, before: ChatScroll, now: ChatScroll, model: CoachModel, unscrolled: Bool,
                            lastLive: String?) -> (id: String, kept: ChatScroll, judged: ChatScroll, by: CGFloat)? {
        // `.hold` is decided before the reader's place is read (`landing`): it is the same wherever they are
        guard let old, old != key,
              case .hold(let id) = landing(atEnd: false, pinned: false, from: old, model: model, unscrolled: unscrolled, lastLive: lastLive),
              let k = keep(before: before, now: now), abs(k.above) > 0.5 else { return nil }
        return (id, k.kept, k.judged, k.by)
    }

    /// Puts the top of the mark `id` (`height` tall) `y` from the scroll view's top edge (F3): a scroll aligns the same
    /// fraction of the mark and of the scroll view, so that fraction is y over the room the mark leaves.
    static func keepAnchor(y: CGFloat, viewport: CGFloat, height: CGFloat) -> UnitPoint? {
        let room = viewport - height
        guard room > 1 else { return nil }
        return UnitPoint(x: 0, y: y / room)
    }

    private func keepScroll(_ proxy: ScrollViewProxy, mark id: String, as m: ChatScroll) {
        guard let y = m.mark, let v = m.viewport, let anchor = Self.keepAnchor(y: y, viewport: v, height: m.markHeight ?? 0) else { return }
        proxy.scrollTo(id, anchor: anchor)
    }

    /// The scroll view was measured (a layout, a scroll): where it stands is kept, and a change of the conversation's
    /// height while a reply is in flight, or while the reply written in view is held, moves it by `growth`. The landing's
    /// own measure, the first that carries its key, keeps the reply written in view where its top stood when the rows
    /// above it changed with it (F3, `keep`) and judges the growth by what changed under it (`judge`).
    ///
    /// The hold is the landing's own change's and nothing after it (round E): the key comes in the measure (the layout of
    /// the model that lands reports it with the conversation's height), so the landing reports even when nothing it
    /// measures moved (a quiet landing: nothing changed above the reply, the dots' room held, nothing under it), and that
    /// measure spends it. A later change above the reply (the earlier reply's PLAN CHANGES card retired by Keep, Undo or
    /// Got it) or a scroll is measured under the same key and is the scroll view's. Nothing here waits on `land`, whose
    /// call SwiftUI makes as a separate action (after the landing's measure, or before a measure that update makes later,
    /// or only once a chat that was out of its window is back in it): a measure that carries the landed key can come only
    /// from a layout of the landed model.
    ///
    /// The scroll view's own height comes first (round F): a measure laid out with a new height (the keys came up as the
    /// reply landed, the composer's photo came) is judged only once the reader's place is carried into that height
    /// (`carry`), and against the place the carry left.
    private func measured(_ m: ChatScroll, viewport: CGFloat, proxy: ScrollViewProxy) {
        var now = m
        now.viewport = viewport
        host.live?.scroll = now
        if watch.last != nil { carry(to: viewport, proxy: proxy) }
        let key = m.key ?? landingKey
        let j = Self.judge(before: watch.last, now: now, bringsEnd: watch.bringsEnd, old: watch.key, key: key, model: model,
                           unscrolled: options.unscrolled, lastLive: host.live?.lastID)
        watch.key = key
        watch.bringsEnd = false
        watch.last = j.last
        switch j.scroll {
        case .none: break
        case .keep(let id): keepScroll(proxy, mark: id, as: j.last)
        case .end: proxy.scrollTo(Self.endID, anchor: .bottom)
        case .reply(let id): proxy.scrollTo(id, anchor: .top)
        }
        if j.atEnd != atEnd { atEnd = j.atEnd }
    }

    /// What a measure decides (`measured`'s rules as one pure step): the scroll it makes, where the chat leaves the scroll
    /// view (`last`, which the next measure is judged against), and whether the reader is then at the end.
    struct Judgement: Equatable {
        enum Scroll: Equatable {
            case none
            /// The reply's mark back where it stood (F3, `keepAnchor`, at its place in `last`).
            case keep(String)
            case end
            /// This mark to the top, as far as the conversation's end allows (the growth rule's `.reply`).
            case reply(String)
        }
        var scroll: Scroll
        var last: ChatScroll
        var atEnd: Bool
    }

    /// `before` is the place the last measure or a carry left, `now` this measure (its viewport set), `old` the landing
    /// key the last measure carried and `key` this one's. `bringsEnd`: a carry brought the end to a new bottom edge since
    /// (round F), and this measure can be the layout from before that scroll (the old offset under the new height), so it
    /// counts that scroll as made (`brought`: the reply's mark where the carry put it). The reader is at the end within 80
    /// pt of it, as the web's _chatAtEnd, judged where this measure's own scroll leaves the scroll view (round F: never on
    /// the old offset a measure still shows under a new height, nor on a row's jump the measure's own keep undoes).
    static func judge(before: ChatScroll?, now: ChatScroll, bringsEnd: Bool, old: String?, key: String, model: CoachModel,
                      unscrolled: Bool, lastLive: String?) -> Judgement {
        let seen = bringsEnd ? brought(now, to: lastLive?.isEmpty == false ? before : nil) : now
        func out(_ scroll: Judgement.Scroll, _ last: ChatScroll) -> Judgement {
            Judgement(scroll: scroll, last: last, atEnd: (last.end ?? 0) - (last.viewport ?? 0) < 80)
        }
        guard let before else { return out(.none, seen) }
        var judged = before, stands = seen
        var hold: (id: String, by: CGFloat)?
        if let h = landingHold(old: old, key: key, before: before, now: seen, model: model, unscrolled: unscrolled, lastLive: lastLive) {
            judged = h.judged
            stands = h.kept
            hold = (h.id, h.by)
        }
        let move = growth(loading: grows(model: model, lastLive: lastLive), unscrolled: unscrolled, before: judged, now: stands)
        switch move {
        case .stay:
            guard let hold else { return out(.none, seen) }
            return out(abs(hold.by) > 0.5 ? .keep(hold.id) : .none, stands)
        case .end:
            return out(.end, after(.end, now: stands))
        case .reply:
            guard let id = lastLive else { return out(.none, seen) }
            return out(.reply("mark-reply-" + id), after(.reply, now: stands))
        }
    }

    /// The scroll view's height changed (round F: the keys came up or went, the composer gained or lost a line or its
    /// photo, Larger Text, an iPad turned; the iPhone app is portrait only): the reader's place is carried into it once,
    /// from where it stood under the height it was judged in, before any measure is judged under the new one (`carried`):
    /// a reader at the end stays at it (what stood at the bottom edge goes to the new one, the reply's mark with it);
    /// anyone else keeps what they read where it was. What lands under the reply in the same update is then the landing's rules' (F-H). The height's
    /// onChange, the measure laid out with the new height and `land` all call it first; whichever SwiftUI runs first
    /// carries (every update traced on iOS 27.0 ran the measure first, then `land`, then the height's onChange), and the
    /// others find the place carried. So neither the old offset that measure still shows nor the order of the three
    /// decides where the reader goes.
    private func carry(to viewport: CGFloat, proxy: ScrollViewProxy) {
        guard !options.unscrolled else { return }
        guard let last = watch.last else {
            // nothing measured yet, nothing to carry: a reader at the end is kept there, as before round F
            if atEnd { proxy.scrollTo(Self.endID, anchor: .bottom) }
            return
        }
        guard let c = Self.carried(last, to: viewport, atEnd: atEnd) else { return }
        if c.bringsEnd {
            // what stood at the bottom edge goes to the new one: the end, and the reply's mark where that puts it when the
            // reply is there to keep (what lands under it in the same update is then the landing's rules' to bring into
            // view, F-H); with the reply gone from the layout the scroll to its mark is none and the end's stands
            proxy.scrollTo(Self.endID, anchor: .bottom)
            if let id = host.live?.lastID, !id.isEmpty, c.place.mark != nil { keepScroll(proxy, mark: "mark-reply-" + id, as: c.place) }
        }
        watch.last = c.place
        watch.bringsEnd = c.bringsEnd
    }

    /// Where the reader stands once the scroll view is `viewport` tall (round F): nil when `last` was judged at that
    /// height already; else `last` with the end at the new bottom edge for a reader at the end (`bringsEnd`: the scroll
    /// that puts it there is made at the next layout, so the first measure judged after it counts it as made), or with
    /// its top where it was for anyone else (the scroll view's top edge did not move).
    static func carried(_ last: ChatScroll, to viewport: CGFloat, atEnd: Bool) -> (place: ChatScroll, bringsEnd: Bool)? {
        guard let was = last.viewport, abs(was - viewport) > 0.5 else { return nil }
        var place = last
        place.viewport = viewport
        return atEnd ? (after(.end, now: place), true) : (place, false)
    }

    /// Where the measure `now` stands once the scroll a carry made for a reader at the end is made (round F): the reply's
    /// mark where the carried `place` has it (the carry keeps what stood at the bottom edge there), or with no mark the
    /// end at the bottom edge.
    static func brought(_ now: ChatScroll, to place: ChatScroll?) -> ChatScroll {
        guard let was = place?.mark, let mark = now.mark, let end = now.end else { return after(.end, now: now) }
        var out = now
        out.mark = was
        out.end = end - (mark - was)
        return out
    }

    /// The owner's own actions that ask for the conversation's end (the web chat scrolls to its end on each).
    static func asksForEnd(_ intent: Intent) -> Bool {
        switch intent {
        case .coachSend, .coachChip, .coachAction, .coachStop, .coachRetry: return true
        default: return false
        }
    }

    /// How long an owner's action waits for the change it asks for (the echo shows at once; the page's answer to a Stop
    /// or a chip within the link's timeouts).
    static let pinWindow: TimeInterval = 5

    /// The landing key changed: the reader's place is carried into the scroll view's height first (round F: the keys can
    /// come up in the landing's update; every update traced called this after that update's measure, which carries, and
    /// before the height's onChange, but nothing in SwiftUI fixes that order), so its own scroll comes after the carry's
    /// in every order. What it reads of the reader is `atEnd`, which only a judged measure writes (`measured`); the carry
    /// moves `watch.last`, never `atEnd` (chatui-12, L3). In every order traced (round F's 49 updates; the fix wave's
    /// landings of a long reply not written in view, with and without the keys, iOS 27.0 and 26.5, chatui-2) the
    /// landing's own measure has judged `atEnd` before this runs, on the place the carry left (for a reply not written
    /// in view the bottom anchor the landing model gives back has already kept the end at the bottom edge in that
    /// measure, so a reader at the end is read as at it and the reply opens at its question); in a land-first order it would read the last measure's verdict from before the change, which the carry
    /// keeps for a reader at the end and for one who scrolled (only a reader the change itself brings within 80 pt of the
    /// end would be read as not at it).
    private func land(_ proxy: ScrollViewProxy, from old: String, to new: String, viewport: CGFloat) {
        if watch.last != nil { carry(to: viewport, proxy: proxy) }
        let pinned = Date() < pinnedUntil
        switch Self.landing(atEnd: atEnd, pinned: pinned, from: old, model: model, unscrolled: options.unscrolled,
                            lastLive: host.live?.lastID) {
        case .stay:
            return
        case .end:
            proxy.scrollTo(Self.endID, anchor: .bottom)
        case .turn(let mark):
            proxy.scrollTo(mark, anchor: .top)
        case .hold:
            // the reply's top stays where it stood, whatever the same change did above it (F3): the landing's own measure
            // puts it back there (`measured`, which alone knows what the rows above it gained or lost, and which that
            // measure's key, not this call, tells apart from every later one: round E)
            return
        }
        pinnedUntil = .distantPast   // spent: a reader who scrolls up from here keeps their place
    }

    /// The owner acted: the next landing brings the end into view, wherever the reader was.
    private func pinEnd() {
        pinnedUntil = Date().addingTimeInterval(Self.pinWindow)
    }

    /// The host the conversation's own controls use (a chip, Try again, the empty chat's suggestions): the owner's
    /// actions pin the end first.
    private var ownerHost: CoachHost {
        var h = host
        let send = host.send
        let pinned = $pinnedUntil
        h.send = { intent in
            if Self.asksForEnd(intent) { pinned.wrappedValue = Date().addingTimeInterval(Self.pinWindow) }
            send(intent)
        }
        return h
    }

    // MARK: Composer actions

    /// What Send sends: the composer's words and photo (or the page's pending one, which the
    /// composer shows) as one `coach.send` with its own nonce; nil with nothing to send or a reply
    /// in flight. The chat's Send and CoachStore's (the probe's hands) both build it here.
    static func sendIntent(text: String, picked: PickedPhoto?, model: CoachModel, nonce: String = Intent.nonce()) -> Intent? {
        let hasPhoto = picked != nil || model.composer.image != nil
        guard !model.loading, CoachComposer.canSend(text: text, hasPhoto: hasPhoto) else { return nil }
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let usePending: Bool? = picked == nil && model.composer.image != nil ? true : nil
        return .coachSend(text: words, image: picked?.prepared.coachImage, usePending: usePending, nonce: nonce)
    }

    private func send() {
        if let d = host.draft {
            // the host's composer: it echoes the message and keeps what the page never got
            guard let intent = Self.sendIntent(text: d.text, picked: d.picked, model: model) else { return }
            pinEnd()
            host.send(intent)
            d.text = ""
            d.picked = nil
            return
        }
        guard let intent = Self.sendIntent(text: text, picked: picked, model: model) else { return }
        pinEnd()
        host.send(intent)
        text = ""
        picked = nil
    }

    /// Stop, except in a turn's first half second (a double tap on Send must not stop the reply it sent).
    private func stop() {
        guard Date() >= stopGuard else { return }
        pinEnd()
        host.send(.coachStop)
    }

    /// The page's draft goes in the box once per nonce, and the page hears it was taken. A host
    /// that keeps the composer (CoachStore) takes the page's drafts itself.
    private func takeDraft() {
        guard host.draft == nil, let d = model.composer.draft, d.nonce != takenDraft else { return }
        if takenDraft != nil || text.isEmpty || text == d.text { text = d.text }
        takenDraft = d.nonce
        host.send(.coachDraftTaken(nonce: d.nonce))
    }

    /// VoiceOver hears the coach (the page's _coachSay): once per speech id.
    private func announce() {
        guard let s = model.speech, s.id != spoken else { return }
        spoken = s.id
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: s.text)
        }
    }

    // MARK: Toast and confirm

    /// What the chat says when a picked photo comes to nothing (the picker handed nothing over, or
    /// no image the app or the coach can read): a failure toast in the page's words and style, where
    /// a pick that did nothing left the owner guessing.
    static let photoFailedToast = ToastRequest(text: "Couldn\u{2019}t load that photo", style: "err", undo: nil)

    @ViewBuilder private func toastView(_ t: RoomTheme) -> some View {
        if let toast {
            CoachToastView(toast: toast) {
                if let id = toast.undo { host.send(.toastUndo(id: id)) }
                self.toast = nil
            }
            .padding(.horizontal, t.px(20))
            .padding(.top, t.px(8))
            .transition(.opacity)
            .task(id: toast) {
                if UIAccessibility.isVoiceOverRunning {
                    UIAccessibility.post(notification: .announcement, argument: toast.text)
                }
                try? await Task.sleep(nanoseconds: UInt64(toast.duration * 1_000_000_000))
                if self.toast == toast { self.toast = nil }
            }
        }
    }

    @ViewBuilder private func confirmView(_ t: RoomTheme) -> some View {
        if let confirm {
            CoachConfirmSheet(confirm: confirm) { yes in
                host.send(confirm.answer(yes))
                self.confirm = nil
            }
        }
    }
}

/// The composer on the host's draft (CoachStore): only this view observes it, so a keystroke
/// repaints the composer and never the conversation, and words the host puts back (a message that
/// never reached the page, the page's own draft) show at once.
private struct HostDraftComposer: View {
    @ObservedObject var draft: CoachComposerDraft
    let make: (Binding<String>, Binding<PickedPhoto?>) -> CoachComposer

    var body: some View { make($draft.text, $draft.picked) }
}

/// Where the chat's scroll view stands, in its own space (from its top edge): the conversation's end, its height, and
/// the mark over the reply that is, or was, being written this turn (build 63). Each part reports its own field through
/// one preference; the chat adds the scroll view's height.
struct ChatScroll: Equatable {
    /// The conversation's end (the bottom edge of its 16 px end gap).
    var end: CGFloat?
    /// The conversation's height.
    var height: CGFloat?
    /// The top of the 12 pt mark over the reply being written (or just landed): 0 with the reply's start pinned under the
    /// header, more while it is below it.
    var mark: CGFloat?
    /// The scroll view's height.
    var viewport: CGFloat?
    /// The mark's own height (F3: a scroll that puts its top at a given place in the scroll view aligns a point of it).
    var markHeight: CGFloat?
    /// The landing key of the model the conversation was laid out for (`CoachChatView.landingKey`; F3, round E), reported
    /// with its height: a new key alone is a new measure, so the layout of a model that lands a reply is measured even
    /// when nothing else it reports moved.
    var key: String?

    mutating func merge(_ other: ChatScroll) {
        end = other.end ?? end
        height = other.height ?? height
        mark = other.mark ?? mark
        viewport = other.viewport ?? viewport
        markHeight = other.markHeight ?? markHeight
        key = other.key ?? key
    }

    /// Where the reply's mark stands in the conversation itself, from its top (F3): its place on screen plus the scroll
    /// view's offset, which is the conversation's height less its end on screen (the conversation's column is laid out at
    /// the bottom of a viewport-tall frame when it is shorter, which this reads the same way). A scroll leaves it as it
    /// is; it changes only when the rows above the reply change.
    var markInContent: CGFloat? {
        guard let mark, let end, let height else { return nil }
        return mark + height - end
    }
}

struct ChatScrollKey: PreferenceKey {
    static let defaultValue = ChatScroll()
    static func reduce(value: inout ChatScroll, nextValue: () -> ChatScroll) { value.merge(nextValue()) }
}

/// The scroll view's last measure, kept by reference: reading or writing it never draws the chat again.
final class ScrollWatch {
    var last: ChatScroll?
    /// The landing key the last measure carried (F3: the first measure that carries a new one is the change's own, and
    /// `last` is then still where the conversation stood before it; round E: the key is the measure's, so the landing's
    /// own measure, quiet or not, is the one that moves it on).
    var key: String?
    /// A carry brought the end to a new bottom edge (round F, `CoachChatView.carry`): the next measure counts that scroll as
    /// made.
    var bringsEnd = false
}

/// The conversation's scroll anchors: it opens at its end, and while it is idle a change of its height under a reader at
/// its end keeps the end in view, as the scroll view's bottom anchor always did (a photo that arrives in a bubble, a
/// card's note). `own` (build 63): a reply is in flight, or one that was written in view has just landed, and what a
/// change of height does is the chat's own rule (`CoachChatView.growth`, which keeps the reply's start on screen): with
/// the scroll view's own anchor a reply longer than the screen was followed to its end, its start scrolled away, and a
/// PLAN CHANGES card that landed under a reply pushed its text up by the whole card's height, its start past the header
/// (iOS 27.0's simulator, 24 Nov).
/// iOS 17 cannot tell the roles apart: there the scroll view keeps its end in view throughout and the chat's rule moves
/// after it.
private struct ConversationAnchor: ViewModifier {
    let own: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .defaultScrollAnchor(.bottom, for: .initialOffset)
                .defaultScrollAnchor(.bottom, for: .alignment)
                .defaultScrollAnchor(own ? nil : .bottom, for: .sizeChanges)
        } else {
            content.defaultScrollAnchor(.bottom)
        }
    }
}
#endif
