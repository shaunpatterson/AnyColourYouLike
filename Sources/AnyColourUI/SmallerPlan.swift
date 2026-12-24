import AnyColourCanvas
import AnyColourCore
import Foundation

/// What can be done to make a board smaller, and what the person wants of it.
struct SmallerPlan: Sendable {
    let board: UUID
    let survey: StorageSurvey
    /// At most how many bytes each will take that can be made smaller, by its name in the board's files.
    let pictures: [String: Int]
    let videos: [String: Int]
    /// Versions from before this are old.
    let cutoff: Date

    var shrinksPictures = true
    var shrinksVideos = true
    var removesOld = false { didSet { if !removesOld { removesNew = false } } }
    /// Offered only when it is newer versions that keep the large files.
    var removesNew = false { didSet { if removesNew { removesOld = true } } }

    init(board: UUID, survey: StorageSurvey, newSizes: [String: Int], cutoff: Date) {
        (self.board, self.survey, self.cutoff) = (board, survey, cutoff)
        let films = Set(survey.storage.files.filter { $0.part == .video }.map(\.asset))
        (self.videos, pictures) = (
            newSizes.filter { films.contains($0.key) }, newSizes.filter { !films.contains($0.key) }
        )
    }

    var removingBefore: Date? { removesNew ? .distantFuture : removesOld ? cutoff : nil }

    var newSizes: [String: Int] {
        (shrinksPictures ? pictures : [:]).merging(shrinksVideos ? videos : [:]) { size, _ in size }
    }

    /// The files to make smaller. The smallest first, as each makes room for the next.
    var files: [StoredFile] { survey.storage.files.reversed().filter { newSizes[$0.asset] != nil } }

    var saving: Int { survey.saving(newSizes: newSizes, removingBefore: removingBefore) }

    /// What one of the choices adds to the others as they are.
    func saving(by choice: WritableKeyPath<Self, Bool>) -> Int {
        var (with, without) = (self, self)
        // Removing newer versions takes the old ones too, but that is not what they add.
        if choice == \.removesOld { with.removesNew = false }
        with[keyPath: choice] = true
        without[keyPath: choice] = false
        return with.saving - without.saving
    }

    /// How many versions would stay that keep the large files there.
    var holders: Int { survey.holders(of: Set(newSizes.keys), removingBefore: removingBefore) }

    /// Whether anything is gained by also removing versions that are not old.
    var canRemoveNew: Bool {
        survey.holders(of: Set(pictures.keys).union(videos.keys), removingBefore: cutoff) > 0
    }

    /// Whether there is nothing to choose.
    var isHopeless: Bool { pictures.isEmpty && videos.isEmpty && oldVersions.isEmpty }

    var oldVersions: [String?] { survey.versions(before: cutoff) }
    var allVersions: [String?] { survey.versions(before: .distantFuture) }
}

/// Makes smaller copies of what is on a board.
struct SmallerMaker: Sendable {
    /// Not enough space for even one more file.
    struct NoRoom: LocalizedError {
        let needed: Int
        var errorDescription: String? {
            """
            There is not enough free space. A smaller file has to be written before the large one can go, which takes \
            \(StorageSession.words(needed)) for the next one.
            """
        }
    }

    /// Pictures being tried at the same time. Each takes a hundred megabytes or so.
    private static let atOnce = 3
    /// What a file takes besides itself: its note in the list of what is on the board, and encryption.
    private static let overhead = 1_024
    /// Left free for everything else.
    private static let margin = 64 << 20

    let store: BoardStore
    let scratch: Scratch
    let freeSpace: @Sendable () -> Int?

    /// At most how many bytes each file will take that can be made smaller. Pictures are tried to find out.
    func newSizes(of files: [StoredFile], progress: ProgressReport) async throws -> [String: Int] {
        let candidates = files.filter { $0.part == .video || $0.pictures != nil }
        let total = candidates.reduce(0) { $0 + $1.bytes }
        var sizes: [String: Int] = [:]
        var done = 0
        try await withThrowingTaskGroup(of: (StoredFile, Int?).self) { group in
            var waiting = candidates.makeIterator()
            func next() {
                if let file = waiting.next() { group.addTask { (file, try await newSize(of: file)) } }
            }
            for _ in 0..<Self.atOnce { next() }
            while let (file, size) = try await group.next() {
                try Task.checkCancellation()
                sizes[file.asset] = size
                done += file.bytes
                progress(Double(done) / Double(total))
                next()
            }
        }
        return sizes
    }

    private func newSize(of file: StoredFile) async throws -> Int? {
        try Task.checkCancellation()
        let size: Int?
        if let pictures = file.pictures {
            // One that cannot be read is left alone.
            guard let data = try? await store.asset(file.asset) else { return nil }
            size = await SmallerPicture.make(from: data, shownAs: pictures)?.count
        } else {
            size = await withVideo(file) { video, _ in await video.expectedSize() }
        }
        return size.map { $0 + Self.overhead }.flatMap {
            EnoughDetail.isWorthwhile($0, insteadOf: file.bytes) ? $0 : nil
        }
    }

    /// `expected` is how many bytes it may take.
    func make(_ file: StoredFile, expected: Int, progress: @escaping ProgressReport) async throws -> Data? {
        // A video is written twice: by the system, and into the board.
        let needed = file.pictures == nil ? 2 * expected : expected
        if let free = freeSpace(), free < needed + Self.margin { throw NoRoom(needed: needed) }
        if let pictures = file.pictures {
            return await SmallerPicture.make(from: try await store.asset(file.asset), shownAs: pictures)
        }
        return try await withVideo(file) { video, folder in
            let url = folder.appending(path: "smaller").appendingPathExtension("tmp")
            // A scratch file, read back below and never the board's own, so a killed write loses nothing.
            // nosemgrep: acyl-board-writes-are-atomic
            guard try await video.write(to: url, progress: progress) else { return nil }
            // Mapped, so that it need not all be in memory. It stays readable after the file is gone.
            return try Data(contentsOf: url, options: .mappedIfSafe)
        }
    }

    /// Opens a video if it is one that can be made smaller, with a folder to work in.
    private func withVideo<T>(
        _ file: StoredFile, _ work: (SmallerVideo, URL) async throws -> T?
    ) async rethrows -> T? {
        guard let name = SmallerVideo.fileName(for: file.names), let folder = try? scratch.makeFolder() else {
            return nil
        }
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: name)
        guard (try? await store.copyAsset(file.asset, to: url)) != nil, let video = await SmallerVideo(at: url) else {
            return nil
        }
        return try await work(video, folder)
    }
}
