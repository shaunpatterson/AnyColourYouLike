import Foundation

/// Sorts the items of a board into the rows of its outline.
struct OutlineBuilder {
    private enum Node {
        case item(Int)
        case group(UUID)
    }

    private struct Step {
        let node: Node
        let depth: Int
        let parent: UUID?
    }

    private let board: Board
    private let bounds: [Rect]
    /// Where the items on show are. A damaged file may use one identifier twice, and only the first can be reached.
    private var positions: [UUID: Int] = [:]
    /// What is directly in each frame and table, and at the top, back to front.
    private var contents: [UUID?: [Node]] = [:]
    private var members: [UUID: [Node]] = [:]
    private var groupBoxes: [UUID: Rect] = [:]
    /// The note that a drawing is written on. It has no row of its own there: it is some of what the note says.
    private var notes: [UUID: UUID] = [:]
    /// The lines under each item, and those between it and others.
    private var lines: [UUID: [Int]] = [:]
    private(set) var links: [UUID: [BoardOutline.Link]] = [:]
    private var rows: [BoardOutline.Row] = []
    private var done: Set<UUID> = []

    init(_ board: Board, bounds: [Rect]) {
        (self.board, self.bounds) = (board, bounds)
        for i in board.items.indices where positions[board.items[i].id] == nil && board.isVisible(board.items[i]) {
            positions[board.items[i].id] = i
        }
        for (note, writing) in board.writing where positions[note] != nil {
            for i in writing where positions.removeValue(forKey: board.items[i].id) != nil {
                notes[board.items[i].id] = note
            }
        }
        for i in board.items.indices {
            guard let group = board.items[i].group else { continue }
            groupBoxes[group] = groupBoxes[group].map { $0.union(box(ofItem: i)) } ?? box(ofItem: i)
        }
        sort()
    }

    private func isShown(_ i: Int) -> Bool { positions[board.items[i].id] == i }

    // MARK: What is in what

    private mutating func sort() {
        var free: [Int] = []
        for i in board.items.indices where isShown(i) {
            if let home = attach(i) { lines[home, default: []].append(i) } else { free.append(i) }
        }
        // One item left of a group is not a group.
        let grouped = Dictionary(grouping: free.compactMap(group(ofItem:)), by: \.self).filter { $0.value.count > 1 }
        for i in free {
            let holder = holder(ofItem: i)
            guard let group = group(ofItem: i), grouped[group] != nil else {
                contents[holder, default: []].append(.item(i))
                continue
            }
            if members[group] == nil { contents[holder, default: []].append(.group(group)) }
            members[group, default: []].append(.item(i))
        }
    }

    /// Notes what a line joins, and returns the item it goes under. `nil` for anything but a line with an end attached.
    private mutating func attach(_ i: Int) -> UUID? {
        guard case .connector(let line) = board.items[i].content else { return nil }
        let (start, end) = (target(of: line.start), target(of: line.end))
        guard let start, let end else { return start ?? end }
        func way(here: Bool, there: Bool) -> BoardOutline.Link.Way {
            here == there ? .joins : there ? .leadsTo : .comesFrom
        }
        let id = board.items[i].id
        links[start, default: []].append(
            .init(line: id, way: way(here: line.start.arrow, there: line.end.arrow), item: end))
        if start != end {
            links[end, default: []].append(
                .init(line: id, way: way(here: line.end.arrow, there: line.start.arrow), item: start))
        }
        // An arrow drawn backwards leads away from its other end.
        return line.start.arrow && !line.end.arrow ? end : start
    }

    private func target(of end: Connector.End) -> UUID? {
        end.item.map { notes[$0] ?? $0 }
            .flatMap { id in positions[id].flatMap { board.items[$0].isConnector ? nil : id } }
    }

    private func group(ofItem i: Int) -> UUID? {
        // Something in a cell goes with its table.
        guard table(ofItem: i) == nil, let group = board.items[i].group, positions[group] == nil else { return nil }
        return group
    }

    private func table(ofItem i: Int) -> UUID? {
        guard let id = board.items[i].meta.cell?.table, let place = positions[id],
            case .table = board.items[place].content
        else { return nil }
        return id
    }

