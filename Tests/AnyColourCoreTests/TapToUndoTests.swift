import Foundation
import Testing

@testable import AnyColourCore

/// Two fingers undo, three redo.
struct TapToUndoTests {
    private func written(_ tool: Tool = .pen) -> TouchReplay {
        let touch = TouchReplay(tool)
        touch.note(0, 0)
        touch.editor.rename("t")
        touch.editor.undo()
        return touch
    }

    private let gone = "Undo Add Sticky Note"

    @Test(arguments: [Tool.pen, .select, .eraser, .sticky, .hand, .lasso])
    func aQuickTapWithTwoFingersUndoesAndWithThreeRedoes(tool: Tool) {
        let touch = written(tool)
        touch.down("a", at: 1)
        touch.down("b", at: 1.06, x: 600)
        touch.move("a", by: Point(x: 3, y: 2), at: 1.1)
        touch.up("b", at: 1.15)
        touch.up("a", at: 1.2)
        #expect(touch.editor.board.items.isEmpty && touch.controller.undoNote?.text == gone)
        let first = touch.controller.undoNote?.id

        touch.down("a", "b", "c", at: 2)
        touch.up("a", "b", "c", at: 2.15)
        #expect(touch.editor.board.items.count == 1)
        #expect(touch.controller.undoNote?.text == "Redo Add Sticky Note" && touch.controller.undoNote?.id != first)
        #expect(touch.origin == .zero && touch.controller.editingItem == nil)
    }

    /// What must never undo.
    private static let others: [String: @Sendable (TouchReplay) -> Void] = [
        "slow": { touch in
            touch.down("a", "b", at: 1)
            touch.up("a", "b", at: 1.5)
        },
        "one after the other": { touch in
            touch.down("a", at: 1)
            touch.down("b", at: 1.22, x: 600)
            touch.up("a", "b", at: 1.28)
        },
        "a short scroll": { touch in
            touch.down("a", "b", at: 1)
            touch.move("a", "b", by: Point(x: 0, y: 14), at: 1.1)
            touch.up("a", "b", at: 1.15)
        },
        "a short pinch": { touch in
            touch.down("a", "b", at: 1)
            touch.move([("a", Point(x: 12, y: 0)), ("b", Point(x: -12, y: 0))], at: 1.1)
            touch.up("a", "b", at: 1.15)
        },
        "one finger twice": { touch in
            for (time, taps) in [(1.0, 1), (1.15, 2)] {
                touch.down("a", at: time)
                touch.up("a", at: time + 0.05, taps: taps)
            }
        },
        "four fingers": { touch in
            touch.down("a", "b", "c", "d", at: 1)
            touch.up("a", "b", "c", "d", at: 1.1)
        },
        "beside a hand": { touch in
            touch.down("palm", at: 0.5)
            touch.down("a", "b", at: 1, x: 700)
            touch.up("a", "b", at: 1.1)
            touch.up("palm", at: 1.15)
        },
        "beside the Pencil": { touch in
            touch.down("pencil", at: 0.5)
            touch.down("a", "b", at: 1, x: 700)
            touch.up("a", "b", at: 1.1)
        },
        "just before the Pencil": { touch in
            touch.down("a", "b", at: 1)
            touch.down("pencil", at: 1.05, x: 800)
            touch.up("a", "b", at: 1.1)
        },
        "just after the Pencil": { touch in
            touch.down("pencil", at: 0.5)
            touch.up("pencil", at: 0.8)
            touch.down("a", "b", at: 1)
            touch.up("a", "b", at: 1.1)
        },
        "taken away by the system": { touch in
            touch.down("a", "b", at: 1)
            touch.cancel("a", "b", at: 1.1)
        },
        "one widens into a hand": { touch in
            touch.down("a", "b", at: 1)
            touch.move("a", by: Point(x: 1, y: 0), at: 1.05, radius: 60)
            touch.up("a", "b", at: 1.1)
        },
    ]

