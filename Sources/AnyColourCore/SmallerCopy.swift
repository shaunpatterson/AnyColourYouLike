import Foundation

/// Kept with a picture or video that was made smaller. Two devices may change an item without knowing of each other,
/// and then this tells what somebody did to it from what only saved space.
public struct SmallerCopy: Codable, Equatable, Sendable {
    /// The file that took the place of `original`. The item may have been given another since.
    var asset: String
    var original: String

    /// Whether the difference is that `value` is the smaller copy, and `other` still has the original.
    static func isOnlyThat<Value>(_ value: Value?, of other: Value) -> Bool {
        guard let item = value as? CollaborationItem, let rival = other as? CollaborationItem,
            let made = item.meta.smaller
        else { return false }
        return made.asset == item.content.asset && made.original == rival.content.asset
    }
}

extension Item.Content {
    /// The file it is kept in, if it has one of its own.
    var asset: String? {
        get {
            switch self {
            case .picture(let picture): picture.asset
            case .file(let card): card.asset
            default: nil
            }
        }
        set {
            guard let newValue else { return }
            switch self {
            case .picture(var picture):
                picture.asset = newValue
                self = .picture(picture)
            case .file(var card):
                card.asset = newValue
                self = .file(card)
            default: break
            }
        }
    }
}

/// How making a board smaller went.
public struct SmallerOutcome: Sendable {
    /// Bytes the board takes less than before. Less than nothing if something else was saved meanwhile.
    public let freed: Int
    /// Why it stopped early, which leaves the board whole and what was done so far in place.
    public let stopped: (any Error)?
}

public extension Library {
    struct InUse: LocalizedError {
        public var errorDescription: String? { "This board is being used by something else. Try again in a moment." }
    }

    /// Makes a board smaller that nobody has open: whoever opens it meanwhile waits. `hold` it first.
    ///
    /// The versions from before `cutoff` go first. Then `make` is asked for a smaller copy of one of `files` after
    /// another, or for `nil` to leave it as it is. Each takes its place on its own: the new file is written, then the
    /// list of what is on the board, and only then the old one goes. So the board opens whenever this is cut short, it
    /// never takes more than before but for one file, and there has to be room for no more than that.
    func makeSmaller(
        _ id: UUID, _ files: [StoredFile], removingBefore cutoff: Date?,
        make: @Sendable (StoredFile) async throws -> Data?
    ) async throws -> SmallerOutcome {
        guard held[id] == 1, replacing[id] == nil, reserved[id] == nil else { throw InUse() }
        reserved[id] = []
        defer { for waiting in reserved.removeValue(forKey: id) ?? [] { waiting.resume() } }
        let store = store(for: id)
        let before = try await store.size
        var stopped: (any Error)?
        do {
            // Closing the board may have taken a while, and versions that are gone cannot be had back.
            try Task.checkCancellation()
            try await store.removeVersions(before: cutoff ?? .distantPast, watcher)
            let needed = await store.neededByVersions()
            for file in files where needed.map({ !$0.contains(file.location) }) ?? false {
                try Task.checkCancellation()
                guard let data = try await make(file), EnoughDetail.isWorthwhile(data.count, insteadOf: file.bytes)
                else { continue }
                try Task.checkCancellation()
                try await store.exchange(file.asset, for: data, watcher)
            }
        } catch {
            // What was cancelled may have its own words for it.
            stopped = Task.isCancelled ? CancellationError() : error
        }
        return SmallerOutcome(freed: before - (try await store.size), stopped: stopped)
    }
}

extension BoardStore {
    /// All versions, whether or not they can be read.
    func keptVersions() throws -> [KeptVersion] {
        try versionPaths().map { path in
            let url = try files.url(path)
            // Every file has a size, and only this class gives it without a cast that could fail.
            // swiftlint:disable:next legacy_objc_type
            let file = try FileManager.default.attributesOfItem(atPath: url.path) as NSDictionary
            let info = try? JSONDecoder().decode(Header.self, from: files.read(path)).info
            let needs = try? Set(Self.objects(usedBy: manifest(ofVersionAt: path)).map(files.location))
            return KeptVersion(
                path: path, date: info?.date ?? file.fileModificationDate() ?? .distantPast, label: info?.label,
                bytes: Int(file.fileSize()), needs: needs)
        }
    }

    /// Where the files are that versions need; `nil` when one of them cannot say.
    func neededByVersions() -> Set<String>? {
        guard let versions = try? keptVersions(), versions.allSatisfy({ $0.needs != nil }) else { return nil }
        return versions.reduce(into: Set()) { $0.formUnion($1.needs ?? []) }
    }

    /// Removes versions, and then the files that only they needed.
    func removeVersions(before cutoff: Date, _ watcher: Watcher) throws {
        newestVersionDate = nil
        for version in try keptVersions() where version.date < cutoff {
            try files.remove(version.path)
            watcher(.deletedOld)
        }
        // A version that cannot be read may need any of them, so then they stay.
        try? deleteUnused()
        watcher(.deletedOld)
    }

    /// Puts `data` in the place of a picture or video, wherever it is on the board on disk, and deletes the old file.
    func exchange(_ asset: String, for data: Data, _ watcher: Watcher) throws {
        var manifest = try readManifest()
        let copy = SmallerCopy(asset: Self.hash(data), original: asset)
        let places = manifest.items.indices.filter { manifest.items[$0].content?.asset == asset }
        if places.isEmpty { return }
        for i in places {
            manifest.items[i].content?.asset = copy.asset
            manifest.items[i].meta = manifest.items[i].meta ?? ItemMeta()
            manifest.items[i].meta?.smaller = copy
        }
        _ = try addAsset(data)
        // The original is about to go, so make sure this can take its place.
        guard try self.asset(copy.asset) == data else { throw WriteError.unreliable }
        watcher(.wroteFile)
        try write(manifest)
        watcher(.listed)
        try files.remove(Self.assetPath(asset))
        watcher(.deletedOld)
    }

    /// Puts a picture or file where the parts of the system can read it that need a file.
    package func copyAsset(_ name: String, to url: URL) throws {
        let data = try asset(name)
        // A copy of a file on the same disk takes no room.
        if key == nil {
            try FileManager.default.copyItem(at: files.url(Self.assetPath(name)), to: url)
        } else {
            try data.write(to: url, options: .atomic)
        }
    }
}
