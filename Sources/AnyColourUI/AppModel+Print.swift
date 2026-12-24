import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

extension AppModel {
    private static let previewSide = 1_200.0

    /// Makes the sheets, and hands them to the system's print panel.
    func print(_ session: PrintSession) async {
        let (board, layout) = (session.content.board, session.layout)
        guard let sheets = session.sheets, !sheets.isEmpty else {
            error = session.summary
            return
        }
        do {
            var covers = CoverChoice.covered
            if board.hasCovers {
                guard let choice = await coverQuestion.ask() else { return }
                covers = choice
            }
            let url = try scratch.makeExportFolder().appending(path: ExportFormat.pdf.fileName(board.title))
            let export = BoardExport(board, images: images, covers: covers)
            let notes = try await work.run("Preparing \(sheets.count == 1 ? "Page" : "Pages")…", isQuiet: false) {
                try await export.print(sheets, to: url, progress: $0)
            }
            // The system's print panel covers the window, so this is seen after it.
            if !notes.isEmpty { error = notes.map(\.words).joined(separator: "\n") }
            Printing.present(url, named: board.title, on: layout.paper)
        } catch is CancellationError {
            // The person chose to stop.
        } catch {
            self.error = Self.words(for: error)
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
