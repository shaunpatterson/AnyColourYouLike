import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// One item on the canvas, as VoiceOver meets it.
struct CanvasElement: Equatable, Identifiable {
    enum Action: Equatable {
        case editText, editGraph, editSequence, delete, duplicate, moveUp, moveDown, moveLeft, moveRight
        /// Ticks or unticks one line of a checklist.
        case tick(line: Int, name: String)
        /// Shows what is under a cover, or hides it again.
        case toggleCover(isOpen: Bool)
        /// Asks when one line of a checklist is due.
        case date(line: Int, name: String)
        /// Goes to what a line leads to.
        case follow(item: UUID, name: String)
        /// Picks words on a page of a PDF.
        case selectText
        /// Goes to the page that a note's words are from.
        case source(page: UUID)

        /// What can be done to any item.
        static let common: [Self] = [.editText, .delete, .duplicate, .moveUp, .moveDown, .moveLeft, .moveRight]

        var name: String {
            switch self {
            case .editText: "Edit text"
            case .editGraph: "Edit Graph"
            case .editSequence: "Edit Sequence Diagram"
            case .delete: "Delete"
            case .duplicate: "Duplicate"
            case .moveUp: "Move up"
            case .moveDown: "Move down"
            case .moveLeft: "Move left"
            case .moveRight: "Move right"
            case .tick(_, let name), .date(_, let name), .follow(_, let name): name
            case .toggleCover(let isOpen): isOpen ? "Cover" : "Reveal"
            case .selectText: "Select Text"
            case .source: "Go to Source"
            }
        }

        /// The item it leads to.
        var destination: UUID? {
            switch self {
            case .follow(let id, _), .source(let id): id
            default: nil
            }
        }
    }

    /// How far one move goes, in board units.
    static let step = 10.0
    /// Lines and dots are offered as at least this big on screen, so that they can be found by touch.
    static let minimumSize = 24.0
    /// More ways to go than this are quicker found in the outline.
    private static let wayLimit = 10

    let id: UUID
    let label: String
    /// In canvas view points, cut to the visible area.
    let frame: Rect
    let selected: Bool
    let actions: [Action]
}

@MainActor
extension CanvasElement {
    /// The items in sight on a canvas of `size`, in the order of the outline: as they are read, each with its lines.
    /// `words` is what drawings and pictures say.
    static func list(_ controller: CanvasController, size: CGSize, words: [UUID: String]) -> [Self] {
        let editor = controller.editor
        let viewport = controller.viewport
        let hiding = controller.hiding
        var outline = controller.outline
        outline.words = words
        let places = editor.index.bounds
        return outline.rows.compactMap { row in
            guard let position = row.position else { return nil }
            let item = editor.board.items[position]
            if hiding(item) == .all { return nil }
            // A frame is met at its title, so that it does not lie over what is in it.
            let bounds = item.isContainer ? FrameTitle.box(of: item, unit: controller.unit) : places[position]
            let origin = viewport.toView(Point(x: bounds.x, y: bounds.y))
            let box = Rect(
                x: origin.x, y: origin.y, width: bounds.width * viewport.zoom, height: bounds.height * viewport.zoom)
            guard box.maxX > 0, box.maxY > 0, box.minX < size.width, box.minY < size.height else { return nil }
            let edits = controller.isReading ? [] : actions(for: item, on: editor.board)
            let state = item.isCover ? controller.isOpen(item) ? ", open" : ", closed" : ""
            return Self(
                id: item.id,
                label: label(of: item, on: editor.board, outline, isPartlyCovered: hiding(item) == .part) + state,
                frame: frame(box, within: size), selected: editor.selection.contains(item.id),
                actions: (item.isCover ? [.toggleCover(isOpen: controller.isOpen(item))] : []) + edits
                    + passages(of: item, controller) + ways(from: item, in: outline))
        }
    }

    private static func passages(of item: Item, _ controller: CanvasController) -> [Action] {
        let source = controller.editor.sourcePage(of: item).map { Action.source(page: $0.id) }
        return (controller.canPickWords(on: item) ? [.selectText] : []) + (source.map { [$0] } ?? [])
    }

    /// Kind, then text and where lines lead, then whatever else is true of the item.
    private static func label(
        of item: Item, on board: Board, _ outline: BoardOutline, isPartlyCovered: Bool
    ) -> String {
        let typed = lines(of: item).joined(separator: ", ").trimmingCharacters(in: .whitespaces)
        let written = outline.words[item.id] ?? ""
        let text = typed.isEmpty || !item.isNote || written.isEmpty ? typed : "\(typed), \(written)"
        let route = item.isConnector ? outline.route(of: item.id) : outline.connections(of: item.id)
        let axes = item.plot.flatMap(BoardRenderer.graphScale)?.words ?? ""
        // Which of the words can be seen is not known, and one too many gives the answer away.
        let said = isPartlyCovered ? "partly covered" : text.isEmpty ? written : text
        var parts = [
            item.isCover ? "Cover" : item.kindName, said, isPartlyCovered ? "" : axes,
            isPartlyCovered ? "" : item.meta.part?.about ?? "", route,
        ].filter {
            !$0.isEmpty
        }
        if !board.isEditable(item) { parts.append("locked") }
        if item.group != nil { parts.append("grouped") }
        if let id = item.meta.container, outline.row(id) != nil { parts.append("in \(outline.name(of: id))") }
        if let votes = item.meta.votes, votes > 0 { parts.append(votes == 1 ? "1 vote" : "\(votes) votes") }
        if let comment = item.meta.comment, !comment.isEmpty { parts.append("comment: \(comment)") }
        if item.meta.link?.isEmpty == false { parts.append("has link") }
        return parts.joined(separator: ", ")
    }

