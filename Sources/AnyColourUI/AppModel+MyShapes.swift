import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// The person's own shapes. What goes wrong is thrown, because a sheet has to say so itself: no alert can open over it.
extension AppModel {
    private static let pictureSide = 320.0
    /// Far more than are on screen at once.
    private static let pictureLimit = 200

    /// What is selected, ready to be kept as a shape.
    func contentsOfSelection() async throws -> ShapeContents {
        guard let editor else { throw MyShapeError.nothingSelected }
        return try await library.contents(of: editor.selectedWithContents, on: editor.board.id)
    }

    func keepShape(_ contents: ShapeContents, as name: String) async throws {
        try await library.shapes.add(contents, named: name)
        await shapesChanged()
    }

    func renameShape(_ shape: MyShape, to name: String) async throws {
        try await library.shapes.rename(shape.id, to: name)
        await shapesChanged()
    }

    func deleteShape(_ shape: MyShape) async throws {
        try await library.shapes.delete(shape.id)
        await shapesChanged()
    }

    /// Puts a copy in the middle of the view.
    func insert(_ shape: MyShape) async throws {
        guard let controller, !controller.editor.isReadOnly else { return }
        let contents = try await library.shapes.contents(of: shape)
        let store = await library.store(for: controller.editor.board.id)
        for data in contents.pictures.values { _ = try await store.addAsset(data) }
        guard self.controller === controller else { return }
        for (asset, data) in contents.pictures where !images.contains(asset) { images.add(data, as: asset) }
        controller.tool = .select
        controller.editor.insert(contents, around: visibleRect?.center ?? .zero)
    }

    /// A small picture of a shape; `nil` when it cannot be read.
    func picture(of shape: MyShape) async -> CGImage? {
        if let known = shapePictures[shape.file] { return known }
        guard let contents = try? await library.shapes.contents(of: shape) else { return nil }
        let board = Board(title: "", items: contents.items)
        guard let area = Exporter.contentRect(board) else { return nil }
        var artwork = Artwork()
        for (asset, data) in contents.pictures { artwork.add(data, as: asset) }
        let picture = await preview(of: board, area, images: artwork, longestSide: Self.pictureSide)
        if shapePictures.count >= Self.pictureLimit { shapePictures = [:] }
        shapePictures[shape.file] = picture
        return picture
    }

    // MARK: Giving shapes to others

    /// A file with some shapes in it, to save or send.
    func exportShapes(_ shapes: [MyShape]) async throws -> ExportedFile {
        let data = try await library.shapes.export(shapes)
        let name = shapes.count == 1 ? FileName.safe(shapes[0].name, or: "Shape") : "My Shapes"
        let url = try scratch.makeExportFolder().appending(path: "\(name).\(ShapeShelf.fileExtension)")
        try data.write(to: url, options: .atomic)
        return ExportedFile(url, notes: [])
    }

    /// Adds the shapes in a file. Returns what to tell the person.
    func importShapes(_ data: Data) async throws -> String {
        // Those that were added before it stopped stay.
        let outcome: Result<ShapeShelf.Arrivals, any Error>
        do { outcome = .success(try await library.shapes.add(from: data)) } catch { outcome = .failure(error) }
        await shapesChanged()
        return try outcome.get().words
    }

    // MARK: Showing them

    func showShapes() async {
        let shapes = await library.shapes.shapes
        // Setting it redraws the menus it is in, and this is asked after every change to a board.
        if shapes != myShapes { myShapes = shapes }
    }

    private func shapesChanged() async {
        await showShapes()
        syncing.schedule()
    }
}

private extension ShapeShelf.Arrivals {
    var words: String {
        var lines = [added == 1 ? "1 shape was added to My Shapes." : "\(added) shapes were added to My Shapes."]
        if known > 0 { lines.append(known == 1 ? "1 was there already." : "\(known) were there already.") }
        if unreadable > 0 { lines.append("\(unreadable) could not be read.") }
        return lines.joined(separator: " ")
    }
}
