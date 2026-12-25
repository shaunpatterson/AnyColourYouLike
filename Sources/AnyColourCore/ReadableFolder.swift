import Foundation

/// The folder with readable copies in it, one file at a time, and only while no other app that takes part, such as the
/// one behind iCloud Drive, is at it.
struct ReadableFolder: Sendable {
    typealias File = ReadableRecord.File

    /// Whose a file is.
    enum State {
        case ours
        /// By somebody else, so it is theirs.
        case changed
        case missing
        /// It has yet to be downloaded, so it cannot be looked into.
        case waiting
    }

    let url: URL

    init(_ url: URL) throws {
        guard PackageFiles.type(url.resolvingSymlinksInPath()) == .typeDirectory else { throw WriteError.unavailable }
        self.url = url
    }

    func has(_ name: String) -> Bool {
        let file = url.appending(path: name)
        return PackageFiles.type(file) != nil || SyncFolder.hasPlaceholder(file)
    }

    /// Copies a file to the folder's own disk and reads it back, so that all that is left to do is to give it its name.
    func stage(_ made: URL, as name: String, _ sum: String) throws {
        let staged = url.appending(path: name)
        unlink(staged.path)
        try FileManager.default.copyItem(at: made, to: staged)
        let handle = try FileHandle(forWritingTo: staged)
        defer { try? handle.close() }
        try handle.synchronize()
        guard try PackageFiles.checksum(of: staged) == sum else { throw WriteError.unreliable }
    }

    func dropStaged(_ name: String) { unlink(url.appending(path: name).path) }

    /// Puts what has been staged in the place of `file`, if that is ours.
    func replace(_ file: File, with staged: String) async throws -> State {
        let new = url.appending(path: staged)
        return try await change(file.name, .forReplacing) { url in
            let state = try Self.state(of: url, file.sums)
            if state == .ours, rename(new.path, url.path) != 0 { throw WriteError.last }
            return state
        }
    }

    /// Gives what has been staged a name that nothing else has.
    func add(_ staged: String, as name: String) async throws {
        let new = url.appending(path: staged)
        try await change(name, []) { try Self.renameToNew(new, $0) }
    }

    func delete(_ file: File) async throws -> State {
        try await change(file.name, .forDeleting) { url in
            let state = try Self.state(of: url, file.sums)
            if state == .ours { try LibraryBackup.delete(url) }
            return state
        }
    }

    /// Gives a file a name that most disks take for the same. Not if this one does tell them apart, and there is
    /// another file with the new name.
    func respell(_ name: String, as next: String) -> Bool {
        let (old, new) = (url.appending(path: name), url.appending(path: next))
        func number(_ url: URL) -> UInt64? {
            try? FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? UInt64
        }
        guard let other = number(new) else { return (try? Self.renameToNew(old, new)) != nil }
        return other == number(old) && rename(old.path, new.path) == 0
    }

    /// Never takes the place of a file that has just turned up there.
    private static func renameToNew(_ staged: URL, _ url: URL) throws {
        if renamex_np(staged.path, url.path, UInt32(RENAME_EXCL)) == 0 { return }
        // Drives and servers of other makes cannot promise that, so there it is looked at just before.
        guard errno == ENOTSUP || errno == EINVAL, PackageFiles.type(url) == nil,
            rename(staged.path, url.path) == 0
        else { throw WriteError.last }
    }

    private static func state(of url: URL, _ sums: [String]) throws -> State {
        if SyncFolder.isElsewhere(url) { return .waiting }
        switch PackageFiles.type(url) {
        case nil: return .missing
        case .typeRegular: return sums.contains(try PackageFiles.checksum(of: url)) ? .ours : .changed
        default: return .changed
        }
    }

    private func change<T: Sendable>(
        _ name: String, _ options: NSFileCoordinator.WritingOptions, _ body: @escaping @Sendable (URL) throws -> T
    ) async throws -> T {
        try await SyncFolder.coordinate(.writingIntent(with: url.appending(path: name), options: options), body)
    }
}
