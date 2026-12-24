import AnyColourCore
import CoreGraphics
import Foundation

public extension AppModel {
    /// Adds the contents of a `.canvas` or `.excalidraw` file to the middle of the view, as one undo step.
    func importDrawing(_ data: Data, fileExtension: String) async {
        guard let editor else { return }
        var items: [Item]
        var skipped = 0
        do {
            if fileExtension.lowercased() == "excalidraw" {
                // Large drawings take a while to read, so not on the main thread.
                let drawing = try await Task.detached { try Excalidraw.drawing(from: data) }.value
                let assets = await store(drawing.files, on: editor)
                (items, skipped) = drawing.items(placing: assets)
            } else {
                items = try JSONCanvas.items(from: data)
            }
        } catch {
            self.error = "That file could not be read."
            return
        }
        // The board may have closed while this ran.
        guard self.editor === editor else { return }
        if skipped > 0 {
            error = skipped == 1 ? "1 image could not be imported." : "\(skipped) images could not be imported."
        }
        guard !items.isEmpty else {
            if skipped == 0 { error = "There is nothing to import in that file." }
            return
        }
        place(items, on: editor)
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
        if self.editor === editor { images.merge(decoded) { known, _ in known } }
        return assets
    }

    private func place(_ items: [Item], on editor: Editor) {
        guard let first = items.first else { return }
        let area = items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }
        let shift = (visibleRect?.center ?? .zero) - area.center
        controller?.tool = .select
        let layer = editor.activeLayer
        let placed = items.map { item in
            var next = item
            next.frame = next.frame.offsetBy(shift)
            next.meta.layer = layer
            return next
        }
        editor.change { $0.items.append(contentsOf: placed) }
        editor.selection = Set(placed.map(\.id))
        show(area.offsetBy(shift).insetBy(-40))
    }
}
