import Foundation

/// Decides what one touch on the canvas does, so that Apple Pencil can draw whatever tool is selected.
public struct TouchRouting: Equatable, Sendable {
    public enum Role: Equatable, Sendable {
        /// Makes a mark.
        case ink
        /// Does what the selected tool does.
        case tool
        /// Scrolls the board.
        case pan
    }

    public var tool: Tool
    /// The setting that lets the Pencil draw while Select or Pan is chosen.
    public var pencilDraws: Bool
    /// The setting that lets a finger draw while Draw is chosen.
    public var fingerDraws: Bool
    public var editingText: Bool

    public init(tool: Tool, pencilDraws: Bool, fingerDraws: Bool, editingText: Bool) {
        (self.tool, self.pencilDraws, self.fingerDraws) = (tool, pencilDraws, fingerDraws)
        self.editingText = editingText
    }

    /// What the touch does. `onHandle` says that it landed on a handle of the selection.
    public func role(pencil: Bool, onHandle: Bool) -> Role {
        if tool == .pen { return pencil || fingerDraws ? .ink : .pan }
        guard pencil, pencilDraws, !editingText, !onHandle else { return .tool }
        switch tool {
        case .select, .hand: return .ink
        case .pen, .eraser, .shape, .sticky, .text, .connector, .lasso, .laser: return .tool
        }
    }
}

/// What the owner chose in Settings for a double tap or squeeze of the Pencil.
public enum PencilGesture: Sendable {
    case ignore, switchEraser, switchPrevious, showPalette

    /// The tool to change to, or `nil` to change nothing. It never does more than change tool:
    /// both gestures are easy to make by accident.
    public func tool(from current: Tool, previous: Tool?) -> Tool? {
        let next: Tool? =
            switch self {
            case .ignore: nil
            case .switchEraser: current == .eraser ? previous ?? .pen : .eraser
            case .switchPrevious: previous ?? .pen
            // The system palette comes with the Draw tool.
            case .showPalette: .pen
            }
        return next == current ? nil : next
    }
}

public extension CanvasController {
    /// Whether a press at `view` would take hold of the selection: to turn or resize it, or move a line's end.
    func isOnHandle(_ view: Point) -> Bool {
        guard tool == .select, editor.selectedItems.contains(where: { !$0.locked }) else { return false }
        if let (_, line) = singleLine {
            return [line.start, line.end].contains {
                viewport.toView($0.point).distance(to: view) <= Self.handleSlop
            }
        }
        if let handle = rotationHandle, handle.distance(to: view) <= Self.handleSlop { return true }
        return handle(at: view) != nil
    }

    /// Takes in a stroke the Pencil has finished. With Select or Pan chosen, a tap picks the item under it
    /// or clears the selection; anything else is ink.
    func finishPencil(_ stroke: Stroke, heldStill: Bool) {
        let points = stroke.boardPoints
        guard tool != .pen, let first = points.first,
            points.allSatisfy({ $0.distance(to: first) * viewport.zoom <= Self.hitSlop })
        else {
            commit(stroke, heldStill: heldStill)
            return
        }
        if let item = editor.hit(first, tolerance: Self.hitSlop / viewport.zoom) {
            tool = .select
            // The second tap of a pair must not disturb the text it has just opened.
            if !editor.selection.contains(item.id) { editor.select(item.id) }
        } else if editor.selection.isEmpty {
            commit(stroke, heldStill: heldStill)
        } else {
            editor.selection = []
        }
    }

    /// Opens the item under two quick Pencil taps. On empty canvas they are two dots, not a new text box.
    func pencilDoubleTap(at view: Point) {
        guard editor.hit(viewport.toBoard(view), tolerance: Self.hitSlop / viewport.zoom) != nil else { return }
        doubleClick(at: view)
    }

    /// Carries out a double tap or squeeze, unless it would interrupt a drag or typing.
    func perform(_ gesture: PencilGesture, previous: Tool?) {
        guard !isDragging, editingItem == nil, let next = gesture.tool(from: tool, previous: previous) else { return }
        tool = next
    }
}
