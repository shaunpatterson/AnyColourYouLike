import Foundation
import Testing

@testable import AnyColourCore

/// Checks the index against looking at every item, which is slow but cannot go stale.
private func expectInStep(_ editor: Editor, _ comment: Comment, using random: inout ShuffleGenerator) {
    let items = editor.board.items
    #expect(editor.index.bounds == items.map(\.bounds), comment)
    #expect(editor.index.extents == items.map(\.extent), comment)
    #expect(items.enumerated().allSatisfy { editor.index.position(of: $1.id) == $0 }, comment)
    #expect(editor.selectedItems == items.filter { editor.selection.contains($0.id) }, comment)
    for _ in 0..<12 {
        let p = Point(x: .random(in: -50...650, using: &random), y: .random(in: -50...450, using: &random))
        let under = editor.board.visibleItems.last { $0.isHit(at: p, tolerance: 6) }
        #expect(editor.hit(p, tolerance: 6)?.id == under?.id, comment)
    }
}

private func busyBoard() -> Board {
    var items = (0..<24).map { i -> Item in
        let corner = Point(x: Double(i % 6) * 100, y: Double(i / 6) * 100)
        switch i % 4 {
        case 0: return Item(content: .ink([sharedStroke(corner.y, seed: UInt32(i)).moved(to: corner)]))
        case 1: return Item(content: .sticky(Sticky(frame: Rect(corner, corner + Point(x: 60, y: 50)), text: "\(i)")))
        case 2:
            return Item(
                content: .shape(Shape(kind: .star, frame: Rect(corner, corner + Point(x: 70, y: 60)))), rotation: 0.4)
        default: return Item(content: .text(TextBox(frame: Rect(corner, corner + Point(x: 80, y: 30)), text: "t")))
        }
    }
    for (a, b) in [(1, 14), (2, 21), (9, 5)] {
        let ends = [a, b].map { Connector.End(item: items[$0].id, point: .zero) }
        items.append(Item(content: .connector(Connector(start: ends[0], end: ends[1]))))
    }
    items.append(
        Item(content: .table(Table(frame: Rect(x: 150, y: 420, width: 200, height: 90), rows: 2, columns: 2))))
    return Board(title: "busy", items: items, layers: [Layer(name: "one"), Layer(name: "two")])
}

private extension Stroke {
    func moved(to corner: Point) -> Self {
        var stroke = self
        (stroke.transform.tx, stroke.transform.ty) = (corner.x, corner.y - (points.first?.y ?? 0))
        return stroke
    }
}

private struct Edits {
    var random: ShuffleGenerator

    private mutating func someItems(_ editor: Editor) -> Set<UUID> {
        Set(editor.board.items.shuffled(using: &random).prefix(Int.random(in: 1...4, using: &random)).map(\.id))
    }

    private mutating func distance() -> Point {
        Point(x: .random(in: -90...90, using: &random), y: .random(in: -90...90, using: &random))
    }

    /// What a person might do, and what might arrive from another. The commonest are here more than once.
    private static let kinds: [(name: String, act: @Sendable (inout Self, Editor) -> Void)] = [
        ("move", { $1.move(by: $0.distance()) }), ("move", { $1.move(by: $0.distance()) }),
        ("delete", { $1.delete() }), ("undo", { $1.undo() }), ("redo", { $1.redo() }),
        ("raise", { $1.bringToFront() }), ("lower", { $1.sendToBack() }), ("duplicate", { $1.duplicate() }),
        ("rotate", { $1.rotate(by: 0.3) }),
        ("erase", { $1.erase(at: $0.distance() + Point(x: 200, y: 200), radius: 60) }),
        ("write", { $1.addStroke(sharedStroke($0.distance().y, seed: 99).moved(to: $0.distance())) }),
        ("change layer", { $1.moveSelection(toLayer: $1.board.layers.randomElement(using: &$0.random)?.id) }),
        (
            "hide or show",
            { edits, editor in
                guard let layer = editor.board.layers.randomElement(using: &edits.random) else { return }
                editor.setLayer(layer.id, hidden: !layer.hidden)
            }
        ),
        ("someone else's change", { $0.elsewhere($1) }),
        ("put in a cell", { $0.fillCell(on: $1) }), ("put in a cell", { $0.fillCell(on: $1) }),
        ("move tables", { $0.selectTables(on: $1).move(by: $0.distance()) }),
    ]

