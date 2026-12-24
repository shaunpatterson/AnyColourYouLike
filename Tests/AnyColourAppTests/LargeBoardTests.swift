import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourUI

private func note(_ x: Double, _ y: Double) -> Item {
    Item(content: .sticky(Sticky(frame: Rect(x: x, y: y, width: 100, height: 100), color: .blue)))
}

@MainActor
struct LargeBoardTests {
    @Test func theMinimapFollowsTheBoardAndLeavesOutHiddenLayers() throws {
        let layer = Layer(name: "l")
        var hidden = note(800, 0)
        hidden.meta.layer = layer.id
        let editor = Editor(board: Board(title: "t", items: [note(0, 0), hidden], layers: [layer]))
        let picture = MinimapPicture()
        func isMarked(_ x: Double) throws -> Bool {
            let world = Rect(x: 0, y: 0, width: 1_000, height: 100)
            let image = try #require(picture.image(of: editor, world: world, scale: 0.1))
            let bytes = try #require(image.dataProvider?.data) as Data
            return bytes[image.height / 2 * image.bytesPerRow + Int(x * 0.1 * 2) * 4 + 3] > 0
        }
        #expect(try isMarked(50) && isMarked(850))
        editor.setLayer(layer.id, hidden: true)
        #expect(try isMarked(50) && !isMarked(850))
        editor.selectAll()
        editor.move(by: Point(x: 400, y: 0))
        #expect(try !isMarked(50) && isMarked(450))
    }

    @Test func thePictureOfALargeBoardIsBroughtUpToDateWhenItIsClosed() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "large-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.newBoard()
        let editor = try #require(model.editor)
        editor.change { board in board.items = (0..<600).map { note(Double($0 % 30) * 120, Double($0 / 30) * 120) } }
        await model.flush()
        func picture() async throws -> CGImage {
            let info = try #require(model.boards.first)
            return try #require(await model.thumbnail(for: info))
        }
        let wide = try await picture()
        #expect(wide.width > wide.height)
        editor.change { board in board.items.removeAll { $0.frame.x > 0 } }
        editor.duplicate()
        editor.change { board in board.items += (0..<600).map { note(0, Double($0) * 120) } }
        await model.flush()
        #expect(try await picture() === wide, "not while it is being changed")
        await model.close()
        let tall = try await picture()
        #expect(tall.width < tall.height)
    }

    @Test func theCanvasIsDrawnSharpOnceAPinchComesToRest() async {
        let painter = CanvasPainter()
        await confirmation { redrawn in
            await withCheckedContinuation { done in
                painter.pinched { Issue.record("the pinch was not over") }
                painter.pinched {
                    redrawn()
                    done.resume()
                }
                #expect(painter.isZooming)
            }
        }
        #expect(!painter.isZooming)
    }
}
