import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import UniformTypeIdentifiers

/// What a board can be written as.
enum ExportFormat: Sendable {
    case pdf, png, svg, jsonCanvas
    /// Only the words, as a list.
    case markdown

    var type: UTType {
        switch self {
        case .pdf: .pdf
        case .png: .png
        case .svg: .svg
        case .jsonCanvas: .jsonCanvas
        case .markdown: .markdown
        }
    }

    private var ending: String {
        switch self {
        case .pdf: "pdf"
        case .png: "png"
        case .svg: "svg"
        case .jsonCanvas: "canvas"
        case .markdown: "md"
        }
    }

    var title: String {
        switch self {
        case .pdf: "Exporting PDF…"
        case .png: "Exporting PNG…"
        case .svg: "Exporting SVG…"
        case .jsonCanvas: "Exporting JSON Canvas…"
        case .markdown: "Exporting Outline…"
        }
    }

    /// The name of a file for a board called `title`.
    func fileName(_ title: String) -> String { "\(FileName.safe(title, or: "Board")).\(ending)" }
}

/// How much of the open board to write.
enum ExportScope: Sendable {
    case board, selection
    /// The frames in hand and what is in them, one page each, and nothing that lies outside or over them.
    case frames
    /// The pages of PDFs with what is drawn on them, and only the selected ones.
    case pages, selectedPages
}

/// Why part of a board cannot be written, in words for the person.
private struct NothingToExport: LocalizedError {
    var errorDescription: String?
}

extension AppModel {
    // MARK: The open board

    /// Writes the open board or part of it to a temporary file. `nil` when that failed or was cancelled.
    /// The board can be changed meanwhile: the file shows it as it is now.
    func export(_ format: ExportFormat, of scope: ExportScope) async -> ExportedFile? {
        guard let editor else { return nil }
        do {
            let (board, area) = try excerpt(scope, of: editor)
            var covers = CoverChoice.covered
            if board.hasCovers {
                guard let choice = await coverQuestion.ask() else { return nil }
                covers = choice
            }
            let url = try scratch.makeExportFolder().appending(path: format.fileName(board.title))
            let pages = scope == .selectedPages ? editor.selection : nil
            let notes: [ExportNote]
            if scope == .pages || scope == .selectedPages {
                if covers == .covered, board.hasCoveredPages {
                    throw NothingToExport(
                        errorDescription: """
                            A cover lies over a page, and this export keeps the page's own words. \
                            Use Export PDF instead.
                            """)
                }
                let export = BoardExport(board, images: images, covers: covers)
                notes = try await work.run(format.title, isQuiet: false) { progress in
                    try await export.annotatedPDF(to: url, pages: pages, progress: progress)
                }
            } else {
                notes = try await write(board, area, as: format, covers, to: url)
            }
            return ExportedFile(url, notes: notes.map(\.words))
        } catch is CancellationError {
            return nil
        } catch Exporter.Failure.nothingToExport {
            error = Self.words(forNothingIn: scope)
        } catch {
            self.error = Self.words(for: error)
        }
        return nil
    }

    /// The part of the board, and the area of it to show when that is not simply everything.
    private func excerpt(_ scope: ExportScope, of editor: Editor) throws -> (Board, Rect?) {
        switch scope {
        case .board, .pages, .selectedPages: return (editor.board, nil)
        case .selection:
            guard !editor.selection.isEmpty else { throw NothingToExport(errorDescription: "Select something first.") }
            var board = editor.board
            (board.items, board.scenes) = (editor.selectedWithContents, [])
            return (board, nil)
        case .frames:
            guard let (board, area) = editor.board.excerpt(of: editor.framesInHand) else {
                throw NothingToExport(errorDescription: "Select a frame first.")
            }
            return (board, area)
        }
    }

    private static func words(forNothingIn scope: ExportScope) -> String {
        switch scope {
        case .board, .selection: "Nothing to export."
        case .frames: "The frame could not be exported."
        case .pages: "There are no PDF pages on this board."
        case .selectedPages: "Select a PDF page first."
        }
    }

    private func write(
        _ board: Board, _ area: Rect?, as format: ExportFormat, _ covers: CoverChoice, to url: URL
    ) async throws -> [ExportNote] {
        let export = BoardExport(board, images: images, covers: covers)
        var files: [String: Data] = [:]
        if format == .svg {
            let store = await library.store(for: board.id)
            for asset in board.assets { files[asset] = try? await store.asset(asset) }
            files.merge(posterFiles(for: board)) { _, poster in poster }
        }
        if format == .markdown { await readHandwriting() }
        // These formats have no half items.
        let plain = covers == .covered ? board.withoutCovered : board.withoutCovers
        return try await work.run(format.title, isQuiet: false) { [files, words = inkText.drawings] progress in
            switch format {
            case .pdf: return try await export.pdf(to: url, progress: progress)
            case .png: return try await export.png(of: area, to: url, progress: progress)
            case .svg: return try await export.svg(to: url, files: files, progress: progress)
            case .jsonCanvas: try JSONCanvas.export(plain).write(to: url, options: .atomic)
            case .markdown:
                var outline = BoardOutline(plain)
                outline.words = words
                guard !outline.rows.isEmpty else { throw Exporter.Failure.nothingToExport }
                try Data(outline.markdown().utf8).write(to: url, options: .atomic)
            }
            return []
        }
    }

    func printBoard() async {
        guard let title = editor?.board.title, let made = await export(.pdf, of: .board) else { return }
        Printing.present(made.url, named: title)
    }

    // MARK: Any board

    /// The pictures of a board that can be read, by asset name, and a poster for each video. The others show as grey.
    func pictures(for board: Board, in store: BoardStore) async -> Artwork {
        var made = await Artwork.of(board) { (try? await store.asset($0)) ?? Data() }
        made.merge(await posters(for: board, in: store))
        return made
    }

    /// A board that need not be open, ready to be written.
    func export(of board: Board, in store: BoardStore) async -> BoardExport {
        BoardExport(board, images: await pictures(for: board, in: store), covers: .covered)
    }
}

extension ExportNote {
    var words: String {
        switch self {
        case .missingPictures(1): "1 picture is missing or damaged, and is shown in gray."
        case .missingPictures(let count): "\(count) pictures are missing or damaged, and are shown in gray."
        case .reduced(let scale):
            """
            The board is too large for one picture at full size, so this one is at \
            \(scale.formatted(.percent.precision(.significantDigits(2)))). A PDF keeps text and lines sharp.
            """
        case .coarseInk: "There is so much ink that it is less sharp than on the board."
        case .missingInk: "Some ink could not be drawn."
        case .notDrawn: "It could not be made into a PDF."
        }
    }
}
