import AnyColourCanvas
import AnyColourCore
import Foundation

/// The things that can be done to a board from a menu, a panel or the keyboard.
@MainActor
enum EditingSteps {
    typealias Step = (name: String, run: @MainActor (Editor, Choices) -> Void)

    /// Does one of them, returning its name.
    @discardableResult
    static func take(on editor: Editor, _ choices: Choices) -> String {
        if choices.below(3) == 1 { select(on: editor, choices) }
        let step = choices.pick(all)
        choices.note("\(step.name), \(editor.selection.count) of \(editor.board.items.count) selected")
        step.run(editor, choices)
        return step.name
    }

    static func select(on editor: Editor, _ choices: Choices) {
        if choices.once(in: 4) {
            editor.selectAll()
        } else {
            editor.selection = Set(editor.board.items.map(\.id).filter { _ in choices.once(in: 3) })
        }
    }

    static let all = items + arranging + styling + tables + ink + layers + frames + board

    private static let items: [Step] = [
        ("insert", { $0.insert($1.content(among: $0.board.items, assets: [])) }),
        (
            "copy and paste",
            { editor, _ in
                editor.copy()
                editor.paste()
            }
        ),
        (
            "cut and paste",
            { editor, _ in
                editor.cut()
                editor.paste()
            }
        ),
        ("duplicate", { editor, _ in editor.duplicate() }), ("delete", { editor, _ in editor.delete() }),
        ("undo", { editor, _ in editor.undo() }), ("redo", { editor, _ in editor.redo() }),
        ("start of a drag", { editor, _ in editor.beginTransaction() }),
        ("end of a drag", { editor, _ in editor.endTransaction() }),
        ("group", { editor, _ in editor.group() }), ("ungroup", { editor, _ in editor.ungroup() }),
        ("lock", { $0.setLocked($1.once(in: 2)) }),
        ("template", { $0.insert($1.pick(Templates.all), at: $1.point()) }),
        ("notes", { _ = $0.addStickies([$1.words(), $1.words(), "third"], centredOn: $1.point()) }),
        ("mind map child", { editor, choices in one(editor, choices).map { _ = editor.addMindMapChild(of: $0) } }),
        ("mind map sibling", { editor, choices in one(editor, choices).map { _ = editor.addMindMapSibling(of: $0) } }),
        ("arrange a map", { $0.arrangeMap(biggerHubs: $1.once(in: 2)) }),
        ("map theme", { $0.setMapTheme($1.pick(MapTheme.all)) }),
        ("node kind", { $0.setNodeKind($1.pick(NodeKind.self)) }),
        ("line kind", { $0.setLineKind($1.pick(LineKind.self)) }),
        ("tidy mind map", { editor, choices in one(editor, choices).map(editor.tidyMindMap) }),
    ]

    private static let arranging: [Step] = [
        ("move", { $0.move(by: $1.point()) }), ("resize", { $0.resize(to: $1.rect()) }),
        (
            "type a size",
            { editor, choices in
                let typed = choices.pick(["1", "0.01 mm", "12 ft 3 in", "9999999", "99999999999999999999 m"])
                guard let length = (editor.board.scale ?? BoardScale(unit: .points)).length(typed) else { return }
                if choices.below(2) == 0 {
                    editor.setSelectionSize(
                        width: choices.maybe { length }, height: choices.maybe { length },
                        keepingProportions: choices.once(in: 2))
                } else {
                    let angle = choices.pick([choices.number(-400...400), .nan, .infinity])
                    one(editor, choices).map { editor.setLine($0, length: length, angle: angle) }
                }
            }
        ),
        ("set the frame", { $0.setFrame($1.rect()) }), ("rotate", { $0.rotate(by: $1.number(-4...4)) }),
        ("turn back", { editor, _ in editor.resetRotation() }), ("match sizes", { editor, _ in editor.matchSize() }),
        ("align", { $0.align($1.pick(Editor.Alignment.self)) }),
        ("distribute", { $0.distribute($1.pick(Editor.Axis.self)) }),
        ("flip", { $0.flip($1.pick(Editor.Axis.self)) }), ("to front", { editor, _ in editor.bringToFront() }),
        ("to back", { editor, _ in editor.sendToBack() }), ("forward", { editor, _ in editor.bringForward() }),
        ("backward", { editor, _ in editor.sendBackward() }),
        ("combine", { $0.combine($1.pick(ShapeOperation.self)) }),
        (
            "crop",
            { editor, choices in
                let part = Rect(x: choices.number(-1...2), y: 0.3, width: choices.number(-1...2), height: 0.5)
                one(editor, choices).map { editor.crop($0, to: part) }
            }
        ),
        ("set a picture's scale", { $0.setPictureScale($1.pictureScale(), of: one($0, $1) ?? UUID()) }),
    ]

