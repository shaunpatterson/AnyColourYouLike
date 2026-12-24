import AnyColourCanvas
import AnyColourCore
import Foundation
import ImagePlayground
import SwiftUI

/// What Image Playground starts from.
struct ImageRequest: Equatable {
    /// Words from the selected notes.
    var concept: String?
    /// A temporary picture of the selected sketch.
    var sketch: URL?

    func discard() {
        if let sketch { try? FileManager.default.removeItem(at: sketch) }
    }
}

extension AppModel {
    /// Pixels. Image Playground only takes the gist of a sketch.
    private static let sketchSide = 2_048.0

    /// Words come from selected notes, and a sketch from selected drawings and pictures. Nothing selected starts blank.
    func imageRequest() -> ImageRequest {
        guard let editor else { return ImageRequest() }
        let words = editor.assistantNotes.map(\.text).joined(separator: ", ")
        let drawn = editor.selectedItems.filter { item in
            switch item.content {
            case .ink, .picture: true
            default: false
            }
        }
        var request = ImageRequest(concept: words.isEmpty ? nil : words)
        guard !drawn.isEmpty else { return request }
        var board = editor.board
        (board.items, board.scenes, board.showsGrid) = (drawn, [], false)
        guard let url = try? scratch.makeFolder().appending(path: "sketch.png"),
            let png = try? Exporter.png(board, images: images, longestSide: Self.sketchSide),
            (try? png.write(to: url, options: .atomic)) != nil
        else { return request }
        request.sketch = url
        return request
    }

    /// Puts a picture Image Playground made on the board, and deletes its temporary file.
    func takeCreatedImage(at url: URL) async {
        let data = try? Data(contentsOf: url)
        try? FileManager.default.removeItem(at: url)
        guard let data else {
            error = "The image could not be read."
            return
        }
        await insertFile(data)
    }
}

/// Opens Image Playground, where the device and the person's settings allow it.
struct CreateImageButton: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        let isSupported = ImagePlaygroundViewController.isAvailable
        MenuCommand("Create Image…", systemImage: "apple.image.playground") {
            board.panels.creatingImage = board.model.imageRequest()
        }
        .disabled(!isSupported)
        .accessibilityHint(isSupported ? "" : "Needs Apple Intelligence")
        .accessibilityIdentifier("createImage")
    }
}

struct ImageCreation: ViewModifier {
    let model: AppModel
    @Binding var request: ImageRequest?

    private var isPresented: Binding<Bool> {
        Binding(get: { request != nil }, set: { if !$0 { finish() } })
    }

    func body(content: Content) -> some View {
        if let sketch = request?.sketch {
            content.imagePlaygroundSheet(
                isPresented: isPresented, concepts: concepts, sourceImageURL: sketch, onCompletion: take)
        } else {
            content.imagePlaygroundSheet(isPresented: isPresented, concepts: concepts, onCompletion: take)
        }
    }

    private var concepts: [ImagePlaygroundConcept] {
        request?.concept.map { [.extracted(from: $0, title: nil)] } ?? []
    }

    private func take(_ url: URL) {
        finish()
        Task { await model.takeCreatedImage(at: url) }
    }

    private func finish() {
        request?.discard()
        request = nil
    }
}
