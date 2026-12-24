import Foundation
import Testing

@testable import AnyColourCore

/// Getting about the board with the keyboard.
@Suite struct CanvasKeyTests {
    private let editor = Editor(board: Board(title: ""))
    private let controller: CanvasController
    private let view = tableBox(0, 0, 1_000, 800)

    init() { controller = CanvasController(editor: editor) }

    private func arrow(_ direction: CanvasKey.Direction) -> Bool {
        controller.press(.arrow(direction, shift: false, option: false), in: view)
    }

    @Test func arrowsGoToTheNearestItemThatWay() {
        let grid = (0..<9).map { editor.note("\($0)", Double($0 % 3) * 100, Double($0 / 3) * 100) }
        editor.selection = [grid[4]]
        let ways: [(CanvasKey.Direction, Int)] = [(.right, 5), (.down, 8), (.left, 7), (.up, 4), (.up, 1), (.left, 0)]
        for (direction, next) in ways {
            #expect(arrow(direction) && editor.selection == [grid[next]])
        }
        #expect(!arrow(.left) && editor.selection == [grid[0]], "nothing further that way")
        #expect(!editor.canUndo || editor.board.items.count == 9)
    }

    @Test func everyItemOnATidyBoardCanBeReached() {
        for seed in 1...20 {
            var dice = Dice(seed)
            let lived = OutlineBoards.lived(&dice)
            for frame in lived.outline.siblings(in: nil) {
                lived.selection = [frame]
                lived.tidyUp()
            }
            let stops = lived.outline.rows.filter { $0.kind == .item || $0.kind == .frame }.map(\.id)
            #expect(reached(from: stops[0], on: CanvasController(editor: lived)) == Set(stops), "seed \(seed)")
        }
    }

    /// Everything the arrow keys get to, however long it takes.
    private func reached(from start: UUID, on canvas: CanvasController) -> Set<UUID> {
        var (found, waiting): (Set<UUID>, [UUID]) = ([], [start])
        while let next = waiting.popLast() {
            canvas.editor.select(next)
            let from = canvas.editor.selection
            guard found.isDisjoint(with: from) else { continue }
            found.formUnion(from)
            for direction in CanvasKey.Direction.allCases {
                canvas.editor.selection = from
                canvas.press(.arrow(direction, shift: false, option: false), in: nil)
                waiting += canvas.editor.selection.prefix(1)
            }
        }
        return found
    }

    @Test func aFrameIsMetAtItsTitleAndLinesArePassedOver() {
        let frame = editor.addFrame(tableBox(0, 0, 600, 400))
        let (a, b) = (editor.note("a", 20, 200), editor.note("b", 500, 200))
        editor.arrow(a, b)
        editor.selection = [a]
        #expect(arrow(.right) && editor.selection == [b])
        #expect(arrow(.left) && arrow(.up) && editor.selection == [frame])
        #expect(arrow(.down) && editor.selection == [a])
    }

    @Test func withNothingSelectedTheFirstArrowStartsInTheMiddleOfTheView() {
        editor.note("far", 5_000, 0)
        let near = editor.note("near", 480, 380)
        editor.selection = []
        #expect(arrow(.right) && editor.selection == [near])
        controller.tool = .pen
        #expect(!arrow(.right), "drawing is not interrupted")
        #expect(!CanvasController(editor: Editor(board: Board(title: ""))).press(.enter, in: nil))
    }

    @Test func optionNudgesAndShiftNudgesFurther() {
        let id = editor.note("a", 0, 0)
        #expect(controller.press(.arrow(.right, shift: false, option: true), in: view))
        #expect(controller.press(.arrow(.down, shift: true, option: false), in: view))
        #expect(controller.press(.arrow(.left, shift: true, option: true), in: view))
        #expect(controller.press(.arrow(.up, shift: false, option: true), in: view))
        #expect(editor.item(id)?.frame == tableBox(-9, 9, 50, 50))
        editor.selection = []
        #expect(!controller.press(.arrow(.up, shift: true, option: false), in: view))
    }

    @Test func returnOpensAndNothingWorksWhileTyping() {
        let id = editor.note("a", 0, 0)
        #expect(controller.press(.enter, in: view) && controller.editingItem == id)
        for key: CanvasKey in [.enter, .delete, .follow(back: false), .arrow(.left, shift: true, option: false)] {
            #expect(!controller.press(key, in: view))
        }
        controller.editingItem = nil
        #expect(controller.press(.delete, in: view) && editor.board.items.isEmpty)
        #expect(!controller.press(.delete, in: view) && !controller.press(.enter, in: view))
        editor.insert(.file(FileCard(frame: tableBox(0, 0, 50, 50), asset: "x", name: "n")))
        #expect(controller.press(.enter, in: view) && controller.activatedItem != nil)
        editor.setLocked(true)
        #expect(!controller.press(.enter, in: view))
    }

    @Test func linesAreGoneAlongAndBack() {
        let ids = ["idea", "left", "right", "end"].enumerated().map { editor.note($1, Double($0) * 100, 0) }
        editor.arrow(ids[0], ids[1])
        editor.arrow(ids[0], ids[2])
        let last = editor.arrow(ids[2], ids[3])
        editor.arrow(ids[3], ids[0])
        editor.selection = [ids[0]]
        func follow(back: Bool) -> UUID? {
            #expect(controller.press(.follow(back: back), in: view))
            return editor.selection.first
        }
        #expect(follow(back: false) == ids[1])
        #expect(follow(back: true) == ids[0])
        #expect(follow(back: false) == ids[2], "the next line, having been along the first")
        #expect(follow(back: false) == ids[3] && follow(back: false) == ids[0], "round in a circle")
        #expect(follow(back: true) == ids[3] && follow(back: true) == ids[2] && follow(back: true) == ids[0])
        #expect(follow(back: true) == ids[3], "against an arrow it did not come by")
        editor.selection = [last]
        #expect(follow(back: false) == ids[3])
        editor.selection = [last]
        #expect(follow(back: true) == ids[2])
        let alone = editor.note("alone", 900, 900)
        editor.selection = [alone]
        #expect(!controller.press(.follow(back: false), in: view))
    }

    @Test func linesAreFollowedInAndOutOfGroups() {
        let ids = ["a", "b", "c"].enumerated().map { editor.note($1, Double($0) * 100, 0) }
        editor.arrow(ids[1], ids[2])
        editor.selection = [ids[0], ids[1]]
        editor.group()
        #expect(controller.press(.follow(back: false), in: view) && editor.selection == [ids[2]])
        #expect(controller.press(.follow(back: true), in: view) && editor.selection == [ids[0], ids[1]])
        #expect(controller.press(.follow(back: false), in: view) && editor.selection == [ids[2]])
    }

    @Test func theViewMovesNoFurtherThanItHasTo() {
        var viewport = Viewport(origin: .zero, zoom: 2)
        func show(_ box: Rect) -> Point {
            viewport.bringIntoView(box, viewWidth: 1_000, viewHeight: 800)
            return viewport.origin
        }
        #expect(show(tableBox(100, 100, 50, 50)) == .zero)
        #expect(show(tableBox(500, 100, 50, 50)) == Point(x: 74, y: 0))
        #expect(show(tableBox(0, 0, 50, 50)) == Point(x: -24, y: -24))
        #expect(show(tableBox(300, 300, 5_000, 5_000)) == Point(x: 276, y: 276))
    }
}
