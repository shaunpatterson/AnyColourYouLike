import AnyColourCanvas
import AnyColourCore
import Foundation

/// Making the readable copy of a board, which need not be open. As the board can be large and somebody may be at work
/// on another, all but the drawing and reading of ink is done away from the main thread.
extension AppModel {
    private struct Damaged: LocalizedError {
        var errorDescription: String? { "The board is damaged." }
    }

    /// Writes the board as last saved to `url`, without what its covers hide. `false` if there is nothing on it.
    func writeReadable(
        _ id: UUID, as format: CopyFormat, to url: URL, progress: @escaping ProgressReport
    ) async throws -> Bool {
        // Not the library's own store, which would keep the ink of every board in memory.
        let store = BoardStore(url: library.packageURL(for: id))
        guard let board = try? await store.load() else { throw Damaged() }
        if board.visibleItems.isEmpty { return false }
        try requireInk(for: board)
        switch format {
        case .pdf: _ = try await export(of: board, in: store).pdf(to: url, progress: progress)
        case .markdown: try await writeOutline(of: board, to: url)
        case .webPage: try await writePage(of: board, in: store, to: url, progress: progress)
        }
        // It may have been kept from drawing halfway.
        try requireInk(for: board)
        return true
    }

    private func requireInk(for board: Board) throws {
        guard readable.isAway else { return }
        let hasInk = board.items.contains { if case .ink = $0.content { true } else { false } }
        if hasInk, !InkRenderer.comesOut() { throw Exporter.Failure.missingInk }
    }

    private func writePage(
        of board: Board, in store: BoardStore, to url: URL, progress: @escaping ProgressReport
    ) async throws {
        let look = await Self.look(of: board)
        let posters = await posters(for: look, in: store)
        var artwork = await Artwork.of(look) { (try? await store.asset($0)) ?? Data() }
        artwork.merge(posters)
        let export = BoardExport(look, images: artwork, covers: .covered)
        var size = 0
        for asset in Set(export.fileCards.map(\.asset)) { size += await store.assetSize(asset) ?? 0 }
        let clips = size > WebPageSession.clipLimit ? [:] : await Self.clips(of: export, in: store)
        let files = await Self.pictureFiles(for: look, in: store, posters: posters)
        _ = try await export.webPage(to: url, files: files, clips: clips, progress: progress)
    }

    @concurrent
    nonisolated private static func look(of board: Board) async -> Board { board.asItLooks }

    private func writeOutline(of board: Board, to url: URL) async throws {
        let (plain, unread) = await Self.uncovered(board)
        await readPageText(of: unread, on: board.id)
        var words: [UUID: String] = [:]
        for item in unread {
            words[item.id] = await inkText.read(item) { await image(of: $0, on: board.id) }
            try Task.checkCancellation()
        }
        try await Self.writeOutline(of: plain, words, to: url)
    }

    @concurrent
    nonisolated private static func uncovered(_ board: Board) async -> (Board, unread: [Item]) {
        let plain = board.withoutCovered
        return (plain, plain.unread)
    }

    @concurrent
    nonisolated private static func writeOutline(of board: Board, _ words: [UUID: String], to url: URL) async throws {
        var outline = BoardOutline(board)
        outline.words = words
        try Data(outline.markdown().utf8).write(to: url, options: .atomic)
    }
}
