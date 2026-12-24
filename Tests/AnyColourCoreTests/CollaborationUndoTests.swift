import Foundation
import Testing

@testable import AnyColourCore

/// Ink, where one item holds what several people drew, and undo.
struct CollaborationUndoTests {
    @Test func strokesAddedAtOnceToOneDrawingAllSurviveAndErasedOnesStayErased() throws {
        var a = Replica(sharing: Board(title: "t", items: [Item(content: .ink([sharedStroke(0, seed: 1)]))]))
        var b = try Replica(joining: a)
        let mine = a.edit { $0.addStroke(sharedStroke(10, seed: 2)) }
        let theirs = b.edit { e in
            e.erase(at: Point(x: 20, y: 0), radius: 3)
            e.addStroke(sharedStroke(20, seed: 3))
        }
        try a.receive(theirs)
        try b.receive(mine)
        #expect(a.shared == b.shared)
        #expect(Set(sharedSeeds(a.shared)) == [2, 3])
    }

    @Test func aStrokeDrawnWhileTheDrawingIsDeletedIsKept() throws {
        var a = Replica(sharing: Board(title: "t", items: [Item(content: .ink([sharedStroke(0, seed: 1)]))]))
        var b = try Replica(joining: a)
        let deletion = a.edit { e in
            e.selectAll()
            e.delete()
        }
        let drawing = b.edit { $0.addStroke(sharedStroke(10, seed: 2)) }
        try a.receive(drawing)
        try b.receive(deletion)
        #expect(a.shared == b.shared)
        #expect(sharedSeeds(a.shared) == [2])
    }

    @Test func undoTakesBackOnlyWhatWasDoneHere() throws {
        var a = Replica(sharing: sharedShapes(["one", "two"]))
        var b = try Replica(joining: a)
        let ids = a.editor.board.items.map(\.id)
        let mine = a.edit { $0.setText("one by a", of: ids[0]) }
        let theirs = b.edit { e in
            e.setText("two by b", of: ids[1])
            e.insert(sharedBox(300, "three by b"))
        }
        try a.receive(theirs)
        try b.receive(mine)
        let undo = a.edit { $0.undo() }
        try b.receive(undo)
        #expect(sharedTexts(a.shared) == ["one", "two by b", "three by b"])
        #expect(a.shared == b.shared)
        #expect(!a.editor.canUndo)
        try b.receive(a.edit { $0.redo() })
        #expect(sharedTexts(b.shared) == ["one by a", "two by b", "three by b"])
    }

    @Test func undoNeverBringsBackWhatSomeoneElseDeletedAndSkipsOverwrittenSteps() throws {
        var a = Replica(sharing: sharedShapes(["one", "two"]))
        var b = try Replica(joining: a)
        let ids = a.editor.board.items.map(\.id)
        try b.receive(a.edit { $0.setText("two by a", of: ids[1]) })
        try b.receive(a.edit { $0.setText("one by a", of: ids[0]) })
        try a.receive(
            b.edit { e in
                e.select(ids[0])
                e.delete()
            })
        // The newest step changed the deleted item, so there is nothing left of it: the one before runs.
        try b.receive(a.edit { $0.undo() })
        #expect(sharedTexts(a.shared) == ["two"])
        #expect(a.shared == b.shared)
    }

    @Test func undoingMyStrokeAndMyDrawingLeavesTheirStrokesAlone() throws {
        var a = Replica(sharing: Board(title: "t"))
        var b = try Replica(joining: a)
        try b.receive(a.edit { $0.addStroke(sharedStroke(0, seed: 1)) })
        try a.receive(b.edit { $0.addStroke(sharedStroke(10, seed: 2)) })
        #expect(a.shared.items.count == 1)
        try b.receive(a.edit { $0.undo() })
        #expect(sharedSeeds(a.shared) == [2])
        #expect(a.shared == b.shared)
        try b.receive(a.edit { $0.redo() })
        #expect(Set(sharedSeeds(b.shared)) == [1, 2])
    }

    @Test func undoOfMyDeletionAndReorderRestoresTheItemEverywhere() throws {
        var a = Replica(sharing: sharedShapes(["one", "two", "three"]))
        var b = try Replica(joining: a)
        let ids = a.editor.board.items.map(\.id)
        try b.receive(
            a.edit { e in
                e.select(ids[1])
                e.delete()
            })
        try b.receive(
            a.edit { e in
                e.select(ids[0])
                e.bringToFront()
            })
        try a.receive(b.edit { $0.setText("three by b", of: ids[2]) })
        try b.receive(a.edit { $0.undo() })
        try b.receive(a.edit { $0.undo() })
        #expect(sharedTexts(a.shared) == ["one", "two", "three by b"])
        #expect(a.shared == b.shared)
    }

