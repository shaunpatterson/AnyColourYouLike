import Foundation

/// What becomes of a stroke once it is finished.
public extension CanvasController {
    /// Adds a finished stroke, turning it into a shape if it was held and looks like one,
    /// or erasing what it was scribbled over.
    /// Returns whether the stroke stayed on the board as ink.
    @discardableResult
    func commit(_ stroke: Stroke, heldStill: Bool) -> Bool {
        if snapsToShapes, heldStill, let content = ShapeRecognizer.recognize(stroke) {
            editor.insert(content, select: false)
            return false
        }
        if scratchesToErase, editor.scratchOut(stroke, minimumSize: 40 / viewport.zoom) { return false }
        editor.addStroke(stroke)
        return true
    }
}