    private func holder(ofItem i: Int) -> UUID? {
        if let table = table(ofItem: i) { return table }
        return board.items[i].meta.container.flatMap { id in
            positions[id].flatMap { board.items[$0].isContainer ? id : nil }
        }
    }

    // MARK: In what order

    private func box(ofItem i: Int) -> Rect { TidyLayout.room(for: board.items[i], bounds[i]) }

    private func box(of node: Node) -> Rect {
        switch node {
        case .item(let i): box(ofItem: i)
        case .group(let id): groupBoxes[id] ?? Rect(.zero, .zero)
        }
    }

    private func isLine(_ node: Node) -> Bool {
        if case .item(let i) = node { board.items[i].isConnector } else { false }
    }

    /// As they are read, and in a table cell by cell. Loose lines come before the first row that begins below them,
    /// and do not take part in finding the rows, so that these are the same as when tidying.
    private func ordered(_ nodes: [Node], inTable: Bool) -> [Node] {
        if nodes.count < 2 { return nodes }
        let solid = nodes.filter { !isLine($0) }
        let boxes = solid.map(box(of:))
        var loose = nodes.filter(isLine).sorted {
            (box(of: $0).minY, box(of: $0).minX) < (box(of: $1).minY, box(of: $1).minX)
        }[...]
        var result: [Node] = []
        for row in TidyLayout.readingRows(boxes) {
            let top = row.map { boxes[$0].minY }.min() ?? 0
            while let line = loose.first, box(of: line).minY < top { result.append(loose.removeFirst()) }
            result += row.map { solid[$0] }
        }
        result += loose
        return inTable ? byCell(result) : result
    }

    private func byCell(_ nodes: [Node]) -> [Node] {
        func place(_ node: Node) -> (Int, Int) {
            guard case .item(let i) = node, let cell = board.items[i].meta.cell else { return (.max, .max) }
            return (cell.row, cell.column)
        }
        return nodes.enumerated().sorted { a, b in
            let (first, second) = (place(a.element), place(b.element))
            return (first.0, first.1, a.offset) < (second.0, second.1, b.offset)
        }
        .map(\.element)
    }

    // MARK: Rows

    mutating func build() -> [BoardOutline.Row] {
        rows.reserveCapacity(positions.count)
        list(ordered(contents[nil] ?? [], inTable: false))
        // Whatever cannot be reached from the top is in something that is, in the end, in itself. The lines there
        // come with the items they leave.
        for i in board.items.indices
        where isShown(i) && !board.items[i].isConnector && !done.contains(board.items[i].id) { list([.item(i)]) }
        for i in board.items.indices where isShown(i) && !done.contains(board.items[i].id) { list([.item(i)]) }
        return rows
    }

    /// Not recursive, because a stranger's file may nest frames as deep as it likes.
    private mutating func list(_ nodes: [Node]) {
        var stack = nodes.reversed().map { Step(node: $0, depth: 0, parent: nil) }
        while let step = stack.popLast() {
            let inside: [Node]
            let id: UUID
            switch step.node {
            case .item(let i):
                id = board.items[i].id
                guard done.insert(id).inserted else { continue }
                inside = add(i, at: step)
            case .group(let group):
                id = group
                guard done.insert(id).inserted else { continue }
                inside = ordered(members[group] ?? [], inTable: false)
                var row = BoardOutline.Row(
                    id: id, kind: .group, depth: step.depth, parent: step.parent, position: nil)
                row.itemCount = inside.count
                rows.append(row)
            }
            stack += inside.reversed().map { Step(node: $0, depth: step.depth + 1, parent: id) }
        }
    }

    /// Adds the row of an item, and returns what goes under it: the lines that leave it, then what it holds.
    private mutating func add(_ i: Int, at step: Step) -> [Node] {
        let item = board.items[i]
        let kind: BoardOutline.Row.Kind = item.isContainer ? .frame : item.isConnector ? .line : .item
        let leaving = (lines[item.id] ?? []).map(Node.item)
        let held = item.canHold ? ordered(contents[item.id] ?? [], inTable: !item.isContainer) : []
        var row = BoardOutline.Row(id: item.id, kind: kind, depth: step.depth, parent: step.parent, position: i)
        (row.itemCount, row.lineCount) = (held.count, leaving.count)
        rows.append(row)
        return leaving + held
    }
}
