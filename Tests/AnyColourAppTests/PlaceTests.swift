import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

@MainActor
struct PlaceTests {
    @Test func aBoardOpensWhereItWasLeftAlsoAfterQuitting() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.newBoard()
        let id = try #require(model.openID)
        for x in [0.0, 5_000] {
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: x, y: 0, width: 100, height: 100))))
        }
        let left = Viewport(origin: Point(x: 4_900, y: -50), zoom: 2.5)
        model.controller?.viewport = left
        await model.close()
        await model.open(id)
        #expect(model.controller?.viewport == left)

        // Quitting saves, and closes nothing.
        model.controller?.viewport.origin.x = 4_950
        await model.flush()
        let later = try AppModel(root: root)
        await later.open(id)
        #expect(later.controller?.viewport.origin == Point(x: 4_950, y: -50))

        // What was there has gone.
        later.editor?.selection = Set(later.editor?.board.items.suffix(1).map(\.id) ?? [])
        later.editor?.delete()
        await later.close()
        await later.open(id)
        #expect(later.visibleRect?.contains(Point(x: 50, y: 50)) == true)
    }
}