    @Test(arguments: others.keys.sorted())
    func otherTouchesDoNot(what: String) throws {
        let touch = written()
        let before = touch.editor.board
        let play = try #require(Self.others[what])
        play(touch)
        #expect(touch.editor.board == before && touch.controller.undoNote == nil)
    }

    @Test func turnedOffItDoesNothing() {
        let touch = written()
        touch.settings.tapsUndo = false
        touch.down("a", "b", at: 1)
        touch.up("a", "b", at: 1.1)
        #expect(touch.editor.board.items.count == 1 && touch.controller.undoNote == nil)
    }

    @Test func typingIsNotUndoneNorEnded() {
        let touch = written(.select)
        touch.controller.doubleClick(at: Point(x: 50, y: 50))
        touch.down("a", at: 1, x: 500)
        touch.down("b", at: 1.05, x: 700)
        touch.up("a", "b", at: 1.1)
        #expect(touch.controller.editingItem != nil && touch.controller.undoNote == nil)
    }

    @Test func aTapThatFollowsARestingHandStillWorksOnceItHasLifted() {
        let touch = written()
        touch.down("palm", at: 0, radius: 60)
        touch.up("palm", at: 0.5)
        touch.down("a", "b", at: 1)
        touch.up("a", "b", at: 1.1)
        #expect(touch.editor.board.items.isEmpty)
    }

    @Test func withNothingLeftItSaysSo() {
        let touch = TouchReplay(.pen)
        touch.down("a", "b", at: 1)
        touch.up("a", "b", at: 1.1)
        #expect(touch.controller.undoNote?.text == "Nothing to Undo" && touch.controller.undoNote?.area == nil)
        touch.down("a", "b", "c", at: 2)
        touch.up("a", "b", "c", at: 2.1)
        #expect(touch.controller.undoNote?.text == "Nothing to Redo")
    }
}

/// The words for what was undone.
struct UndoNoteTests {
    private let editor = Editor(board: Board(title: "b"))

    private func undone(_ edit: () -> Void) -> UndoNote {
        edit()
        let before = editor.board
        editor.undo()
        return UndoNote(from: before, to: editor.board, redoing: false)
    }

    private func stroke(_ x: Double) -> Stroke {
        Stroke(
            inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 0,
            points: [0, 20].map { step in
                StrokePoint(
                    x: x + step, y: 0, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0,
                    altitude: 1, secondaryScale: 1, threshold: 0)
            })
    }

    @Test func itNamesTheEdit() {
        #expect(undone { editor.addStroke(stroke(0)) }.text == "Undo Drawing")
        editor.addStroke(stroke(0))
        #expect(undone { editor.addStroke(stroke(30)) }.text == "Undo Drawing", "added to the drawing beside it")
        editor.addStroke(stroke(30))
        #expect(undone { editor.erase(at: Point(x: 40, y: 0), radius: 4) }.text == "Undo Erase")

        let a = editor.insert(.sticky(Sticky(frame: Rect(x: 500, y: 0, width: 50, height: 50))))
        let b = editor.insert(.shape(Shape(kind: .star, frame: Rect(x: 700, y: 0, width: 50, height: 50))))
        editor.insert(
            .connector(
                Connector(
                    start: .init(item: a, point: Point(x: 550, y: 25)),
                    end: .init(item: b, point: Point(x: 700, y: 25)))))
        editor.select(a)
        let move = undone { editor.move(by: Point(x: 0, y: 90)) }
        #expect(move.text == "Undo Move Sticky Note", "not the line that followed it")
        #expect(move.area?.contains(Point(x: 510, y: 130)) == true)
        #expect(undone { editor.setBackground(.red) }.text == "Undo Change to Board")
        editor.selection = [a, b]
        #expect(undone { editor.delete() }.text.hasPrefix("Undo Delete"))
        editor.select(b)
        #expect(undone { editor.setOpacity(0.5) }.text == "Undo Change Shape")
    }
}
