import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

/// A PDF as another app might write it: y up, each page with a word and a black square at the bottom left.
@MainActor
func letterPDF(_ words: [String]) throws -> Data {
    try letterPDF(words, page: CGRect(x: 0, y: 0, width: 612, height: 792))
}

@MainActor
func letterPDF(_ words: [String], page box: CGRect) throws -> Data {
    let data = NSMutableData()
    var media = box
    let consumer = try #require(CGDataConsumer(data: data))
    let context = try #require(CGContext(consumer: consumer, mediaBox: &media, nil))
    let font = CTFontCreateWithName("Helvetica" as CFString, 24, nil)
    for word in words {
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: box.minX, y: box.minY, width: 100, height: 100))
        let line = NSAttributedString(string: word, attributes: [.init(kCTFontAttributeName as String): font])
        context.textPosition = CGPoint(x: box.minX + 200, y: box.maxY - 100)
        CTLineDraw(CTLineCreateWithAttributedString(line), context)
        context.endPDFPage()
    }
    context.closePDF()
    return data as Data
}

/// The same file opened and written again after a change.
@MainActor
func changed(_ data: Data, options: [PDFDocumentWriteOption: Any], _ body: (PDFDocument) -> Void) throws -> Data {
    let document = try #require(PDFDocument(data: data))
    body(document)
    return try #require(document.dataRepresentation(options: options))
}

/// Grey levels of an image, from its top left.
struct Shades {
    let width, height: Int
    private let bytes: Data
    private let rowBytes: Int

    init(_ image: CGImage) throws {
        (width, height) = (image.width, image.height)
        rowBytes = width
        var made = Data(count: width * height)
        let space = CGColorSpaceCreateDeviceGray()
        try made.withUnsafeMutableBytes { buffer in
            let context = try #require(
                CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        bytes = made
    }

    subscript(x: Int, y: Int) -> UInt8 { bytes[y * rowBytes + x] }

    /// The shade at a place given as fractions of the width and height.
    func at(_ x: Double, _ y: Double) -> UInt8 { self[Int(x * Double(width)), Int(y * Double(height))] }
}

/// Draws `area` of a board the way the screen does, at `scale` pixels a unit.
@MainActor
func screen(_ items: [Item], _ area: Rect, scale: Double, images: Artwork) throws -> Shades {
    let (width, height) = (Int(area.width * scale), Int(area.height * scale))
    let context = try #require(
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.translateBy(x: 0, y: Double(height))
    context.scaleBy(x: scale, y: -scale)
    context.translateBy(x: -area.x, y: -area.y)
    BoardRenderer(images: images, scale: scale)
        .draw(Board(title: "t", items: items, showsGrid: false), visible: area, in: context)
    return try Shades(try #require(context.makeImage()))
}