    @Test func othersChangesDuringADragAreNotPartOfItsUndoStep() throws {
        var a = Replica(sharing: sharedShapes(["one", "two"]))
        var b = try Replica(joining: a)
        let ids = a.editor.board.items.map(\.id)
        try b.receive(
            a.edit { e in
                e.select(ids[0])
                e.beginTransaction()
                e.move(by: Point(x: 5, y: 0))
            })
        try a.receive(b.edit { $0.setText("two by b", of: ids[1]) })
        a.edit { $0.endTransaction() }
        a.edit { $0.undo() }
        #expect(a.editor.board.items.map(\.frame.x) == [0, 100])
        #expect(sharedTexts(a.shared) == ["one", "two by b"])
    }
}

extension CollaborationUndoTests {
    @Test func whatSomeoneTypesIntoTheItemBeingDraggedIsNotUndoneWithTheDrag() throws {
        var a = Replica(sharing: sharedShapes(["one", "two"]))
        var b = try Replica(joining: a)
        let id = a.editor.board.items[0].id
        try b.receive(
            a.edit { e in
                e.select(id)
                e.beginTransaction()
                e.move(by: Point(x: 5, y: 0))
            })
        try a.receive(b.edit { $0.setText("one by b", of: id) })
        a.edit { $0.endTransaction() }
        a.edit { $0.undo() }
        #expect(sharedTexts(a.shared) == ["one by b", "two"])
    }

    @Test func undoLeavesLinesAttachedToWhereOthersHaveMovedThings() throws {
        var board = sharedShapes(["one", "two"])
        let ends = board.items.map { Connector.End(item: $0.id, point: .zero) }
        board.items.append(Item(content: .connector(Connector(start: ends[0], end: ends[1]))))
        var a = Replica(sharing: Editor(board: board).board)
        var b = try Replica(joining: a)
        let ids = a.editor.board.items.map(\.id)
        try b.receive(
            a.edit { e in
                e.select(ids[0])
                e.move(by: Point(x: 0, y: 400))
            })
        try a.receive(
            b.edit { e in
                e.select(ids[1])
                e.move(by: Point(x: 300, y: 0))
            })
        a.edit { $0.undo() }
        // Level with each other again: from the right side of one to the left side of two.
        guard case .connector(let line) = a.editor.board.items[2].content else { return }
        #expect(line.start.point == Point(x: 50, y: 25) && line.end.point == Point(x: 400, y: 25))
    }

    @Test func whatSomeoneElseRemovedIsNoLongerSelectedOrDrawnOn() throws {
        var a = Replica(sharing: sharedShapes(["one", "two"]))
        var b = try Replica(joining: a)
        let ids = a.editor.board.items.map(\.id)
        try b.receive(a.edit { $0.addLayer(named: "notes") })
        a.edit { $0.selection = Set(ids) }
        try a.receive(b.edit { $0.rename("still here") })
        #expect(a.editor.activeLayer != nil && a.editor.selection.count == 2)
        try a.receive(
            b.edit { e in
                e.removeLayer(e.board.layers[0].id)
                e.select(ids[0])
                e.delete()
            })
        #expect(a.editor.activeLayer == nil && a.editor.selection == [ids[1]])
    }
}

/// Long sessions and large boards.
struct CollaborationScaleTests {
    @Test func manyInsertionsAtEitherEndAndInTheMiddleKeepTheirOrder() throws {
        var a = Replica(sharing: sharedShapes(["first", "last"]))
        var b = try Replica(joining: a)
        for n in 0..<60 {
            try b.receive(
                a.edit { e in
                    e.insert(sharedBox(0, "back \(n)"))
                    e.sendToBack()
                    e.insert(sharedBox(0, "front \(n)"))
                    e.insert(sharedBox(0, "middle \(n)"))
                    e.sendBackward()
                })
        }
        #expect(sharedTexts(b.shared) == sharedTexts(a.shared))
    }

    @Test func aLargeBoardIsSentInPiecesThatAddUpToIt() throws {
        var board = sharedShapes((0..<40).map { "item \($0)" })
        board.items.append(Item(content: .ink((0..<20).map { sharedStroke(Double($0), seed: UInt32($0)) })))
        let host = CollaborationDocument(sharing: board)
        let parts = host.state.parts(of: 4_096)
        #expect(parts.count > 5)
        var guest = CollaborationDocument()
        for part in parts.reversed() { guest.merge(try overTheWire(part)) }
        #expect(guest.board(keeping: board) == board)
    }
}
