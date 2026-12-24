import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import UniformTypeIdentifiers

/// What a board can be written as.
enum ExportFormat: Sendable {
    case pdf, png, svg, jsonCanvas

    var type: UTType {
        switch self {
        case .pdf: .pdf
        case .png: .png
        case .svg: .svg
        case .jsonCanvas: .jsonCanvas
        }
    }

    private var ending: String {
        switch self {
        case .pdf: "pdf"
        case .png: "png"
        case .svg: "svg"
        case .jsonCanvas: "canvas"
        }
    }

    var title: String {
        switch self {
        case .pdf: "Exporting PDF…"
        case .png: "Exporting PNG…"
        case .svg: "Exporting SVG…"
        case .jsonCanvas: "Exporting JSON Canvas…"
        }
    }

    /// A place for a file in a folder of its own, so that it can have any name. The system is slow to clear up
    /// temporary files, so those nobody can still be saving or printing go now.
    func temporaryFile(named title: String) throws -> URL {
        let files = FileManager.default
        let exports = URL.temporaryDirectory.appending(path: "Exports", directoryHint: .isDirectory)
        let anHourAgo = Date(timeIntervalSinceNow: -3_600)
        for old in (try? files.contentsOfDirectory(at: exports, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
            let made = try? old.resourceValues(forKeys: [.creationDateKey]).creationDate
            if let made, made < anHourAgo { try? files.removeItem(at: old) }
        }
        let folder = exports.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "\(FileName.safe(title, or: "Board")).\(ending)")
    }
}

extension AppModel {
    // MARK: The open board

    /// Writes the open board, or only what is selected, to a temporary file. `nil` when that failed or was cancelled.
    /// The board can be changed meanwhile: the file shows it as it is now.
    func export(_ format: ExportFormat, selectionOnly: Bool) async -> ExportedFile? {
        guard let editor else { return nil }
        var board = editor.board
        if selectionOnly {
            guard !editor.selection.isEmpty else {
                error = "Select something first."
                return nil
            }
            (board.items, board.scenes) = (editor.selectedItems, [])
        }
        do {
            let url = try format.temporaryFile(named: board.title)
            let notes = try await write(board, as: format, to: url)
            return ExportedFile(url, notes: notes.map(\.words))
        } catch is CancellationError {
            return nil
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    private func write(_ board: Board, as format: ExportFormat, to url: URL) async throws -> [ExportNote] {
        let export = BoardExport(board, images: images)
        var files: [String: Data] = [:]
        if format == .svg {
            let store = await library.store(for: editor?.board.id ?? board.id)
            for asset in board.assets { files[asset] = try? await store.asset(asset) }
            files.merge(posterFiles(for: board)) { _, poster in poster }
        }
        return try await work.run(format.title, isQuiet: false) { [files] progress in
            switch format {
            case .pdf: return try await export.pdf(to: url, progress: progress)
            case .png: return try await export.png(to: url, progress: progress)
            case .svg: return try await export.svg(to: url, files: files, progress: progress)
            case .jsonCanvas:
                try JSONCanvas.export(board).write(to: url, options: .atomic)
                return []
            }
        }
    }

    func printBoard() async {
        guard let title = editor?.board.title, let made = await export(.pdf, selectionOnly: false) else { return }
        Printing.present(made.url, named: title)
    }

    // MARK: Any board

    /// The pictures of a board that can be read, by asset name, and a poster for each video. The others show as grey.
    func pictures(for board: Board, in store: BoardStore) async -> [String: CGImage] {
        var made: [String: CGImage] = [:]
        for case .picture(let picture) in board.items.map(\.content) where made[picture.asset] == nil {
            made[picture.asset] = (try? await store.asset(picture.asset)).flatMap(Exporter.decode)
        }
        return made.merging(await posters(for: board, in: store)) { picture, _ in picture }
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
