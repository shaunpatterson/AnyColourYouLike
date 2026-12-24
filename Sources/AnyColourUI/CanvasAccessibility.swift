import AnyColourCore
import CoreGraphics
import Foundation

/// One item on the canvas, as VoiceOver meets it.
struct CanvasElement: Equatable, Identifiable {
    enum Action: Equatable {
        case editText, delete, duplicate, moveUp, moveDown, moveLeft, moveRight
        /// Ticks or unticks one line of a checklist.
        case tick(line: Int, name: String)
        /// Shows what is under a cover, or hides it again.
        case toggleCover(isOpen: Bool)
        /// Asks when one line of a checklist is due.
        case date(line: Int, name: String)

        /// What can be done to any item.
        static let common: [Self] = [.editText, .delete, .duplicate, .moveUp, .moveDown, .moveLeft, .moveRight]

        var name: String {
            switch self {
            case .editText: "Edit text"
            case .delete: "Delete"
            case .duplicate: "Duplicate"
            case .moveUp: "Move up"
            case .moveDown: "Move down"
            case .moveLeft: "Move left"
            case .moveRight: "Move right"
            case .tick(_, let name), .date(_, let name): name
            case .toggleCover(let isOpen): isOpen ? "Cover" : "Reveal"
            }
        }
    }

    /// How far one move goes, in board units.
    static let step = 10.0
    /// Lines and dots are offered as at least this big on screen, so that they can be found by touch.
    static let minimumSize = 24.0

    let id: UUID
    let label: String
    /// In canvas view points, cut to the visible area.
    let frame: Rect
    let selected: Bool
    let actions: [Action]
}

@MainActor
extension CanvasElement {
    /// The items in sight on a canvas of `size`, in reading order: top to bottom, then left to right.
    static func list(_ controller: CanvasController, size: CGSize) -> [Self] {
        let board = controller.editor.board
        let viewport = controller.viewport
        let hiding = controller.hiding
        let inSight = board.visibleItems.compactMap { item -> (item: Item, box: Rect)? in
            if hiding(item) == .all { return nil }
            // A frame is met at its title, so that it does not lie over what is in it.
            let bounds = item.isContainer ? FrameTitle.box(of: item, unit: controller.unit) : item.bounds
            let origin = viewport.toView(Point(x: bounds.x, y: bounds.y))
            let box = Rect(
                x: origin.x, y: origin.y, width: bounds.width * viewport.zoom, height: bounds.height * viewport.zoom)
            guard box.maxX > 0, box.maxY > 0, box.minX < size.width, box.minY < size.height else { return nil }
            return (item, box)
        }
        return inSight.sorted { ($0.box.minY, $0.box.minX) < ($1.box.minY, $1.box.minX) }.map { item, box in
            Self(
                id: item.id,
                label: label(of: item, on: board, isPartlyCovered: hiding(item) == .part)
                    + (item.isCover ? controller.isOpen(item) ? ", open" : ", closed" : ""),
                frame: frame(box, within: size), selected: controller.editor.selection.contains(item.id),
                actions: (item.isCover ? [.toggleCover(isOpen: controller.isOpen(item))] : [])
                    + (controller.isReading ? [] : actions(for: item, on: board)))
        }
    }

    /// Kind, then text, then whatever else is true of the item.
    static func label(of item: Item, on board: Board, isPartlyCovered: Bool) -> String {
        var parts = [item.isCover ? "Cover" : item.isContainer ? "Frame" : kind(of: item.content)]
        let text = lines(of: item).joined(separator: ", ").trimmingCharacters(in: .whitespaces)
        if isPartlyCovered {
            // Which of the words can be seen is not known, and one too many gives the answer away.
            parts.append("partly covered")
        } else if !text.isEmpty {
            parts.append(text)
        }
        if !board.isEditable(item) { parts.append("locked") }
        if item.group != nil { parts.append("grouped") }
        if let id = item.meta.container, let frame = board.items.first(where: { $0.id == id }) {
            parts.append("in \(FrameTitle.text(of: frame))")
        }
        if let votes = item.meta.votes, votes > 0 { parts.append(votes == 1 ? "1 vote" : "\(votes) votes") }
        if let comment = item.meta.comment, !comment.isEmpty { parts.append("comment: \(comment)") }
        if item.meta.link?.isEmpty == false { parts.append("has link") }
        return parts.joined(separator: ", ")
    }

    private static func kind(of content: Item.Content) -> String {
        switch content {
        case .ink: "Drawing"
        case .shape(let shape): shape.kind == .custom ? "Shape" : BoardView.name(shape.kind)
        case .sticky: "Sticky note"
        case .text: "Text box"
        case .picture(let picture): picture.page.map { "PDF page \($0)" } ?? "Picture"
        case .connector(let line): line.start.arrow || line.end.arrow ? "Arrow" : "Line"
        case .table(let table): "Table, \(table.rows) rows, \(table.columns) columns"
        case .link: "Link"
        case .file: "File"
        case .board: "Linked board"
        }
    }

    private static func actions(for item: Item, on board: Board) -> [Action] {
        // A locked item can still be copied, and nothing else.
        guard board.isEditable(item) else { return [.duplicate] }
        switch item.content {
        case .ink, .picture: return Action.common.filter { $0 != .editText }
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
        guard let item = editor.item(id), action == .duplicate || editor.board.isEditable(item), activate(id)
        else { return false }
        let step = CanvasElement.step
        switch action {
        case .editText:
            editingCell = 0
            editingItem = id
        case .delete: editor.delete()
        case .duplicate: editor.duplicate()
        case .moveUp: editor.move(by: Point(x: 0, y: -step))
        case .moveDown: editor.move(by: Point(x: 0, y: step))
        case .moveLeft: editor.move(by: Point(x: -step, y: 0))
        case .moveRight: editor.move(by: Point(x: step, y: 0))
        case .tick, .date, .toggleCover: break
        }
        return true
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
    }

    private var key: Key?
    private var byID: [UUID: Node] = [:]
    private var nodes: [Node] = []

    func nodes(
        _ controller: CanvasController, size: CGSize, make: () -> Node, update: (Node, CanvasElement) -> Void
    ) -> [Node] {
        let next = Key(
            controller: ObjectIdentifier(controller), revision: controller.editor.revision,
            selection: controller.editor.selection, viewport: controller.viewport, size: size,
            openCovers: controller.openCovers)
        guard next != key else { return nodes }
        key = next
        var kept: [UUID: Node] = [:]
        nodes = CanvasElement.list(controller, size: size).map { element in
            let node = byID[element.id] ?? make()
            update(node, element)
            kept[element.id] = node
            return node
        }
        byID = kept
        return nodes
    }
}
