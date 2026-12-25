import Foundation

/// What becomes of a stroke once it is finished.
public extension CanvasController {
    /// Adds a finished stroke, turning it into a shape if it was held and looks like one,
    /// or erasing what it was scribbled over. Along the edge of a geometry tool it is put on that edge and stays ink.
    /// Returns whether the stroke stayed on the board as ink.
    @discardableResult
    func commit(_ stroke: Stroke, heldStill: Bool) -> Bool {
        if let guided = guided(stroke) {
            editor.addStroke(guided)
            return true
        }
        if snapsToShapes, heldStill, let content = ShapeRecognizer.recognize(stroke) {
            editor.insert(content, select: false)
            return false
        }
        if scratchesToErase, editor.scratchOut(stroke, minimumSize: 40 / viewport.zoom) { return false }
        editor.addStroke(stroke)
        return true
    }

    /// One stroke from start to finish, so that its grain does not change when it is put on the board.
    internal func extend(_ stroke: Stroke, to view: Point, time: Double) {
        let p = viewport.toBoard(view)
        if let last = stroke.points.last, Point(x: last.x, y: last.y).distance(to: p) < 0.5 / viewport.zoom { return }
        var longer = stroke
        longer.points.append(pens.point(p, at: time - stroke.createdAt))
        drag = .draw(longer)
        liveStroke = guided(longer) ?? longer
        downPoint = view
        lastMoveTime = time
    }

    internal func finish(_ stroke: Stroke, at p: Point, time: Double) {
        var stroke = stroke
        if stroke.points.count == 1 { stroke.points.append(pens.point(p, at: time - stroke.createdAt)) }
        commit(stroke, heldStill: time - lastMoveTime > Self.holdTime)
    }
}
