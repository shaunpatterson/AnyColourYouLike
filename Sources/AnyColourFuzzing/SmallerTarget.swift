import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import Synchronization
import UniformTypeIdentifiers

/// Making a board smaller, stopped anywhere: by an error, by the person, or by the end of the app.
@MainActor
enum SmallerTarget {
    /// How a case is cut short, and after how many steps.
    private enum Stop: CaseIterable { case never, error, cancel }

    private struct Failure: Error {}

    /// The library as it was made, and what a sound copy of it has to hold.
    private struct Sample {
        let library: Library
        let root: URL
        let board: Board
        /// The versions made since the cut-off, which have to stay, by when they were made.
        let cutoff: Date
        let kept: Set<UUID>
        let key: BoardKey?
    }

    /// What is told from other threads while it goes on.
    private struct Progress {
        var steps = 0
        var copies: [URL] = []
        var work: Task<SmallerOutcome, any Error>?
    }

    static func smaller(_ choices: Choices, _ folder: URL) async throws {
        if choices.below(4) == 0 {
            try await picture(choices)
            return
        }
        let sample = try await made(choices, in: folder.appending(path: "Library"))
        let (library, id) = (sample.library, sample.board.id)
        let (stop, last) = (choices.pick(Stop.self), 1 + choices.below(12))
        let photographed = Set((0..<3).map { _ in 1 + choices.below(12) })
        let sizes = (0..<8).map { _ in choices.pick([0, 1, 40, 80, 95, 200]) }
        choices.note("\(stop) at \(last), \(sizes)")
        let progress = Mutex(Progress())
        // What is on the disk at a step is what is left when the app ends there.
        await library.onStep { [root = sample.root] in
            progress.withLock { now in
                now.steps += 1
                if photographed.contains(now.steps) {
                    let copy = folder.appending(path: "Stopped \(now.steps)")
                    if (try? FileManager.default.copyItem(at: root, to: copy)) != nil { now.copies.append(copy) }
                }
                if stop == .cancel, now.steps == last { now.work?.cancel() }
            }
        }
        await library.hold(id)
        let survey = try await library.survey(of: id) { _ in .files }
        let files = survey.storage.files
        let work = Task {
            try await library.makeSmaller(id, files, removingBefore: sample.cutoff) { file in
                if stop == .error, progress.withLock({ $0.steps }) >= last { throw Failure() }
                let size = sizes[(files.firstIndex { $0.asset == file.asset } ?? 0) % sizes.count]
                // Some become the same file, and some nothing.
                return size == 0 ? nil : Data(repeating: UInt8(size), count: file.bytes * size / 100)
            }
        }
        progress.withLock { $0.work = work }
        let outcome = try await work.value
        await library.release(id)
        try require(outcome.freed >= -2_048 * files.count, "the board takes \(-outcome.freed) bytes more")
        try require(stop != .never || outcome.stopped == nil, "it stopped by itself: \(outcome)")
        for copy in progress.withLock(\.copies) { try await isWhole(copy, sample, "when the app ended half way") }
        try await isWhole(sample.root, sample, "afterwards")
        try nothingIsLeft(sample.root, id, isEncrypted: sample.key != nil)
    }

    // MARK: Checks

    private static func isWhole(_ root: URL, _ sample: Sample, _ moment: String) async throws {
        let library = try Library(root: root)
        let id = sample.board.id
        await library.hold(id)
        if let key = sample.key { try await library.unlock(id, with: key) }
        let board: Board
        do { board = try await library.open(id) } catch { throw Broken("the board does not open \(moment): \(error)") }
        try require(board.items.map(\.id) == sample.board.items.map(\.id), "something is gone \(moment)")
        for (now, before) in zip(board.items, sample.board.items) {
            try require(now.frame == before.frame && now.text == before.text, "something changed \(moment)")
        }
        try await hasFiles(board, library, moment)
        let versions = try await library.versions(of: id)
        try require(sample.kept.isSubset(of: versions.map(\.id)), "a version is gone \(moment)")
        for version in versions {
            let old: Board
            do { old = try await library.restore(version: version.id, of: id) } catch {
                throw Broken("a version does not open \(moment): \(error)")
            }
            try await hasFiles(old, library, "\(moment), in a version")
        }
        await library.release(id)
    }

