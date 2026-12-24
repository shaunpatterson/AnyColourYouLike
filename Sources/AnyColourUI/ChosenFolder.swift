import AnyColourCore
import Foundation

/// A folder a person chose, remembered with permission to use it again after a relaunch.
struct ChosenFolder: Codable, Equatable, Sendable {
    private var bookmark: Data
    private(set) var name: String
    /// When it was last synced with or backed up to.
    var lastUse: Date?

    private enum CodingKeys: String, CodingKey {
        case bookmark, name
        // Older versions only had a folder to sync with.
        case lastUse = "lastSync"
    }

    /// `url` comes from the system's folder picker, or from an earlier choice.
    init(_ url: URL, lastUse: Date?) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
            // Only a sandboxed app can, or needs to, keep the permission in the bookmark.
            let options: URL.BookmarkCreationOptions = .withSecurityScope
            bookmark = try (try? url.bookmarkData(options: options)) ?? url.bookmarkData()
        #else
            bookmark = try url.bookmarkData()
        #endif
        (name, self.lastUse) = (url.lastPathComponent, lastUse)
    }

    /// Where the folder is now, and whether the bookmark should be made afresh. Not on the main actor: a
    /// folder on a server can take a while to answer.
    @concurrent
    func resolve() async throws -> (url: URL, isStale: Bool) {
        var isStale = false
        #if os(macOS)
            let scoped = try? URL(
                resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutUI],
                bookmarkDataIsStale: &isStale)
            if let scoped { return (scoped, isStale) }
        #endif
        do {
            let url = try URL(resolvingBookmarkData: bookmark, options: .withoutUI, bookmarkDataIsStale: &isStale)
            return (url, isStale)
        } catch {
            throw WriteError.unavailable
        }
    }
}
