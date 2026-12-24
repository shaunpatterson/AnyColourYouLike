import Foundation

/// Putting this device's side in the shared folder.
extension LibrarySync {
    typealias Listing = [String: SyncFolder.Entry]

    /// `others` is what the other devices have there, as far as it could be read.
    func publish(to folder: SyncFolder, others: [SyncIndex], isComplete: Bool) async throws {
        let mine = try await folder.list("\(Self.devices)/\(state.device.uuidString)")
        let present = try await folder.list(Self.assets)
        var copies: [UUID: SyncCopy] = [:]
        var locked: Set<UUID> = []
        for info in await library.index.boards {
            if info.locked == true {
                locked.insert(info.id)
            } else if let record = state.boards[info.id] {
                guard record.isSendable else {
                    note("“\(info.title)” is too large to sync.")
                    continue
                }
                if try await send(record, of: info, to: folder, mine: mine, assets: present) {
                    copies[info.id] = SyncCopy(
                        file: record.file, assets: record.assets, seen: record.seen,
                        overruled: record.overruled.sorted())
                }
            }
        }
        let shapes = try await sendShapes(to: folder, assets: present)
        let index = SyncIndex(catalog: state.catalog.hidingDetails(of: locked), boards: copies, shapes: shapes)
        try await send(index, to: folder, mine: mine)
        let current = Set(copies.values.map { "\($0.file).board" })
        for name in mine.keys where name.hasSuffix(".board") && !current.contains(name) {
            try await folder.remove(path(name))
        }
        report.exposed = locked.filter { id in
            // One that was never shared is not there, whatever could not be read.
            state.boards[id] != nil && !(isComplete && others.allSatisfy { $0.boards[id] == nil })
        }
        report.sent = Set(copies.keys)
        report.inFolder = Self.boards(offeredBy: others + [index], knowing: state.catalog).count
        if isComplete { try await removeAssets(from: folder, present: present, keeping: others + [index]) }
        try saveState()
    }

    /// Returns `false` if the board's files are not all here to send.
    private func send(
        _ record: Record, of info: BoardInfo, to folder: SyncFolder, mine: Listing, assets: Listing
    ) async throws -> Bool {
        let store = await library.store(for: info.id)
        for name in record.assets {
            guard let size = await store.assetSize(name) else {
                note("“\(info.title)” is missing a picture or file, so it was not synced.")
                return false
            }
            if !Self.has(assets, "\(name).bin", of: size) {
                try await folder.write(try await store.asset(name), to: "\(Self.assets)/\(name).bin")
            }
        }
        if Self.has(mine, "\(record.file).board", of: record.size) { return true }
        guard let data = try? Data(contentsOf: replicaURL(info.id)), BoardStore.hash(data) == record.file else {
            // Lost or damaged here. The next sync makes a new one from the board itself.
            state.boards[info.id]?.revision = nil
            return false
        }
        try await folder.write(data, to: path("\(record.file).board"))
        return true
    }

    private func send(_ index: SyncIndex, to folder: SyncFolder, mine: Listing) async throws {
        let data = try SyncFile.seal(index)
        let hash = BoardStore.hash(data)
        if state.published.last == hash, Self.has(mine, Self.index, of: data.count) { return }
        // Remembered first: an index in the folder that this device does not know is taken for another's.
        state.published = [state.published.last, hash].compactMap(\.self)
        state.shared.formUnion(index.assets)
        try saveState()
        try await folder.write(data, to: path(Self.index))
    }

    /// Deletes pictures and files that this device put there and no device needs any more.
    private func removeAssets(from folder: SyncFolder, present: Listing, keeping indexes: [SyncIndex]) async throws {
        var unused = state.shared
        for index in indexes { unused.subtract(index.assets) }
        for name in unused {
            if present["\(name).bin"] != nil { try await folder.remove("\(Self.assets)/\(name).bin") }
            state.shared.remove(name)
        }
    }

    /// Whether a file is there and whole. The size gives away one that was cut short.
    static func has(_ listing: Listing, _ name: String, of size: Int) -> Bool {
        guard let entry = listing[name] else { return false }
        return entry.size.map { $0 == size } ?? true
    }
}
