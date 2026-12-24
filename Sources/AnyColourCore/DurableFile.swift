import Foundation

/// Replaces a file so that a crash or power loss leaves either the old contents or the new.
enum DurableFile {
    /// Ends the name of a package being made, or of one just replaced.
    static let stagingSuffix = ".staging"
    private static let temporarySuffix = ".tmp"

    /// Deletes what the app was writing, or had replaced, when it was last killed. Only names it makes itself.
    static func deleteLeftovers(in folder: URL) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where isLeftover(name) {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }

    static func isLeftover(_ name: String) -> Bool {
        name.hasPrefix(".")
            && [stagingSuffix, temporarySuffix].contains { suffix in
                name.hasSuffix(suffix) && UUID(uuidString: String(name.dropFirst().dropLast(suffix.count))) != nil
            }
    }

    /// `F_BARRIERFSYNC` puts the bytes on disk ahead of anything written later, the rename included.
    /// `F_FULLFSYNC` also empties the drive's cache, making everything written so far permanent.
    /// `nil` leaves both to a later write that asks for `F_FULLFSYNC`.
    static func replace(_ url: URL, with data: Data, flush: Int32?) throws {
        let temporary = url.deletingLastPathComponent().appending(path: ".\(UUID().uuidString)\(temporarySuffix)")
        do {
            // Atomic by the rename below, after a flush that `.atomic` would not do.
            // nosemgrep: acyl-board-writes-are-atomic
            try data.write(to: temporary)
            let handle = try FileHandle(forWritingTo: temporary)
            defer { try? handle.close() }
            // Some volumes refuse the Apple-specific calls; plain fsync is the most they offer.
            if flush.map({ fcntl(handle.fileDescriptor, $0) == -1 }) ?? true { try handle.synchronize() }
            guard rename(temporary.path, url.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }

    /// Makes two folders beside each other change places, in one step that a crash cannot divide.
    static func swap(_ a: URL, _ b: URL) throws {
        guard renamex_np(a.path, b.path, UInt32(RENAME_SWAP)) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        // What was there may be deleted next, so the exchange has to be permanent first.
        let folder = open(b.deletingLastPathComponent().path, O_RDONLY)
        guard folder >= 0 else { return }
        defer { close(folder) }
        if fcntl(folder, F_FULLFSYNC) == -1 { fsync(folder) }
    }
}
