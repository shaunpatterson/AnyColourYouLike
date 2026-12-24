import Foundation

/// Copies the whole library to a folder and back. Each copy stands on its own: unlike sync, it never hears of what is
/// changed or deleted afterwards.
public struct LibraryBackup: Sendable {
    public struct Options: Sendable {
        /// Tells this library's backups from those of others in the same folder.
        public var maker: UUID
        /// How many backups to keep.
        public var keep: Int
        /// Boards that are locked but not encrypted can be read by anyone who can open the folder.
        public var includesLocked: Bool

        public init(maker: UUID, keep: Int, includesLocked: Bool) {
            (self.maker, self.keep, self.includesLocked) = (maker, keep, includesLocked)
        }
    }

    private enum Outcome {
        case copied(isMissingFiles: Bool)
        case damaged
        /// The board was deleted in the meantime.
        case gone
    }

    let library: Library

    public init(_ library: Library) { self.library = library }

    /// Makes a backup, reads it back, and then deletes old ones. Cancelling leaves nothing behind.
    @concurrent
    public func make(in chosen: URL, _ options: Options, progress: @escaping ProgressReport) async throws -> Backup {
        guard PackageFiles.type(chosen.resolvingSymlinksInPath()) == .typeDirectory else {
            throw WriteError.unavailable
        }
        let (all, folders) = await library.listing()
        let date = library.now()
        let (url, name) = try Self.makeFolder(for: date, in: chosen)
        func isExposed(_ info: BoardInfo) -> Bool {
            !options.includesLocked && info.locked == true && info.encrypted != true
        }
        let boards = all.filter { !isExposed($0) }
        var record = BackupRecord(maker: options.maker, name: name, date: date, boards: boards, folders: folders)
        let shapes = await library.shapes.catalog.living
        if !shapes.entries.isEmpty { record.shapes = shapes }
        record.leftOut = all.filter(isExposed)
            .map { LeftOutBoard(title: $0.title, reason: .locked) }
        do {
            try record.write(in: url)
            try await copy(boards, to: url, noting: &record, progress: progress)
            try await copyShapes(to: url, noting: &record)
            // Everything has to be on the disk before the record says that it is.
            sync_volume_np(url.path, SYNC_VOLUME_FULLSYNC | SYNC_VOLUME_WAIT)
            record.state = .finished
            try record.write(in: url)
        } catch {
            try? Self.remove(Backup(url: url, record: record))
            throw error is CancellationError ? error : WriteError(error)
        }
        let made = Backup(url: Self.rename(url, to: chosen.appending(path: name)), record: record)
        progress(1)
        // The new backup is safe whether or not old ones can be deleted.
        try? await tidy(chosen, options, after: made)
        return made
    }

    private static func makeFolder(for date: Date, in chosen: URL) throws -> (URL, name: String) {
        let base = "Any Colour You Like Backup \(FileNames.stamp(date))"
        for number in 1...1_000 {
            let name = number == 1 ? base : "\(base) \(number)"
            if PackageFiles.type(chosen.appending(path: name)) != nil { continue }
            let url = chosen.appending(path: name + BackupRecord.unfinished, directoryHint: .isDirectory)
            if mkdir(url.path, 0o755) == 0 { return (url, name) }
            guard errno == EEXIST else { throw WriteError.last }
        }
        throw WriteError.unavailable
    }

    /// The record already says that the backup is finished, so it does not matter if this fails.
    private static func rename(_ url: URL, to other: URL) -> URL {
        Foundation.rename(url.path, other.path) == 0 ? other : url
    }

    // MARK: Boards

    private func copy(
        _ boards: [BoardInfo], to backup: URL, noting record: inout BackupRecord, progress: ProgressReport
    ) async throws {
        try FileManager.default.createDirectory(
            at: backup.appending(path: BackupRecord.folder), withIntermediateDirectories: false)
        for (index, info) in boards.enumerated() {
            let outcome = try await copy(info, to: backup) {
                progress((Double(index) + $0) / Double(boards.count))
            }
            switch outcome {
            case .copied(let isMissingFiles):
                if isMissingFiles { record.missingFiles.append(info.title) }
                continue
            case .damaged: record.leftOut.append(LeftOutBoard(title: info.title, reason: .damaged))
            case .gone: break
            }
            try Self.remove(info.id, from: backup)
            record.boards.removeAll { $0.id == info.id }
        }
    }

