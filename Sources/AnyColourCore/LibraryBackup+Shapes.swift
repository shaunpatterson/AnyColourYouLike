import Foundation

/// The person's own shapes, in a folder beside the boards.
extension LibraryBackup {
    /// Copies the shapes in the record and reads them back. Those that cannot be read are taken off it.
    func copyShapes(to backup: URL, noting record: inout BackupRecord) async throws {
        guard let catalog = record.shapes else { return }
        try FileManager.default.createDirectory(
            at: backup.appending(path: ShapeShelf.folder), withIntermediateDirectories: false)
        for shape in catalog.shapes {
            try Task.checkCancellation()
            guard let data = try? await library.shapes.data(of: shape.file), (try? ShapeContents(data)) != nil else {
                // It may only have been deleted in the meantime.
                if await library.shapes.shapes.contains(where: { $0.id == shape.id }) {
                    record.leftOut.append(LeftOutBoard(title: shape.name, reason: .damaged))
                }
                record.shapes?.leaveOut([shape.file])
                continue
            }
            let copy = backup.appending(path: BackupRecord.shape(shape.file))
            try DurableFile.replace(copy, with: data, flush: F_BARRIERFSYNC)
            guard try PackageFiles.checksum(of: copy) == shape.file else { throw WriteError.unreliable }
        }
    }

    /// Adds the shapes of a backup that are not in the library any more. The others stay as they are.
    func restoreShapes(_ backup: Backup, noting report: inout RestoreReport) async throws {
        let source = SyncFolder(root: backup.url)
        for shape in backup.shapes {
            try Task.checkCancellation()
            switch try? await source.read(BackupRecord.shape(shape.file)) {
            case .data(let data) where BoardStore.hash(data) == shape.file && (try? ShapeContents(data)) != nil:
                if try await library.shapes.add(data, named: shape.name, as: shape.id) { report.shapes += 1 }
            case .waiting: throw RestoreError.waiting
            case .data, .missing, nil: report.damaged.append(shape.name)
            }
        }
    }

    static func removeShapes(_ record: BackupRecord, from backup: URL) throws {
        let folder = backup.appending(path: ShapeShelf.folder)
        // A link could lead out of the backup.
        guard let files = record.shapes?.files, PackageFiles.type(folder) == .typeDirectory else { return }
        for file in files { try delete(backup.appending(path: BackupRecord.shape(file))) }
        removeFolder(folder)
    }
}
