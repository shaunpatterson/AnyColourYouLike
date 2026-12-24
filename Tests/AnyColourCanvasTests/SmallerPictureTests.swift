import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import AnyColourCanvas

/// A photograph of sorts: soft colors with some grain, half of it see-through if asked for.
private func photo(_ width: Int, _ height: Int, in space: CFString, isClear: Bool) throws -> CGImage {
    let colors = try #require(CGColorSpace(name: space))
    func canvas(_ across: Int, _ down: Int) throws -> CGContext {
        try #require(
            CGContext(
                data: nil, width: across, height: down, bitsPerComponent: 8, bytesPerRow: 0, space: colors,
                bitmapInfo: (isClear ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue))
    }
    let grain = try canvas(256, 256)
    arc4random_buf(grain.data, grain.bytesPerRow * grain.height)
    let context = try canvas(width, height)
    let size = CGSize(width: width, height: height)
    let ends = [CGColor(red: 0.9, green: 0.2, blue: 0.4, alpha: 1), CGColor(red: 0.1, green: 0.8, blue: 0.5, alpha: 1)]
    let shades = try #require(CGGradient(colorsSpace: colors, colors: ends as CFArray, locations: nil))
    if isClear { context.clip(to: CGRect(x: size.width / 2, y: 0, width: size.width / 2, height: size.height)) }
    context.drawLinearGradient(
        shades, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [.drawsAfterEndLocation])
    context.setAlpha(0.02)
    context.setBlendMode(.sourceAtop)
    let tile = try #require(grain.makeImage())
    context.draw(tile, in: CGRect(x: 0, y: 0, width: 256, height: 256), byTiling: true)
    return try #require(context.makeImage())
}

private func file(_ images: [CGImage], as type: UTType, orientation: Int) throws -> Data {
    let data = NSMutableData()
    let destination = try #require(
        CGImageDestinationCreateWithData(data, type.identifier as CFString, images.count, nil))
    let options: [CFString: Any] = [
        kCGImagePropertyOrientation: orientation, kCGImageDestinationLossyCompressionQuality: 0.95,
    ]
    for image in images { CGImageDestinationAddImage(destination, image, options as CFDictionary) }
    try #require(CGImageDestinationFinalize(destination))
    return data as Data
}

private func shown(_ width: Double, _ height: Double) -> [Picture] {
    [Picture(frame: Rect(x: 0, y: 0, width: width, height: height), asset: "picture")]
}

@MainActor
@Suite struct SmallerPictureTests {
    struct Kind: Sendable, CustomTestStringConvertible {
        let type: UTType
        let isClear: Bool
        var testDescription: String { "\(type.identifier)\(isClear ? ", see-through" : "")" }
    }