    private static let styling: [Step] = [
        ("colour", { $0.setColor($1.color()) }), ("line colour", { $0.setStrokeColor($1.maybe($1.color)) }),
        (
            "copy and paste style",
            { editor, choices in
                editor.copyStyle()
                select(on: editor, choices)
                editor.pasteStyle()
            }
        ),
        (
            "text style",
            { editor, choices in
                let style = choices.style()
                editor.setTextStyle { (text: inout TextStyle) in
                    (text.size, text.bold, text.list) = (style.size, style.bold, style.list)
                }
            }
        ),
        ("list", { $0.setList($1.pick(TextLine.List.self)) }), ("indent", { $0.indentText(by: $1.below(5) - 2) }),
        ("opacity", { $0.setOpacity($1.number(-1...2)) }), ("vote", { $0.vote($1.below(5) - 2) }),
        ("clear votes", { editor, _ in editor.clearVotes() }),
        ("link", { $0.setLink($1.pick(["", "example.com", "x"])) }),
        ("comment", { editor, choices in one(editor, choices).map { editor.setComment(choices.words(), of: $0) } }),
        (
            "due",
            { editor, choices in
                let boxes = editor.board.toDos.map(\.id.box)
                if !boxes.isEmpty { editor.setDue(choices.due(), of: [choices.pick(boxes)]) }
            }
        ),
        (
            "tick",
            { editor, choices in
                let toDos = editor.board.toDos
                if !toDos.isEmpty { _ = editor.setTicked(choices.once(in: 2), choices.pick(toDos)) }
            }
        ),
        (
            "text",
            { editor, choices in
                one(editor, choices).map { editor.setText(choices.words(), of: $0, cell: choices.below(6)) }
            }
        ),
        (
            "format text",
            { editor, choices in
                one(editor, choices).map { editor.updateText(of: $0) { text in choices.format(&text) } }
            }
        ),
        (
            "line width",
            { editor, choices in
                let width = choices.number(0...30)
                editor.setShapeStyle { $0.lineWidth = width }
                editor.setLineStyle { $0.lineWidth = width }
            }
        ),
    ]

    private static let ink: [Step] = [
        ("write", { $0.addStroke($1.stroke()) }),
        (
            "write on a note",
            { editor, choices in
                let notes = editor.board.items.filter(\.isNote)
                guard !notes.isEmpty else { return }
                var stroke = choices.stroke()
                let place = choices.pick(notes).bounds.center
                // Small enough that most of it is on the note.
                (stroke.transform.a, stroke.transform.d) = (0.1, 0.1)
                (stroke.transform.tx, stroke.transform.ty) = (place.x, place.y)
                editor.addStroke(stroke)
            }
        ),
        (
            "attach to a note",
            { editor, choices in
                let notes = editor.board.items.filter(\.isNote)
                if !notes.isEmpty, choices.once(in: 2) {
                    editor.selection = Set(editor.board.items.filter(\.isInk).map(\.id) + [choices.pick(notes).id])
                }
                editor.attachToNote()
            }
        ),
        ("detach from a note", { editor, _ in editor.detachFromNote() }),
        ("erase", { $0.erase(at: $1.point(), radius: $1.number(1...300)) }),
        ("break apart", { editor, _ in editor.breakApart() }), ("join", { editor, _ in editor.joinInk() }),
        ("fill", { $0.fill($1.color()) }), ("scratch out", { $0.scratchOut($1.stroke(), minimumSize: 1) }),
        ("lasso", { editor, choices in editor.finishLasso(choices.several(upTo: 8) { _ in choices.point() }) }),
    ]

    private static let layers: [Step] = [
        ("add layer", { $0.addLayer(named: $1.words()) }),
        ("remove layer", { editor, choices in layer(editor, choices).map(editor.removeLayer) }),
        (
            "hide layer",
            { editor, choices in
                layer(editor, choices).map { editor.setLayer($0, hidden: choices.once(in: 2)) }
            }
        ),
        (
            "lock layer",
            { editor, choices in
                layer(editor, choices).map { editor.setLayer($0, locked: choices.once(in: 2)) }
            }
        ),
        (
            "move to layer",
            { editor, choices in
                editor.moveSelection(toLayer: choices.once(in: 3) ? nil : layer(editor, choices))
            }
        ),
    ]

    private static let frames: [Step] = [
        ("add frame", { $0.addFrame($1.rect()) }), ("frame selection", { editor, _ in editor.frameSelection() }),
        ("remove frames", { editor, _ in editor.removeFrames() }),
        ("scenes from frames", { editor, _ in editor.addScenesFromFrames() }),
        ("cover", { $0.setCover($1.once(in: 2)) }), ("cover selection", { editor, _ in editor.coverSelection() }),
        (
            "move in the outline",
            { editor, choices in
                guard !editor.outline.rows.isEmpty else { return }
                let row = choices.pick(editor.outline.rows).id
                switch choices.below(3) {
                case 0: _ = editor.move(row, choices.pick(ReadingStep.self))
                case 1: editor.move(row, toFrame: nil)
                default: editor.frames(for: row).last.map { editor.move(row, toFrame: $0) }
                }
            }
        ),
        ("tidy up", { editor, _ in editor.tidyUp() }), ("stack by colour", { editor, _ in editor.stackByColor() }),
    ]

    private static let board: [Step] = [
        ("rename", { $0.rename($1.words()) }), ("background", { $0.setBackground($1.color()) }),
        ("scale", { $0.setScale($1.maybe($1.scale)) }), ("paper", { $0.setPaper($1.pick(Paper.self)) }),
        ("grid", { $0.setShowsGrid($1.once(in: 2)) }),
        ("add scene", { $0.addScene(named: $1.words(), rect: $1.rect()) }),
        (
            "move scene",
            { editor, choices in
                guard !editor.board.scenes.isEmpty else { return }
                editor.moveScene(choices.pick(editor.board.scenes).id, by: choices.below(5) - 2)
            }
        ),
        (
            "remove scene",
            { editor, choices in
                guard !editor.board.scenes.isEmpty else { return }
                editor.removeScene(choices.pick(editor.board.scenes).id)
            }
        ),
    ]

    private static func one(_ editor: Editor, _ choices: Choices) -> UUID? {
        editor.board.items.isEmpty ? nil : choices.pick(editor.board.items).id
    }

    private static func layer(_ editor: Editor, _ choices: Choices) -> UUID? {
        editor.board.layers.isEmpty ? nil : choices.pick(editor.board.layers).id
    }
}
