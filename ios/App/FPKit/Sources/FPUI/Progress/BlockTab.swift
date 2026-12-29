#if os(iOS)
import Foundation
import FPCore

/// One of the tabs drawn from blocks: Progress (build 66), the Log (build 67). `ProgressStore`, `BlockTabHost`, the stack
/// and the deck serve either; what differs between the two for them is this value.
struct BlockTab: Sendable {
    /// The tab, its piece and its crash markers, and the first word of its lines in the log.
    let id: String
    /// What it asks the page.
    let snapshot: Intent
    let read: @Sendable (_ what: String, _ key: String) -> Intent
    let act: @Sendable (_ id: String, _ value: String?) -> Intent
    let open: @Sendable (_ id: String, _ args: [String: String]?) -> Intent
    let share: @Sendable (_ what: String, _ key: String) -> Intent
    /// Where the glass is, for the tab whose main screen is several.
    var at: (@Sendable (_ place: String, _ day: String?, _ path: [String]?, _ form: String?) -> Intent)?

    static let progress = BlockTab(id: "progress", snapshot: .progressSnapshot, read: { .progressRead(what: $0, key: $1) },
                                   act: { .progressAct(id: $0, value: $1) }, open: { .progressOpen(id: $0, args: $1) },
                                   share: { .progressShare(what: $0, key: $1) })
    static let log = BlockTab(id: "log", snapshot: .logSnapshot, read: { .logRead(what: $0, key: $1, fields: nil, text: nil) },
                              act: { .logAct(id: $0, value: $1) }, open: { .logOpen(id: $0, args: $1) },
                              share: { .logShare(what: $0, key: $1) }, at: { .logAt(place: $0, day: $1, path: $2, form: $3) })
}

/// What the store and the screens read of such a tab's model.
protocol BlockTabModel: NativeTabModel {
    static var tab: BlockTab { get }
    var today: ProgressDay? { get }
    /// Rises whenever something the page's figures come from has changed.
    var logs: Int { get }
    /// The first screen: its title, the word beside it, its blocks.
    var title: String { get }
    var pill: ProgressPill? { get }
    var blocks: [ProgressBlock] { get }
    var picture: ProgressModel.Picture? { get }
    /// The pages the page asks for.
    var pageRoute: ProgressModel.Route? { get }
    var skipped: [String] { get }
}

extension BlockTabModel {
    var leftOut: Int { skipped.count }
}

extension ProgressModel: BlockTabModel {
    static var tab: BlockTab { .progress }
    var pageRoute: Route? { route }
}

/// The Log's first screen is the page its first place opens on; from there on the store knows which is on the glass.
extension LogModel: BlockTabModel {
    static var tab: BlockTab { .log }
    private var page: ProgressPage { places[0].page(places[0].first) ?? places[0].pages[0] }
    var title: String { page.title }
    var pill: ProgressPill? { nil }
    var blocks: [ProgressBlock] { page.blocks }
    var pageRoute: ProgressModel.Route? { route.map { ProgressModel.Route(path: $0.path, at: $0.at, n: $0.n) } }
}
#endif
