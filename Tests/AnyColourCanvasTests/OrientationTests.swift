import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import AnyColourCanvas

@MainActor
@Suite struct OrientationTests {
    @Test func aPhotoTaggedAsTurnedIsDecodedUpright() throws {
        // 40x20 pixels tagged "rotate 90 degrees clockwise to view", as a portrait camera photo is.
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(
            destination, try #require(context.makeImage()), [kCGImagePropertyOrientation: 6] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        let image = try #require(Exporter.decode(data as Data))
        #expect(image.width == 20 && image.height == 40)
        #expect(Exporter.decode(Data("not a picture".utf8)) == nil)
    }
}
