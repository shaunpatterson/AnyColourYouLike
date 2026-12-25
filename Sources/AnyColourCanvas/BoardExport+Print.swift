import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

public extension BoardExport {
    /// Pixels of ink for each point on paper: 288 to the inch.
    private static let printedInk = 4.0

    /// Writes a PDF with a page for each sheet of paper, at the size it has when printed.
    @concurrent
    func print(_ sheets: [PrintSheet], to url: URL, progress: @escaping ProgressReport) async throws -> [ExportNote] {
        let content = try await content()
        let (board, artwork) = (content.board, Artwork(content.source))
        let scene = BoardRenderer.Scene(board: board, index: BoardIndex(board.items))
        let pages = try sheets.map { sheet in
            let area = try Self.check(sheet.area)
            return Sheet(
                size: CGSize(width: sheet.size.width, height: sheet.size.height), area: area,
                inkScale: Self.inkScale(max(0.01, sheet.scale * Self.printedInk), on: area, of: scene),
                unit: sheet.scale
            ) { context in
                if let part = sheet.part { Self.drawMarks(for: part, on: sheet, in: context) }
                context.clip(to: sheet.place.cgRect)
                context.translateBy(x: sheet.place.x, y: sheet.place.y)
                context.scaleBy(x: sheet.scale, y: sheet.scale)
                context.translateBy(x: -area.x, y: -area.y)
            }
        }
        let notes = try await write(pages, to: url, artwork, titles: board, progress: progress) { _ in scene }
        let isCoarse = zip(pages, sheets).contains { $0.inkScale < $1.scale }
        return content.missing(from: artwork) + (isCoarse ? [.coarseInk(1)] : []) + notes
    }

    // MARK: Marks for putting a poster together

    private static let markLength = 12.0
    private static let markGap = 4.0
    private static let labelSize = 8.0

    /// Where to cut, at each corner, and which sheet this is. All of it is in the margin.
    private static func drawMarks(for part: PrintSheet.Part, on sheet: PrintSheet, in context: CGContext) {
        let place = sheet.place
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(CGColor(gray: 0.4, alpha: 1))
        context.setLineWidth(0.5)
        for (x, across) in [(place.minX, -1.0), (place.maxX, 1.0)] {
            for (y, down) in [(place.minY, -1.0), (place.maxY, 1.0)] {
                let (near, far) = (markGap, markGap + markLength)
                context.strokeLineSegments(between: [
                    CGPoint(x: x + across * near, y: y), CGPoint(x: x + across * far, y: y),
                    CGPoint(x: x, y: y + down * near), CGPoint(x: x, y: y + down * far),
                ])
            }
        }
        let words = "\(part.label)   \(part.rows) × \(part.columns)"
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(
                string: words,
                attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateUIFontForLanguage(
                        .system, labelSize, nil) as Any,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.4, alpha: 1),
                ]))
        // The y axis points down here, and letters stand on one that points up.
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: place.minX + 2 * markLength, y: place.minY - markGap - 2)
        CTLineDraw(line, context)
    }
}
