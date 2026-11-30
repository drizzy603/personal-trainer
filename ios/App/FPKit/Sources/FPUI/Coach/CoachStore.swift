#if os(iOS)
import Combine
import Foundation
import SwiftUI
import UIKit
import os.log
import FPCore

/// The owner's composer, kept by its host across presents and launches (plan task C7; decision.md section 9, C7; build
/// 62's S6): the words in UserDefaults under `fpDraft.coach`, a picked photo in the host's folder (`draft-photo`, the
/// prepared bytes, with its media type, size, byte count and time under `fpDraft.coachPhoto`) for 24 h, as long as the page
/// keeps a photo. Only the composer observes it, so a keystroke repaints the composer and never the conversation.
///
/// A pick is written as it is made (the file first, then its key; `atomic`, out of the device's backups) and removed as it
/// leaves (the key first, then the file): Send and Remove take it, a send that never reached the page puts it back
/// (`CoachStore.putBack`) and so writes it again, and the binding's teardown keeps the pick of a message still on its way
/// (one the page took goes: build 62's review, F-S4). The next composer over the same defaults and folder (a relaunch, a
/// scene's reconnect) opens on it. A file whose key does not name its byte count (an end between the two writes), one with
/// no key, a key with no file, one older than 24 h or dated more than a minute ahead of the clock (as the page's kept
/// photo), or bytes no preview can be drawn from: dropped. A pick brought back that way never hides a page photo
/// (`keptPickWaiting`, build 62's review, F-S1): the first chat model that carries one drops it (`CoachStore.apply`).
@MainActor
public final class CoachComposerDraft: ObservableObject {
    /// Where the words wait between presents and launches.
    public static let defaultsKey = "fpDraft.coach"
    /// Where a picked photo's media type, size, byte count and time wait (`photoFileName` in the folder holds its bytes).
    public static let photoKey = "fpDraft.coachPhoto"
    /// The picked photo's bytes in the folder.
    public static let photoFileName = "draft-photo"
    /// How long a kept pick waits for its send: as long as the page keeps a photo (index.html's `_photoRestore`, 24 h).
    public static let photoLife: TimeInterval = 24 * 3600

    /// The composer's words, as typed (an empty draft removes the key).
    @Published public var text: String {
        didSet { if text != oldValue { save() } }
    }
    /// A photo the owner picked and has not sent: kept across presents and launches (24 h) when the composer has a folder,
    /// else in memory only. Any change in this binding (a pick, Send, Remove, a message put back) makes it this binding's.
    @Published public var picked: PickedPhoto? {
        didSet {
            keptPickWaiting = false
            if picked?.prepared != oldValue?.prepared { savePhoto() }
        }
    }
    /// The pick is the one an earlier composer kept, read back at this one's start, and nothing in this binding has
    /// touched it since (build 62's review, F-S1). Such a pick gives way to a page photo (`dropKeptPick`): the owner has
    /// not chosen it here, and a share that opened the chat must show and send its own photo, as build 61 did, whose pick
    /// never outlived a launch. A pick made in this binding keeps the two slots (the pick wins the box and the send).
    public private(set) var keptPickWaiting = false
    /// The owner asked to send what the composer holds from outside the chat's own Send button (a hardware keyboard's
    /// Cmd+Return, which the screen's controller takes): the chat sends it as its Send does.
    public let sendAsked = PassthroughSubject<Void, Never>()

    private let defaults: UserDefaults?
    private let folder: URL?

    /// `defaults` nil keeps the words in memory only (previews, tests); `folder` nil (or `defaults` nil) keeps a picked
    /// photo in memory only. The app's composer (ShellBridge's binding) is the standard defaults and `FPShell`.
    public init(defaults: UserDefaults? = .standard, folder: URL? = nil) {
        self.defaults = defaults
        self.folder = defaults == nil ? nil : folder
        text = defaults?.string(forKey: Self.defaultsKey) ?? ""
        // the storage itself, not the property: `picked` already holds its default nil here, so assigning it would run its
        // didSet and write the kept pick again, its time renewed at every launch
        let kept = Self.keptPhoto(defaults: defaults, folder: self.folder, now: Date())
        _picked = Published(initialValue: kept)
        keptPickWaiting = kept != nil
    }

    /// A page photo came (build 62's review, F-S1): a pick kept from an earlier composer that nothing in this binding has
    /// touched gives way to it, its file and key going with it (`picked` set to nil). True when it dropped one.
    @discardableResult
    func dropKeptPick() -> Bool {
        guard keptPickWaiting, picked != nil else { return false }
        picked = nil
        return true
    }

    private func save() {
        guard let defaults else { return }
        if text.isEmpty { defaults.removeObject(forKey: Self.defaultsKey) } else { defaults.set(text, forKey: Self.defaultsKey) }
    }

    private var photoURL: URL? { folder?.appendingPathComponent(Self.photoFileName) }