    /// What the item's lines lead to, or for a line what is at its ends.
    private static func ways(from item: Item, in outline: BoardOutline) -> [Action] {
        var ends = (outline.links[item.id] ?? []).map(\.item)
        if case .connector(let line) = item.content {
            ends = [line.start.item, line.end.item].compactMap(\.self).filter { outline.row($0) != nil }
        }
        var seen: Set = [item.id]
        return ends.filter { seen.insert($0).inserted }.prefix(wayLimit).map { id in
            .follow(item: id, name: "Go to \(outline.name(of: id))")
        }
    }

    private static func actions(for item: Item, on board: Board) -> [Action] {
        // A locked item can still be copied, and nothing else.
        guard board.isEditable(item) else { return [.duplicate] }
        if item.sequence != nil || item.meta.part != nil {
            return [.editSequence] + Action.common
        }
        switch item.content {
        case .ink, .picture: return Action.common.filter { $0 != .editText }
        case .shape(let shape) where shape.plot != nil:
            return [.editGraph] + Action.common.filter { $0 != .editText }
        case .table(let table) where table.cells.isEmpty: return Action.common.filter { $0 != .editText }
        case .shape, .sticky, .text, .table, .connector, .link, .file, .board: return Action.common + ticks(of: item)
        }
    }

    private static func frame(_ box: Rect, within size: CGSize) -> Rect {
        let width = max(box.width, minimumSize)
        let height = max(box.height, minimumSize)
        let x = box.midX - width / 2
        let y = box.midY - height / 2
        return Rect(
            Point(x: max(0, x), y: max(0, y)),
            Point(x: min(size.width, x + width), y: min(size.height, y + height)))
    }
}

@MainActor
extension CanvasController {
    /// Selects the item, as a tap on it would. False when it is no longer on the board.
    @discardableResult
    func activate(_ id: UUID) -> Bool {
        guard let item = editor.item(id) else { return false }
        if isReading {
            if item.isMedia { activatedItem = id }
            return true
        }
        // Text being typed elsewhere is its own undo step.
        editingItem = nil
        editor.endTransaction()
        tool = .select
        editor.select(id)
        return true
    }

    /// What works on locked items too, and leaves the selection alone.
    private func flip(_ action: CanvasElement.Action, on id: UUID) -> Bool {
        switch action {
        case .toggleCover: toggleCover(id)
        case .tick(let line, _): editor.toggleCheck(line: line, of: id)
        case .date(let line, _): askForDue(of: [CheckBox(item: id, line: line)])
        default: return false
        }
        return true
    }

    /// Carries out a VoiceOver action on one item and whatever is grouped with it.
    @discardableResult
    func perform(_ action: CanvasElement.Action, on id: UUID) -> Bool {
        if flip(action, on: id) { return true }
        if case .follow(let target, _) = action { return activate(target) }
        guard let item = editor.item(id), action == .duplicate || editor.board.isEditable(item), activate(id)
        else { return false }
        switch action {
        case .editText:
            editingCell = 0
            editingItem = id
        case .editGraph: askForGraph(in: id)
        case .editSequence: askForSequence(in: id)
        case .delete: editor.delete()
        case .duplicate: editor.duplicate()
        default: if let shift = action.shift { editor.move(by: shift) }
        }
        return true
    }
}

private extension CanvasElement.Action {
    /// How far it moves an item.
    var shift: Point? {
        switch self {
        case .moveUp: Point(x: 0, y: -CanvasElement.step)
        case .moveDown: Point(x: 0, y: CanvasElement.step)
        case .moveLeft: Point(x: -CanvasElement.step, y: 0)
        case .moveRight: Point(x: CanvasElement.step, y: 0)
        case .editText, .editGraph, .editSequence, .delete, .duplicate, .tick, .date, .toggleCover, .follow,
            .selectText, .source:
            nil
        }
    }
}

/// Keeps one platform element per item, so that VoiceOver's focus survives a change,
/// and rebuilds only when something the list is made from has changed.
@MainActor
final class CanvasElementCache<Node: AnyObject> {
    private struct Key: Equatable {
        let controller: ObjectIdentifier
        let revision: Int
        let selection: Set<UUID>
        let viewport: Viewport
        let size: CGSize
        let openCovers: Set<UUID>
        let words: [UUID: String]
    }

    private var key: Key?
    private var byID: [UUID: Node] = [:]
    private var nodes: [Node] = []

    func node(_ id: UUID) -> Node? { byID[id] }

    func nodes(
        _ controller: CanvasController, size: CGSize, words: [UUID: String], make: () -> Node,
        update: (Node, CanvasElement) -> Void
    ) -> [Node] {
        let next = Key(
            controller: ObjectIdentifier(controller), revision: controller.editor.revision,
            selection: controller.editor.selection, viewport: controller.viewport, size: size,
            openCovers: controller.openCovers, words: words)
        guard next != key else { return nodes }
        key = next
        var kept: [UUID: Node] = [:]
        nodes = CanvasElement.list(controller, size: size, words: words).map { element in
            let node = byID[element.id] ?? make()
            update(node, element)
            kept[element.id] = node
            return node
        }
        byID = kept
        return nodes
    }
}
