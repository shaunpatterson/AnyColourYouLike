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
        /// Waits for a second finger.
        case nothing
    }

    public var tool: Tool
    /// The setting that lets the Pencil draw while Select or Pan is chosen.
    public var pencilDraws: Bool
    /// The setting that lets a finger draw while Draw is chosen.
    public var fingerDraws: Bool
    /// The setting that lets one finger scroll while Draw is chosen and fingers do not draw.
    public var oneFingerScrolls: Bool
    public var editingText: Bool

    public init(tool: Tool, pencilDraws: Bool, fingerDraws: Bool, oneFingerScrolls: Bool, editingText: Bool) {
        (self.tool, self.pencilDraws, self.fingerDraws) = (tool, pencilDraws, fingerDraws)
        (self.oneFingerScrolls, self.editingText) = (oneFingerScrolls, editingText)
    }

    /// What the touch does. `onHandle` says that it landed on a handle of the selection.
    public func role(pencil: Bool, onHandle: Bool) -> Role {
        if tool == .pen { return pencil || fingerDraws ? .ink : oneFingerScrolls ? .pan : .nothing }
        guard pencil, pencilDraws, !editingText, !onHandle else { return .tool }
        switch tool {
        case .select, .hand: return .ink
        case .pen, .eraser, .shape, .sticky, .text, .connector, .frame, .lasso, .laser, .room: return .tool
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

/// Where and when the Pencil last wrote. A tap that follows closely is part of the writing, such as the dot
/// of an "i" or a full stop, and not a choice of the item underneath.
struct RecentWriting {
    /// Seconds between lifting the Pencil and the next mark.
    static let pause = 1.5
    /// View points around the writing; divided by zoom to get board units.
    static let reach = 40.0

    /// In board coordinates.
    var area: Rect
    var end: Double

    func continues(at place: Point, time: Double, zoom: Double) -> Bool {
        abs(time - end) <= Self.pause && area.insetBy(-Self.reach / zoom).contains(place)
    }
}

/// A Pencil tap that selected an item, and how things were before it.
struct SelectingTap {
    var stroke: Stroke
    var writing: RecentWriting
    var tool: Tool
    var selection: Set<UUID>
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
        if linkHandle(at: view) != nil { return true }
        return handle(at: view) != nil
    }

    /// Takes in a stroke the Pencil has finished. With Select or Pan chosen, a tap picks the item under it
    /// or clears the selection; anything else is ink. So is a tap in the middle of writing, unless it is held.
    func finishPencil(_ stroke: Stroke, heldStill: Bool) {
        finishNeatening()
        let points = stroke.boardPoints
        guard tool != .pen, let first = points.first else {
            commit(stroke, heldStill: heldStill)
            return
        }
        let isTap = points.allSatisfy { $0.distance(to: first) * viewport.zoom <= Self.hitSlop }
        let isWriting = writing?.continues(at: first, time: stroke.createdAt, zoom: viewport.zoom) == true
        let tap = lastTap
        lastTap = nil
        if !isTap, let tap, tap.writing.continues(at: first, time: stroke.createdAt, zoom: viewport.zoom) {
            // A bullet, or an "i" begun with its dot: the tap was the first mark of the writing.
            tool = tap.tool
            editor.selection = tap.selection
            write(tap.stroke, points: tap.stroke.boardPoints, heldStill: false, continuing: false)
            write(stroke, points: points, heldStill: heldStill, continuing: true)
            return
        }
        if !isTap || (isWriting && !heldStill) {
            write(stroke, points: points, heldStill: heldStill, continuing: isWriting)
            return
        }
        writing = nil
        if let box = checkBox(at: first) {
            editor.toggleCheck(line: box.line, of: box.item)
        } else if let cover = cover(at: first) {
            toggleCover(cover.id)
        } else if let (item, writing) = pick(at: first) {
            let before = (tool: tool, selection: editor.selection)
            tool = .select
            // The second tap of a pair must not disturb the text it has just opened.
            guard !editor.selection.contains(writing ?? item.id) else { return }
            editor.select(writing ?? item.id)
            guard !heldStill else { return }
            lastTap = SelectingTap(
                stroke: stroke, writing: RecentWriting(area: Rect(first, first), end: stroke.createdAt),
                tool: before.tool, selection: before.selection)
        } else if editor.selection.isEmpty {
            write(stroke, points: points, heldStill: heldStill, continuing: false)
        } else {
            editor.selection = []
        }
    }

    /// Adds a stroke to the board and remembers it as writing, if it stayed there as ink.
    private func write(_ stroke: Stroke, points: [Point], heldStill: Bool, continuing: Bool) {
        let before = continuing ? writing : nil
        writing = nil
        guard commit(stroke, heldStill: heldStill), let first = points.first else { return }
        let area = points.reduce(before?.area ?? Rect(first, first)) { $0.union(Rect($1, $1)) }
        writing = RecentWriting(area: area, end: stroke.createdAt + (stroke.points.last?.timeOffset ?? 0))
    }

    /// Opens the item under two quick Pencil taps. On empty canvas, or in the middle of writing, they are
    /// two dots. `time` is in seconds since 1970, like a stroke's own.
    func pencilDoubleTap(at view: Point, time: Double) {
        let place = viewport.toBoard(view)
        guard writing?.continues(at: place, time: time, zoom: viewport.zoom) != true,
            item(at: place) != nil
        else { return }
        lastTap = nil
        doubleClick(at: view)
    }

    /// Carries out a double tap or squeeze, unless it would interrupt a drag or typing.
    func perform(_ gesture: PencilGesture, previous: Tool?) {
        guard !isDragging, editingItem == nil, let next = gesture.tool(from: tool, previous: previous) else { return }
        tool = next
    }
}