    /// The pick as it is now: written (the file, then its key) or removed (the key, then the file). A write that fails
    /// leaves nothing behind, so an older pick is never brought back in its place; the pick stays in memory.
    private func savePhoto() {
        guard let defaults, let folder, let url = photoURL else { return }
        guard let p = picked else {
            defaults.removeObject(forKey: Self.photoKey)
            try? FileManager.default.removeItem(at: url)
            return
        }
        let data = p.prepared.data
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            defaults.removeObject(forKey: Self.photoKey)
            try? FileManager.default.removeItem(at: url)
            CoachStore.log.error("composer: the picked photo could not be kept (\(String(describing: error), privacy: .public)); it stays in memory")
            return
        }
        // an atomic write is a new file each time: it is kept out of the device's backups after every write
        var marked = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do { try marked.setResourceValues(values) } catch {
            CoachStore.log.error("composer: the kept photo could not be kept out of backups (\(String(describing: error), privacy: .public))")
        }
        defaults.set(["mediaType": p.prepared.mediaType, "width": p.prepared.width, "height": p.prepared.height,
                      "bytes": data.count, "at": (Date().timeIntervalSince1970 * 1000).rounded()] as [String: Any], forKey: Self.photoKey)
        CoachStore.log.info("composer: the picked photo kept (\(data.count / 1024, privacy: .public) KB)")
    }

    /// The pick a composer before this one kept, when it is whole and young enough (see the type); anything else found is
    /// removed. Nil without defaults or a folder.
    static func keptPhoto(defaults: UserDefaults?, folder: URL?, now: Date) -> PickedPhoto? {
        guard let defaults, let folder else { return nil }
        let url = folder.appendingPathComponent(photoFileName)
        let meta = defaults.dictionary(forKey: photoKey)
        let data = try? Data(contentsOf: url)
        func drop(_ why: String) -> PickedPhoto? {
            defaults.removeObject(forKey: photoKey)
            try? FileManager.default.removeItem(at: url)
            CoachStore.log.info("composer: a kept photo dropped (\(why, privacy: .public))")
            return nil
        }
        switch (meta, data) {
        case (nil, nil): return nil
        case (nil, _?): return drop("its file had no key")
        case (_?, nil): return drop("its key had no file")
        case (let meta?, let data?):
            guard let type = meta["mediaType"] as? String, !type.isEmpty,
                  let width = (meta["width"] as? NSNumber)?.intValue, let height = (meta["height"] as? NSNumber)?.intValue,
                  let bytes = (meta["bytes"] as? NSNumber)?.intValue, let at = (meta["at"] as? NSNumber)?.doubleValue else {
                return drop("its key is not whole")
            }
            guard bytes == data.count else { return drop("its file is not the one its key names") }
            let age = now.timeIntervalSince1970 - at / 1000
            if age <= -60 { return drop("dated ahead of the clock") }
            if age >= photoLife { return drop("\(Int(age / 3600)) h old") }
            guard let photo = CoachComposer.picked(CoachPhoto.Prepared(data: data, mediaType: type, width: width, height: height)) else {
                return drop("no preview can be drawn from it")
            }
            CoachStore.log.info("composer: a kept photo is back (\(data.count / 1024, privacy: .public) KB, \(Int(age / 60), privacy: .public) min old)")
            return photo
        }
    }
}

/// The reply being written (build 63, typing replies; DESIGN section 3): what the chat's live row draws, in an object of
/// its own so that only that row is drawn again as the words come, never the conversation above it.
///
/// `shown` is the page's entry for the reply over the text so far (`coachLive`'s `live`, built by the finished message's
/// own builder, so the row is the reply that will land), and only while it may show: CoachStore sets it by its rules
/// (the model names its id in `liveId` and holds no message with that id yet, the entry has words, the newest rev of the
/// model's boot, not frozen by Stop). `lastID` is the id of the live reply that had words in this turn, kept after the
/// reply has landed until the next turn starts or another document's model comes: the chat reads it where the reply
/// lands (a reply that was written in view stays where the reader has it) and holds the conversation's height there.
@MainActor
public final class CoachLiveReply: ObservableObject {
    /// The live reply to draw, nil for none.
    @Published public private(set) var shown: Message?
    /// The id of the live reply that had words in this turn (nil: none, or its words were taken back).
    public private(set) var lastID: String?
    /// The live row is frozen by the owner's Stop (later pushes of the turn wait until the page has answered).
    public private(set) var frozen = false
    /// Where the chat's scroll view stands, as the chat last measured it (CoachChatView): the probe's and the tests'.
    var scroll: ChatScroll?

    /// `shown`: a reply to draw from the start (previews and renders of a live reply; a store sets its own).
    public init(shown: Message? = nil) {
        self.shown = shown
        lastID = shown?.id
    }

    func show(_ m: Message?) {
        if m != shown { shown = m }
    }

    func setLast(_ id: String?) { lastID = id }

    func setFrozen(_ on: Bool) { frozen = on }
}

