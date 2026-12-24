import Foundation

/// A line of a checklist that has not been ticked, on some board.
public struct ToDo: Equatable, Sendable, Identifiable {
    /// Where it is.
    public struct Place: Hashable, Sendable {
        public let board: UUID
        public let box: CheckBox

        public init(board: UUID, box: CheckBox) { (self.board, self.box) = (board, box) }
    }

    /// The parts of the list, in order.
    public enum Part: CaseIterable, Sendable { case overdue, today, later, undated }

    public let id: Place
    public let words: String
    public let due: DueDate?
    public let boardTitle: String
    /// How far from the back its item is on the board.
    public let depth: Int
    /// `false` when the item or its layer is locked on the board.
    public let isEditable: Bool

    /// A line due earlier today still belongs to today.
    public func part(today: DueDate) -> Part {
        guard let day = due?.wholeDay else { return .undated }
        if day == today.wholeDay { return .today }
        return day < today.wholeDay ? .overdue : .later
    }
}

/// Every line still to be done, and what had to be left out.
public struct ToDoList: Equatable, Sendable {
    /// Board by board, the one changed last first, and within a board back to front.
    public internal(set) var toDos: [ToDo] = []
    public internal(set) var lockedBoards = 0
    public internal(set) var unreadableBoards = 0

    public init() {
        // Nothing found yet.
    }

    /// Without anything from one board.
    public mutating func forget(board: UUID) { toDos.removeAll { $0.id.board == board } }
}

public extension Board {
    /// Every line with an empty box and some words beside it.
    var toDos: [ToDo] {
        items.enumerated().flatMap { depth, item -> [ToDo] in
            guard let lines = item.content.formatting?.lines,
                lines.contains(where: { $0.list == .checklist && $0.checked != true }),
                let rich = item.content.richText
            else { return [] }
            let texts = rich.lineTexts
            return texts.indices.compactMap { index in
                let line = rich.line(index)
                guard line.list == .checklist, line.checked != true,
                    let words = texts[index].nilIfBlank
                else { return nil }
                return ToDo(
                    id: ToDo.Place(board: id, box: CheckBox(item: item.id, line: index)), words: words, due: line.due,
                    boardTitle: title, depth: depth, isEditable: isEditable(item))
            }
        }
    }
}

private extension String {
    var nilIfBlank: String? {
        let words = trimmingCharacters(in: .whitespaces)
        return words.isEmpty ? nil : words
    }
}

public extension Editor {
    /// Ticks a line of the to-do list on its board, or takes the tick away. `false` if it is not there any more, or
    /// may not be changed.
    func setTicked(_ ticked: Bool, _ toDo: ToDo) -> Bool {
        guard let item = item(toDo.id.box.item), board.isEditable(item), let rich = item.content.richText else {
            return false
        }
        let texts = rich.lineTexts
        let same = texts.indices.filter { index in
            let line = rich.line(index)
            return line.list == .checklist && (line.checked == true) != ticked
                && texts[index].trimmingCharacters(in: .whitespaces) == toDo.words
        }
        // Lines may have come or gone above it. Of two that read the same, neither is certain to be the one.
        guard let line = same.first(where: { $0 == toDo.id.box.line }) ?? (same.count == 1 ? same.first : nil) else {
            return false
        }
        toggleCheck(line: line, of: item.id)
        return true
    }
}
