import Foundation

/// Finding backups, and deleting old ones.
extension LibraryBackup {
    public struct Listing: Sendable {
        /// Newest first.
        public var backups: [Backup] = []
        /// How many have yet to be downloaded from a service such as iCloud Drive.
        public var waiting = 0
    }

    /// The backups in a folder, or the one that the folder is.
    @concurrent
    public static func list(in chosen: URL) async throws -> Listing {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: chosen.path) else {
            throw WriteError.unavailable
        }
        var result = Listing()
        for url in [chosen] + names.filter({ $0.first != "." }).map({ chosen.appending(path: $0) })
        where PackageFiles.type(url) == .typeDirectory || url == chosen {
            switch try? await SyncFolder(root: url).read(BackupRecord.file) {
            case .data(let data):
                if let record = BackupRecord(data) { result.backups.append(Backup(url: url, record: record)) }
            case .waiting: result.waiting += 1
            case .missing, nil: break
            }
        }
        result.backups.sort { $0.date > $1.date }
        return result
    }

    /// Deletes this library's backups but for the newest, and what is left of any that were interrupted. The last
    /// that had every board in it stays, however old. So does one that has been given another name.
    func tidy(_ chosen: URL, _ options: Options, after made: Backup) async throws {
        let mine = try await Self.list(in: chosen).backups
            .filter {
                $0.record.maker == options.maker && $0.hasOwnName
                    && $0.url.lastPathComponent != made.url.lastPathComponent
            }
        let finished = mine.filter(\.isFinished)
        var kept = Set(finished.prefix(max(0, options.keep - 1)).map(\.url))
        if !made.isComplete, let whole = finished.first(where: \.isComplete) { kept.insert(whole.url) }
        for old in mine where !kept.contains(old.url) { try? Self.remove(old) }
    }

    /// Deletes the files a backup lists, and then the folders if nothing else is in them.
    static func remove(_ backup: Backup) throws {
        var record = backup.record
        if record.state == .finished {
            // From here on it no longer passes for a backup, even if the rest has to wait for another day.
            record.state = .removing
            try record.write(in: backup.url)
        }
        for board in record.boards { try remove(board.id, from: backup.url) }
        try removeShapes(record, from: backup.url)
        removeFolder(backup.url.appending(path: BackupRecord.folder))
        try delete(backup.url.appending(path: BackupRecord.file))
        removeFolder(backup.url)
    }

    static func remove(_ board: UUID, from backup: URL) throws {
        let folder = backup.appending(path: BackupRecord.folder)
        let package = backup.appending(path: BackupRecord.package(of: board))
        let list = backup.appending(path: BackupRecord.list(of: board))
        // Links could lead out of the backup.
        guard PackageFiles.type(folder) == .typeDirectory, PackageFiles.type(list) == .typeRegular else { return }
        if PackageFiles.type(package) == .typeDirectory, let files = BackupFiles(try Data(contentsOf: list))?.files {
            let inner = PackageFiles.folders.filter {
                PackageFiles.type(package.appending(path: $0)) == .typeDirectory
            }
            for path in files.keys where !path.contains("/") || inner.contains(where: { path.hasPrefix("\($0)/") }) {
                try delete(package.appending(path: path))
            }
            for name in inner { removeFolder(package.appending(path: name)) }
            removeFolder(package)
        }
        try delete(list)
    }

    static func delete(_ file: URL) throws {
        guard unlink(file.path) == 0 || errno == ENOENT else { throw WriteError.last }
    }

    /// Deletes a folder with nothing left in it but what the system or an interrupted write put there.
    static func removeFolder(_ url: URL) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        if names.allSatisfy({ $0 == ".DS_Store" || DurableFile.isLeftover($0) }) {
            for name in names { unlink(url.appending(path: name).path) }
        }
        rmdir(url.path)
    }
}
