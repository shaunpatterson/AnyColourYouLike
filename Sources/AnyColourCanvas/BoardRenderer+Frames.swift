import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

public extension BoardRenderer {
    /// The titles of the frames on show, over everything else on the board, for export.
    func drawTitles(_ board: Board, in context: CGContext) {
        drawTitles(of: board.visibleItems.filter(\.isContainer), on: board.background, unit: 1, in: context)
    }

    /// `unit` is how many board units make one point, which keeps titles readable on screen at any zoom.
    ///
    /// Titles are never kept in `CanvasCache`: they are few, and change with every step of the zoom.
    func drawTitles(of frames: [Item], on background: RGBA, unit: Double, in context: CGContext) {
        let shown = dark && background == .white ? Self.darkBackground : background
        let color = Self.titleColor(on: shown)
        for item in frames where item.id != editing {
            drawTitle(of: item, unit: unit, color: color, in: context)
        }
    }

    internal static func titleColor(on background: RGBA) -> RGBA {
        let light = 0.299 * background.r + 0.587 * background.g + 0.114 * background.b
        let gray = light > 0.5 ? 0.25 : 0.9
        return RGBA(r: gray, g: gray, b: gray)
    }

    private func drawTitle(of item: Item, unit: Double, color: RGBA, in context: CGContext) {
        func line(_ text: String) -> CTLine {
            CTLineCreateWithAttributedString(
                Self.attributed(text, TextStyle(size: FrameTitle.fontSize, bold: true, color: color)))
        }
        let whole = line(FrameTitle.text(of: item))
        let limit = FrameTitle.widthLimit(of: item, unit: unit) / unit
        guard let shown = CTLineCreateTruncatedLine(whole, limit, .end, line("…")) else { return }
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        _ = CTLineGetTypographicBounds(shown, &ascent, &descent, nil)
        let box = FrameTitle.box(of: item, unit: unit)
        context.saveGState()
        // Its own scale, so that the type is always set at the same size.
        context.translateBy(x: box.x, y: box.midY)
        context.scaleBy(x: unit, y: -unit)
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: 0, y: (descent - ascent) / 2)
        CTLineDraw(shown, context)
        context.restoreGState()
    }
}

extension SVGWriter {
    /// Titles come last, as on screen.
    mutating func titles(_ board: Board) {
        let color = BoardRenderer.titleColor(on: board.background)
        for item in board.visibleItems where item.isContainer {
            let style = TextStyle(size: FrameTitle.fontSize, bold: true, color: color)
            let limit = FrameTitle.widthLimit(of: item, unit: 1)
            // Room for one line, and the margin that `text` leaves.
            let margin = 8.0
            var box = FrameTitle.box(of: item, unit: 1).insetBy(-margin)
            box.width = limit + 2 * margin
            text(FrameTitle.text(of: item), style, in: box, centred: false)
            body += "\n"
        }
    }
}
