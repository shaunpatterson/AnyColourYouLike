import Foundation

/// A first board with five small things to try. Its list ticks itself as each is done.
public enum StarterBoard {
    /// In the order of the lines.
    enum Task: Int, CaseIterable {
        case draw, note, move, undo, zoom

        var words: String {
            switch self {
            case .draw: "Draw something"
            case .note: "Add a sticky note and write on it"
            case .move: "Move the yellow note into the box"
            case .undo: "Undo that, and redo it"
            case .zoom: "Pinch to zoom out and in"
            }
        }

        #if os(macOS)
            static let zoomWords = "Zoom out and in with View → Zoom Out"
        #endif
    }

    // The same on every copy of the board, so that it is known again after a relaunch or on another device.
    static let list = fixed(1)
    static let note = fixed(2)
    private static let box = fixed(3)

    private static func fixed(_ last: UInt8) -> UUID {
        UUID(uuid: (0x5A, 0x7A, 0x27, 0xB0, 0xA2, 0xD0, 0x4C, 0x0D, 0x9A, 0x11, 0, 0, 0, 0, 0, last))
    }

    // Taller than wide, so that it is shown in the middle, clear of the controls at the sides.
    static let noteFrame = Rect(x: 0, y: 240, width: 150, height: 150)
    static let boxFrame = Rect(x: 250, y: 220, width: 190, height: 190)

    /// Puts what there is to try on an empty board.
    public static func fill(_ board: Board) -> Board {
        let words = Task.allCases.map { task in
            #if os(macOS)
                task == .zoom ? Task.zoomWords : task.words
            #else
                task.words
            #endif
        }
        var tasks = TextBox(
            frame: Rect(x: 0, y: 0, width: 440, height: 190), text: words.joined(separator: "\n"),
            style: TextStyle(size: 20))
        tasks.formatting = TextFormatting(lines: words.map { _ in TextLine(list: .checklist) })
        let hint = TextBox(
            frame: Rect(x: 0, y: 440, width: 440, height: 60),
            text: "Looking for something? Open More and choose Find a Tool. Delete this board whenever you like.",
            style: TextStyle(size: 15, color: .gray))
        let target = Shape(
            kind: .roundedRectangle, frame: boxFrame, fill: nil, stroke: .gray, text: "Here",
            textStyle: TextStyle(alignment: .center, color: .gray))
        var next = board
        next.items = [
            Item(id: list, content: .text(tasks)), Item(content: .text(hint)), Item(id: box, content: .shape(target)),
            Item(id: note, content: .sticky(Sticky(frame: noteFrame, text: "Move me"))),
        ]
        return next
    }

    /// Whether the board still has the list, with something left on it.
    static func left(on board: Board) -> [Task] {
        guard let text = board.items.first(where: { $0.id == list })?.content.richText else { return [] }
        return Task.allCases.filter {
            text.line($0.rawValue).list == .checklist && text.line($0.rawValue).checked != true
        }
    }
}

public extension CanvasController {
    /// Whether there is something left to try, and so something to watch for.
    var isStarting: Bool { !StarterBoard.left(on: editor.board).isEmpty }

    /// Ticks what has been tried on a starter board. `zoom` is what it was when the board opened.
    func tickStarter(from zoom: Double) {
        let board = editor.board
        let done = StarterBoard.left(on: board).filter { task in
            switch task {
            case .draw: board.items.contains { if case .ink = $0.content { true } else { false } }
            case .note: board.items.contains { $0.id != StarterBoard.note && $0.isWrittenNote }
            case .move:
                StarterBoard.boxFrame.intersects(editor.item(StarterBoard.note)?.frame ?? StarterBoard.noteFrame)
            case .undo: editor.canRedo
            case .zoom: abs(viewport.zoom / zoom - 1) > 0.1
            }
        }
        guard !done.isEmpty, !isDragging else { return }
        var next = board
        for i in next.items.indices where next.items[i].id == StarterBoard.list {
            for task in done { next.items[i].content.richText?.toggleCheck(line: task.rawValue) }
        }
        // Not a step of the person's own, so that undo takes back what they did.
        editor.integrate(next)
    }
}

private extension Item {
    var isWrittenNote: Bool { if case .sticky(let note) = content { !note.text.isEmpty } else { false } }
}
