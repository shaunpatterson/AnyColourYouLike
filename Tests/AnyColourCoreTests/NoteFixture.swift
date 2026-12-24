import Foundation

@testable import AnyColourCore

/// A board with a note 200 wide and high, and words written on it.
struct NoteFixture {
    let editor: Editor
    let note: UUID

    init() {
        editor = Editor(board: Board(title: ""))
        note = editor.insert(.sticky(Sticky(frame: tableBox(0, 0, 200, 200))), select: false)
    }

    /// Writes a line from one place to another, and returns the drawing it is in.
    @discardableResult
    func write(_ x: Double, _ y: Double, to endX: Double, _ endY: Double) -> UUID {
        let before = Set(editor.board.items.map(\.id))
        let stroke = inkLine(x, y, to: endX, endY)
        editor.addStroke(stroke)
        return editor.board.items.first { !before.contains($0.id) }?.id
            ?? editor.board.items.last { $0.strokes.contains { $0.points == stroke.points } }?.id ?? note
    }

    func home(_ id: UUID) -> UUID? { editor.item(id)?.meta.container }
    func start(_ id: UUID) -> Point { editor.item(id)?.strokes.first?.boardPoints.first ?? Point(x: -9_999, y: 0) }
    func end(_ id: UUID) -> Point { editor.item(id)?.strokes.last?.boardPoints.last ?? Point(x: -9_999, y: 0) }
    var order: [UUID] { editor.board.items.map(\.id) }

    func move(_ ids: UUID..., by x: Double, _ y: Double) {
        editor.selection = Set(ids)
        editor.move(by: Point(x: x, y: y))
    }

    /// As when somebody drags: in many small steps, which are one to undo.
    func drag(_ id: UUID, by x: Double, _ y: Double) {
        editor.selection = [id]
        editor.beginTransaction()
        for _ in 0..<10 { editor.move(by: Point(x: x / 10, y: y / 10)) }
        editor.endTransaction()
    }
}

/// A straight stroke that no other is like.
func inkLine(_ x: Double, _ y: Double, to endX: Double, _ endY: Double) -> Stroke {
    var stroke = pen([Point(x: x, y: y), Point(x: endX, y: endY)])
    stroke.randomSeed = UInt32(abs(x * 7 + y * 131 + endX * 1_009 + endY * 7_919).rounded()) &+ 1
    return stroke
}

extension Item {
    var strokes: [Stroke] { if case .ink(let strokes) = content { strokes } else { [] } }
}