    /// Tries again when the board changes under its hands.
    private func copy(_ info: BoardInfo, to backup: URL, progress: (Double) -> Void) async throws -> Outcome {
        let attempts = 3
        for _ in 0..<attempts {
            let sums: [String: String]
            do {
                guard let (files, found) = try await read(info.id) else { break }
                try write(files, found, of: info.id, to: backup, progress: progress)
                sums = found
            } catch is PackageFiles.Changed {
                try Self.remove(info.id, from: backup)
                continue
            }
            // The app has to be able to open it too, or it is of no use to anyone.
            let copy = backup.appending(path: BackupRecord.package(of: info.id))
            let store = BoardStore(url: copy)
            if BoardFiles.isEncrypted(copy) {
                guard (try? BoardVault(contentsOf: BoardFiles(copy).vaultURL)) != nil,
                    sums[BoardFiles.manifest + BoardSeal.suffix] != nil
                else { return .damaged }
                // Nobody can look further into a locked board, but that it is the same can still be told.
                guard let key = await library.key(of: info.id) else { return .copied(isMissingFiles: false) }
                guard (try? await store.unlock(with: key)) != nil, let board = try? await store.load() else {
                    return .damaged
                }
                for asset in Set(board.assets) where (try? await store.asset(asset)) == nil {
                    return .copied(isMissingFiles: true)
                }
                return .copied(isMissingFiles: false)
            }
            guard let board = try? await store.load() else { return .damaged }
            return .copied(isMissingFiles: board.assets.contains { sums["objects/\($0).bin"] != $0 })
        }
        return await library.has(info.id) ? .damaged : .gone
    }

    /// What the board is made of now, and the checksum of each file; `nil` when it cannot be read.
    private func read(_ id: UUID) async throws -> (PackageFiles, sums: [String: String])? {
        let package = library.packageURL(for: id)
        guard let files = try? await library.store(for: id).contentsForBackup() else { return nil }
        var sums = files.head.mapValues(BoardStore.hash)
        for part in files.parts {
            try Task.checkCancellation()
            let url = package.appending(path: part)
            // Whether the board can do without a file that cannot be read is for loading the copy to say.
            sums[part] = try? PackageFiles.checksum(of: url)
            if sums[part] == nil, PackageFiles.type(url) == nil { throw PackageFiles.Changed() }
        }
        return (files, sums)
    }

    /// Copies the files and reads them back.
    private func write(
        _ files: PackageFiles, _ sums: [String: String], of id: UUID, to backup: URL, progress: (Double) -> Void
    ) throws {
        // First, so that whatever is written can be deleted again.
        try DurableFile.replace(
            backup.appending(path: BackupRecord.list(of: id)), with: JSONEncoder().encode(BackupFiles(files: sums)),
            flush: F_BARRIERFSYNC)
        let copy = backup.appending(path: BackupRecord.package(of: id), directoryHint: .isDirectory)
        var files = files
        files.parts.removeAll { sums[$0] == nil }
        // Copying takes about as long as reading back.
        try files.copy(to: copy) { progress($0 / 2) }
        for (index, (path, sum)) in sums.enumerated() {
            try Task.checkCancellation()
            guard try PackageFiles.checksum(of: copy.appending(path: path)) == sum else { throw WriteError.unreliable }
            progress(0.5 + Double(index + 1) / Double(sums.count) / 2)
        }
    }
}

extension Library {
    /// The live boards and all folders at one moment.
    func listing() -> (boards: [BoardInfo], folders: [Folder]) { (boards(sortedBy: .title), index.folders) }

    func has(_ id: UUID) -> Bool { index.boards.contains { $0.id == id && $0.deleted == nil } }
}
