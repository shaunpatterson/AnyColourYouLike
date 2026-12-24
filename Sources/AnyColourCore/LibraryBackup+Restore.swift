import Foundation

public enum RestoreError: Error, Equatable, LocalizedError {
    /// A service such as iCloud Drive has not downloaded everything yet.
    case waiting

    public var errorDescription: String? {
        "Part of the backup is still being downloaded. Try again in a few minutes."
    }
}

/// Adding the boards of a backup to the library again.
extension LibraryBackup {
    public struct RestoreReport: Equatable, Sendable {
        /// The folder the boards are in.
        public var folder: String?
        public var restored = 0
        /// How many of the person's own shapes were added.
        public var shapes = 0
        /// Titles of boards, and names of shapes, that could not be read.
        public var damaged: [String] = []
    }

    /// What a stranger's file may claim is cut to this.
    private static let nameLimit = 200

    /// Adds copies of some boards, with their versions, in a folder of their own. Boards that are in the library
    /// already stay as they are. Cards that lead from one of the boards to another lead to its copy.
    ///
    /// Encrypted boards stay encrypted, and open with the password they had. Nothing in them can be changed until
    /// then, so `BoardStore.settle` does the rest, and their cards go on leading to the originals.
    @concurrent
    public func restore(
        _ backup: Backup, boards wanted: Set<UUID>, withShapes: Bool = false, progress: @escaping ProgressReport
    ) async throws -> RestoreReport {
        let boards = backup.boards.filter { wanted.contains($0.id) }
        let copies = Dictionary(boards.map { ($0.id, UUID()) }) { first, _ in first }
        var folders = RestoredFolders(library: library, backup: backup)
        var report = RestoreReport()
        if withShapes { try await restoreShapes(backup, noting: &report) }
        for (index, info) in boards.enumerated() {
            let staged = URL.temporaryDirectory.appending(path: "restore-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: staged) }
            guard let id = copies[info.id] else { continue }
            let isWhole = try await fetch(info.id, from: backup.url, to: staged) {
                progress((Double(index) + $0) / Double(boards.count))
            }
            try Task.checkCancellation()
            let isEncrypted = BoardFiles.isEncrypted(staged)
            let title =
                isEncrypted
                ? Self.title(ofEncrypted: info, at: staged) : await Self.prepare(staged, as: id, among: copies)
            guard isWhole, let title else {
                report.damaged.append(info.title)
                continue
            }
            var copy = info
            (copy.id, copy.title, copy.deleted) = (id, title, nil)
            (copy.encrypted, copy.encryptionOffered, copy.isUnsettled) = (nil, nil, nil)
            if isEncrypted { (copy.locked, copy.encrypted, copy.isUnsettled, copy.tags) = (true, true, true, nil) }
            copy.folder = try await folders.place(info.folder)
            do { try await library.adopt(staged, as: copy) } catch { throw WriteError(error) }
            report.restored += 1
        }
        report.folder = folders.name
        return report
    }

    /// Copies the files of one board, checking each. Returns whether they are all there and unharmed.
    private func fetch(
        _ board: UUID, from backup: URL, to staged: URL, progress: (Double) -> Void
    ) async throws -> Bool {
        let source = SyncFolder(root: backup)
        func read(_ path: String) async throws -> Data? {
            switch try? await source.read(path) {
            case .data(let data): return data
            case .waiting: throw RestoreError.waiting
            case .missing, nil: return nil
            }
        }
        guard let list = try await read(BackupRecord.list(of: board)).flatMap(BackupFiles.init) else { return false }
        for folder in PackageFiles.folders {
            try FileManager.default.createDirectory(
                at: staged.appending(path: folder), withIntermediateDirectories: true)
        }
        for (index, file) in list.files.enumerated() {
            try Task.checkCancellation()
            guard let data = try await read("\(BackupRecord.package(of: board))/\(file.key)"),
                BoardStore.hash(data) == file.value
            else { return false }
            do { try data.write(to: staged.appending(path: file.key), options: .atomic) } catch {
                throw WriteError(error)
            }
            progress(Double(index + 1) / Double(list.files.count))
        }
        return true
    }

    private static func title(ofEncrypted info: BoardInfo, at package: URL) -> String? {
        guard (try? BoardVault(contentsOf: BoardFiles(package).vaultURL)) != nil else { return nil }
        return String(info.title.prefix(nameLimit))
    }

    /// Gives a copy its own identity and proves that it opens. Returns the board's title, or `nil` if it does not.
    private static func prepare(_ package: URL, as id: UUID, among copies: [UUID: UUID]) async -> String? {
        let store = BoardStore(url: package)
        do {
            try await store.readdress(to: id, among: copies)
            return try await store.load().title
        } catch { return nil }
    }

    /// The folders of a backup, made again inside one new folder as boards need them.
    private struct RestoredFolders {
        let library: Library
        let backup: Backup
        private(set) var name: String?
        private var top: UUID?
        private var made: [UUID: UUID] = [:]

        init(library: Library, backup: Backup) { (self.library, self.backup) = (library, backup) }

        mutating func place(_ folder: UUID?) async throws -> UUID {
            var parent = try await makeTop()
            // From the outermost in. A damaged list could have folders inside each other.
            var path: [Folder] = []
            var next = folder
            while let id = next, let found = backup.record.folders.first(where: { $0.id == id }),
                !path.contains(where: { $0.id == id })
            {
                path.insert(found, at: 0)
                next = found.parent
            }
            for step in path {
                if let known = made[step.id] {
                    parent = known
                } else {
                    let title = String(step.name.prefix(LibraryBackup.nameLimit))
                    parent = try await library.createFolder(name: title, parent: parent).id
                    made[step.id] = parent
                }
            }
            return parent
        }

        private mutating func makeTop() async throws -> UUID {
            if let top { return top }
            let title = "Backup of \(backup.date.formatted(date: .abbreviated, time: .shortened))"
            let folder = try await library.createFolder(name: title).id
            (name, top) = (title, folder)
            return folder
        }
    }
}

extension Library {
    /// Moves a package made elsewhere into the library, as a board it does not have yet.
    func adopt(_ package: URL, as info: BoardInfo) throws {
        let target = packageURL(for: info.id)
        try FileManager.default.moveItem(at: package, to: target)
        do {
            try updateIndex { index, _ in index.boards.append(info) }
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
        if info.encrypted != true { try setTags(info.id, info.tags ?? []) }
    }
}
