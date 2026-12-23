#if os(iOS)
import Foundation
import UniformTypeIdentifiers

/// A backup file picked with the iPhone's file picker, read as text for the page to check, ask about and restore. It is
/// the owner's whole history: it goes into `settings.restore` and nowhere else.
enum SettingsImport {
    /// What came of reading a file.
    enum Read: Equatable, Sendable {
        case text(String)
        case tooLarge
        /// Not UTF-8 text, or not to be read at all.
        case unreadable
        /// The copy is not there any more. iOS clears a picked copy away a minute after its pick, by its path, and the next
        /// pick of a file of that name has the same one: a backup picked twice about a minute apart. Picked again it reads.
        case gone
    }

    static let types: [UTType] = [.json]
    static let limit = 20 * 1_048_576
    static let tooLarge = "Import failed \u{2014} the file is over 20 MB"
    static let invalid = "Import failed \u{2014} invalid file"
    static let gone = "Import failed \u{2014} try again"

    /// The file's text (never on the main thread: it may be megabytes). The picker hands over a copy in the app's
    /// temporary folder, which goes again here; a file anywhere else stays.
    @Sendable static func read(_ url: URL) -> Read {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
            let temporary = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path
            if url.resolvingSymlinksInPath().path.hasPrefix(temporary) { try? FileManager.default.removeItem(at: url) }
        }
        guard FileManager.default.fileExists(atPath: url.path) else { return .gone }
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return .unreadable }
        guard size <= limit else { return .tooLarge }
        guard var data = try? Data(contentsOf: url) else {
            return FileManager.default.fileExists(atPath: url.path) ? .unreadable : .gone
        }
        // the mark some editors put in front of UTF-8 text is no part of it (the page's own reader drops it too)
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { data = data.dropFirst(3) }
        guard let text = String(data: data, encoding: .utf8) else { return .unreadable }
        return .text(text)
    }
}
#endif