    /// It stays the same kind of file, and what it is seen with comes along.
    @Test(arguments: [
        Kind(type: .jpeg, isClear: false), Kind(type: .heic, isClear: false), Kind(type: .png, isClear: true),
        Kind(type: .png, isClear: false), Kind(type: .heic, isClear: true),
    ])
    func aLargePictureKeepsItsColorsItsTurnAndWhatIsSeeThrough(kind: Kind) async throws {
        // Lies on its side, as a phone keeps a portrait.
        let old = try file(
            [try photo(3_200, 2_400, in: CGColorSpace.displayP3, isClear: kind.isClear)], as: kind.type, orientation: 6)
        let new = try #require(await SmallerPicture.make(from: old, shownAs: shown(300, 400)))
        #expect(new.count < old.count / 10 * 9)
        let source = try #require(CGImageSourceCreateWithData(new as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == kind.type.identifier)
        let (before, after) = (try #require(Exporter.decode(old)), try #require(Exporter.decode(new)))
        #expect(after.width == 1_536 && after.height == 2_048)
        #expect(after.colorSpace?.name == before.colorSpace?.name)
        #expect(after.colorSpace?.name == CGColorSpace.displayP3)
        for (x, y) in [(0.1, 0.1), (0.9, 0.1), (0.1, 0.9), (0.9, 0.9), (0.5, 0.75)] {
            let (a, b) = (try pixel(of: before, x, y), try pixel(of: after, x, y))
            #expect(zip(a, b).allSatisfy { abs($0 - $1) <= 6 }, "\(a) became \(b)")
        }
    }

    @Test func whatIsSmallEnoughOrMovesIsLeftAlone() async throws {
        let image = try photo(2_000, 1_500, in: CGColorSpace.sRGB, isClear: false)
        let small = try file([image], as: .jpeg, orientation: 1)
        #expect(await SmallerPicture.make(from: small, shownAs: shown(80, 60)) == nil)
        let large = try photo(3_000, 2_000, in: CGColorSpace.sRGB, isClear: false)
        let needed = try file([large], as: .jpeg, orientation: 1)
        #expect(await SmallerPicture.make(from: needed, shownAs: shown(1_500, 1_000)) == nil)
        let moving = try file([large, large], as: .gif, orientation: 1)
        #expect(await SmallerPicture.make(from: moving, shownAs: shown(80, 60)) == nil)
        #expect(await SmallerPicture.make(from: Data("not a picture".utf8), shownAs: shown(80, 60)) == nil)
        let once = try #require(await SmallerPicture.make(from: needed, shownAs: shown(80, 60)))
        #expect(await SmallerPicture.make(from: once, shownAs: shown(80, 60)) == nil, "and not a second time")
    }

    /// What is drawn on a picture still lies on the same part of it, and a crop still shows the same.
    @Test func anExportAtNormalSizeLooksTheSame() async throws {
        let old = try file(
            [try photo(4_000, 3_000, in: CGColorSpace.sRGB, isClear: false)], as: .jpeg, orientation: 6)
        var picture = Picture(
            frame: Rect(x: 0, y: 0, width: 300, height: 400), asset: "picture",
            crop: Rect(x: 0.25, y: 0.1, width: 0.5, height: 0.5))
        (picture.flipHorizontal, picture.mask) = (true, .ellipse)
        let new = try #require(await SmallerPicture.make(from: old, shownAs: [picture]))
        var circle = Shape(kind: .ellipse, frame: Rect(x: 100, y: 150, width: 80, height: 80), fill: nil)
        circle.stroke = .red
        let board = Board(
            title: "Photo", items: [Item(content: .picture(picture), rotation: 0.3), Item(content: .shape(circle))])
        func exported(_ data: Data) throws -> CGImage {
            let image = try #require(Exporter.decode(data))
            let made = try Exporter.png(board, images: ["picture": image])
            return try #require(Exporter.decode(made))
        }
        let (before, after) = (try exported(old), try exported(new))
        #expect(before.width == after.width && before.height == after.height)
        let (a, b) = (try bytes(of: before), try bytes(of: after))
        // Going through all of them is slow in a debug build.
        let looked = Array(stride(from: 0, to: a.count, by: 37))
        let far = looked.count { abs(Int(a[$0]) - Int(b[$0])) > 4 }
        #expect(Double(far) < 0.002 * Double(looked.count), "\(far) of \(looked.count) differ")
    }

    @Test func aThumbnailIsUpright() throws {
        let data = try file([try photo(400, 200, in: CGColorSpace.sRGB, isClear: false)], as: .jpeg, orientation: 6)
        let small = try #require(Exporter.thumbnail(of: data, side: 100))
        #expect(small.width == 50 && small.height == 100)
    }

    private func pixel(of image: CGImage, _ x: Double, _ y: Double) throws -> [Int] {
        let all = try bytes(of: image)
        let at = (Int(y * Double(image.height)) * image.width + Int(x * Double(image.width))) * 4
        return all[at..<(at + 4)].map(Int.init)
    }

    private func bytes(of image: CGImage) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(
                CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return bytes
    }
}
