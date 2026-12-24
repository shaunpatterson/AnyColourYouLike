import AnyColourCore
import CoreGraphics

extension RGBA {
    /// Whether paper of this color has light lines.
    var isDim: Bool { r + g + b < 1.5 }
}

extension BoardRenderer {
    private static let dotSize = 1.5

    func drawPaper(_ board: Board, _ visible: Rect, on background: RGBA, in context: CGContext) {
        // Spacing doubles as the board shrinks, so the pattern never merges into a fill.
        var spacing = board.gridSpacing
        while spacing * scale < 12 { spacing *= 2 }
        let ink = background.isDim ? 1.0 : 0.0
        context.setFillColor(CGColor(gray: ink, alpha: 0.18))
        context.setStrokeColor(CGColor(gray: ink, alpha: 0.1))
        context.setLineWidth(1 / min(1, scale))
        switch board.paper ?? .dots {
        case .dots: drawDots(visible, spacing: spacing, in: context)
        case .lines: rule(visible, spacing: spacing, slope: 0, in: context)
        case .grid:
            rule(visible, spacing: spacing, slope: 0, in: context)
            var x = (visible.minX / spacing).rounded(.down) * spacing
            while x <= visible.maxX {
                context.strokeLineSegments(
                    between: [CGPoint(x: x, y: visible.minY), CGPoint(x: x, y: visible.maxY)])
                x += spacing
            }
        case .isometric:
            // Horizontal lines and the two diagonals at 30 degrees from them.
            rule(visible, spacing: spacing, slope: 0, in: context)
            rule(visible, spacing: spacing * 2, slope: tan(.pi / 3), in: context)
            rule(visible, spacing: spacing * 2, slope: -tan(.pi / 3), in: context)
        case .hexagons:
            HexGrid(spacing: spacing).centers(near: visible) { center, corners in
                // The other three sides belong to the neighbours.
                context.addLines(between: corners.map { CGPoint(x: center.x + $0.x, y: center.y + $0.y) })
            }
            context.strokePath()
        }
    }

    private func drawDots(_ visible: Rect, spacing: Double, in context: CGContext) {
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

    /// Parallel lines `spacing` apart vertically, rising by `slope`, across the visible area.
    private func rule(_ visible: Rect, spacing: Double, slope: Double, in context: CGContext) {
        let rises = [slope * visible.minX, slope * visible.maxX]
        var offset = ((visible.minY - (rises.max() ?? 0)) / spacing).rounded(.down) * spacing
        while offset + (rises.min() ?? 0) <= visible.maxY {
            context.strokeLineSegments(between: [
                CGPoint(x: visible.minX, y: offset + rises[0]), CGPoint(x: visible.maxX, y: offset + rises[1]),
            ])
            offset += spacing
        }
    }
}
