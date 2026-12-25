import Foundation

/// Why nothing could be synced, in words for the person.
public enum SyncError: Error, Equatable, LocalizedError {
    case folderUnavailable
    case busy

    public var errorDescription: String? {
        switch self {
        case .folderUnavailable:
            "The sync folder is not available. Your boards are safe on this device and will sync when it is back."
        case .busy: "A sync is already running."
        }
    }
}

/// The folder devices share. It may belong to iCloud Drive or another service, whose own process reads and
/// writes it at the same time as this one, so every access is coordinated.
struct SyncFolder: Sendable {
    struct Entry: Sendable {
        /// `nil` when unknown, because the file has yet to be downloaded.
        var size: Int?
    }

    enum Contents: Sendable {
        case data(Data)
        /// It exists, but has yet to be downloaded.
        case waiting
        case missing
    }

    /// Kept apart from whatever else is in the chosen folder.
    static let name = "AnyColourSync"
    /// How long to wait for another process, such as one fetching the file over the network.
    private static let patience = Duration.seconds(30)

    private let root: URL

    init(in chosen: URL) throws {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: chosen.path, isDirectory: &isFolder), isFolder.boolValue
        else { throw SyncError.folderUnavailable }
        // On a second device people may well choose the folder made by the first.
        root = chosen.lastPathComponent == Self.name ? chosen : chosen.appending(path: Self.name)
    }

    init(root: URL) { self.root = root }

    func url(_ path: String) -> URL { root.appending(path: path) }

    /// What is in a folder; nothing if it does not exist.
    func list(_ path: String) async throws -> [String: Entry] {
        let url = url(path)
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        return try await Self.coordinate(.readingIntent(with: url)) { folder in
            var result: [String: Entry] = [:]
            for item in try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.fileSizeKey])
            {
                let file = item.lastPathComponent
                if let hidden = Self.placeholder(file) {
                    result[hidden] = Entry(size: nil)
                } else {
                    result[file] = Entry(size: try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize)
                }
            }
            return result
        }
    }

    func read(_ path: String) async throws -> Contents {
        let url = url(path)
        if Self.isElsewhere(url) { return .waiting }
        do {
            return .data(try await Self.coordinate(.readingIntent(with: url)) { try Data(contentsOf: $0) })
        } catch CocoaError.fileReadNoSuchFile {
            return .missing
        } catch CocoaError.userCancelled {
            return .waiting
        }
    }

    func write(_ data: Data, to path: String) async throws {
        try await Self.coordinate(.writingIntent(with: url(path), options: .forReplacing)) { url in
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        }
    }

    func remove(_ path: String) async throws {
        try await Self.coordinate(.writingIntent(with: url(path), options: .forDeleting)) { url in
            do { try FileManager.default.removeItem(at: url) } catch CocoaError.fileNoSuchFile {
                // Already gone, which is what was wanted.
            }
        }
    }

    /// Whether there is a file that has yet to be downloaded, which is then asked for.
    static func isElsewhere(_ url: URL) -> Bool {
        let status = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
            .ubiquitousItemDownloadingStatus
        let isMissing = hasPlaceholder(url) || status == .notDownloaded
        // If an older version is here, that will do, and the newer one is fetched.
        if isMissing || status == .downloaded {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
        }
        return isMissing
    }

    /// Whether iCloud Drive has put something smaller in the place of the file.
    static func hasPlaceholder(_ url: URL) -> Bool {
        let hidden = ".\(url.lastPathComponent).icloud"
        return FileManager.default.fileExists(atPath: url.deletingLastPathComponent().appending(path: hidden).path)
    }

    /// The real name of an iCloud placeholder such as `.index.icloud`.
    private static func placeholder(_ name: String) -> String? {
        guard name.hasPrefix("."), name.hasSuffix(".icloud") else { return nil }
        return String(name.dropFirst().dropLast(".icloud".count))
    }

    /// Runs `work` when no other process is in the way, giving up after `patience`.
    static func coordinate<T: Sendable>(
        _ intent: NSFileAccessIntent, _ work: @escaping @Sendable (URL) throws -> T
    ) async throws -> T {
        // Made to be cancelled from another thread.
        nonisolated(unsafe) let coordinator = NSFileCoordinator()
        let limit = Task {
            try await Task.sleep(for: patience)
            coordinator.cancel()
        }
        defer { limit.cancel() }
        return try await withCheckedThrowingContinuation { continuation in
            coordinator.coordinate(with: [intent], queue: OperationQueue()) { error in
                continuation.resume(
                    with: Result {
                        if let error { throw error }
                        return try work(intent.url)
                    })
            }
        }
    }
}
