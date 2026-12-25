import Foundation

/// The box of one line of a checklist on the board.
public struct CheckBox: Hashable, Sendable {
    public var item: UUID
    public var line: Int

    public init(item: UUID, line: Int) { (self.item, self.line) = (item, line) }
}

/// Somebody wants to choose a date for these lines.
public struct DueRequest: Identifiable {
    public let id = UUID()
    public let boxes: [CheckBox]
}

/// Dates on the lines of checklists.
public extension CanvasController {
    /// The box a finger or pointer is on, if it may be changed.
    func checkBox(under view: Point) -> CheckBox? {
        isOnGeometry(view) ? nil : checkBox(at: viewport.toBoard(view))
    }

    /// The checklist lines the cursor or selection is in while typing, or else all those of the selected items.
    var boxesInHand: [CheckBox] {
        if let typing {
            let content = typing.content
            return content.checklist(in: content.lines(in: typing.selection)).map {
                CheckBox(item: typing.item, line: $0)
            }
        }
        return editor.selectedItems.filter(editor.board.isEditable).flatMap { item in
            guard item.content.formatting != nil, let rich = item.content.richText else { return [CheckBox]() }
            return rich.checklist(in: 0...rich.lineCount - 1).map { CheckBox(item: item.id, line: $0) }
        }
    }

    /// When each of these lines is due.
    func dues(of boxes: [CheckBox]) -> [DueDate?] {
        boxes.map { editor.item($0.item)?.content.richText?.line($0.line).due }
    }

    /// Says when lines are due, or with `nil` that they no longer are.
    func setDue(_ due: DueDate?, of boxes: [CheckBox]) {
        // Part of the undo step for all that is typed.
        if typing != nil { editor.beginTransaction() }
        editor.setDue(due, of: boxes)
    }

    func askForDue(of boxes: [CheckBox]) { if !boxes.isEmpty { dueRequest = DueRequest(boxes: boxes) } }

    // MARK: Words from a menu

    /// Puts words where the cursor is, or on the board around `middle` when nothing is being typed.
    func insertWords(_ words: String, around middle: Point) {
        if let typing {
            typing.insert(words)
        } else if editingItem != nil {
            wordsForField = words
        } else {
            let size = (styles.text ?? TextStyle()).size
            var frame = textFrame(at: middle)
            // Wide enough for one line, going by how wide letters usually are.
            frame.width = max(frame.width, Double(words.count) * size * 0.65 + 16)
            frame.height = max(frame.height, size * 1.4 + 16)
            var box = styles.text(frame: frame.offsetBy(middle - frame.center))
            box.text = words
            create(.text(box), edit: false)
        }
    }
}

extension RichText {
    /// Those of these lines that have a box.
    func checklist(in range: ClosedRange<Int>) -> [Int] { range.filter { line($0).list == .checklist } }
}
