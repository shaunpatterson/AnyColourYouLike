import Foundation

@testable import AnyColourCore

/// A page of two lines, "The quick brown" over "fox jumps high", 400 wide and 400 high at the origin of a board.
/// Each word is 100 by 40 with 20 between, and the lines begin at (20, 40) and (20, 100).
struct PassageFixture {
    static let asset = String(repeating: "a", count: 64)
    static let text = PageText(
        ["The", "quick", "brown", "fox", "jumps", "high"].enumerated().map { i, word in
            PageText.Word(
                word,
                box: Rect(x: Double(i % 3) * 0.3 + 0.05, y: Double(i / 3) * 0.15 + 0.1, width: 0.25, height: 0.1))
        })

    let editor = Editor(board: Board(title: ""))
    let controller: CanvasController
    let page: UUID

    init() {
        controller = CanvasController(editor: editor)
        controller.snapsToItems = false
        page = editor.insert(.picture(Self.picture))
        editor.selection = []
    }

    static var picture: Picture { Picture(frame: tableBox(0, 0, 400, 400), asset: asset, page: 3) }

    @discardableResult
    func begin() -> Bool { controller.beginPickingWords(on: page, Self.text) }

    func drag(_ from: Point, _ to: Point) {
        controller.pointerDown(at: from, time: 0)
        controller.pointerMoved(to: to, time: 0.1)
        controller.pointerUp(at: to, time: 0.2)
    }

    func tap(_ place: Point, extending: Bool) {
        controller.pointerDown(at: place, time: 0, extending: extending)
        controller.pointerUp(at: place, time: 0.1)
    }

    /// The middle of a word on the board, while the page is where it began.
    func middle(_ word: Int) -> Point { at(70 + Double(word % 3) * 120, 60 + Double(word / 3) * 60) }

    /// Picks words by dragging from the middle of one to the middle of another.
    func pick(_ from: Int, _ to: Int) { drag(middle(from), middle(to)) }

    /// Picks "quick brown" and makes a note of it.
    func note() throws -> UUID {
        begin()
        pick(1, 2)
        guard let made = controller.makeNoteFromPassage() else { throw Missing() }
        controller.endPickingWords()
        return made
    }

    struct Missing: Error {}

    func cover(_ box: Rect) -> UUID {
        let id = editor.insert(.shape(Shape(kind: .rectangle, frame: box)))
        editor.setCover(true)
        editor.selection = []
        return id
    }

    func change(_ body: (inout Item) -> Void) {
        editor.change { board in
            if let i = board.items.firstIndex(where: { $0.id == page }) { body(&board.items[i]) }
        }
    }

    func go(_ note: UUID) -> Bool { controller.goToSource(of: note, viewWidth: 800, viewHeight: 600) }
}
