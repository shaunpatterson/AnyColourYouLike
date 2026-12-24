import AnyColourCanvas
import AnyColourCore
import Foundation

/// A person at work, on their own.
@MainActor
enum EditingTargets {
    private static let steps = 30

    /// Menu commands in any order.
    static func editor(_ choices: Choices, _ folder: URL) async throws {
        let editor = Editor(board: choices.board())
        let start = editor.board
        try choices.several(upTo: steps) { _ in
            let name = EditingSteps.take(on: editor, choices)
            try check(editor, "after “\(name)”")
        }
        try await finish(editor, from: start, choices, in: folder)
    }

    /// A mouse or a Pencil doing anything anywhere.
    static func pointer(_ choices: Choices, _ folder: URL) async throws {
        let controller = CanvasController(editor: Editor(board: choices.board()))
        controller.checkBoxFinder = BoardRenderer.checkBox(in:at:reach:)
        let start = controller.editor.board
        controller.viewport = Viewport(origin: choices.point(), zoom: choices.pick([1, 0.05, 0.3, 8]))
        var time = 0.0
        try choices.several(upTo: steps) { _ in
            let name = PointerSteps.take(on: controller, choices, &time)
            try check(controller.editor, "after “\(name)”")
        }
        controller.pointerUp(at: .zero, time: time)
        controller.editingItem = nil
        controller.finishNeatening()
        try await finish(controller.editor, from: start, choices, in: folder)
    }

    private static func check(_ editor: Editor, _ moment: String) throws {
        try Checks.canBeRead(editor.board, moment)
        try Checks.isIndexed(editor, moment)
        let ids = Set(editor.board.items.map(\.id))
        try require(ids.count == editor.board.items.count, "two items have one identifier \(moment)")
        try require(editor.selection.isSubset(of: ids), "something that is gone is still selected \(moment)")
        try Checks.isSettled(editor, moment)
    }

    /// Undoes everything and does it all again.
    private static func finish(
        _ editor: Editor, from start: Board, _ choices: Choices, in folder: URL
    ) async throws {
        editor.endTransaction()
        while editor.canRedo { editor.redo() }
        let end = editor.board
        while editor.canUndo { editor.undo() }
        try require(
            editor.board == start, "undo did not bring back the board: \(Checks.difference(start, editor.board))")
        while editor.canRedo { editor.redo() }
        try require(editor.board == end, "redo did not bring back the board: \(Checks.difference(end, editor.board))")
        try await Checks.survivesSaving(end, choices, in: folder)
    }
}

/// What reaches the canvas from a mouse, a finger, a Pencil and the keyboard.
@MainActor
enum PointerSteps {
    typealias Step = (name: String, run: @MainActor (CanvasController, Choices, Double) -> Void)

    static func take(on controller: CanvasController, _ choices: Choices, _ time: inout Double) -> String {
        time += choices.number(0...1)
        let step = choices.pick(all)
        choices.note("\(step.name) with \(controller.tool)")
        step.run(controller, choices, time)
        return step.name
    }

    private static let all = pointer + pointer + choosing + typing

    /// Somewhere on the screen or not far from it.
    private static func place(_ controller: CanvasController, _ choices: Choices) -> Point {
        let spot = interest(controller, choices)
        return Point(x: min(max(spot.x, -100), 1_500), y: min(max(spot.y, -100), 1_500))
    }

    /// Mostly something that matters: an item, or a handle of the selection.
    private static func interest(_ controller: CanvasController, _ choices: Choices) -> Point {
        let items = controller.editor.board.items
        switch choices.below(6) {
        case 1 where !items.isEmpty: return controller.viewport.toView(choices.pick(items).bounds.center)
        case 2 where !items.isEmpty:
            let box = choices.pick(items).frame
            return controller.viewport.toView(Point(x: box.minX + 12, y: box.minY + 16))
        case 3: return controller.position(of: choices.pick(Handle.self)).map(controller.viewport.toView) ?? .zero
        case 4: return controller.rotationHandle ?? .zero
        case 5: return controller.linkHandles.last ?? .zero
        default: return Point(x: choices.number(-100...1_000), y: choices.number(-100...1_000))
        }
    }

