import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

public extension RGBA {
    var cgColor: CGColor {
        let components = [r, g, b, a].map { CGFloat($0) }
        let space = CGColorSpace(name: CGColorSpace.extendedSRGB) ?? CGColorSpaceCreateDeviceRGB()
        return CGColor(colorSpace: space, components: components) ?? CGColor(gray: 0, alpha: 1)
    }
}

/// Draws a board into a context whose y axis points down. Used for the screen and for export.
public struct BoardRenderer {
    static let arrowLength = 12.0

    public var images: Artwork
    /// Pixels per board unit, for rasterising ink.
    public var scale: Double
    /// The item whose text is being edited, drawn without it.
    public var editing: UUID?
    /// In a table being edited, the only cell whose text is left out.
    public var editingCell = 0
    /// Draws a white board dark, for Dark Mode.
    public var dark: Bool
    /// Draws the pages of PDFs as shapes and letters whatever their size, for a file rather than a screen.
    var outlines = false
    /// What the board is drawn on, already dark if it is.
    var canvas = RGBA.white
    /// Shadows are measured in the units a context started with, whatever is done to it since, so they have to be
    /// told apart from everything else: these are how many of those make one point on screen, right and down.
    var shadowUnit = CGSize(width: 1, height: 1)

    public init(images: Artwork = [:], scale: Double = 1, editing: UUID? = nil, dark: Bool = false) {
        (self.images, self.scale, self.editing, self.dark) = (images, scale, editing, dark)
    }

    /// Draws `visible` once, for export. Returns whether all of the ink could be drawn.
    @MainActor
    @discardableResult
    public func draw(_ board: Board, visible: Rect, in context: CGContext) -> Bool {
        let grid = PixelGrid(scale: scale, offset: Point(x: visible.x * scale, y: visible.y * scale))
        let area = grid.pixels(touching: visible)
        let tiles = InkTiles(grid: grid, once: area)
        let plan = plan(Scene(board: board, index: BoardIndex(board.items)), area: area, tiles: tiles)
        draw(plan, over: visible, in: context)
        return !tiles.lacksInk
    }

    package static func turn(_ context: CGContext, for item: Item) {
        guard item.rotation != 0 else { return }
        let centre = item.frame.center
        context.translateBy(x: centre.x, y: centre.y)
        context.rotate(by: item.rotation)
        context.translateBy(x: -centre.x, y: -centre.y)
    }

    func drawUpright(_ image: CGImage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }
}

public extension Rect {
    var cgRect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}