/// The live native chat (plan task C7): what the chat draws and where its taps go, between the page's models and the
/// owner's hands. ScreenHost keeps one per web view binding, so it outlives every presentation of the chat.
///
/// - **Models in order.** The page's models replace each other by `rev` within a document; an older or equal rev is
///   stale and ignored (the link's LinkState drops them first; a snapshot's answer and a push can still cross). A model
///   of another document (a reload, a WebContent restart) replaces the one drawn whatever its rev: the new boot's resync.
/// - **The optimistic echo.** The owner's message (Send, an empty chat's suggestion) shows as their bubble at once, keyed
///   by the send's nonce, and gives way to the page's own message as soon as a model holds it: by the message id
///   `coach.send` answers with, or (when the model comes first) a message of the owner's with the same words or photo
///   said at or after the send. A send the page refuses (a reply in flight), or one that never reached it (no page
///   linked; no answer and the page's next model, or the next document's, does not have it), goes back in the composer
///   with a word to the owner. Never resent.
/// - **The composer** (`draft`) is the store's: the owner's words survive the chat going down and up again and a
///   relaunch (`fpDraft.coach`), and so does a photo they picked (24 h, in the composer's folder: build 62), until the
///   first model that carries a page photo, which a pick brought back from an earlier launch and not touched since gives
///   way to (build 62's review, F-S1); the page's own draft (Build day's question, a shared photo's comment) goes in once
///   per nonce and the page hears `coach.draftTaken`, as its web composer fills from `coachPrefill`.
/// - **Photos.** The ones this chat sends ("n:<nonce>", as the page keys them) and the page's pending one (fetched once
///   with `coach.image`) are drawn by key; without one the chat says Photo, as the web does after a relaunch.
/// - **Toasts and confirms** go through the bridge: the page forwards its own while the chat covers it and the host
///   draws them above every screen; the chat's own (a photo that came to nothing, a message not sent) go to the same
///   place through `hooks.toast`. A confirm open when the page's document goes closes there as stale (ScreenHost).
/// - **The reply being written** (build 63, `live`): the page's `coachLive` entries by rev within the model's boot (an
///   older or equal rev is stale, one of another boot than the drawn model's is dropped), shown only while the model names
///   the entry's id in `liveId`, is loading and holds no message with that id, and only while the entry has words.
///   `lastLiveID` is the live id that had words this turn (none once they were taken back), kept until the next turn
///   starts or another document's model comes. The owner's Stop freezes the row at once (later entries of the turn wait)
///   and asks `coach.stop`; anything but the page's ok lifts the freeze and the newest entry shows. Published by `live`
///   alone, so a word that comes draws its row and nothing else.
@MainActor
public final class CoachStore: ObservableObject {
    static let log = Logger(subsystem: "app.kt.trainer", category: "coach")

    /// What the store asks of its host (ScreenHost, and through it ShellBridge's link).
    public struct Hooks {
        /// An intent for the page, and how it ended.
        public var ask: (Intent, @escaping (PageLink.Outcome) -> Void) -> Void = { _, done in done(.notLinked) }
        /// The owner's Back: the screen goes down here and now, and the host tells the page.
        public var back: () -> Void = {}
        /// A toast of the chat's own, shown where the page's forwarded ones are.
        public var toast: (ToastRequest) -> Void = { _ in }
        public init() {}
    }

    /// An owner's message on its way to the page, drawn as their bubble until a model of the page's holds it.
    public struct Echo: Equatable {
        public enum Phase: String, Equatable {
            /// Asked; the page has not answered.
            case sending
            /// The page took it (`coach.send` done): it waits for the model that holds it.
            case sent
            /// No answer to rely on (a timeout, a broken bridge, its document gone): the page's next model decides.
            case unsure
        }

        public let nonce: String
        /// The words as sent (trimmed); empty for a photo sent alone.
        public let words: String
        /// The photo's key in the page's message: "n:<nonce>" for one this chat picked, the pending photo's own key.
        public let imageKey: String?
        /// When the owner sent it.
        public let at: Date
        public internal(set) var phase: Phase = .sending
        /// The page's message id (`coach.send`'s answer).
        public internal(set) var pageID: String?
        /// When it entered its phase.
        var since: Date
        /// Unsure: the document whose model was drawn when it became so. A model of another document, or of this one a
        /// while later, decides.
        var unsureOf: String?
        /// The photo to put back with the words if the message never reached the page.
        var picked: PickedPhoto?
    }

    /// The page's newest model (nil before the first, and once the document it came from went while the chat was down).
    @Published public private(set) var model: CoachModel?
    /// The owner's messages on their way, oldest first.
    @Published public private(set) var echoes: [Echo] = []
    @Published private var images: [String: UIImage] = [:]
    /// The composer's words and photo.
    public let draft: CoachComposerDraft
    /// The reply being written (build 63): what the chat's live row draws, published apart from the store.
    public let live = CoachLiveReply()
    public var hooks = Hooks()

    /// How a `coachLive` entry was taken.
    public enum LiveVerdict: String, Equatable, Sendable {
        /// Kept, and the chat draws it.
        case shown
        /// Kept, and not drawn: the model does not name its id (yet, or any more), or it has no words (a retraction).
        case hidden
        /// Not newer than the entry the store holds for this boot: ignored.
        case stale
        /// Of another boot than the drawn model's (or no model is drawn): dropped.
        case otherBoot
        /// The owner pressed Stop: it waits for the page's answer to `coach.stop`.
        case frozen
    }

