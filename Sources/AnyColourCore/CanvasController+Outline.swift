import Foundation

/// Building a board from the keyboard, or with a switch or a voice: nothing here has to be dragged.
public extension CanvasController {
    private func putDownTool() {
        editingItem = nil
        tool = .select
    }

    /// The frame being worked in: the one selected, or the one around what is.
    private var frameInUse: UUID? {
        let outline = editor.outline
        guard let row = outline.row(selected: editor.selection) else { return nil }
        let frame = row.kind == .frame ? row.id : outline.frame(around: row.id)
        return frame.flatMap { editor.item($0) }.map(editor.board.isEditable) == true ? frame : nil
    }

    /// Adds a note after what is in the frame being worked in, or beside the selection, or in the middle of `view`.
    @discardableResult
    func addNote(in view: Rect?) -> UUID {
        add(.sticky(styles.sticky(frame: Self.stickySize)), size: Self.stickySize, in: view)
    }

    /// Adds something where a new note would go.
    internal func add(_ content: Item.Content, size: Rect, in view: Rect?) -> UUID {
        putDownTool()
        let middle = (view?.center ?? .zero) - size.center
        let start = editor.selectionFrame.map { Point(x: $0.maxX + TidyLayout.gap, y: $0.minY) } ?? middle
        return editor.insert(content, inFrame: frameInUse, from: start)
    }

    /// Adds a frame beside the selection and what that is in, or in the middle of `view`.
    @discardableResult
    func addFrame(in view: Rect?) -> UUID {
        putDownTool()
        let corner = clearCorner(for: Self.containerSize, in: view)
        return editor.addFrame(Self.containerSize.offsetBy(corner))
    }

    /// Adds a page of paper where a new frame would go.
    @discardableResult
    func addPage(_ paper: PaperSize, sideways: Bool, ruling: Ruling?, in view: Rect?) -> UUID {
        putDownTool()
        let corner = clearCorner(for: paper.rect(sideways: sideways), in: view)
        return editor.addPage(paper, sideways: sideways, ruling: ruling, at: corner)
    }

    /// Where something of `size` with a title has room.
    internal func clearCorner(for size: Rect, in view: Rect?) -> Point {
        let around = editor.outline.row(selected: editor.selection).flatMap { editor.outermost($0.id) }
        let box = around.flatMap { editor.unit(ofRow: $0)?.box } ?? editor.selectionFrame
        let start =
            box.map { Point(x: $0.maxX + 2 * TidyLayout.gap, y: $0.minY) } ?? (view?.center ?? .zero) - size.center
        let whole = Rect(x: start.x, y: start.y, width: size.width, height: size.height + FrameTitle.room)
        let corner = editor.clearCorner(for: whole, besides: nil)
        return Point(x: corner.x, y: corner.y + FrameTitle.room)
    }

    // MARK: Lines

    /// Whether a line can be drawn from the row; a line that is there can be led somewhere else.
    func canConnect(_ id: UUID) -> Bool {
        guard !isReading, let item = editor.item(id) else { return false }
        return item.isConnector ? editor.board.isEditable(item) : item.takesLines
    }

    /// The items that a line from the row can lead to, in reading order.
    func targets(for id: UUID) -> [BoardOutline.Row] {
        let outline = editor.outline
        guard canConnect(id) else { return [] }
        var taken = Set((outline.links[id] ?? []).filter { $0.way == .leadsTo }.map(\.item))
        if case .connector(let line) = outline.item(id)?.content {
            taken = Set([line.start.item, line.end.item].compactMap(\.self))
        }
        return outline.rows.filter { row in
            row.id != id && !taken.contains(row.id) && outline.item(row.id)?.takesLines == true
        }
    }

    /// Draws an arrow from one item to another, or leads the far end of a line there. Returns the line.
    @discardableResult
    func connect(_ id: UUID, to target: UUID) -> UUID? {
        guard targets(for: id).contains(where: { $0.id == target }), let from = editor.item(id),
            let to = editor.item(target)
        else { return nil }
        if case .connector = from.content {
            editor.update(id) { content in
                guard case .connector(var line) = content else { return }
                line.end.item = target
                content = .connector(line)
            }
            return id
        }
        let line = styles.connector(
            from: .init(item: id, point: from.bounds.center),
            to: .init(item: target, point: to.bounds.center, arrow: true), color: inkColor)
        return editor.insert(.connector(line), select: false)
    }
}
