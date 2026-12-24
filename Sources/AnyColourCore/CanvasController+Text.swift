import Foundation

public extension CanvasController {
    /// View points from the middle of a box that still count as on it: half of Apple's 44 point target.
    private static let checkBoxReach = 22.0

    // MARK: Ticking

    /// The box a tap at `p` would tick, if the front-most item there has one and may be changed.
    internal func checkBox(at p: Point) -> CheckBox? {
        guard tool == .select || tool == .hand,
            let item = item(at: p), item.content.formatting != nil,
            editor.board.isEditable(item), let line = checkBoxFinder(item, p, Self.checkBoxReach / viewport.zoom)
        else { return nil }
        return CheckBox(item: item.id, line: line)
    }

    /// A press on a box that turns into a drag moves the item, like one anywhere else on it.
    internal func dragFromCheckBox(_ start: Point, to p: Point) {
        guard start.distance(to: p) * viewport.zoom > Self.tapSlop else { return }
        select(at: start, extending: false)
        pointerMoved(to: viewport.toView(p), time: lastMoveTime)
    }

    // MARK: Typing

    /// Typing into one item, however long, is one undo step.
    internal func changeTyping(from old: UUID?) {
        typing?.onEnding?()
        if let old {
            editor.growToFit(old)
            editor.endTransaction()
        }
        (naming, afterLabel) = (nil, nil)
        typing = editingItem.flatMap { id in
            editor.item(id)?.content.richText == nil ? nil : TextSession(editor: editor, item: id)
        }
        if isNaming { typing?.onReturn = { [weak self] in self?.finishName() ?? false } }
    }

    /// Changes the plain text of the item being edited, or of one of its cells.
    func type(_ text: String, cell: Int) {
        guard let editingItem else { return }
        editor.beginTransaction()
        editor.setText(text, of: editingItem, cell: cell)
    }

    // MARK: Formatting

    /// Formats what is selected in the text being typed, or else everything selected on the board.
    func setTextStyle(_ body: (inout TextStyle) -> Void) {
        if let typing { typing.restyle(body) } else { editor.setTextStyle(body) }
    }

    func setList(_ list: TextLine.List) {
        if let typing { typing.setList(list) } else { editor.setList(list) }
    }

    func indentText(by levels: Int) {
        if let typing { typing.indent(by: levels) } else { editor.indentText(by: levels) }
    }

    /// Web addresses linked to where the cursor is, or anywhere in the one item selected.
    var textLinks: [String] {
        if let typing { return typing.links }
        guard editor.selection.count == 1, let rich = editor.selectedItems.first?.content.richText else { return [] }
        return rich.links(in: 0..<rich.length)
    }
}
