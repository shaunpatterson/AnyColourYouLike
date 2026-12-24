import Foundation

extension CanvasController {
    static let containerSize = Rect(x: 0, y: 0, width: 480, height: 320)

    /// Board units in one view point.
    public var unit: Double { 1 / viewport.zoom }

    /// Frames on show, back to front.
    public var frames: [Item] { editor.board.visibleItems.filter(\.isContainer) }

    /// What a press at `p` picks. Titles come first, because they are drawn over everything else.
    func item(at p: Point) -> Item? {
        let shown = frames
        return shown.last { FrameTitle.box(of: $0, unit: unit).contains(p) }
            ?? editor.hit(p, tolerance: Self.hitSlop * unit)
            ?? shown.last { FrameTitle.touchBox(of: $0, unit: unit).contains(p) }
    }

    /// The box around the selection, with the titles of selected frames.
    public var selectionWithTitles: Rect? {
        let titles = editor.selectedItems.filter(\.isContainer).map { FrameTitle.box(of: $0, unit: unit) }
        return editor.selectionFrame.map { titles.reduce($0) { $0.union($1) } }
    }
}
