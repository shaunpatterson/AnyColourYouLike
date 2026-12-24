import AnyColourCore
import CoreGraphics
import Foundation

/// The canvas as it was last drawn. Each frame redraws only what changed or came into sight.
///
/// Colours, letters and ink are the same as if everything had been drawn afresh. Scrolling moves the picture by whole
/// pixels, so it may stand up to half a pixel from where it would otherwise.
@MainActor
package final class CanvasCache {
    /// Everything a frame shows.
    package struct Frame {
        package var editor: Editor
        package var viewport: Viewport
        /// In points.
        package var size: CGSize
        package var pixelScale: Double
        package var images: Artwork = [:]
        package var dark = false
        /// The item whose text is being edited, drawn without it.
        package var editing: UUID?
        /// In a table being edited, the only cell whose text is left out.
        package var editingCell = 0
        /// Drawn though not on the board: in place of the item with the same identifier, or on top when there is none.
        package var extras: [Item] = []
        /// The zoom is about to change again: a stretched picture will do for now.
        package var isZooming = false

        package init(editor: Editor, viewport: Viewport, size: CGSize, pixelScale: Double) {
            (self.editor, self.viewport, self.size, self.pixelScale) = (editor, viewport, size, pixelScale)
        }
    }

    private static let inkLimit = 64 << 20
    private static let wideSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()

    private var store: CanvasStore?
    private var tiles = InkTiles(
        grid: PixelGrid(scale: 1, offset: .zero), side: CanvasStore.side, byteLimit: 0, space: wideSpace)
    /// What the store holds, in squares.
    private var held = PixelRect.empty
    private var drawn: Frame?
    private var revision = 0

    package init() {}

    /// Draws a frame into a context measured in points, y down. Returns the viewport it was drawn for.
    @discardableResult
    package func draw(_ frame: Frame, in context: CGContext) -> Viewport {
        let scale = frame.viewport.zoom * frame.pixelScale
        let width = Int((frame.size.width * frame.pixelScale).rounded(.up))
        let height = Int((frame.size.height * frame.pixelScale).rounded(.up))
        guard width > 0, height > 0, scale > 0 else { return frame.viewport }
        // Read whatever happens next, so that a view watching the board hears of every change.
        let changes = changes(for: frame)
        if frame.isZooming, scale != tiles.grid.scale, stretch(frame, in: context) { return frame.viewport }
        let space = Self.space(for: context)
        if store?.fits(width: width, height: height, space: space) != true {
            store = CanvasStore(width: width, height: height, space: space)
            held = .empty
        }
        guard let store else { return frame.viewport }

        let start = Point(x: frame.viewport.origin.x * scale, y: frame.viewport.origin.y * scale)
        if scale != tiles.grid.scale {
            tiles = InkTiles(
                grid: PixelGrid(scale: scale, startingAt: start), side: CanvasStore.side, byteLimit: Self.inkLimit,
                space: space)
            held = .empty
        }
        let grid = tiles.grid
        let left = Int(bounded: (start.x - grid.offset.x).rounded())
        let top = Int(bounded: (start.y - grid.offset.y).rounded())
        let seen = PixelRect(minX: left, minY: top, maxX: left + width, maxY: top + height)
        refresh(store, for: frame, seeing: seen, after: changes)
        store.show(seen, scale: frame.pixelScale, in: context)
        let shown = grid.board(seen)
        return Viewport(origin: Point(x: shown.x, y: shown.y), zoom: frame.viewport.zoom)
    }

    /// The colours the context is in, as converting a screenful takes longer than anything else a frame does.
    /// A context that does not say is on its way to a screen, which may show more than sRGB.
    private static func space(for context: CGContext) -> CGColorSpace {
        guard let space = context.colorSpace, space.model == .rgb, context.bitsPerComponent == 8 else {
            return wideSpace
        }
        return space
    }

    /// The areas that differ from the last frame drawn, in board units; `nil` when everything may.
    private func changes(for frame: Frame) -> [Rect]? {
        let areas = frame.editor.areasChanged(since: revision)
        guard let drawn, drawn.editor === frame.editor, var areas, drawn.dark == frame.dark,
            drawn.pixelScale == frame.pixelScale, drawn.images.keys == frame.images.keys
        else { return nil }
        let extras = drawn.extras + frame.extras
        areas += extras.map(\.extent)
        // Items that have just been hidden behind an extra or a text field, or are back.
        var covered = extras.map(\.id)
        if (drawn.editing, drawn.editingCell) != (frame.editing, frame.editingCell) {
            covered += [drawn.editing, frame.editing].compactMap(\.self)
        }
        let index = frame.editor.index
        areas += covered.compactMap(index.position).map { index.extents[$0] }
        return areas
    }

    // MARK: Drawing what is missing

    private func refresh(_ store: CanvasStore, for frame: Frame, seeing seen: PixelRect, after changes: [Rect]?) {
        let needed = seen.squares(CanvasStore.side)
        let window = store.window(around: needed)
        let renderer = renderer(for: frame)
        var stale: [PixelRect] = []
        if let changes {
            held = held.intersection(window)
            let kept = held.scaled(CanvasStore.side)
            stale = Self.merged(
                changes.map { tiles.grid.pixels(touching: $0.insetBy(-renderer.shadowReach)).intersection(kept) })
        } else {
            held = .empty
        }
        // While zooming out, a wider picture lasts for more frames.
        let next = frame.isZooming ? window : held.union(needed).intersection(window)
        let fresh = held.union(next).subtracting(held).map { $0.scaled(CanvasStore.side) }
        held = held.union(next)
        (drawn, revision) = (frame, frame.editor.revision)
        var scene = BoardRenderer.Scene(board: frame.editor.board, index: frame.editor.index)
        for extra in frame.extras { scene.place(extra) }
        for area in stale + fresh {
            let plan = renderer.plan(scene, area: area, tiles: tiles)
            // The next frame starts afresh, to try again.
            if tiles.lacksInk { drawn = nil }
            store.paint(area, tiles.grid) { part, context in
                renderer.draw(plan, over: tiles.grid.board(part), in: context)
            }
        }
    }

    private func renderer(for frame: Frame) -> BoardRenderer {
        var renderer = BoardRenderer(
            images: frame.images, scale: tiles.grid.scale, editing: frame.editing, dark: frame.dark)
        renderer.editingCell = frame.editingCell
        // The store counts in pixels from its lower edge, unlike the view's context, which has points and points down.
        renderer.shadowUnit = CGSize(width: frame.pixelScale, height: -frame.pixelScale)
        return renderer
    }

    /// Joins areas that overlap or nearly do, so that little is drawn twice.
    private static func merged(_ areas: [PixelRect]) -> [PixelRect] {
        let limit = 8
        var result: [PixelRect] = []
        for area in areas where !area.isEmpty {
            var next = area
            while let i = result.firstIndex(where: { $0.union(next).area <= $0.area + next.area }) {
                next = next.union(result.remove(at: i))
            }
            result.append(next)
        }
        return result.count > limit ? [result.reduce(.empty) { $0.union($1) }] : result
    }

    /// Shows the last picture at another zoom, if it reaches every edge of the view.
    private func stretch(_ frame: Frame, in context: CGContext) -> Bool {
        guard let store, let drawn, drawn.editor === frame.editor else { return false }
        let grid = tiles.grid
        let (origin, zoom) = (frame.viewport.origin, frame.viewport.zoom)
        let view = Rect(origin, frame.viewport.toBoard(Point(x: frame.size.width, y: frame.size.height)))
        let area = held.scaled(CanvasStore.side)
        let shown = grid.pixels(touching: view)
        guard !shown.isEmpty, area.contains(shown) else { return false }
        let place = grid.board(shown)
        store.stretch(
            shown,
            to: CGRect(
                x: (place.x - origin.x) * zoom, y: (place.y - origin.y) * zoom, width: place.width * zoom,
                height: place.height * zoom), in: context)
        return true
    }
}
