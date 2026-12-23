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
    private static let arrowLength = 12.0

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

    public func draw(_ board: Board, visible: Rect, in context: CGContext) {
        let darkened = dark && board.background == .white
        let canvas = darkened ? Self.darkBackground : board.background
        context.setFillColor(canvas.cgColor)
        context.fill(visible.cgRect)
        if board.showsGrid { drawGrid(visible, on: canvas, in: context) }
        // Ink items next to each other are drawn as one, which is far cheaper than one at a time.
        var run: [Stroke] = []
        for stored in board.items {
            let item = darkened ? Self.adapted(stored) : stored
            if case .ink(let strokes) = item.content {
                run += strokes.filter { $0.bounds.intersects(visible) }
                continue
            }
            drawInk(run, visible: visible, in: context)
            run = []
            if item.bounds.insetBy(-Self.arrowLength).intersects(visible) { draw(item, in: context) }
        }
        drawInk(run, visible: visible, in: context)
    }

    private static func turn(_ context: CGContext, for item: Item) {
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

    private func drawUpright(_ image: CGImage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }

    private func draw(_ item: Item, in context: CGContext) {
        let showsText = item.id != editing
        context.saveGState()
        defer { context.restoreGState() }
        Self.turn(context, for: item)
        switch item.content {
        case .shape(let shape): draw(shape, showsText: showsText, in: context)
        case .sticky(let sticky):
            context.setShadow(offset: CGSize(width: 0, height: 3), blur: 8, color: CGColor(gray: 0, alpha: 0.25))
            context.setFillColor(sticky.color.cgColor)
            context.fill(sticky.frame.cgRect)
            context.setShadow(offset: .zero, blur: 0, color: nil)
            if showsText { drawText(sticky.text, sticky.textStyle, in: sticky.frame, centred: false, context: context) }
        case .text(let box):
            if showsText { drawText(box.text, box.style, in: box.frame, centred: false, context: context) }
        case .picture(let picture): draw(picture, in: context)
        case .connector(let connector): draw(connector, in: context)
        case .table(let table): draw(table, showsText: showsText, in: context)
        case .link(let link):
            context.setFillColor(CGColor(gray: 0.95, alpha: 1))
            context.setStrokeColor(RGBA.gray.cgColor)
            let path = CGPath(roundedRect: link.frame.cgRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
            context.addPath(path)
            context.drawPath(using: .fillStroke)
            drawText(
                "\(link.title)\n\(link.url)", TextStyle(size: 14, color: .blue), in: link.frame, centred: false,
                context: context)
        case .ink: break
        }
    }

    private func draw(_ shape: Shape, showsText: Bool, in context: CGContext) {
        if let fill = shape.fill {
            context.addPath(shape.cgPath)
            context.setFillColor(fill.cgColor)
            context.fillPath()
        }
        if let stroke = shape.stroke {
            context.addPath(shape.cgPath)
            context.setStrokeColor(stroke.cgColor)
            context.setLineWidth(shape.lineWidth)
            context.setLineJoin(.round)
            context.strokePath()
        }
        if showsText { drawText(shape.text, shape.textStyle, in: shape.frame, centred: true, context: context) }
    }

    private func draw(_ picture: Picture, in context: CGContext) {
        guard let image = images[picture.asset] else {
            context.setFillColor(CGColor(gray: 0.85, alpha: 1))
            context.fill(picture.frame.cgRect)
            return
        }
        let crop = CGRect(
            x: picture.crop.x * Double(image.width), y: picture.crop.y * Double(image.height),
            width: picture.crop.width * Double(image.width), height: picture.crop.height * Double(image.height))
        drawUpright(image.cropping(to: crop) ?? image, in: picture.frame.cgRect, context: context)
    }

    private func draw(_ connector: Connector, in context: CGContext) {
        let points = connector.polyline.map { CGPoint(x: $0.x, y: $0.y) }
        context.setStrokeColor(connector.color.cgColor)
        context.setFillColor(connector.color.cgColor)
        context.setLineWidth(connector.lineWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addLines(between: points)
        context.strokePath()
        let length = Self.arrowLength + connector.lineWidth
        func head(at tip: CGPoint, from previous: CGPoint) {
            let angle = atan2(tip.y - previous.y, tip.x - previous.x)
            context.move(to: tip)
            for side in [-1.0, 1.0] {
                let a = angle + .pi - side * .pi / 7
                context.addLine(to: CGPoint(x: tip.x + length * cos(a), y: tip.y + length * sin(a)))
            }
            context.fillPath()
        }
        if connector.end.arrow { head(at: points[points.count - 1], from: points[points.count - 2]) }
        if connector.start.arrow { head(at: points[0], from: points[1]) }
    }

    private func draw(_ table: Table, showsText: Bool, in context: CGContext) {
        let width = table.frame.width / Double(table.columns)
        let height = table.frame.height / Double(table.rows)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(table.frame.cgRect)
        context.setStrokeColor(table.lineColor.cgColor)
        context.setLineWidth(1)
        for row in 0..<table.rows {
            for column in 0..<table.columns {
                let cell = Rect(
                    x: table.frame.x + Double(column) * width, y: table.frame.y + Double(row) * height,
                    width: width, height: height)
                context.stroke(cell.cgRect)
                if showsText {
                    drawText(table[row, column], table.textStyle, in: cell, centred: false, context: context)
                }
            }
        }
    }
}

public extension Rect {
    var cgRect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}
