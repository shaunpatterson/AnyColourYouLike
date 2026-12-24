import AnyColourCore
import Foundation
import Testing

private func connectors(_ items: [Item]) -> [Connector] {
    items.compactMap { item in
        guard case .connector(let c) = item.content else { return nil }
        return c
    }
}

private func boxes(_ items: [Item]) -> [Item] {
    items.filter { item in
        if case .connector = item.content { return false }
        return true
    }
}

/// Pairs of boxes covering common area.
private func overlaps(_ items: [Item]) -> Int {
    let frames = boxes(items).map(\.bounds)
    return frames.indices.reduce(0) { total, i in
        total
            + frames[(i + 1)...].count { other in
                frames[i].minX < other.maxX && other.minX < frames[i].maxX && frames[i].minY < other.maxY
                    && other.minY < frames[i].maxY
            }
    }
}

private func touches(_ point: Point, _ item: Item) -> Bool {
    let rect = item.bounds
    if case .shape(let shape) = item.content, shape.kind == .ellipse, rect.width == rect.height {
        return abs(point.distance(to: rect.center) - rect.width / 2) < 0.01
    }
    return rect.insetBy(-0.01).contains(point) && !rect.insetBy(0.01).contains(point)
}

private func node(_ x: Double = 0, _ y: Double = 0, _ width: Double = 120, _ height: Double = 60) -> Item {
    Item(content: .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: width, height: height))))
}

private func link(_ from: Item, _ to: Item) -> Item {
    Item(
        content: .connector(
            Connector(
                start: Connector.End(item: from.id, point: .zero), end: Connector.End(item: to.id, point: .zero))))
}

struct TemplateTests {
    @Test func offersTheExpectedTemplates() {
        let ids = Templates.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        let expected = [
            "kanban", "mind-map", "flowchart", "swot", "cornell-notes", "weekly-planner", "retrospective",
            "storyboard", "eisenhower", "timeline", "user-story-map", "meeting-notes", "venn", "habit-tracker",
            "problem", "mood-board", "trip", "game-map",
        ]
        #expect(Set(expected).isSubset(of: ids))
    }

    @Test(arguments: Templates.all)
    func everyCopyHasItsOwnIdentitiesAndConnectedLines(template: BoardTemplate) {
        let first = template.items(at: .zero)
        let second = template.items(at: .zero)
        let ids = (first + second).map(\.id)
        #expect(!first.isEmpty)
        #expect(Set(ids).count == ids.count)
        let scenes = template.scenes(at: .zero) + template.scenes(at: .zero)
        #expect(Set(scenes.map(\.id)).count == scenes.count)
        let items = Dictionary(uniqueKeysWithValues: first.map { ($0.id, $0) })
        for end in connectors(first).flatMap({ [$0.start, $0.end] }) {
            guard let target = end.item else { continue }
            #expect(items[target].map { touches(end.point, $0) } == true)
        }
    }

    @Test(arguments: Templates.all)
    func placesItemsAndScenesAtTheOrigin(template: BoardTemplate) throws {
        let origin = Point(x: 1_000, y: -500)
        let base = try #require(template.scenes(at: .zero).first?.rect)
        let moved = try #require(template.scenes(at: origin).first?.rect)
        #expect(abs(moved.x - base.x - origin.x) < 0.01 && abs(moved.y - base.y - origin.y) < 0.01)
        #expect(template.items(at: origin).allSatisfy { moved.contains($0.bounds.center) })
    }

    @Test(arguments: Templates.all)
    func insertingIsOneUndoStep(template: BoardTemplate) {
        let editor = Editor(board: Board(title: "t", items: [node(-900, -900)]))
        let before = editor.board
        editor.insert(template, at: .zero)
        #expect(editor.selection == Set(editor.board.items.dropFirst().map(\.id)))
        #expect(!editor.board.scenes.isEmpty)
        let after = editor.board
        editor.undo()
        #expect(editor.board == before)
        #expect(!editor.canUndo)
        editor.redo()
        #expect(editor.board == after)
    }
}

