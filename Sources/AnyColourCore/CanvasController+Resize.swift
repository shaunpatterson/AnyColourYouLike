import Foundation

/// The pointer behaviour of the selection's drag handles.
extension CanvasController {
    /// True while the pointer is down on the canvas.
    public var isDragging: Bool { drag != nil }

    /// The turn of the selection box: an item selected alone keeps its own axes.
    public var selectionRotation: Double {
        editor.selection.count == 1 ? editor.selectedItems.first?.rotation ?? 0 : 0
    }

    /// The selection box before `selectionRotation` is applied.
    public var handleFrame: Rect? {
        if selectionRotation != 0 { return editor.selectedItems.first?.frame }
        return editor.selectionFrame
    }

    /// Where a handle sits on the board.
    public func position(of handle: Handle) -> Point? {
        guard let frame = handleFrame else { return nil }
        return handle.point(in: frame).rotated(by: selectionRotation, around: frame.center)
    }

    public func handle(at view: Point) -> Handle? {
        guard singleLine == nil else { return nil }
        // Corners come first: on a small item they overlap the side handles.
        return Handle.allCases.first { handle in
            guard let p = position(of: handle) else { return false }
            return viewport.toView(p).distance(to: view) <= Self.handleSlop
        }
    }

    func resize(_ handle: Handle, from original: Rect, turned angle: Double, to p: Point) {
        // Work in the box's own axes, then put the fixed side back where it was on the board.
        let local = angle == 0 ? snapped(p) : p.rotated(by: -angle, around: original.center)
        let next = handle.resized(original, to: local, keepingAspect: constrains)
        guard next.width > 0, next.height > 0 else { return }
        if angle == 0 {
            editor.resize(to: next)
        } else {
            let centre = next.center.rotated(by: angle, around: original.center)
            editor.setFrame(next.offsetBy(centre - next.center))
        }
    }

    /// Constrained drags move along one axis only.
    func constrained(_ delta: Point) -> Point {
        guard constrains else { return delta }
        return abs(delta.x) >= abs(delta.y) ? Point(x: delta.x, y: 0) : Point(x: 0, y: delta.y)
    }

    /// A line end held to multiples of 45 degrees, or a box held square, measured from `start`.
    func constrained(_ end: Point, from start: Point) -> Point {
        guard constrains else { return end }
        let d = end - start
        if case .connector = tool {
            let angle = (atan2(d.y, d.x) / (.pi / 4)).rounded() * (.pi / 4)
            let length = start.distance(to: end)
            return Point(x: start.x + length * cos(angle), y: start.y + length * sin(angle))
        }
        let side = max(abs(d.x), abs(d.y))
        return Point(x: start.x + (d.x < 0 ? -side : side), y: start.y + (d.y < 0 ? -side : side))
    }
}