    /// The newest live entry of the model's boot (nil: none this turn, or the turn ended).
    private var liveEntry: (message: Message, rev: Int, boot: String)?
    /// The highest live rev taken, and its boot: revs are compared within a boot.
    private var liveRev: (rev: Int, boot: String)?
    /// The live id the owner's Stop froze, and the newest entry that came for it since.
    private var liveFrozen: String?
    private var liveWaiting: (message: Message, rev: Int, boot: String)?
    /// The boot the live state belongs to (another document's model starts it clean), and the boot of the last entry
    /// dropped as another document's (said once).
    private var liveBoot: String?
    private var liveDropped: String?

    /// The live id that had words this turn (DESIGN section 3): set while a live reply shows, nil once its words were
    /// taken back, kept after the reply landed until the next turn's start or another document's model.
    public var lastLiveID: String? { live.lastID }

    /// What happened, for the log and the probe (the last 80 lines).
    public private(set) var events: [String] = []
    /// The words of every message put back in the composer.
    public private(set) var restored: [String] = []
    /// The page's drafts taken, by nonce (the last 20).
    public private(set) var draftsTaken: [String] = []
    /// The toasts the store asked for (the probe's).
    public private(set) var toasts: [String] = []
    private var imageKeys: [String] = []
    private var fetching: Set<String> = []
    private var noImage: Set<String> = []

    /// How long a message the page took waits for a model that holds it before the echo goes without it (the page let
    /// it go: Clear chat).
    var sentGrace: TimeInterval = 5
    /// How long a message with no answer to rely on waits for the page's word before it goes back in the composer.
    var unsureGrace: TimeInterval = 8
    /// A model of the same document this long after the failure, without the message, says it never arrived.
    var unsureSettle: TimeInterval = 1.5
    var now: () -> Date = Date.init

    static let notSent = "Couldn\u{2019}t send that \u{2014} your message is back in the box"
    static let busy = "The coach is still replying \u{2014} your message is back in the box"

    /// `draft`: the composer to keep (nil: the app's, in `fpDraft.coach`).
    public init(draft: CoachComposerDraft? = nil) {
        self.draft = draft ?? CoachComposerDraft()
    }

    /// The chat's host: every control's intent through `handle`, the photos held here, the composer.
    public var host: CoachHost {
        CoachHost(send: { [weak self] in self?.handle($0) }, image: { [weak self] in self?.image($0) }, draft: draft, live: live)
    }

    /// What the chat draws: the page's model with the owner's messages still on their way after its own, each over a
    /// day divider where the page would put one.
    public var display: CoachModel? {
        guard var m = model else { return nil }
        let waiting = echoes.filter { !holds($0, m) }
        guard !waiting.isEmpty else { return m }
        let cal = Calendar.current
        var day = m.messages.last(where: { $0.at != nil })?.at.map { cal.startOfDay(for: $0) }
        for e in waiting {
            let d = cal.startOfDay(for: e.at)
            m.messages.append(Message(id: "echo-" + e.nonce, role: .user, at: e.at, day: day == d ? nil : "Today",
                                      body: .text(e.words), image: e.imageKey.map { MessageImage(key: $0) }))
            day = d
        }
        return m
    }

    /// A photo by key, if the store holds it.
    public func image(_ key: String) -> UIImage? { images[key] }

    // MARK: Models

    /// A model the link accepted. Within a document only a newer rev replaces the one drawn (false: stale, ignored); a
    /// model of another document replaces it whatever its rev. The first that carries a page photo drops a pick the
    /// composer brought back from an earlier launch and nothing here has touched (build 62's review, F-S1): the page's
    /// photo shows and goes with Send (`usePending`), as in build 61.
    @discardableResult
    public func apply(_ m: CoachModel) -> Bool {
        if let cur = model, cur.boot == m.boot, m.rev <= cur.rev {
            note("model rev \(m.rev) ignored: not newer than rev \(cur.rev)")
            return false
        }
        if let cur = model, cur.boot != m.boot { note("a new document's model (rev \(m.rev))") }
        model = m
        liveFollows(m)
        settle(m)
        if let k = m.composer.image?.key, draft.dropKeptPick() {
            note("the photo kept from an earlier launch gave way to the page's photo \(k)")
        }
        takePageDraft(m)
        fetchPendingPhoto(m)
        return true
    }

    /// The document under the chat went (a reload, a WebContent restart): with the chat up the model stays drawn until
    /// the next document's resync; down, it goes with its document (the chat opens on its own document's model).
    /// Messages on their way wait for the next document's model: their sends end `documentGone`.
    public func documentGone(chatUp: Bool) {
        if !chatUp {
            model = nil
            refreshLive()   // nothing is drawn: the reply being written goes with its model
        }
        note("the page's document went" + (chatUp ? " (the chat stays up for the next one)" : ""))
    }

