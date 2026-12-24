import Foundation

/// The replicated form of a library's list of boards and folders. Joining copies in any order, any number
/// of times, gives the same result.
struct SyncCatalog: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable {
        var folder: CollaborationRegister<UUID?>?
        var favorite: CollaborationRegister<Bool>?
        var tags: CollaborationRegister<[String]?>?
        var lock: CollaborationRegister<Bool>?
        /// Counts changes to what is on the board. A deletion says which of them it knew of, so one made
        /// without knowing of an edit elsewhere does not hold.
        var edits = SyncVector()
        var deletions = SyncVector()
        var purges = SyncVector()
        var deleted: Date?
        var modified = Date.distantPast

        /// In Recently Deleted.
        var isDeleted: Bool { !deletions.isEmpty && deletions.covers(edits) }
        /// Deleted for good.
        var isPurged: Bool { !purges.isEmpty && purges.covers(edits) }

        mutating func join(_ other: Self) {
            CollaborationRegister.join(&folder, other.folder)
            CollaborationRegister.join(&favorite, other.favorite)
            CollaborationRegister.join(&tags, other.tags)
            CollaborationRegister.join(&lock, other.lock)
            edits.join(other.edits)
            deletions.join(other.deletions)
            purges.join(other.purges)
            deleted = [deleted, other.deleted].compactMap(\.self).max()
            modified = max(modified, other.modified)
        }
    }

    private var clock = 0
    @KeyedByID private(set) var boards: [UUID: Entry] = [:]
    private var folders = CollaborationList<UUID, Folder>()

    var isSound: Bool {
        SyncVector.counts.contains(clock) && folders.cells.values.allSatisfy(CollaborationCheck.isSound)
            && boards.values.allSatisfy { $0.edits.isSound && $0.deletions.isSound && $0.purges.isSound }
    }

    mutating func join(_ other: Self) {
        clock = max(clock, other.clock)
        for (id, entry) in other.boards { boards[id, default: Entry()].join(entry) }
        folders.join(other.folders)
    }

    /// Notes that `device` has changed what is on a board.
    mutating func noteEdit(of board: UUID, by device: UUID) { boards[board, default: Entry()].edits.bump(device) }

    func isLive(_ board: UUID) -> Bool { boards[board].map { !$0.isDeleted && !$0.isPurged } ?? false }

    /// Notes that `device` holds on to a board as it is, so that no deletion made without knowing of this holds.
    mutating func keep(_ board: UUID, by device: UUID) {
        var entry = boards[board] ?? Entry()
        let wasDeleted = entry.isDeleted
        entry.edits.bump(device)
        // Recently Deleted is where it stays.
        if wasDeleted { entry.deletions.join(entry.edits) }
        boards[board] = entry
    }

    /// Puts boards that were deleted for good elsewhere in Recently Deleted instead. For those encrypted here, because
    /// whoever deleted a copy cannot have seen what has been written since.
    mutating func spare(_ encrypted: Set<UUID>, by device: UUID, at date: Date) {
        for id in encrypted {
            guard var entry = boards[id], entry.isPurged else { continue }
            entry.edits.bump(device)
            entry.deletions.join(entry.edits)
            // The time it is kept starts now.
            entry.deleted = date
            boards[id] = entry
        }
    }

    /// Without what a lock hides on the device itself.
    func hidingDetails(of locked: Set<UUID>) -> Self {
        var result = self
        for id in locked { result.boards[id]?.tags = nil }
        return result
    }

    // MARK: This device's changes

    /// Writes down how the library differs from what this catalog says.
    /// `locks` holds the boards known at the last sync, and whether they were locked then.
    /// `gone` holds those of them that have been deleted for good since.
    mutating func record(_ index: Library.Index, locks: [UUID: Bool], gone: Set<UUID>, by device: UUID) {
        let stamp = CollaborationStamp(clock: clock + 1, peer: device)
        let before = self
        let known = orderedFolders
        _ = folders.record(from: known.map { ($0.id, $0) }, to: index.folders.map { ($0.id, $0) }, at: stamp)
        for info in index.boards {
            var entry = boards[info.id] ?? Entry()
            if entry.edits.isEmpty { entry.edits.bump(device) }
            Self.write(info.folder, over: folder(of: entry, among: known), to: &entry.folder, at: stamp)
            Self.write(info.favorite, over: entry.favorite?.value ?? false, to: &entry.favorite, at: stamp)
            Self.write(info.tags, over: entry.tags.flatMap(\.value), to: &entry.tags, at: stamp)
            let wasLocked = locks[info.id] ?? entry.lock?.value ?? false
            Self.write(info.locked ?? false, over: wasLocked, to: &entry.lock, at: stamp)
            if let date = info.deleted, !entry.isDeleted {
                entry.deletions.join(entry.edits)
                entry.deleted = max(entry.deleted ?? date, date)
            } else if info.deleted == nil, entry.isDeleted {
                // Taking a board out of Recently Deleted counts as an edit no deletion has seen.
                entry.edits.bump(device)
            }
            entry.modified = max(entry.modified, info.modified)
            boards[info.id] = entry
        }
        for id in gone {
            guard let edits = boards[id]?.edits else { continue }
            boards[id]?.deletions.join(edits)
            boards[id]?.purges.join(edits)
        }
        if self != before { clock += 1 }
    }

    private static func write<Value>(
        _ value: Value, over old: Value, to register: inout CollaborationRegister<Value>?, at stamp: CollaborationStamp
    ) {
        if value != old { register = CollaborationRegister(stamp: stamp, value: value) }
    }

    // MARK: Everybody's changes

    /// Makes the library what this catalog says, returning the boards that are to be deleted for good.
    /// `mine` is the catalog before the other devices' were joined to it. Boards in `held` are being worked on.
    func apply(to index: inout Library.Index, after mine: Self, held: Set<UUID>) -> [UUID] {
        index.folders = orderedFolders
        var purged: [UUID] = []
        for i in index.boards.indices {
            let id = index.boards[i].id
            guard let entry = boards[id] else { continue }
            if entry.isPurged, !held.contains(id) { purged.append(id) }
            index.boards[i] = info(for: id, updating: index.boards[i])
            // Locking a board locks it everywhere. Unlocking takes its owner, on each device.
            if entry.lock?.value == true, entry.lock?.stamp != mine.boards[id]?.lock?.stamp {
                index.boards[i].locked = true
            }
        }
        index.boards.removeAll { purged.contains($0.id) }
        return purged
    }

    /// The library's entry for a board arriving from another device.
    func info(for id: UUID, titled title: String) -> BoardInfo {
        var info = BoardInfo(id: id, title: title, favorite: false, modified: .distantPast)
        info.locked = boards[id]?.lock?.value == true ? true : nil
        return self.info(for: id, updating: info)
    }

    private func info(for id: UUID, updating old: BoardInfo) -> BoardInfo {
        guard let entry = boards[id] else { return old }
        var info = old
        info.folder = folder(of: entry, among: orderedFolders)
        info.favorite = entry.favorite?.value ?? false
        info.tags = entry.tags.flatMap(\.value)
        info.modified = max(info.modified, entry.modified)
        info.deleted = entry.isDeleted ? entry.deleted ?? info.modified : nil
        return info
    }

    /// `nil` once the folder has been deleted.
    private func folder(of entry: Entry, among folders: [Folder]) -> UUID? {
        folders.first { $0.id == entry.folder?.value }?.id
    }

    /// The folders, without parents that are gone or that lead round in a circle.
    private var orderedFolders: [Folder] {
        var result = folders.ordered.map(\.value)
        for i in result.indices {
            var above: Set<UUID> = [result[i].id]
            var next = result[i].parent
            while let id = next, let parent = result.first(where: { $0.id == id }), above.insert(id).inserted {
                next = parent.parent
            }
            if next != nil { result[i].parent = nil }
        }
        return result
    }
}