    /// Does one of them, to a few items.
    mutating func make(on editor: Editor) -> String {
        editor.selection = someItems(editor)
        let kind = Self.kinds[Int.random(in: Self.kinds.indices, using: &random)]
        kind.act(&self, editor)
        return kind.name
    }

    /// The table grows to fit, and what it held already moves along.
    private mutating func fillCell(on editor: Editor) {
        for case (let id, .table) in editor.board.items.map({ ($0.id, $0.content) }) {
            editor.put(in: CellAnchor(table: id, row: Int.random(in: 0...1, using: &random), column: 1))
        }
    }

    private func selectTables(on editor: Editor) -> Editor {
        editor.selection = Set(
            editor.board.items.filter { if case .table = $0.content { true } else { false } }.map(\.id))
        return editor
    }

    /// Somebody else moves one item, deletes another and adds a third.
    private mutating func elsewhere(_ editor: Editor) {
        var remote = editor.board
        guard remote.items.count > 2 else { return }
        remote.items.remove(at: Int.random(in: remote.items.indices, using: &random))
        let i = Int.random(in: remote.items.indices, using: &random)
        remote.items[i].frame = remote.items[i].frame.offsetBy(distance())
        remote.items.insert(Item(content: sharedBox(distance().x, "remote")), at: i)
        editor.integrate(remote)
    }
}

struct BoardIndexTests {
    @Test(arguments: 1...12)
    func whatIsFoundIsRightAfterAnyRunOfEdits(seed: UInt64) {
        var edits = Edits(random: ShuffleGenerator(state: seed))
        var looking = ShuffleGenerator(state: seed + 100)
        let editor = Editor(board: busyBoard())
        for step in 0..<60 {
            let what = edits.make(on: editor)
            expectInStep(editor, "seed \(seed), step \(step), \(what)", using: &looking)
        }
    }

    @Test(arguments: 1...6)
    func aViewIsToldOfEveryAreaThatChanged(seed: UInt64) {
        var edits = Edits(random: ShuffleGenerator(state: seed))
        let editor = Editor(board: busyBoard())
        for _ in 0..<60 {
            let (before, revision) = (editor.board, editor.revision)
            let what = edits.make(on: editor)
            guard let areas = editor.areasChanged(since: revision) else {
                #expect(!before.hasSameSettings(as: editor.board), "everything again, for no reason: \(what)")
                continue
            }
            func isCovered(_ item: Item) -> Bool {
                let (e, rounding) = (item.extent, -1e-6)
                return areas.contains { area in
                    area.insetBy(rounding).contains(Point(x: e.minX, y: e.minY))
                        && area.insetBy(rounding).contains(Point(x: e.maxX, y: e.maxY))
                }
            }
            for item in Set(before.items.map(\.id)).union(editor.board.items.map(\.id)) {
                let old = before.items.first { $0.id == item }
                let new = editor.item(item)
                if old != new { #expect([old, new].compactMap(\.self).allSatisfy(isCovered), "\(what)") }
            }
        }
    }

    @Test func anItemRaisedAboveAnotherIsDrawnAgain() {
        let editor = Editor(board: sharedShapes(["a", "b", "c"]))
        editor.selection = [editor.board.items[0].id]
        let revision = editor.revision
        editor.bringToFront()
        let areas = editor.areasChanged(since: revision) ?? []
        #expect(areas.contains { $0.intersects(Rect(x: 10, y: 10, width: 1, height: 1)) })
    }

    @Test func aViewThatMissedTooMuchDrawsEverything() {
        let editor = Editor(board: sharedShapes(["a"]))
        editor.selectAll()
        for _ in 0..<100 { editor.move(by: Point(x: 1, y: 0)) }
        #expect(editor.areasChanged(since: 0) == nil)
        #expect(editor.areasChanged(since: editor.revision - 1)?.isEmpty == false)
        #expect(editor.areasChanged(since: editor.revision)?.isEmpty == true)
    }

    @Test func undoingAndRedoingEverythingPassesThroughTheSameBoards() {
        var edits = Edits(random: ShuffleGenerator(state: 7))
        let editor = Editor(board: busyBoard())
        // From a board where the lines already reach their ends.
        editor.rename("start")
        while editor.canUndo { editor.undo() }
        editor.redo()
        var boards = [editor.board]
        for step in 1..<40 {
            editor.selection = Set(editor.board.items.map(\.id).shuffled(using: &edits.random).prefix(3))
            if step.isMultiple(of: 5) { editor.duplicate() } else { editor.move(by: Point(x: 3, y: 5)) }
            if step.isMultiple(of: 7) { editor.delete() }
            if editor.board != boards.last { boards.append(editor.board) }
        }
        var later: [Board] = []
        while editor.board != boards[0], editor.canUndo {
            later.append(editor.board)
            editor.undo()
        }
        #expect(editor.board == boards[0])
        for board in later.reversed() {
            editor.redo()
            #expect(editor.board == board)
        }
    }

    @Test func theTitleFollowsTheBoardWhoeverChangesIt() {
        let editor = Editor(board: sharedShapes(["a"]))
        editor.rename("mine")
        #expect(editor.title == "mine")
        editor.undo()
        #expect(editor.title == "t")
        var remote = editor.board
        remote.title = "theirs"
        editor.integrate(remote)
        #expect(editor.title == "theirs")
    }

    @Test func everyDrawingOfALargeBoardComesBackInItsPlace() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "many-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: url) }
        var board = busyBoard()
        board.items += (0..<200).map { Item(content: .ink([sharedStroke(Double($0), seed: UInt32($0))])) }
        try await BoardStore(url: url).save(board)
        #expect(try await BoardStore(url: url).load().items == board.items)
    }

