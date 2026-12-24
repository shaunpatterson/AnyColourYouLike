import Foundation
import Testing

@testable import AnyColourCore

/// A valve as an engineer might keep it: two boxes joined by an arrow, words with some of them bold, ink, a covered
/// answer and a ruled page, all in one group.
func valve() -> Editor {
    let editor = Editor(board: Board(title: "Plant"))
    let (left, right) = (editor.insert(sharedBox(1_000, "in")), editor.insert(sharedBox(1_200, "out")))
    var line = Connector(
        start: Connector.End(item: left, point: .zero), end: Connector.End(item: right, point: .zero, arrow: true))
    (line.label, line.dash) = ("flow", .dashed)
    editor.insert(.connector(line))
    var words = Item.Content.text(TextBox(frame: Rect(x: 1_000, y: 80, width: 200, height: 40)))
    words.richText = RichText("Gate valve", bold: "valve")
    editor.insert(words)
    editor.insert(.ink([sharedStroke(140, seed: 7)]))
    var page = Shape(kind: .rectangle, frame: Rect(x: 1_000, y: 200, width: 90, height: 90), fill: .white)
    page.ruling = .grid
    let answer = editor.insert(.shape(page))
    editor.selection = [answer]
    editor.setCover(true)
    editor.selectAll()
    editor.group()
    return editor
}

extension Editor {
    var contents: ShapeContents { get throws { try ShapeContents(selectedWithContents, pictures: [:]) } }
}

/// A shape that is only a box with a word on it.
func boxShape(_ word: String) throws -> ShapeContents {
    try ShapeContents([Item(content: sharedBox(0, word))], pictures: [:])
}

extension Library {
    @discardableResult
    func keep(_ names: String...) async throws -> [MyShape] {
        for name in names { try await shapes.add(boxShape(name), named: name) }
        return await shapes.shapes
    }

    func shapeNames() async -> [String] { await shapes.shapes.map(\.name) }
}
