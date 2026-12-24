import Foundation

/// Knowledge maps are ordinary items: shapes that say which kind they are, and the lines between them.
public extension Editor {
    /// What a command for knowledge maps works on: the map around the selection, or with nothing selected every node on
    /// the board.
    var knowledgeMap: KnowledgeMap {
        KnowledgeMap(
            board,
            around: selection.isEmpty
                ? Set(board.visibleItems.filter { $0.meta.mapPart != nil && $0.canBeNode }.map(\.id)) : selection)
    }

    /// Sets the map out anew, around the place where it is. What is locked stays, and nothing is put on top of it.
    func arrangeMap(biggerHubs: Bool = false) {
        let map = knowledgeMap
        guard map.nodes.count > 1 else { return }
        let isFixed = { (item: Item) in !self.board.isEditable(item) }
        var next = map.arranged(biggerHubs: biggerHubs, isNew: { _ in false }, isFixed: isFixed)
        if !map.nodes.contains(where: isFixed), let old = map.area, let new = next.area {
            next.move(by: old.center - new.center)
        }
        put(next)
    }

    /// Gives the whole map another look. What each thing is stays the same.
    func setMapTheme(_ theme: MapTheme) {
        var map = knowledgeMap
        map.dress(as: theme)
        put(map)
    }

    /// Says what the selected things are. Those that were no part of a map get the theme of the one they hang on.
    func setNodeKind(_ kind: NodeKind) {
        let look = knowledgeMap.theme ?? .earth
        updateSelected { item in
            if item.canBeNode { (item.meta.mapPart?.look ?? look).dress(&item, as: kind) }
        }
    }

    func setLineKind(_ kind: LineKind) {
        let look = knowledgeMap.theme ?? .earth
        updateSelected { item in
            if item.canBeMapLine { (item.meta.mapPart?.look ?? look).dress(&item, as: kind) }
        }
    }

    /// Makes room for the name just typed, as part of the same undo step.
    internal func growToFit(_ id: UUID) {
        guard transaction != nil, var next = item(id), board.isEditable(next) else { return }
        let old = next.frame
        next.growToFit()
        guard next.frame != old else { return }
        change { board in
            if let i = board.items.firstIndex(where: { $0.id == id }) { board.items[i].frame = next.frame }
        }
    }

    /// Changes the things that are on the board already to what they are in `map`.
    private func put(_ map: KnowledgeMap) {
        let known = Dictionary(uniqueKeysWithValues: (map.nodes + map.lines).map { ($0.id, $0) })
        change { board in
            for i in board.items.indices {
                if let next = known[board.items[i].id], board.isEditable(board.items[i]) { board.items[i] = next }
            }
        }
    }

    /// Puts a map that was typed on the board, near `center`, or changes the one it was made from. One undo step.
    internal func put(_ map: KnowledgeMap, from draft: MapDraft, near center: Point) {
        guard !isReadOnly else { return }
        endTransaction()
        if draft.isNew {
            add(map, near: center)
            return
        }
        let (old, kept) = (draft.map.ids, map.ids)
        let layer = draft.map.nodes.first?.meta.layer
        change { board in
            let going = old.subtracting(kept)
            board.items = board.items.filter { !going.contains($0.id) || !board.isEditable($0) }
            for item in map.nodes + map.lines {
                guard let i = board.items.firstIndex(where: { $0.id == item.id }) else { continue }
                if board.isEditable(board.items[i]) { board.items[i] = item }
            }
            let known = Set(board.items.map(\.id))
            func new(_ items: [Item]) -> [Item] {
                items.filter { !known.contains($0.id) }.map { item in
                    var item = item
                    item.meta.layer = layer
                    return item
                }
            }
            // Lines go under the nodes.
            let bottom = board.items.firstIndex { kept.contains($0.id) } ?? board.items.count
            board.items.insert(contentsOf: new(map.lines), at: bottom)
            board.items += new(map.nodes)
        }
        selection = Set(map.nodes.map(\.id).filter { item($0) != nil })
        forgetMissing()
    }

    private func add(_ map: KnowledgeMap, near center: Point) {
        guard let area = map.area else { return }
        var map = map
        let start = area.offsetBy(center - area.center)
        map.move(by: clearCorner(for: start, besides: nil) - Point(x: area.x, y: area.y))
        let items = (map.lines + map.nodes).map { item in
            var item = item
            item.meta.layer = activeLayer
            return item
        }
        change { $0.items += items }
        selection = Set(map.nodes.map(\.id))
    }
}

extension KnowledgeMap {
    /// The box around the nodes.
    var area: Rect? {
        nodes.first.map { first in nodes.dropFirst().reduce(first.bounds) { $0.union($1.bounds) } }
    }

    mutating func move(by shift: Point) {
        for i in nodes.indices { nodes[i].frame = nodes[i].frame.offsetBy(shift) }
    }

    /// The map by itself, with lines that end at the edges of what they join, for a picture of it.
    public var board: Board {
        let editor = Editor(board: Board(title: "", items: lines + nodes))
        // Any change to a board reattaches its lines.
        editor.change { _ in }
        return editor.board
    }
}