    @Test func itemsSharingAnIdentifierAreAllSelectedAndMoved() {
        // Only a damaged or forged file has them.
        var board = sharedShapes(["a", "b"])
        board.items[1].id = board.items[0].id
        let editor = Editor(board: board)
        editor.selectAll()
        editor.move(by: Point(x: 5, y: 0))
        #expect(editor.board.items.map(\.frame.x) == [5, 105])
        editor.delete()
        #expect(editor.board.items.isEmpty && editor.selection.isEmpty)
    }

    @Test func anItemWithNonsenseForAPlaceDoesNotHideTheOthers() {
        var board = sharedShapes(["a", "b"])
        board.items[1].frame = Rect(x: .nan, y: 0, width: 50, height: .infinity)
        let editor = Editor(board: board)
        #expect(editor.hit(Point(x: 25, y: 25), tolerance: 6)?.id == board.items[0].id)
        editor.selectAll()
        editor.move(by: Point(x: 200, y: 0))
        #expect(editor.hit(Point(x: 225, y: 25), tolerance: 6)?.id == board.items[0].id)
    }
}

struct ExtentTests {
    /// Swift takes both ways of writing an accent for the same text, so to the index nothing has changed.
    @Test func bothWaysOfWritingAnAccentTakeAsMuchRoom() {
        let words = String(repeating: "re\u{301}sume\u{301} ", count: 9)
        let editor = Editor(board: Board(title: "t", items: [Item(content: sharedBox(0, words))]))
        editor.change { board in
            board.items[0].content = sharedBox(0, words.precomposedStringWithCanonicalMapping)
            // By itself the first would be no change at all.
            board.items.append(Item(content: sharedBox(1, "another")))
        }
        #expect(editor.index.extents == editor.board.items.map(\.extent))
    }

    @Test func turnedShapesAndMirroredOutlinesStayInside() {
        var arrow = Shape(kind: .custom, frame: Rect(x: 0, y: 0, width: 100, height: 100), lineWidth: 4)
        // A tail that leaves the frame to the right, and so to the left once mirrored.
        arrow.path = [.move(x: 0, y: 0), .line(x: 1.5, y: 0.5), .line(x: 0, y: 1), .close]
        arrow.flipHorizontal = true
        #expect(Item(content: .shape(arrow)).extent.minX <= -52)
        let turned = Item(content: .shape(arrow), rotation: .pi / 2).extent
        #expect(turned.minY <= -52 && turned.maxY >= 152)
    }

    @Test func markersOnTheCornersAreInside() {
        var item = Item(content: sharedBox(0, "a"))
        let plain = item.extent
        item.meta.votes = 3
        #expect(item.extent.maxX >= plain.maxX + 12 && item.extent.minY <= plain.minY - 12)
    }
}