    private static let pointer: [Step] = [
        ("press", { $0.pointerDown(at: place($0, $1), time: $2, extending: $1.once(in: 4)) }),
        (
            "drag",
            { controller, choices, time in
                choices.several(upTo: 12) { i in
                    controller.pointerMoved(to: place(controller, choices), time: time + Double(i) / 60)
                }
            }
        ),
        ("let go", { $0.pointerUp(at: place($0, $1), time: $2) }),
        (
            "fingers",
            { controller, choices, time in
                let settings = TouchSettings(
                    pencilDraws: choices.once(in: 2), fingerDraws: choices.once(in: 2),
                    oneFingerScrolls: choices.once(in: 2), tapsUndo: true)
                choices.several(upTo: 20) { i in
                    // Not always in an order that a screen would report.
                    let touch = TouchGuard.Touch(
                        id: choices.below(4), kind: choices.pick([.finger, .finger, .pencil, .pointer]),
                        phase: choices.pick([.down, .moved, .up, .cancelled]), place: place(controller, choices),
                        time: time + Double(i) / 60, radius: choices.pick([12, 60]))
                    _ = controller.touch([touch], settings: settings, date: 1_700_000_000 + time)
                    _ = controller.wakeTouches(at: touch.time + 0.05)
                }
            }
        ),
        (
            "key",
            { controller, choices, _ in
                let way = choices.pick(CanvasKey.Direction.self)
                let keys: [CanvasKey] = [
                    .arrow(way, shift: false, option: false), .arrow(way, shift: true, option: choices.once(in: 2)),
                    .follow(back: false), .follow(back: true), .enter, .delete,
                ]
                controller.press(choices.pick(keys), in: choices.maybe(choices.rect))
            }
        ),
        ("double click", { controller, choices, _ in controller.doubleClick(at: place(controller, choices)) }),
        (
            "tap",
            { controller, choices, time in
                let spot = place(controller, choices)
                controller.pointerDown(at: spot, time: time)
                controller.pointerUp(at: spot, time: time + 0.1)
            }
        ),
    ]

    private static let choosing: [Step] = [
        (
            "tool",
            { controller, choices, _ in
                controller.tool = choices.pick([
                    .select, .hand, .pen, .eraser, .shape(choices.pick(Shape.Kind.self)), .sticky, .text,
                    .connector(arrow: true), .connector(arrow: false), .lasso, .laser, .room,
                ])
            }
        ),
        (
            "switches",
            { controller, choices, _ in
                controller.snapsToGrid = choices.once(in: 2)
                controller.constrains = choices.once(in: 2)
                controller.snapsToItems = choices.once(in: 2)
            }
        ),
        ("menu", { controller, choices, _ in EditingSteps.take(on: controller.editor, choices) }),
        (
            "zoom",
            { controller, choices, _ in
                controller.viewport.zoom(by: choices.number(0...4), at: place(controller, choices))
            }
        ),
        ("cancelled touch", { controller, _, _ in controller.cancelTouch() }),
        (
            "connected item",
            { controller, choices, _ in _ = controller.addConnectedItem(choices.pick(ConnectedItem.common)) }
        ),
        (
            "connected node",
            { controller, _, _ in
                if let id = controller.editor.selection.first { controller.addConnectedNode(to: id) }
            }
        ),
        (
            "map from text",
            { controller, choices, _ in
                if choices.once(in: 2) { controller.askForMap() } else { controller.askForMapText() }
                guard let request = controller.mapRequest else { return }
                controller.mapRequest = nil
                let text = KnowledgeText(TextTargets.facts(choices, from: request.draft.text.written))
                controller.answer(
                    request, with: text, theme: choices.maybe { choices.pick(MapTheme.all) },
                    biggerHubs: choices.once(in: 2), in: choices.maybe(choices.rect))
            }
        ),
        (
            "another note",
            { controller, _, _ in
                guard case .sticky(let note) = controller.editor.selectedItems.first?.content else { return }
                controller.addNote(beside: note)
            }
        ),
        (
            "neaten",
            { controller, choices, _ in
                controller.beginNeatening()
                controller.neaten(by: choices.number(0...1))
                if choices.once(in: 3) { controller.cancelNeatening() }
            }
        ),
    ]

    private static let typing: [Step] = [
        (
            "type",
            { controller, choices, _ in
                guard let session = controller.typing else {
                    controller.type(choices.words(), cell: choices.below(8))
                    return
                }
                let text = session.content.text + choices.words()
                session.edited(text, caret: text.utf16.count)
            }
        ),
        (
            "place the cursor",
            { controller, choices, _ in
                guard let session = controller.typing else { return }
                let start = choices.below(session.content.length + 1)
                session.select(
                    start..<(start + choices.below(session.content.length - start + 1)), in: session.content.text)
            }
        ),
        (
            "text keys",
            { controller, choices, _ in
                guard let session = controller.typing else { return }
                switch choices.below(3) {
                case 0: _ = session.endsName() || session.returnKey()
                case 1: _ = session.deleteKey()
                default: _ = session.tabKey(back: choices.once(in: 2))
                }
            }
        ),
        (
            "format",
            { controller, choices, _ in
                controller.setList(choices.pick(TextLine.List.self))
                controller.indentText(by: choices.below(4) - 1)
                let style = choices.style()
                controller.setTextStyle { $0 = style }
            }
        ),
    ]
}