    /// The binding is going (its scene went): every message still on its way goes back in the composer (kept for the
    /// next chat in fpDraft.coach, its pick in the folder), whether still being asked or with no answer to rely on; no
    /// toast, no one is looking. One the page took (`.sent`: the model that holds it has not come) goes, words and pick
    /// both (build 62's review, F-S4): the page has it, and the next launch must not offer it to send again.
    public func tearDown() {
        endLive()
        let left = echoes
        echoes = []
        for e in left {
            if e.phase == .sent {
                note("echo \(e.nonce) went with the binding: the page took it")
            } else {
                putBack(e, why: "the chat went", toast: false)
            }
        }
    }

    /// Whether the page's model holds this message: by the id the page answered with (ids carry their boot's tag), or a
    /// message of the owner's with the same photo or words, said at or after the send (a model can come before the
    /// answer, and the next document's ids are new). A photo sent with no words is held by a message of the owner's with a
    /// photo and no words: the page keeps no photo key across a reload, so the next document's message has none, and a
    /// photo-only send whose answer the reload lost went back in the composer although the page had it.
    func holds(_ e: Echo, _ m: CoachModel) -> Bool {
        if let id = e.pageID, m.message(id: id) != nil { return true }
        let floor = e.at.addingTimeInterval(-2)
        return m.messages.contains { msg in
            guard msg.role == .user, msg.seed == nil, let at = msg.at, at >= floor else { return false }
            if let k = e.imageKey, msg.image?.key == k { return true }
            if e.words.isEmpty { return e.imageKey != nil && msg.image != nil && ChatPart.bubbleText(msg).isEmpty }
            return ChatPart.bubbleText(msg) == e.words
        }
    }

    /// Each message on its way against a new model: the page's own replaces it. One with no answer to rely on that a model
    /// of another document, or of its own a while later, does not hold never arrived: back in the composer. One still
    /// being asked waits for its answer (the next document's resync can come before a send made right after a reload is
    /// taken, since intents go in order); one the page took waits for the model that holds it.
    private func settle(_ m: CoachModel) {
        guard !echoes.isEmpty else { return }
        let t = now()
        var keep: [Echo] = []
        var back: [Echo] = []
        for e in echoes {
            if holds(e, m) {
                note("echo \(e.nonce) replaced by the page's message")
            } else if e.phase == .unsure, m.boot != e.unsureOf || t.timeIntervalSince(e.since) >= unsureSettle {
                back.append(e)
            } else {
                keep.append(e)
            }
        }
        echoes = keep
        for e in back { putBack(e, why: "not in the page's model") }
    }

    // MARK: The reply being written (build 63)

    /// A `coachLive` entry the bridge took for this binding's chat: the reply's message entry over the text so far, the
    /// page's `rev` and `boot`. One of another boot than the drawn model's is dropped; within the boot only a newer rev
    /// counts (an older or equal one is stale). Kept, it is drawn while the model names its id (`refreshLive`); while the
    /// owner's Stop holds the row it waits for the page's answer.
    @discardableResult
    public func applyLive(_ message: Message, rev: Int, boot: String) -> LiveVerdict {
        guard let m = model, m.boot == boot else {
            if liveDropped != boot {
                liveDropped = boot
                note("a live reply of another document (not the drawn model's) dropped")
            }
            return .otherBoot
        }
        if let r = liveRev, r.boot == boot, rev <= r.rev {
            note("live rev \(rev) ignored: not newer than live rev \(r.rev)")
            return .stale
        }
        liveRev = (rev, boot)
        if liveFrozen != nil {
            liveWaiting = (message, rev, boot)
            return .frozen
        }
        liveEntry = (message, rev, boot)
        return refreshLive() ? .shown : .hidden
    }

    /// The live reply against a model that was just taken. Another document's model: nothing of the document before is
    /// live, shown or remembered. The turn over (not loading), or the reply landed (a message carries the entry's id):
    /// the entry goes and a freeze with it, while `lastLiveID` stays for the chat's landing. A turn that begins (loading,
    /// under another reply id or none): `lastLiveID` goes, and a freeze of the turn before.
    private func liveFollows(_ m: CoachModel) {
        if liveBoot != m.boot {
            liveBoot = m.boot
            liveEntry = nil
            liveRev = nil
            liveWaiting = nil
            liveFrozen = nil
            live.setFrozen(false)
            live.setLast(nil)
        }
        if !m.loading || liveEntry.map({ m.message(id: $0.message.id) != nil }) == true {
            liveEntry = nil
            liveWaiting = nil
        }
        if let f = liveFrozen, !m.loading || m.liveId != f {
            liveFrozen = nil
            liveWaiting = nil
            live.setFrozen(false)
        }
        if m.loading, let last = live.lastID, m.liveId != last { live.setLast(nil) }
        refreshLive()
    }

