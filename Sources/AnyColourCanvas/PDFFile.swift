import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit

/// A PDF whose pages can be drawn on a board, sharp at any size.
public final class PDFFile {
    public enum Problem: Error { case damaged, locked, tooLarge }

    /// The largest file taken in. A shared board can send no more in one piece.
    public static let byteLimit = 100_000_000
    /// A page fewer pixels long than this is too small to read, so a picture of it will do. One that can be read is
    /// always drawn itself, as sharp as the screen allows.
    static let glance = 512.0
    /// Pictures have at least this many times the pixels shown, and lose nothing on being shrunk.
    private static let previewDetail = 1.5
    private static let smallestPreview = 128
    private static let previewBytes = 96 << 20
    /// PDF allows 14,400 points a side. A page that claims to be a speck or endless is not shown.
    private static let sides = 1.0...20_000.0

    public let pageCount: Int
    /// For opening it again, as one file cannot be drawn from two threads at once.
    let data: Data
    private let document: PDFDocument
    /// Pictures of pages seen from afar, when there may be hundreds in sight.
    private var previews: [Preview: CGImage] = [:]
    private var previewSize = 0

    private struct Preview: Hashable {
        let page, side: Int
    }

    public static func isPDF(_ data: Data) -> Bool { data.starts(with: Data("%PDF".utf8)) }

    public init(_ data: Data) throws(Problem) {
        guard data.count <= Self.byteLimit else { throw .tooLarge }
        guard Self.isPDF(data), let opened = PDFDocument(data: data) else { throw .damaged }
        // Files that only restrict printing or editing open with an empty password.
        guard !opened.isLocked || opened.unlock(withPassword: "") else { throw .locked }
        guard opened.pageCount > 0 else { throw .damaged }
        (self.data, document, pageCount) = (data, opened, opened.pageCount)
    }

    // MARK: Pages, counted from 1

    private func page(_ number: Int) -> PDFPage? {
        (1...pageCount).contains(number) ? document.page(at: number - 1) : nil
    }

    /// The page as it is meant to be read, in points; `nil` when there is no such page or its size is nonsense.
    public func size(ofPage number: Int) -> CGSize? {
        guard let page = page(number) else { return nil }
        let box = page.bounds(for: .cropBox)
        guard Self.sides.contains(box.width), Self.sides.contains(box.height) else { return nil }
        return page.rotation.isMultiple(of: 180) ? box.size : CGSize(width: box.height, height: box.width)
    }

    /// Draws a page over all of `frame`, in a context whose y axis points down. False when it cannot be shown.
    ///
    /// `scale` is how many pixels a unit has. Leave it out to draw shapes and letters whatever the size, for a file.
    @discardableResult
    func draw(page number: Int, in frame: CGRect, scale: Double?, context: CGContext) -> Bool {
        guard let page = page(number), let size = size(ofPage: number) else { return false }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: frame.minX, y: frame.maxY)
        if let scale, let picture = preview(ofPage: number, longest: max(frame.width, frame.height) * scale) {
            context.interpolationQuality = .high
            context.scaleBy(x: 1, y: -1)
            context.draw(picture, in: CGRect(origin: .zero, size: frame.size))
            return true
        }
        context.scaleBy(x: frame.width / size.width, y: -frame.height / size.height)
        Self.draw(page, of: size, in: context)
        return true
    }

    /// Draws at the size of the page, with y pointing up. Paper is white whatever the board's colour.
    private static func draw(_ page: PDFPage, of size: CGSize, in context: CGContext) {
        let paper = CGRect(origin: .zero, size: size)
        context.clip(to: paper)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(paper)
        // PDFKit rather than Core Graphics, which would leave out highlights, notes and filled-in forms.
        page.draw(with: .cropBox, to: context)
    }

    /// A picture for a page shown `longest` pixels long, or `nil` when the page has to be drawn itself.
    private func preview(ofPage number: Int, longest: Double) -> CGImage? {
        guard longest < Self.glance else { return nil }
        var side = Self.smallestPreview
        while Double(side) < longest * Self.previewDetail { side *= 2 }
        let key = Preview(page: number, side: side)
        if let known = previews[key] { return known }
        guard let made = bitmap(ofPage: number, longest: side) else { return nil }
        previewSize += made.bytesPerRow * made.height
        // Whatever is still in sight is soon made again.
        if previewSize > Self.previewBytes { (previews, previewSize) = ([:], made.bytesPerRow * made.height) }
        previews[key] = made
        return made
    }

    /// The page as an image with this many pixels on its longest side.
    public func bitmap(ofPage number: Int, longest: Int) -> CGImage? {
        guard let page = page(number), let size = size(ofPage: number),
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        let scale = Double(longest) / max(size.width, size.height)
        let width = max(1, Int((size.width * scale).rounded()))
        let height = max(1, Int((size.height * scale).rounded()))
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.scaleBy(x: Double(width) / size.width, y: Double(height) / size.height)
        Self.draw(page, of: size, in: context)
        return context.makeImage()
    }

    // MARK: Words

    /// Part of a page, in unit coordinates from its top left as in `Picture.crop`.
    public struct Part: Hashable, Sendable {
        public let page: Int
        private let x, y, width, height: Double

        public init(page: Int, crop: Rect) {
            (self.page, x, y, width, height) = (page, crop.x, crop.y, crop.width, crop.height)
        }

        func area(of size: CGSize) -> CGRect {
            CGRect(
                x: x * size.width, y: (1 - y - height) * size.height, width: width * size.width,
                height: height * size.height)
        }
    }

    /// Characters kept of one page: several times a full page of small print.
    private static let wordLimit = 50_000

    func text(in part: Part) -> String {
        guard let page = page(part.page), let size = size(ofPage: part.page) else { return "" }
        // From the page as it is read back to how it is stored, which may be turned or off centre.
        let area = part.area(of: size).applying(page.transform(for: .cropBox).inverted())
        let text = page.selection(for: area)?.string ?? ""
        return String(text.prefix(Self.wordLimit)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The words a PDF keeps with its pages. Parts without any, such as scans, are left out.
    @concurrent
    public static func words(in data: Data, _ parts: Set<Part>) async -> [Part: String] {
        guard let file = try? PDFFile(data) else { return [:] }
        var found: [Part: String] = [:]
        for part in parts {
            if Task.isCancelled { break }
            // Drained page by page, as PDFKit leaves much behind for later.
            let text = autoreleasepool { file.text(in: part) }
            if !text.isEmpty { found[part] = text }
        }
        return found
    }

    /// A page as an image, drawn away from the main thread.
    @concurrent
    public static func bitmap(in data: Data, ofPage number: Int, longest: Int) async -> CGImage? {
        try? PDFFile(data).bitmap(ofPage: number, longest: longest)
    }
}
