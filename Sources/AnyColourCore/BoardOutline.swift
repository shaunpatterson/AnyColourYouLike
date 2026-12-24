import Foundation

/// The board as a list: frames, the groups and items in them, and the lines that leave each item. Everything is in
/// the order Tidy Up reads it in.
///
/// Every item on show is in it exactly once, whatever state a file is in: also when frames hold each other, or lines
/// go round in circles. Only the writing on a note is not, because it is what the note says. A line is under the item
/// it starts from; one attached to nothing is among the items.
public struct BoardOutline: Sendable {
    public struct Row: Equatable, Identifiable, Sendable {
        public enum Kind: Sendable { case frame, group, item, line }

        /// The item's identifier, or the group's.
        public let id: UUID
        public let kind: Kind
        /// How many rows it is inside.
        public let depth: Int
        public let parent: UUID?
        /// Where the item is in the board; `nil` for a group.
        package let position: Int?
        /// How many rows directly inside it are not lines leaving it.
        public internal(set) var itemCount = 0
        public internal(set) var lineCount = 0

        public var hasRowsInside: Bool { itemCount + lineCount > 0 }
    }

    /// How a line joins an item to another, as the item has it.
    public struct Link: Equatable, Sendable {
        public enum Way: CaseIterable, Sendable { case leadsTo, comesFrom, joins }

        public let line: UUID
        public let way: Way
        /// What is at the other end.
        public let item: UUID
    }

    public let rows: [Row]
    /// What drawings and pictures say, for those that have been read, and what is written on notes, by the note.
    public var words: [UUID: String] = [:]
    /// Items whose words are not to be given away, because a cover hides them.
    public internal(set) var hidden: Set<UUID> = []
    let board: Board
    /// Where each row is in `rows`.
    let places: [UUID: Int]
    /// The lines between each item and others, in the order they were drawn.
    package let links: [UUID: [Link]]

    public init(_ board: Board) { self.init(board, bounds: board.items.map(\.bounds)) }

    /// `bounds` are those of the board's items.
    init(_ board: Board, bounds: [Rect]) {
        var builder = OutlineBuilder(board, bounds: bounds)
        rows = builder.build()
        links = builder.links
        places = Dictionary(uniqueKeysWithValues: rows.enumerated().map { ($1.id, $0) })
        self.board = board
    }

    public func row(_ id: UUID) -> Row? { places[id].map { rows[$0] } }

    package func item(_ id: UUID) -> Item? { row(id)?.position.map { board.items[$0] } }

    /// The row and the rows inside it, as places in `rows`.
    func branch(of id: UUID) -> Range<Int> {
        guard let start = places[id] else { return 0..<0 }
        let end = rows[(start + 1)...].firstIndex { $0.depth <= rows[start].depth } ?? rows.count
        return start..<end
    }

    /// The rows directly inside `parent`, or at the top, whose order is that of their places on the board. Not lines,
    /// which go where they lead, nor what is in the cells of a table.
    public func siblings(in parent: UUID?) -> [UUID] {
        if let parent, let item = item(parent), !item.isContainer { return [] }
        return rows.filter { $0.parent == parent && $0.kind != .line }.map(\.id)
    }

    /// The nearest frame around the row.
    public func frame(around id: UUID) -> UUID? {
        var above = row(id)?.parent.flatMap(row)
        while let row = above, row.kind != .frame { above = row.parent.flatMap(self.row) }
        return above?.id
    }

    /// The row that is all of `selection`: an item, or a group with every member.
    public func row(selected selection: Set<UUID>) -> Row? {
        guard let id = selection.first else { return nil }
        if selection.count == 1 { return row(id) }
        guard let group = item(id)?.group, let row = row(group), row.kind == .group else { return nil }
        return members(of: group) == selection ? row : nil
    }

    /// The items a row stands for: itself, or all that is grouped.
    func members(of id: UUID) -> Set<UUID> {
        guard row(id)?.kind == .group else { return [id] }
        return Set(board.items.filter { $0.group == id }.map(\.id))
    }
}
