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
    private static let gridSpacing = 20.0
    private static let dotSize = 1.5
    static let arrowLength = 12.0

    public var images: [String: CGImage]
    /// Pixels per board unit, for rasterising ink.
    public var scale: Double
    /// The item whose text is being edited, drawn without it.
    public var editing: UUID?
    /// Draws a white board dark, for Dark Mode.
    public var dark: Bool

    public init(images: [String: CGImage] = [:], scale: Double = 1, editing: UUID? = nil, dark: Bool = false) {
        (self.images, self.scale, self.editing, self.dark) = (images, scale, editing, dark)
    }

    @MainActor
    public func draw(_ board: Board, visible: Rect, in context: CGContext) {
        let darkened = dark && board.background == .white
        let canvas = darkened ? Self.darkBackground : board.background
        context.setFillColor(canvas.cgColor)
        context.fill(visible.cgRect)
        if board.showsGrid { drawGrid(visible, on: canvas, in: context) }
        // Ink items next to each other are drawn as one, which is far cheaper than one at a time.
        var run: [Stroke] = []
        for stored in board.visibleItems {
            let item = darkened ? Self.adapted(stored) : stored
            let opacity = item.meta.opacity ?? 1
            if case .ink(let strokes) = item.content, opacity >= 1, item.meta == ItemMeta() {
                run += strokes.filter { $0.bounds.intersects(visible) }
                continue
            }
            drawInk(run, visible: visible, in: context)
            run = []
            guard item.bounds.insetBy(-Self.arrowLength).intersects(visible) else { continue }
            context.saveGState()
            if opacity < 1 {
                context.setAlpha(opacity)
                context.beginTransparencyLayer(auxiliaryInfo: nil)
            }
            if case .ink(let strokes) = item.content {
                drawInk(strokes, visible: visible, in: context)
            } else {
                draw(item, in: context)
            }
            if opacity < 1 { context.endTransparencyLayer() }
            context.restoreGState()
            drawBadges(item, in: context)
        }
        drawInk(run, visible: visible, in: context)
    }

    static func turn(_ context: CGContext, for item: Item) {
        guard item.rotation != 0 else { return }
        let centre = item.frame.center
        context.translateBy(x: centre.x, y: centre.y)
        context.rotate(by: item.rotation)
        context.translateBy(x: -centre.x, y: -centre.y)
    }

    private func drawGrid(_ visible: Rect, on background: RGBA, in context: CGContext) {
        // Spacing doubles as the board shrinks, so the dots never merge into a fill.
        var spacing = Self.gridSpacing
        while spacing * scale < 12 { spacing *= 2 }
        let dimBackground = background.r + background.g + background.b < 1.5
        context.setFillColor(CGColor(gray: dimBackground ? 1 : 0, alpha: 0.18))
        let size = Self.dotSize / min(1, scale)
        var y = (visible.minY / spacing).rounded(.down) * spacing
        while y <= visible.maxY {
            var x = (visible.minX / spacing).rounded(.down) * spacing
            while x <= visible.maxX {
                context.fill(CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size))
                x += spacing
            }
            y += spacing
        }
    }

    @MainActor
    private func drawInk(_ strokes: [Stroke], visible: Rect, in context: CGContext) {
        guard let first = strokes.first else { return }
        let bounds = strokes.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }
        let x = max(bounds.minX, visible.minX)
        let y = max(bounds.minY, visible.minY)
        let rect = CGRect(
            x: x, y: y, width: min(bounds.maxX, visible.maxX) - x,
            height: min(bounds.maxY, visible.maxY) - y)
        guard rect.width > 0, rect.height > 0,
            let image = InkRenderer.image(InkRenderer.drawing(strokes), in: rect, scale: scale)
        else { return }
        drawUpright(image, in: rect, context: context)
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
