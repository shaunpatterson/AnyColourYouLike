import Foundation
import Testing

@testable import AnyColourCore

/// Everything about a shared board that is not an item, and changes by people who joined later.
struct CollaborationSettingsTests {
    @Test func settingsLayersAndScenesReachTheOthersAndCanBeUndoneAmidTheirChanges() throws {
        var a = Replica(sharing: sharedShapes(["one"]))
        var b = try Replica(joining: a)
        let before = a.shared
        let steps: [(Editor) -> Void] = [
            { $0.rename("renamed") }, { $0.setBackground(.green) }, { $0.setPaper(.lines) },
            { $0.setShowsGrid(false) }, { $0.addLayer(named: "layer") },
            { $0.addScene(named: "scene", rect: Rect(x: 1, y: 2, width: 3, height: 4)) },
        ]
        for step in steps { try b.receive(a.edit(step)) }
        #expect(b.shared == a.shared && b.shared.background == .green && !b.shared.showsGrid)
        try a.receive(b.edit { $0.insert(sharedBox(300, "two")) })
        for _ in steps { a.edit { $0.undo() } }
        var expected = before
        expected.items = b.shared.items
        #expect(a.shared == expected)
    }

    @Test func undoLeavesASettingSomebodyElseHasChangedSince() throws {
        var a = Replica(sharing: sharedShapes(["one"]))
        var b = try Replica(joining: a)
        try b.receive(a.edit { $0.setBackground(.red) })
        try a.receive(b.edit { $0.setBackground(.green) })
        a.edit { $0.undo() }
        #expect(a.shared.background == .green)
    }

    /// Whatever the host changed last, a guest's change after joining is newer, and has to win.
    @Test(arguments: 0..<4)
    func aGuestCanChangeWhatTheHostHasChangedOften(kind: Int) throws {
        var board = sharedShapes(["one"])
        board.items.append(Item(content: .ink([sharedStroke(0, seed: 1)])))
        board.layers = [Layer(name: "0")]
        board.scenes = [BoardScene(name: "0", rect: Rect(x: 0, y: 0, width: 9, height: 9))]
        var host = Replica(sharing: board)
        func change(_ e: Editor, to value: Int) {
            switch kind {
            case 0: e.renameLayer(e.board.layers[0].id, to: "\(value)")
            case 1: e.renameScene(e.board.scenes[0].id, to: "\(value)")
            case 2: e.rename("\(value)")
            default:
                e.select(e.board.items[1].id)
                e.move(by: Point(x: Double(value), y: 0))
            }
        }
        for value in 1...4 { host.edit { change($0, to: value) } }
        var guest = try Replica(joining: host)
        try host.receive(guest.edit { change($0, to: 9) })
        #expect(host.shared == guest.shared && guest.shared != Replica(sharing: board).shared)
        try guest.receive(host.edit { change($0, to: 10) })
        #expect(host.shared == guest.shared)
    }

    @Test func aStrokePastedOnTopOfItselfIsStillTwo() throws {
        let stroke = sharedStroke(0, seed: 1)
        let a = Replica(sharing: Board(title: "t", items: [Item(content: .ink([stroke, stroke, stroke]))]))
        #expect(sharedSeeds(try Replica(joining: a).shared) == [1, 1, 1])
    }

    /// The less that is written, the less there is to clash with what others move at the same time.
    @Test func movingOneItemMovesNoOther() {
        var a = Replica(sharing: sharedShapes(["one", "two", "three", "four", "five"]))
        for (position, reorder) in [(1, { $0.bringToFront() }), (3, { $0.sendToBack() })] as [(Int, (Editor) -> Void)] {
            let id = a.editor.board.items[position].id
            let changes = a.edit { e in
                e.select(id)
                reorder(e)
            }
            #expect(changes.items.cells.keys.map(\.self) == [id])
        }
    }
}
