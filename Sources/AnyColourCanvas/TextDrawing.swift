import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import Synchronization

/// Fonts already made. Making one measures its letters, which takes longer than drawing the text.
private final class Fonts: Sendable {
    private struct Key: Hashable {
        var family: String?
        var size: Double
        var traits: UInt32
    }

    /// Core Text fonts never change, and may be used from any thread.
    private struct Made: @unchecked Sendable {
        var font: CTFont
    }

    /// Far more than a board's few styles; dragging the size of some text passes through many.
    private static let limit = 256
    static let shared = Fonts()
    private let made = Mutex<[Key: Made]>([:])
    /// Held while a font is made. The system asks another process for it and waits, and that one has been seen to
    /// answer nobody when every thread asked at once.
    private let making = Mutex(())

    func font(_ style: TextStyle, _ traits: CTFontSymbolicTraits, make: () -> CTFont) -> CTFont {
        let key = Key(family: style.font, size: style.size, traits: traits.rawValue)
        if let known = made.withLock({ $0[key] }) { return known.font }
        return making.withLock { _ in
            // Another thread may have made it meanwhile.
            if let known = made.withLock({ $0[key] }) { return known }
            let new = Made(font: make())
            made.withLock { made in
                if made.count == Self.limit { made = [:] }
                made[key] = new
            }
            return new
        }.font
    }
}

extension BoardRenderer {
    /// Clear space inside the edges of an item.
    public static let textInset = 8.0

    /// Text that looks the same throughout.
    func drawText(_ text: String, _ style: TextStyle, in frame: Rect, centred: Bool, context: CGContext) {
        drawText(text, style, nil, in: frame, centred: centred, context: context)
    }

    func drawText(
        _ text: String, _ style: TextStyle, _ formatting: TextFormatting?, in frame: Rect, centred: Bool,
        context: CGContext
    ) {
        if TextLayout.isNeeded(for: style, formatting) {
            let rich = RichText(text, style: style, formatting: formatting)
            TextLayout(rich, in: frame, centred: centred)?.draw(in: context)
            return
        }
        guard !text.isEmpty else { return }
        let string = Self.attributed(text, style)
        let setter = CTFramesetterCreateWithAttributedString(string)
        var box = frame.insetBy(Self.textInset).cgRect
        guard box.width > 0, box.height > 0 else { return }
        let fitted = Self.height(setter, width: box.width)
        // Core Text drops any line that does not fit, so a short box would show nothing at all: text
        // that is too tall spills over instead, evenly when centred and downwards otherwise.
        if centred {
            box = CGRect(x: box.minX, y: box.midY - fitted / 2, width: box.width, height: fitted)
        } else {
            box.size.height = max(box.height, fitted)
        }
        context.saveGState()
        context.translateBy(x: box.minX, y: box.maxY)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        let path = CGPath(rect: CGRect(origin: .zero, size: box.size), transform: nil)
        CTFrameDraw(CTFramesetterCreateFrame(setter, CFRange(), path, nil), context)
        context.restoreGState()
    }

    private static func height(_ setter: CTFramesetter, width: Double) -> Double {
        CTFramesetterSuggestFrameSizeWithConstraints(
            setter, CFRange(), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil
        ).height.rounded(.up)
    }

    /// Whether text that looks the same throughout stays inside its box.
    static func fits(_ text: String, _ style: TextStyle, in frame: Rect) -> Bool {
        let box = frame.insetBy(textInset)
        guard !text.isEmpty, box.width > 0, box.height > 0 else { return true }
        return height(CTFramesetterCreateWithAttributedString(attributed(text, style)), width: box.width) <= box.height
    }

    public static func font(for style: TextStyle) -> CTFont {
        var traits: CTFontSymbolicTraits = []
        if style.bold { traits.insert(.traitBold) }
        if style.italic { traits.insert(.traitItalic) }
        return Fonts.shared.font(style, traits) { makeFont(style, traits) }
    }

    private static func makeFont(_ style: TextStyle, _ traits: CTFontSymbolicTraits) -> CTFont {
        var font =
            CTFontCreateUIFontForLanguage(.system, style.size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, style.size, nil)
        if let family = style.font {
            let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary)
            font = CTFontCreateWithFontDescriptor(descriptor, style.size, nil)
        }
        return CTFontCreateCopyWithSymbolicTraits(font, style.size, nil, traits, traits) ?? font
    }

    static func attributed(_ text: String, _ style: TextStyle) -> NSAttributedString {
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
        return NSAttributedString(string: broken(shown, splitting: true), attributes: attributes(style, indent: 0))
    }

    /// The text with breaks in paragraphs of thousands of letters, which take Core Text seconds: four times as long for
    /// twice the letters. A break takes the place of a space, so places in the text stay what they are, unless words
    /// may be split where there is none.
    static func broken(_ text: String, splitting: Bool) -> String {
        guard text.utf8.count > TextRoom.longestParagraph else { return text }
        let (space, lineBreak) = (UInt16(UInt8(ascii: " ")), UInt16(UInt8(ascii: "\n")))
        var result: [UInt16] = []
        var (start, gap): (Int, Int?) = (0, nil)
        for unit in text.utf16 {
            if result.count - start >= TextRoom.longestParagraph {
                if let end = gap {
                    result[end] = lineBreak
                    (start, gap) = (end + 1, nil)
                } else if splitting, !UTF16.isTrailSurrogate(unit) {
                    result.append(lineBreak)
                    start = result.count
                }
            }
            if unit == space { gap = result.count }
            if unit == lineBreak { (start, gap) = (result.count + 1, nil) }
            result.append(unit)
        }
        return String(decoding: result, as: UTF16.self)
    }

    /// Everything Core Text can draw by itself. `indent` is where the lines of a paragraph start.
    static func attributes(_ style: TextStyle, indent: Double) -> [NSAttributedString.Key: Any] {
        var result: [CFString: Any] = [
            kCTFontAttributeName: font(for: style),
            kCTForegroundColorAttributeName: style.color.cgColor,
            kCTParagraphStyleAttributeName: paragraph(style.alignment, indent: indent, room: 0),
        ]
        if style.underline == true { result[kCTUnderlineStyleAttributeName] = CTUnderlineStyle.single.rawValue }
        return Dictionary(uniqueKeysWithValues: result.map { (NSAttributedString.Key($0 as String), $1) })
    }

    /// `room` is left free under a paragraph.
    static func paragraph(_ alignment: TextStyle.Alignment, indent: Double, room: Double) -> CTParagraphStyle {
        var side: CTTextAlignment =
            switch alignment {
            case .leading: .natural
            case .center: .center
            case .trailing: .right
            }
        var (start, under) = (CGFloat(indent), CGFloat(room))
        let size = MemoryLayout<CGFloat>.size
        return withUnsafePointer(to: &side) { side in
            withUnsafePointer(to: &start) { start in
                withUnsafePointer(to: &under) { under in
                    let settings = [
                        CTParagraphStyleSetting(
                            spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: side),
                        CTParagraphStyleSetting(spec: .firstLineHeadIndent, valueSize: size, value: start),
                        CTParagraphStyleSetting(spec: .headIndent, valueSize: size, value: start),
                        CTParagraphStyleSetting(spec: .paragraphSpacing, valueSize: size, value: under),
                    ]
                    return CTParagraphStyleCreate(settings, settings.count)
                }
            }
        }
    }
}
