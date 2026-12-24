import AnyColourCore
import Foundation

/// The folder a person chose to sync with, remembered with permission to use it again after a relaunch.
struct SyncFolderChoice: Codable, Equatable, Sendable {
    private var bookmark: Data
    private(set) var name: String
    var lastSync: Date?

    /// `url` comes from the system's folder picker, or from an earlier choice.
    init(_ url: URL, lastSync: Date?) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
            // Only a sandboxed app can, or needs to, keep the permission in the bookmark.
            let options: URL.BookmarkCreationOptions = .withSecurityScope
            bookmark = try (try? url.bookmarkData(options: options)) ?? url.bookmarkData()
        #else
            bookmark = try url.bookmarkData()
        #endif
        (name, self.lastSync) = (url.lastPathComponent, lastSync)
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
            throw SyncError.folderUnavailable
        }
    }
}