struct MindMapTests {
    @Test func childrenAndGrandchildrenNeverOverlap() throws {
        let root = node()
        let editor = Editor(board: Board(title: "t", items: [root]))
        let children = try (0..<3).map { _ in try #require(editor.addMindMapChild(of: root.id)) }
        for parent in [children[0], children[0], children[1]] { editor.addMindMapChild(of: parent) }
        #expect(boxes(editor.board.items).count == 7)
        #expect(overlaps(editor.board.items) == 0)
        for id in children {
            #expect(try #require(editor.item(id)).bounds.minX > root.bounds.maxX)
        }
        let lines = connectors(editor.board.items)
        #expect(lines.count == 6)
        #expect(lines.allSatisfy { $0.route == .curved && $0.start.item != nil && $0.end.item != nil })
    }

    @Test(arguments: [
        Item.Content.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 200, height: 200))),
        Item.Content.text(TextBox(frame: Rect(x: 0, y: 0, width: 200, height: 40))),
    ])
    func growsFromStickiesAndTextAsOneUndoStep(content: Item.Content) throws {
        let parent = Item(content: content)
        let editor = Editor(board: Board(title: "t", items: [parent]))
        let child = try #require(editor.addMindMapChild(of: parent.id))
        #expect(editor.selection == [child])
        #expect(connectors(editor.board.items).map(\.end.item) == [child])
        #expect(overlaps(editor.board.items) == 0)
        editor.undo()
        #expect(editor.board.items == [parent])
        #expect(!editor.canUndo)
    }

    @Test func siblingsShareTheParentAndTheRootHasNone() throws {
        let root = node()
        let editor = Editor(board: Board(title: "t", items: [root]))
        let child = try #require(editor.addMindMapChild(of: root.id))
        let sibling = try #require(editor.addMindMapSibling(of: child))
        #expect(connectors(editor.board.items).map(\.start.item) == [root.id, root.id])
        #expect(try #require(editor.item(sibling)).frame.minY > (try #require(editor.item(child))).frame.maxY)
        #expect(overlaps(editor.board.items) == 0)
        let before = editor.board
        #expect(editor.addMindMapSibling(of: root.id) == nil)
        #expect(editor.addMindMapChild(of: UUID()) == nil)
        #expect(editor.addMindMapChild(of: before.items[1].id) == nil, "a connector is not a node")
        #expect(editor.board == before)
    }

    @Test func tidySeparatesAPiledUpTreeInOneUndoStep() throws {
        let nodes = (0..<7).map { node(Double($0) * 5, Double($0) * 3) }
        let pairs = [(0, 1), (0, 2), (0, 3), (1, 4), (1, 5), (3, 6)]
        let editor = Editor(board: Board(title: "t", items: nodes + pairs.map { link(nodes[$0.0], nodes[$0.1]) }))
        let before = editor.board
        editor.tidyMindMap(from: nodes[0].id)
        #expect(overlaps(editor.board.items) == 0)
        #expect(editor.item(nodes[0].id)?.frame == nodes[0].frame)
        for (from, to) in pairs {
            let parent = try #require(editor.item(nodes[from].id))
            let child = try #require(editor.item(nodes[to].id))
            #expect(child.frame.minX > parent.frame.maxX)
        }
        editor.undo()
        #expect(editor.board == before)
    }

    /// Beside the middle of the parent at first, then under the lowest child, and always clear of what is there.
    @Test func newNodesGoToTheNextFreePlace() throws {
        let root = node(0, 0, 100, 100)
        let editor = Editor(board: Board(title: "t", items: [root]))
        func corner(_ id: UUID?) -> Point? { id.flatMap(editor.item).map { Point(x: $0.frame.x, y: $0.frame.y) } }
        let first = try #require(editor.addMindMapChild(of: root.id))
        #expect(corner(first) == Point(x: 164, y: 22))
        let second = try #require(editor.addMindMapChild(of: root.id))
        #expect(corner(second) == Point(x: 164, y: 98))
        editor.select(first)
        editor.move(by: Point(x: 0, y: 278))
        #expect(corner(editor.addMindMapChild(of: root.id)) == Point(x: 164, y: 376))
        #expect(corner(editor.addMindMapSibling(of: second)) == Point(x: 164, y: 174))
    }

    @Test func newNodesStepDownPastWhatIsInTheWayButNotTheBackdrop() throws {
        let backdrop = node(-50, -50, 800, 800)
        let root = node(0, 0, 100, 100)
        // The last is just far enough below the one before it for a node to fit.
        let obstacles = [node(170, 342, 20, 20), node(170, 235, 20, 20), node(170, 130, 20, 20), node(170, 30, 50, 50)]
        let editor = Editor(board: Board(title: "t", items: [backdrop, root] + obstacles))
        let made = try #require(editor.addMindMapChild(of: root.id))
        #expect(editor.item(made)?.frame.y == 275)
    }

    @Test func tidyCentresEachNodeBesideItsBranch() {
        let root = node(0, 0, 100, 100)
        let (lower, upper) = (node(10, 10, 120, 56), node(10, 5, 80, 40))
        let twigs = [node(5, 1, 50, 100), node(5, 0, 50, 56)]
        let lines = [link(root, lower), link(root, upper), link(lower, twigs[0]), link(lower, twigs[1])]
        let editor = Editor(board: Board(title: "t", items: [root, lower, upper] + twigs + lines))
        editor.tidyMindMap(from: root.id)
        #expect(
            editor.board.items.prefix(5).map { Point(x: $0.frame.x, y: $0.frame.y) } == [
                Point(x: 0, y: 0), Point(x: 164, y: 52), Point(x: 164, y: -68), Point(x: 348, y: 68),
                Point(x: 348, y: -8),
            ], "they keep their order from top to bottom")
    }

    @Test(.timeLimit(.minutes(1))) func tidyWithALoopTerminates() {
        let nodes = [node(), node(10, 10), node(20, 20)]
        let lines = [link(nodes[0], nodes[1]), link(nodes[1], nodes[2]), link(nodes[2], nodes[0])]
        let editor = Editor(board: Board(title: "t", items: nodes + lines))
        editor.tidyMindMap(from: nodes[0].id)
        #expect(overlaps(editor.board.items) == 0)
        #expect(editor.item(nodes[0].id)?.frame == nodes[0].frame)
    }
}
