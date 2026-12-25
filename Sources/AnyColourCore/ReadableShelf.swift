import Foundation

/// Keeps a readable copy of each board in a folder that belongs to the person, who may have files of their own there,
/// and change these. Somebody else makes the copies; this decides which are needed and what becomes of the files.
public actor ReadableShelf {
    /// Why one board has to wait, while others can be copied.
    public enum Delay: Error, LocalizedError {
        case downloading

        public var errorDescription: String? {
            "Its last copy is still being downloaded, and is replaced after that."
        }
    }

    private let library: Library
    private let file: URL
    private var record: ReadableRecord
    private var saved: ReadableRecord

    public init(library: Library, file: URL) {
        (self.library, self.file) = (library, file)
        record = (try? Data(contentsOf: file)).flatMap(ReadableRecord.init) ?? ReadableRecord()
        saved = record
    }

    /// The boards that are taken care of, those with nothing on them included.
    public var copied: Set<UUID> { Set(record.copies.keys) }
    /// How many files are still to be deleted.
    public var leftovers: Int { record.leftovers.count }

    /// Starts afresh, for another folder. What is in the last one stays there.
    public func forget() throws {
        record = ReadableRecord()
        try save()
    }

    // MARK: What is needed

    /// Gives up the copies of boards that have been locked and, unless `onlyLocked`, of those deleted for good.
    public func follow(onlyLocked: Bool) async throws {
        let all = Dictionary(await library.index.boards.map { ($0.id, $0) }) { first, _ in first }
        for id in Array(record.copies.keys) where all[id].map(\.isLocked) ?? !onlyLocked { giveUp(id) }
        try save()
    }

    private func giveUp(_ id: UUID) {
        if let old = record.copies.removeValue(forKey: id)?.file { record.leftovers.append(old) }
    }

    /// Boards that have changed since they were copied, or never were, the latest first.
    public func due(as format: CopyFormat, except open: UUID?) async -> [BoardInfo] {
        await library.boards().filter { info in
            guard !info.isLocked, info.id != open else { return false }
            return record.copies[info.id].map { $0.modified != info.modified || $0.format != format } ?? true
        }
    }

    // MARK: The folder

    /// Clears up after the last time, and notices copies that somebody has deleted.
    public func begin(in chosen: URL) async throws {
        let folder = try ReadableFolder(chosen)
        folder.dropStaged(record.staged)
        for (id, copy) in record.copies {
            if let name = copy.file?.name, !folder.has(name) { record.copies[id] = nil }
        }
        try await clear(folder)
    }

    /// Notes that there is nothing on a board to copy.
    public func putNothing(for info: BoardInfo, as format: CopyFormat, in chosen: URL) async throws {
        giveUp(info.id)
        record.copies[info.id] = Self.copy(of: info, as: format, nil)
        try save()
        try await clear(ReadableFolder(chosen))
    }

    /// Puts `made` in the folder, named after its board, in place of the last copy. If this fails, that stays.
    public func put(_ made: URL, for info: BoardInfo, as format: CopyFormat, in chosen: URL) async throws {
        let folder = try ReadableFolder(chosen)
        let sum = try PackageFiles.checksum(of: made)
        defer { folder.dropStaged(record.staged) }
        try folder.stage(made, as: record.staged, sum)
        // It may have been locked or deleted while the copy was made.
        guard let latest = await library.info(info.id), !latest.isLocked, latest.deleted == nil else { return }
        try Task.checkCancellation()
        let next = Self.copy(of: info, as: format, ReadableRecord.File(name: "", sums: [sum]))
        if try await !replace(with: next, of: info.id, in: folder) { try await add(next, of: info.id, to: folder) }
        try await clear(folder)
    }

    private static func copy(of info: BoardInfo, as format: CopyFormat, _ file: ReadableRecord.File?)
        -> ReadableRecord.Copy
    {
        ReadableRecord.Copy(
            title: FileName.safe(info.title, or: "Untitled"), modified: info.modified, format: format, file: file)
    }

    /// `false` if there is no file of ours that has the right name.
    private func replace(with next: ReadableRecord.Copy, of id: UUID, in folder: ReadableFolder) async throws -> Bool {
        guard let old = record.copies[id], let last = old.file, var new = next.file, old.format == next.format,
            FileName.key(old.title) == FileName.key(next.title)
        else { return false }
        // First, so that it is known for ours should the app be stopped right after.
        record.copies[id]?.file?.sums += new.sums
        try save()
        let state: ReadableFolder.State
        do { state = try await folder.replace(last, with: record.staged) } catch {
            record.copies[id]?.file = last
            throw error
        }
        switch state {
        case .ours: break
        case .waiting:
            record.copies[id]?.file = last
            throw Delay.downloading
        case .changed, .missing:
            // From now on it belongs to whoever changed it.
            record.copies[id] = nil
            return false
        }
        // Only capitals or accents may differ.
        new.name = next.title + last.name.dropFirst(old.title.count)
        if new.name != last.name, !folder.respell(last.name, as: new.name) { new.name = last.name }
        try claim(new, next, of: id)
        return true
    }

    /// Puts a copy beside whatever is there.
    private func add(_ next: ReadableRecord.Copy, of id: UUID, to folder: ReadableFolder) async throws {
        guard var new = next.file else { return }
        new.name = freeName(next.title, next.format.ending, in: folder)
        // Of no use until it is known whose it is, but ours.
        record.leftovers.append(new)
        try save()
        do { try await folder.add(record.staged, as: new.name) } catch {
            record.leftovers.removeAll { $0.name == new.name }
            throw error
        }
        giveUp(id)
        record.leftovers.removeAll { $0.name == new.name }
        try claim(new, next, of: id)
    }

    private func claim(_ file: ReadableRecord.File, _ copy: ReadableRecord.Copy, of id: UUID) throws {
        var copy = copy
        copy.file = file
        record.copies[id] = copy
        try save()
    }

    private func freeName(_ title: String, _ ending: String, in folder: ReadableFolder) -> String {
        let taken = record.names
        var number = 1
        while true {
            let name = (number == 1 ? title : "\(title) \(number)") + ending
            if !taken.contains(FileName.key(name)), !folder.has(name) { return name }
            number += 1
        }
    }

    /// Deletes the files that are not needed any more, unless somebody else has changed them.
    private func clear(_ folder: ReadableFolder) async throws {
        for old in record.leftovers where try await folder.delete(old) != .waiting {
            record.leftovers.removeAll { $0 == old }
        }
        try save()
    }

    private func save() throws {
        guard record != saved else { return }
        try DeviceFile.write(record, to: file)
        saved = record
    }
}
