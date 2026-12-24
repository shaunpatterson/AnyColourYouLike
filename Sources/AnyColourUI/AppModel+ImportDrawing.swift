import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// A drawing from another whiteboard, read but not yet on a board.
package struct ImportedDrawing: Sendable {
    /// Complete items, from a format that holds no pictures.
    package var items: [Item] = []
    /// A drawing whose pictures must be stored with the board first.
    package var excalidraw: ExcalidrawDrawing?
    /// Lines of a sequence diagram that could not be used.
    package var problems: [SequenceProblem] = []

    static let fileExtensions = ["canvas", "excalidraw", "mmd", "mermaid"]

    package init(_ data: Data, fileExtension: String) throws {
        switch fileExtension.lowercased() {
        case "excalidraw": excalidraw = try Excalidraw.drawing(from: data)
        case "mmd", "mermaid":
            guard let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
            if let drawing = Self(sequence: text) {
                self = drawing
            } else if let chart = MermaidFlowchart(text) {
                items = chart.items()
            } else {
                throw CocoaError(.fileReadCorruptFile)
            }
        default: items = try JSONCanvas.items(from: data)
        }
    }

    init(_ chart: MermaidFlowchart) { items = chart.items() }

    /// `nil` when `text` is no sequence diagram, or one with nobody in it.
    package init?(sequence text: String) {
        guard SequenceDiagram.isWritten(in: text) else { return nil }
        let read = SequenceDiagram.reading(text)
        guard !read.diagram.isEmpty else { return nil }
        (items, problems) = (read.diagram.items(), read.problems)
    }

    /// Whether there is nothing in it, not even a picture that cannot be read.
    package var isEmpty: Bool {
        guard let excalidraw else { return items.isEmpty }
        let (known, skipped) = excalidraw.items()
        return known.isEmpty && skipped == 0
    }
}

public extension AppModel {
    /// Adds the contents of a `.canvas`, `.excalidraw` or `.mmd` file to the middle of the view, as one undo step.
    func importDrawing(_ data: Data, fileExtension: String) async {
        guard editor != nil else { return }
        do {
            // Large drawings take a while to read, so not on the main thread.
            let drawing = try await Task.detached { try ImportedDrawing(data, fileExtension: fileExtension) }.value
            if drawing.isEmpty {
                error = "There is nothing to import in that file."
            } else {
                await place(drawing, at: nil)
            }
        } catch {
            self.error = "That file could not be read."
        }
    }

    /// Adds a drawing around `point`, or else in the middle of the view, as one undo step, and says so if pictures
    /// were left out.
    internal func place(_ drawing: ImportedDrawing, at point: Point?) async {
        guard let editor else { return }
        var (items, skipped) = (drawing.items, 0)
        if let pictures = drawing.excalidraw {
            let assets = await store(pictures.files, on: editor)
            (items, skipped) = pictures.items(placing: assets)
        }
        // The board may have closed while this ran.
        guard self.editor === editor else { return }
        if skipped > 0 {
            error = skipped == 1 ? "1 image could not be imported." : "\(skipped) images could not be imported."
        }
        if let words = Self.words(for: drawing.problems) { error = words }
        place(items, on: editor, at: point)
    }

    /// What was left out of a text, of which the rest is on the board.
    private static func words(for problems: [SequenceProblem]) -> String? {
        guard !problems.isEmpty else { return nil }
        let more = problems.count > 3 ? "\nThere are \(problems.count - 3) more." : ""
        return "Some of the text could not be used.\n" + problems.prefix(3).map(\.text).joined(separator: "\n") + more
    }

    /// Keeps the readable pictures among `files` in the board, and returns their asset names by file name.
    private func store(_ files: [String: Data], on editor: Editor) async -> [String: String] {
        guard !files.isEmpty else { return [:] }
        let pictures = await Task.detached { ImportedPicture.read(files) }.value
        let store = await library.store(for: editor.board.id)
        var assets: [String: String] = [:]
        var decoded: [String: CGImage] = [:]
        for (file, picture) in pictures {
            // One that cannot be saved is reported with the unreadable ones.
            guard let asset = try? await store.addAsset(picture.data) else { continue }
            assets[file] = asset
            decoded[asset] = picture.image
        }
        if self.editor === editor { images.merge(decoded) }
        return assets
    }

    private func place(_ items: [Item], on editor: Editor, at point: Point?) {
        guard let first = items.first else { return }
        let area = items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }
        let shift = (point ?? visibleRect?.center ?? .zero) - area.center
        controller?.tool = .select
        let layer = editor.activeLayer
        let placed = items.map { item in
            var next = item
            next.frame = next.frame.offsetBy(shift)
            next.meta.layer = layer
            return next
        }
        editor.change { $0.items.append(contentsOf: placed) }
        // The frame of a diagram stands for all of it.
        editor.selection = Set(placed.filter { $0.meta.part == nil || $0.isContainer }.map(\.id))
        show(area.offsetBy(shift).insetBy(-40))
    }
}
