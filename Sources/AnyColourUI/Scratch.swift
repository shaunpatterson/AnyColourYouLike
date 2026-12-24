import CryptoKit
import Foundation

/// Where the app puts files that other parts of the system have to read: previews, recordings and copies to send.
/// They can show what is on a locked board, so they go when the board closes, and whatever a killed app left
/// behind goes when it next starts.
struct Scratch: Sendable {
    let folder: URL

    /// Apart from those of other libraries, so that starting one does not disturb another.
    init(for library: URL) {
        let name = SHA256.hash(data: Data(library.standardizedFileURL.path.utf8)).prefix(8)
            .map { String($0, radix: 16) }.joined(separator: "-")
        folder = URL.temporaryDirectory.appending(path: "AnyColour-\(name)", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
    }

    private var previews: URL { folder.appending(path: "previews", directoryHint: .isDirectory) }
    private var outgoing: URL { folder.appending(path: "outgoing", directoryHint: .isDirectory) }

    private var exports: URL { folder.appending(path: "exports", directoryHint: .isDirectory) }

    /// A new, empty folder.
    func makeFolder() throws -> URL { try make(folder.appending(path: UUID().uuidString)) }

    func makePreviewFolder(for asset: String) throws -> URL { try make(previews.appending(path: asset)) }

    /// For one copy to send. An earlier one that nobody took goes.
    func makeOutgoingFolder() throws -> URL {
        removeOutgoing()
        return try make(outgoing)
    }

    /// For one export. The system may still be saving or printing the last ones, but not those of an hour ago.
    func makeExportFolder() throws -> URL {
        let files = FileManager.default
        let anHourAgo = Date(timeIntervalSinceNow: -3_600)
        for old in (try? files.contentsOfDirectory(at: exports, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
            let made = try? old.resourceValues(forKeys: [.creationDateKey]).creationDate
            if let made, made < anHourAgo { try? files.removeItem(at: old) }
        }
        return try make(exports.appending(path: UUID().uuidString))
    }

    func removeExports() { try? FileManager.default.removeItem(at: exports) }

    func removeOutgoing() { try? FileManager.default.removeItem(at: outgoing) }

    /// Everything that shows the open board.
    func removeCopies() {
        removeOutgoing()
        try? FileManager.default.removeItem(at: previews)
    }

    private func make(_ url: URL) throws -> URL {
        #if os(iOS)
            // What is made in a folder is protected as the folder is: unreadable while the device is locked.
            try FileManager.default.createDirectory(
                at: folder, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete])
        #endif
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
