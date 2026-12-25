import AnyColourCore
import Foundation

/// A folder a person chose, remembered with permission to use it again after a relaunch.
struct ChosenFolder: Codable, Equatable, Sendable {
    private var bookmark: Data
    private(set) var name: String
    /// Where it was when it was chosen. That alone gives no permission to use it.
    private var path: String?
    private(set) var place = FolderPlace.unknown
    /// When there was last a whole copy of the library in it.
    var lastUse: Date?
    /// Which boards that copy has.
    var boards: Set<UUID>?
    /// Why it could not be used since.
    var trouble: CopyTrouble?

    private enum CodingKeys: String, CodingKey {
        case bookmark, name, path, place, boards, trouble
        // Older versions only had a folder to sync with.
        case lastUse = "lastSync"
    }

    /// `url` comes from the system's folder picker, or from an earlier choice.
    init(_ url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
            // Only a sandboxed app can, or needs to, keep the permission in the bookmark.
            let options: URL.BookmarkCreationOptions = .withSecurityScope
            bookmark = try (try? url.bookmarkData(options: options)) ?? url.bookmarkData()
        #else
            bookmark = try url.bookmarkData()
        #endif
        (name, path, place) = (url.lastPathComponent, url.standardizedFileURL.path, FolderPlace(of: url))
    }

    /// Without the folder itself nothing can be done. The rest can be found out again.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        bookmark = try values.decode(Data.self, forKey: .bookmark)
        name = try values.decode(String.self, forKey: .name)
        path = try? values.decodeIfPresent(String.self, forKey: .path)
        place = (try? values.decodeIfPresent(FolderPlace.self, forKey: .place)) ?? .unknown
        lastUse = try? values.decodeIfPresent(Date.self, forKey: .lastUse)
        boards = try? values.decodeIfPresent(Set<UUID>.self, forKey: .boards)
        trouble = try? values.decodeIfPresent(CopyTrouble.self, forKey: .trouble)
    }

    /// The same folder with a fresh bookmark, or another one. What is known of the copies stays if it is the same.
    func chosenAgain(at url: URL) throws -> Self {
        var next = try Self(url)
        if next.path == path { (next.lastUse, next.boards) = (lastUse, boards) }
        return next
    }

    func isSame(as other: Self) -> Bool { path != nil && path == other.path }

    /// Uses the folder while there is permission to. `moved` is given a fresh bookmark when this one is out of date.
    @MainActor
    func use<T>(_ body: (URL) async throws -> T, moved: (Self) -> Void) async throws -> T {
        let (url, isStale) = try await resolve()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if isStale, let fresh = try? chosenAgain(at: url) { moved(fresh) }
        return try await body(url)
    }

    func copy(waiting: Int) -> CopyFacts.Copy {
        CopyFacts.Copy(
            folder: name, place: place, last: lastUse, trouble: trouble, boards: boards, waiting: waiting)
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
