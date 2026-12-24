#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import CoreGraphics
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct ImageCreationTests {
        private func withBoard(_ body: @MainActor (AppModel, Editor) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            try await body(model, try #require(model.editor))
            await model.close()
        }

        private func note(_ text: String, x: Double) -> Item.Content {
            .sticky(Sticky(frame: Rect(x: x, y: 0, width: 50, height: 50), text: text))
        }

        @Test func wordsAndSketchesInTheSelectionAreTheStartingPoint() async throws {
            try await withBoard { model, editor in
                #expect(model.imageRequest() == ImageRequest())
                let lighthouse = editor.insert(note("a lighthouse", x: 0))
                let dusk = editor.insert(note("at dusk", x: 100))
                editor.insert(note("shopping list", x: 200))
                editor.selection = [dusk, lighthouse]
                #expect(model.imageRequest() == ImageRequest(concept: "a lighthouse, at dusk"))

                let point = { (x: Double) in
                    StrokePoint(
                        x: x, y: 400, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0,
                        altitude: 1, secondaryScale: 1, threshold: 0)
                }
                let line = Stroke(
                    inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
                    points: [point(0), point(90)])
                editor.selection.insert(editor.insert(.ink([line]), select: false))
                let request = model.imageRequest()
                let sketch = try #require(request.sketch)
                let image = try #require(Exporter.decode(try Data(contentsOf: sketch)))
                #expect(image.width > image.height, "only the drawing, not the notes above it")
                request.discard()
                #expect(!FileManager.default.fileExists(atPath: sketch.path))
            }
        }

        @Test func aFinishedImageLandsOnTheBoardAndLeavesNoFileBehind() async throws {
            try await withBoard { model, editor in
                let shape = Shape(kind: .star, frame: Rect(x: 0, y: 0, width: 40, height: 40))
                let png = try Exporter.png(Board(title: "", items: [Item(content: .shape(shape))]))
                let url = URL.temporaryDirectory.appending(path: "made-\(UUID().uuidString).png")
                try png.write(to: url)
                await model.takeCreatedImage(at: url)
                #expect(editor.board.assets.count == 1 && model.error == nil)
                #expect(!FileManager.default.fileExists(atPath: url.path))
                await model.takeCreatedImage(at: url)
                #expect(editor.board.items.count == 1 && model.error == "The image could not be read.")
            }
        }
    }
#endif
