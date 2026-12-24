import Foundation

@testable import AnyColourCore

/// A board with a 400 by 300 frame at the origin and whatever notes a test adds.
struct FrameFixture {
    let editor = Editor(board: Board(title: ""))
    let frame: UUID

    init() { frame = editor.addFrame(tableBox(0, 0, 400, 300)) }

    /// A note 50 wide and high.
    @discardableResult
    func note(_ x: Double, _ y: Double) -> UUID { note(x, y, side: 50, color: .yellow) }

    @discardableResult
    func note(_ x: Double, _ y: Double, side: Double, color: RGBA) -> UUID {
        editor.insert(.sticky(Sticky(frame: tableBox(x, y, side, side), color: color)))
    }

    func box(_ id: UUID) -> Rect { editor.item(id)?.frame ?? tableBox(-1, -1, -1, -1) }
    func corner(_ id: UUID) -> Point { Point(x: box(id).x, y: box(id).y) }
    func home(_ id: UUID) -> UUID? { editor.item(id)?.meta.container }
    var order: [UUID] { editor.board.items.map(\.id) }

    func move(_ ids: UUID..., by x: Double, _ y: Double) {
        editor.selection = Set(ids)
        editor.move(by: Point(x: x, y: y))
    }
}

/// A frame as a file or another device may describe it.
func strangeFrame(_ id: UUID, _ box: Rect, in container: UUID?) -> Item {
    var shape = Shape(kind: .rectangle, frame: box, text: "F")
    shape.container = true
    var item = Item(id: id, content: .shape(shape))
    item.meta.container = container
    return item
}

func heldNote(_ box: Rect, in container: UUID?) -> Item {
    var item = Item(content: .sticky(Sticky(frame: box)))
    item.meta.container = container
    return item
}
