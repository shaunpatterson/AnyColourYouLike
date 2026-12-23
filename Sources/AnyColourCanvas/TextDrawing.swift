import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

extension BoardRenderer {
    private static let textInset = 8.0

    func drawText(
        _ text: String, _ style: TextStyle, in frame: Rect, centred: Bool, context: CGContext
    ) {
        guard !text.isEmpty else { return }
        let string = Self.attributed(text, style)
        let setter = CTFramesetterCreateWithAttributedString(string)
        var box = frame.insetBy(Self.textInset).cgRect
        guard box.width > 0, box.height > 0 else { return }
        if centred {
            let fitted = CTFramesetterSuggestFrameSizeWithConstraints(
                setter, CFRange(), nil, CGSize(width: box.width, height: .greatestFiniteMagnitude), nil)
            let height = min(box.height, fitted.height.rounded(.up))
            box = CGRect(x: box.minX, y: box.midY - height / 2, width: box.width, height: height)
        }
        context.saveGState()
        context.translateBy(x: box.minX, y: box.maxY)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        let path = CGPath(rect: CGRect(origin: .zero, size: box.size), transform: nil)
        CTFrameDraw(CTFramesetterCreateFrame(setter, CFRange(), path, nil), context)
        context.restoreGState()
    }

    private static func font(for style: TextStyle) -> CTFont {
        var font =
            CTFontCreateUIFontForLanguage(.system, style.size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, style.size, nil)
        if let family = style.font {
            let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary)
            font = CTFontCreateWithFontDescriptor(descriptor, style.size, nil)
        }
        var traits: CTFontSymbolicTraits = []
        if style.bold { traits.insert(.traitBold) }
        if style.italic { traits.insert(.traitItalic) }
        return CTFontCreateCopyWithSymbolicTraits(font, style.size, nil, traits, traits) ?? font
    }

    static func attributed(_ text: String, _ style: TextStyle) -> CFAttributedString {
        let shown: String =
            switch style.list {
            case .plain: text
            case .bullet:
                text.split(separator: "\n", omittingEmptySubsequences: false).map { "• \($0)" }
                    .joined(separator: "\n")
            case .numbered:
                text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
                    .map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
            }
        let font = font(for: style)
        var alignment: CTTextAlignment =
            switch style.alignment {
            case .leading: .natural
            case .center: .center
            case .trailing: .right
            }
        let paragraph = withUnsafeMutablePointer(to: &alignment) { pointer in
            let setting = CTParagraphStyleSetting(
                spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: pointer)
            return CTParagraphStyleCreate([setting], 1)
        }
        var attributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: style.color.cgColor,
            kCTParagraphStyleAttributeName: paragraph,
        ]
        if style.underline == true { attributes[kCTUnderlineStyleAttributeName] = CTUnderlineStyle.single.rawValue }
        guard let result = CFAttributedStringCreate(nil, shown as CFString, attributes as CFDictionary) else {
            preconditionFailure("a string and a dictionary always make an attributed string")
        }
        return result
    }
}
