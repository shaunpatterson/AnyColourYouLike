import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

extension AppModel {
    private static let previewSide = 1_200.0

    /// Writes the sheets to a PDF for the system's print panel. `nil` when that failed or was cancelled.
    func printedFile(_ session: PrintSession) async -> URL? {
        let board = session.content.board
        guard let sheets = session.sheets, !sheets.isEmpty else {
            error = session.summary
            return nil
        }
        do {
            var covers = CoverChoice.covered
            if board.hasCovers {
                guard let choice = await coverQuestion.ask() else { return nil }
                covers = choice
            }
            let url = try scratch.makeExportFolder().appending(path: ExportFormat.pdf.fileName(board.title))
            let export = BoardExport(board, images: images, covers: covers)
            let notes = try await work.run("Preparing \(sheets.count == 1 ? "Page" : "Pages")…", isQuiet: false) {
                try await export.print(sheets, to: url, progress: $0)
            }
            // The system's print panel covers the window, so this is seen after it.
            if !notes.isEmpty { error = notes.map(\.words).joined(separator: "\n") }
            return url
        } catch is CancellationError {
            return nil
        } catch {
            self.error = Self.words(for: error)
            return nil
        }
    }

    /// A small picture of the part of the board that is to be printed.
    func printPreview(of board: Board, _ area: Rect) async -> CGImage? {
        await preview(of: board, area, images: images, longestSide: Self.previewSide)
    }

    /// A small picture of part of a board that need not be open.
    func preview(of board: Board, _ area: Rect, images: Artwork, longestSide: Double) async -> CGImage? {
        guard let url = try? scratch.makeExportFolder().appending(path: "preview.png") else { return nil }
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let export = BoardExport(board, images: images, covers: .covered)
        _ = try? await export.png(of: area, to: url, longestSide: longestSide) { _ in }
        return (try? Data(contentsOf: url)).flatMap(Exporter.decode)
    }
}
