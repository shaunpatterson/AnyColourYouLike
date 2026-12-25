import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

/// A few words to draw centred on a place, such as the numbers along a ruler.
public struct MarkLine {
    private let line: CTLine
    /// Half the height of the figures.
    private let rise: Double
    public let width: Double

    public init(_ words: String, size: Double, color: CGColor) {
        let font = BoardRenderer.font(for: TextStyle(size: size, bold: true))
        let attributes: [CFString: Any] = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color]
        line = CTLineCreateWithAttributedString(
            NSAttributedString(
                string: words,
                attributes: Dictionary(
                    uniqueKeysWithValues: attributes.map { (NSAttributedString.Key($0.key as String), $0.value) })))
        rise = CTFontGetCapHeight(font) / 2
        width = CTLineGetTypographicBounds(line, nil, nil, nil)
    }

    /// Centred on the origin of a context whose y axis points down.
    public func draw(in context: CGContext) { context.drawUpright(line, at: CGPoint(x: -width / 2, y: rise)) }
}