    /// What the live row draws now (`live.shown`): the entry, while the model is loading, names the entry's id in
    /// `liveId`, is of its boot and holds no message with that id, and the entry has something to draw (`blank`). Such
    /// an entry with nothing to draw is the page taking the words back (D3's re-issue, an error's retry): `lastLiveID`
    /// goes with them. True when a reply shows.
    @discardableResult
    private func refreshLive() -> Bool {
        guard let m = model, m.loading, let id = m.liveId, let e = liveEntry, e.boot == m.boot, e.message.id == id,
              m.message(id: id) == nil else {
            live.show(nil)
            return false
        }
        guard !Self.blank(e.message) else {
            if live.lastID == id {
                live.setLast(nil)
                note("the reply \(id) being written was taken back (live rev \(e.rev))")
            }
            live.show(nil)
            return false
        }
        if live.lastID != id {
            live.setLast(id)
            note("the reply \(id) is being written (live rev \(e.rev))")
        }
        live.show(e.message)
        return true
    }

    /// A live entry with nothing to draw: the page's retraction, the same id with an empty body (`{k:'md', blocks:[]}`
    /// under the plain COACH eyebrow every reply has, or empty text). A %% reply's head is not one (chatui-1): from its
    /// `%%type: ...` line until its first body line the page's builder gives the coach block its eyebrow and no sections
    /// yet, which is the card that will land, so the row stays, keeps its id and Thinking does not come back. A coach
    /// block is blank only with neither an eyebrow nor a section.
    static func blank(_ m: Message) -> Bool {
        switch m.body {
        case .text(let s): return s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .markdown(let blocks): return blocks.isEmpty
        case .coach(let sections, _): return sections.isEmpty && m.eyebrow == nil
        case .unknown(let u): return u.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// The owner's Stop on a streaming turn: the live row stays as it is from now (entries that come wait), whether or
    /// not it has words yet. The turn's reply id when it froze one, nil when no streaming turn is loading.
    private func freezeLive() -> String? {
        guard let m = model, m.loading, let id = m.liveId else { return nil }
        if liveFrozen != id {
            liveFrozen = id
            liveWaiting = nil
            live.setFrozen(true)
            note("Stop: the reply \(id) being written is frozen until the page answers")
        }
        return id
    }

    /// `coach.stop` was not taken for the turn that froze (refused, failed, never asked): the row goes on from the newest
    /// entry that came meanwhile.
    private func liftFreeze(_ id: String, why: String) {
        guard liveFrozen == id else { return }
        liveFrozen = nil
        live.setFrozen(false)
        if let w = liveWaiting {
            liveWaiting = nil
            liveEntry = w
        }
        note("Stop was not taken (\(why)): the reply \(id) goes on")
        refreshLive()
    }

    /// The binding is going: nothing is live.
    private func endLive() {
        liveEntry = nil
        liveWaiting = nil
        liveFrozen = nil
        live.setFrozen(false)
        live.setLast(nil)
        live.show(nil)
    }

    // MARK: Intents

    /// Every control's intent: Back goes to the host; a message the owner sends is echoed and followed; the page's
    /// drafts are taken here, not by the chat; the rest goes to the page.
    public func handle(_ intent: Intent) {
        switch intent {
        case .coachBack:
            hooks.back()
        case .coachSend(let text, let image, let usePending, let nonce):
            send(intent, words: text, nonce: nonce, image: image, usePending: usePending == true)
        case .coachChip(let text, let nonce):
            send(intent, words: text, nonce: nonce, image: nil, usePending: true)
        case .coachDraftTaken:
            break
        case .coachStop:
            // Stop stops at once (DESIGN section 3): the reply being written freezes where it is, and the page is asked;
            // anything but its ok (`just-sent` in a turn's first half second, `idle`, a page that did not answer) lifts
            // the freeze, and the reply goes on from the newest entry
            let frozen = freezeLive()
            hooks.ask(intent) { [weak self] outcome in
                guard let self, let frozen else { return }
                if case .answered(.done) = outcome { return }
                self.liftFreeze(frozen, why: outcome.word)
            }
        default:
            hooks.ask(intent) { _ in }
        }
    }

    /// The composer's Send (the chat's button and the probe alike): what the composer holds goes to the page once,
    /// echoed at once, and the composer empties. False with nothing to send or a reply in flight.
    @discardableResult
    public func sendComposer(nonce: String = Intent.nonce()) -> Bool {
        guard let m = display, let intent = CoachChatView.sendIntent(text: draft.text, picked: draft.picked, model: m, nonce: nonce) else {
            return false
        }
        handle(intent)
        draft.text = ""
        draft.picked = nil
        return true
    }

    private func send(_ intent: Intent, words: String, nonce: String, image: CoachImage?, usePending: Bool) {
        guard let m = model else {
            hooks.ask(intent) { _ in }
            return
        }
        var key: String?
        var picked: PickedPhoto?
        if let image {
            key = "n:" + nonce
            picked = draft.picked
            if let p = picked { remember(key!, p.preview) } else if let data = Data(base64Encoded: image.data), let ui = UIImage(data: data) { remember(key!, ui) }
        } else if usePending, let k = m.composer.image?.key {
            key = k
        }
        let t = now()
        let e = Echo(nonce: nonce, words: words.trimmingCharacters(in: .whitespacesAndNewlines), imageKey: key, at: t, since: t, picked: picked)
        echoes.append(e)
        note("echo \(nonce) shown")
        hooks.ask(intent) { [weak self] outcome in self?.answered(nonce, outcome) }
    }

    private func answered(_ nonce: String, _ outcome: PageLink.Outcome) {
        guard let i = echoes.firstIndex(where: { $0.nonce == nonce }) else { return }
        var e = echoes[i]
        e.since = now()
        switch outcome {
        case .answered(.done(let reply)):
            if reply.value["duplicate"]?.bool == true {
                echoes.remove(at: i)
                note("echo \(nonce): the page had it already")
                return
            }
            e.pageID = reply.value["id"]?.string
            e.phase = .sent
            if let m = model, holds(e, m) {
                echoes.remove(at: i)
                note("echo \(nonce) replaced by the page's message")
                return
            }
            echoes[i] = e
            note("echo \(nonce) taken by the page as \(e.pageID ?? "a message with no id")")
            later(sentGrace) { $0.expire(nonce, .sent) }
        case .answered(.refused(let why)):
            echoes.remove(at: i)
            putBack(e, why: why)
        case .answered(.failed), .documentGone:
            e.phase = .unsure
            e.unsureOf = model?.boot
            echoes[i] = e
            note("echo \(nonce): \(outcome.word), the page's next model decides")
            later(unsureGrace) { $0.expire(nonce, .unsure) }
        case .notLinked:
            echoes.remove(at: i)
            putBack(e, why: "no page linked")
        }
    }

    /// A message still waiting after its grace: one the page took goes without its model (the page let it go); one with
    /// no answer to rely on goes back in the composer.
    private func expire(_ nonce: String, _ phase: Echo.Phase) {
        guard let i = echoes.firstIndex(where: { $0.nonce == nonce }), echoes[i].phase == phase else { return }
        let e = echoes.remove(at: i)
        if phase == .sent {
            note("echo \(nonce) went: no model held it \(Int(sentGrace)) s after the page took it")
        } else {
            putBack(e, why: "no word from the page")
        }
    }

    /// A message that never reached the page: its words go back in the composer, in front of anything typed since, and
    /// its photo too; the owner is told. Never resent.
    private func putBack(_ e: Echo, why: String, toast: Bool = true) {
        draft.text = Self.mergeDraft(e.words, into: draft.text)
        if let p = e.picked, draft.picked == nil { draft.picked = p }
        restored.append(e.words)
        note("echo \(e.nonce) back in the composer (\(why))")
        if toast {
            let t = ToastRequest(text: why == "busy" ? Self.busy : Self.notSent, style: "err", undo: nil)
            toasts.append(t.text)
            hooks.toast(t)
        }
    }

    // MARK: The page's draft and photo

    /// The page's draft goes in the composer once per nonce, as the web composer fills from `coachPrefill`: the owner
    /// asked for it (Build day's question, a shared photo's comment, words the page held for the native chat after a
    /// hand-over). It goes in by `mergeDraft`, never replacing: the native composer outlives launches, so the web's
    /// replace would drop words typed days ago, and words the page hands back land once, in front of anything typed
    /// since (contract 4.2). The page hears `coach.draftTaken`.
    private func takePageDraft(_ m: CoachModel) {
        guard let d = m.composer.draft, !draftsTaken.contains(d.nonce) else { return }
        draftsTaken.append(d.nonce)
        if draftsTaken.count > 20 { draftsTaken.removeFirst(draftsTaken.count - 20) }
        draft.text = Self.mergeDraft(d.text, into: draft.text)
        note("the page's draft \(d.nonce) is in the composer")
        hooks.ask(.coachDraftTaken(nonce: d.nonce)) { _ in }
    }

    /// The one draft-merge rule (contract 4.2; the shared vectors `Tests/FPCoreTests/Fixtures/draft/putback.json`, which
    /// the page's `screens.off {screen:'coach', draft}` handler follows too). The words, trimmed, go into the composer:
    /// words empty after trimming leave it as it is; a composer empty after trimming becomes the words; one that already
    /// holds them verbatim is left as it is; any other becomes the words, a new line, then the composer as it was.
    /// "Verbatim" is a UTF-16 match (`NSString` `.literal`, the page's `indexOf`), not `String.contains`, which matches
    /// graphemes and canonical equivalents and so disagrees with the page on emoji modifiers and accent forms.
    static func mergeDraft(_ words: String, into composer: String) -> String {
        let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
        if w.isEmpty { return composer }
        if composer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return w }
        if (composer as NSString).range(of: w, options: .literal).location != NSNotFound { return composer }
        return w + "\n" + composer
    }

    // MARK: The hand-over (contract 4.2)

    /// The composer's words for `screens.off {screen:'coach', draft}` when the shell takes the native chat away: trimmed,
    /// nil when there are none. A picked photo is not handed over: it stays with the native chat (kept in the composer's
    /// folder for the next one, build 62). Nothing changes here; `handedOver` decides once the page has answered.
    public func handOverDraft() -> String? {
        let w = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        note(w.isEmpty ? "hand-over: nothing in the composer" : "hand-over: the composer's words offered to the page")
        return w.isEmpty ? nil : w
    }

    /// The page's answer to the hand-over. `taken` (the answer said `took`, which a page says only once it holds the
    /// words durably, `kt_coach_handover`) and the composer still holding those words: the composer empties and
    /// `fpDraft.coach` goes. Otherwise nothing changes, so the words come back in the next native chat: an older page,
    /// a failed write or an error loses nothing and shows nothing twice. The events never hold the words.
    public func handedOver(_ words: String, taken: Bool) {
        guard taken else {
            note("hand-over: not taken, the words stay in the native composer")
            return
        }
        let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !w.isEmpty else {
            note("hand-over: taken, with no words; the composer stays as it is")
            return
        }
        guard draft.text.trimmingCharacters(in: .whitespacesAndNewlines).utf16.elementsEqual(w.utf16) else {
            note("hand-over: taken, but the composer changed since; it stays as it is")
            return
        }
        draft.text = ""
        note("hand-over: taken by the page; the composer is empty")
    }

    /// The page's pending photo (a shared image), fetched once by its key (one the page would not give, or that is no
    /// image, is not asked for again: the chat says Photo).
    private func fetchPendingPhoto(_ m: CoachModel) {
        guard let key = m.composer.image?.key, images[key] == nil, !fetching.contains(key), !noImage.contains(key) else { return }
        fetching.insert(key)
        hooks.ask(.coachImage(key: key)) { [weak self] outcome in
            guard let self else { return }
            self.fetching.remove(key)
            guard case .answered(.done(let r)) = outcome, let b64 = r.value["data"]?.string, let data = Data(base64Encoded: b64),
                  let ui = UIImage(data: data) else {
                if case .answered(.failed) = outcome {} else { self.noImage.insert(key) }   // a broken bridge may answer next time
                self.note("the page's photo \(key) did not come (\(outcome.word))")
                return
            }
            self.remember(key, ui)
        }
    }

    private func remember(_ key: String, _ image: UIImage) {
        images[key] = image
        imageKeys.removeAll { $0 == key }
        imageKeys.append(key)
        while imageKeys.count > 12 { images[imageKeys.removeFirst()] = nil }
    }

    // MARK: Helpers

    private func later(_ seconds: TimeInterval, _ body: @escaping (CoachStore) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                body(self)
            }
        }
    }

    private func note(_ line: String) {
        events.append(line)
        if events.count > 80 { events.removeFirst(events.count - 80) }
        Self.log.info("coach: \(line, privacy: .public)")
    }

    /// What the probe reports.
    public func describe() -> [String: Any] {
        var out: [String: Any] = [
            "rev": model?.rev ?? NSNull(), "boot": model?.boot ?? NSNull(),
            "echoes": echoes.map { ["nonce": $0.nonce, "words": $0.words, "phase": $0.phase.rawValue, "pageID": $0.pageID ?? NSNull()] as [String: Any] },
            "draft": draft.text, "picked": draft.picked != nil, "restored": restored, "draftsTaken": draftsTaken,
            "toasts": toasts, "images": imageKeys, "events": Array(events.suffix(40)),
        ]
        if let d = display {
            out["tail"] = d.messages.suffix(4).map { m -> [String: Any] in
                var o: [String: Any] = ["id": m.id, "role": m.role == .user ? "user" : "assistant", "text": String(m.body.plainText.prefix(120)),
                                        "pills": m.pills.map(\.label)]
                if let l = m.ledger {
                    o["ledger"] = ["head": l.head, "rows": l.rows.map { [$0.label, $0.value] }, "canUndo": l.canUndo,
                                   "actions": l.actions.map(\.label), "note": l.note ?? NSNull()] as [String: Any]
                }
                return o
            }
            out["loading"] = d.loading
            out["running"] = d.running.map(\.label)
        }
        #if DEBUG
        out["live"] = describeLive()
        #endif
        return out
    }

    #if DEBUG
    /// The reply being written, for the probe (Debug builds only; tests/tools/release-strings.sh names this member):
    /// `id` of the live reply the chat draws (null for none) and its `chars` (the text's length, never the text), the
    /// model's `liveId` (a streaming turn is loading), the newest live `rev` taken, `frozen` (the owner's Stop holds the
    /// row), `lastLiveID`, and where the chat's scroll view stands as it last measured it: `markY` (the top of the 12 pt
    /// mark over the reply that is, or was, being written, from the conversation's top edge), `endGap` (how far the
    /// conversation's end is below its bottom edge) and `height` (the conversation's).
    func describeLive() -> [String: Any] {
        let s = live.scroll
        return [
            "id": live.shown?.id ?? NSNull(), "chars": live.shown.map { $0.body.plainText.utf16.count } ?? 0,
            "liveId": model?.liveId ?? NSNull(), "rev": liveRev?.rev ?? NSNull(), "frozen": liveFrozen != nil,
            "lastLiveID": live.lastID ?? NSNull(), "markY": s?.mark.map { Double($0) } ?? NSNull(),
            "endGap": s.flatMap { m in m.end.flatMap { e in m.viewport.map { Double(e - $0) } } } ?? NSNull(),
            "height": s?.height.map { Double($0) } ?? NSNull(),
        ]
    }
    #endif
}
#endif
