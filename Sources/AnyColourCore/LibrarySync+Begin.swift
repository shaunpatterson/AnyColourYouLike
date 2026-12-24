import Foundation

/// What is in a folder before anything is synced with it.
public struct SyncSurvey: Equatable, Sendable {
    /// Boards other devices have put there.
    public var boards = 0
    /// How many of them are on this device as well.
    public var alreadyHere = 0
    /// Whether everything there could be read. If not, there may be more boards.
    public var isWhole = true

    public init(boards: Int = 0, alreadyHere: Int = 0, isWhole: Bool = true) {
        (self.boards, self.alreadyHere, self.isWhole) = (boards, alreadyHere, isWhole)
    }
}

/// Turning sync on, which only ever adds.
///
/// While it is off, everybody goes on working without the others. A deletion from that time says nothing about the
/// copy on the other side, so none holds: whoever still has a board keeps it, and passes it on. Once a device is in
/// step again, deleting works as it always does.
extension LibrarySync {
    /// Call before the first sync with a folder somebody has just chosen, while no sync is running.
    public func begin() async throws {
        let boards = await library.index.boards
        for info in boards { state.catalog.keep(info.id, by: state.device) }
        // Deleted for good here since the last sync. Forgotten, or the others would be told to do the same.
        let gone = Set(state.boards.keys).subtracting(boards.map(\.id)).filter { !isHere($0) }
        for id in gone {
            state.boards[id] = nil
            try? FileManager.default.removeItem(at: replicaURL(id))
        }
        state.isBeginning = true
        try saveState()
    }

    /// Looks at a folder without changing anything in it, or here.
    public func survey(_ chosen: URL) async throws -> SyncSurvey {
        try await alone {
            let folder = try SyncFolder(in: chosen)
            var (others, isWhole) = try await indexes(in: folder)
            // Its own files too, if another device has gone on under this one's name.
            if let twin = try await twin(in: folder) { others.append(Other(device: state.device, index: twin)) }
            let there = Self.boards(offeredBy: others.map(\.index), knowing: state.catalog)
            let here = await library.boards().filter { there.contains($0.id) }
            return SyncSurvey(boards: there.count, alreadyHere: here.count, isWhole: isWhole)
        }
    }

    func isHere(_ id: UUID) -> Bool { FileManager.default.fileExists(atPath: library.packageURL(for: id).path) }

    /// Boards that are in the folder, and not in anybody's Recently Deleted.
    static func boards(offeredBy indexes: [SyncIndex], knowing known: SyncCatalog) -> Set<UUID> {
        var catalog = known
        for index in indexes { catalog.join(index.catalog) }
        return Set(indexes.flatMap(\.boards.keys)).filter(catalog.isLive)
    }
}