    private static func hasFiles(_ board: Board, _ library: Library, _ moment: String) async throws {
        let store = await library.store(for: board.id)
        for asset in Set(board.assets) {
            do { _ = try await store.asset(asset) } catch { throw Broken("a file in use is gone \(moment): \(error)") }
        }
    }

    private static func nothingIsLeft(_ root: URL, _ id: UUID, isEncrypted: Bool) throws {
        let folder = root.appending(path: "\(id.uuidString).anycolour")
        for name in try FileManager.default.subpathsOfDirectory(atPath: folder.path) {
            try require(!name.hasSuffix(".tmp"), "a half-written file was left: \(name)")
            let isReadable = isEncrypted && (name.hasSuffix(".bin") || name.hasSuffix("manifest.json"))
            try require(!isReadable, "an encrypted board was left readable")
        }
    }

    // MARK: Samples

    private static func made(_ choices: Choices, in root: URL) async throws -> Sample {
        let time = Mutex(Date(timeIntervalSinceReferenceDate: 8e8))
        let library = try Library(root: root) { time.withLock(\.self) }
        var board = try await library.create(title: "Smaller")
        let store = await library.store(for: board.id)
        var assets: [String] = []
        for i in 0..<(1 + choices.below(5)) {
            assets.append(try await store.addAsset(Data(repeating: UInt8(100 + i), count: 20_000 + 1_000 * i)))
        }
        var cutoff = Date.distantPast
        for turn in 0..<(1 + choices.below(4)) {
            // The rest are what was undone since.
            board.items = choices.board(atMost: 6, assets: assets).items
            board.items.append(Item(content: .picture(Picture(frame: choices.rect(), asset: choices.pick(assets)))))
            try await library.save(board)
            if choices.once(in: 3) { try await library.snapshot(board.id, label: "Turn \(turn)") }
            time.withLock { $0 += 24 * 60 * 60 }
            if choices.once(in: 3) { cutoff = time.withLock { $0 - 60 } }
        }
        // As it is on the disk.
        board = try await library.store(for: board.id).load()
        let key = choices.once(in: 25) ? try await library.encrypt(board.id, password: "correct horse").key : nil
        if let key { try await library.unlock(board.id, with: key) }
        let kept = try await library.versions(of: board.id).filter { $0.date >= cutoff }.map(\.id)
        return Sample(library: library, root: root, board: board, cutoff: cutoff, kept: Set(kept), key: key)
    }

    // MARK: Pictures

    /// Wider than any place on a board needs, made once in each process.
    private static let large: [Data] = [UTType.png, .jpeg, .tiff].map { type in
        let data = NSMutableData()
        let context = CGContext(
            data: nil, width: 3_000, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        for i in 0..<300 {
            context?.setFillColor(red: Double(i % 7) / 7, green: Double(i % 11) / 11, blue: 0.3, alpha: 1)
            context?.fill(CGRect(x: i * 10, y: i % 50, width: 9, height: 140))
        }
        guard let image = context?.makeImage(),
            let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)
        else { return Data() }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : Data()
    }

    private static func picture(_ choices: Choices) async throws {
        let whole = choices.pick(large)
        let bytes = choices.once(in: 3) ? whole : choices.damagedBytes(whole)
        var shown =
            [Picture(frame: choices.rect(), asset: "")]
            + choices.several(upTo: 3) { _ in
                Picture(frame: choices.rect(), asset: "")
            }
        if choices.once(in: 4) { shown[0].crop = Rect(x: 0, y: 0, width: choices.pick([0.5, 0, 1e-9, -1]), height: 1) }
        guard let made = await SmallerPicture.make(from: bytes, shownAs: shown) else { return }
        guard let (old, new) = Exporter.decode(bytes).flatMap({ old in Exporter.decode(made).map { (old, $0) } }) else {
            throw Broken("a picture that cannot be read took the place of another")
        }
        try require(made.count < bytes.count, "a smaller picture is larger")
        let isInShape = abs(Double(new.height) - Double(old.height * new.width) / Double(old.width)) <= 1.5
        try require(isInShape, "\(old.width) by \(old.height) became \(new.width) by \(new.height)")
        for picture in shown where picture.crop.width == 1 {
            let isSharp = Double(new.width) + 1 >= min(Double(old.width), 2 * picture.frame.width)
            try require(isSharp, "\(new.width) pixels for \(picture.frame.width) points")
        }
    }
}
