import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import AnyColourCanvas

private struct Pixel {
    var r, g, b, a: Int

    func isNear(_ r: Int, _ g: Int, _ b: Int, within tolerance: Int = 6) -> Bool {
        abs(self.r - r) <= tolerance && abs(self.g - g) <= tolerance && abs(self.b - b) <= tolerance
    }
}

private func canvas(_ width: Int, _ height: Int) throws -> CGContext {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    return try #require(
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
}

private func encoded(_ image: CGImage, as type: UTType = .png) throws -> Data {
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    try #require(CGImageDestinationFinalize(destination))
    return data as Data
}

/// 40 by 20: red and green above, blue and a muted orange below.
private func quadrants(as type: UTType = .png) throws -> Data {
    let context = try canvas(40, 20)
    let colours: [([CGFloat], CGRect)] = [
        ([1, 0, 0, 1], CGRect(x: 0, y: 10, width: 20, height: 10)),
        ([0, 1, 0, 1], CGRect(x: 20, y: 10, width: 20, height: 10)),
        ([0, 0, 1, 1], CGRect(x: 0, y: 0, width: 20, height: 10)),
        ([0.6, 0.4, 0.2, 1], CGRect(x: 20, y: 0, width: 20, height: 10)),
    ]
    for (components, rect) in colours {
        context.setFillColor(red: components[0], green: components[1], blue: components[2], alpha: components[3])
        context.fill(rect)
    }
    return try encoded(try #require(context.makeImage()), as: type)
}

/// The pixel `x` from the left and `y` from the top.
private func pixel(_ data: Data, _ x: Int, _ y: Int) throws -> Pixel {
    let image = try #require(Exporter.decode(data))
    let context = try canvas(image.width, image.height)
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
    let offset = (y * image.width + x) * 4
    return Pixel(
        r: Int(bytes[offset]), g: Int(bytes[offset + 1]), b: Int(bytes[offset + 2]), a: Int(bytes[offset + 3]))
}

private func type(of data: Data) throws -> String? {
    CGImageSourceGetType(try #require(CGImageSourceCreateWithData(data as CFData, nil))) as String?
}

struct ImageEffectsTests {
    /// Centre of the muted orange quadrant, (153, 102, 51).
    private let orange = (x: 30, y: 15)

    private func orange(after effect: PictureEffect) async throws -> Pixel {
        try pixel(try await ImageEffects.apply(effect, to: try quadrants()), orange.x, orange.y)
    }

    @Test func neutralAdjustmentLeavesThePictureAsItWas() async throws {
        let same = try await orange(after: .adjust(brightness: 0, contrast: 1, saturation: 1))
        #expect(same.isNear(153, 102, 51, within: 2), "\(same)")
    }

    @Test func brightnessAddsToEveryChannel() async throws {
        let lighter = try await orange(after: .adjust(brightness: 0.2, contrast: 1, saturation: 1))
        #expect(lighter.isNear(204, 153, 102), "\(lighter)")
        let darker = try await orange(after: .adjust(brightness: -0.2, contrast: 1, saturation: 1))
        #expect(darker.isNear(102, 51, 0), "\(darker)")
    }

    @Test func contrastPushesChannelsAwayFromTheMiddle() async throws {
        let strong = try await orange(after: .adjust(brightness: 0, contrast: 1.5, saturation: 1))
        #expect(strong.r > 160 && strong.b < 40, "\(strong)")
        let flat = try await orange(after: .adjust(brightness: 0, contrast: 0.5, saturation: 1))
        #expect(flat.r < 150 && flat.b > 70, "\(flat)")
    }

    @Test func noSaturationIsGrey() async throws {
        let grey = try await orange(after: .adjust(brightness: 0, contrast: 1, saturation: 0))
        #expect(grey.isNear(grey.g, grey.g, grey.g, within: 2), "\(grey)")
        #expect((60...150).contains(grey.g))
    }

    @Test func blackAndWhiteHasNoColour() async throws {
        let data = try await ImageEffects.apply(.blackAndWhite, to: try quadrants())
        for (x, y) in [(10, 5), (30, 5), (10, 15), (30, 15)] {
            let grey = try pixel(data, x, y)
            #expect(grey.isNear(grey.g, grey.g, grey.g, within: 2), "\(grey)")
        }
    }

    @Test func sepiaTintsBrown() async throws {
        let blue = try pixel(try await ImageEffects.apply(.sepia, to: try quadrants()), 10, 15)
        #expect(blue.r > blue.g && blue.g > blue.b, "\(blue)")
    }

    @Test func invertGivesTheNegative() async throws {
        let negative = try await orange(after: .invert)
        #expect(negative.isNear(102, 153, 204), "\(negative)")
    }

    @Test func invertKeepsTransparentPixelsTransparent() async throws {
        let context = try canvas(8, 8)
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 8))
        let data = try await ImageEffects.apply(.invert, to: try encoded(try #require(context.makeImage())))
        #expect(try pixel(data, 6, 4).a == 0)
        #expect(try pixel(data, 2, 4).isNear(0, 255, 255))
    }

    @Test func rotationIsAClockwiseQuarterTurn() async throws {
        let turned = try await ImageEffects.apply(.rotate, to: try quadrants())
        let image = try #require(Exporter.decode(turned))
        #expect(image.width == 20 && image.height == 40)
        #expect(try pixel(turned, 5, 10).isNear(0, 0, 255), "bottom left moves to the top left")
        #expect(try pixel(turned, 15, 10).isNear(255, 0, 0), "top left moves to the top right")
        #expect(try pixel(turned, 15, 30).isNear(0, 255, 0))
        #expect(try pixel(turned, 5, 30).isNear(153, 102, 51))
    }

    @Test func photographsStayJPEGAndOtherPicturesPNG() async throws {
        let photo = try await ImageEffects.apply(.invert, to: try quadrants(as: .jpeg))
        #expect(try type(of: photo) == UTType.jpeg.identifier)
        let drawing = try await ImageEffects.apply(.invert, to: try quadrants())
        #expect(try type(of: drawing) == UTType.png.identifier)
    }

    @Test func bytesThatAreNotAPictureAreRefused() async {
        await #expect(throws: ImageEffects.Failure.self) {
            try await ImageEffects.apply(.invert, to: Data("not a picture".utf8))
        }
    }

    @Test func removingTheBackgroundKeepsOnlyTheSubject() async throws {
        let context = try canvas(512, 512)
        context.setFillColor(red: 0.95, green: 0.95, blue: 0.93, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 512, height: 512))
        context.setShadow(offset: CGSize(width: 8, height: -8), blur: 24)
        context.setFillColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1)
        context.fillEllipse(in: CGRect(x: 136, y: 136, width: 240, height: 240))
        let ball = try encoded(try #require(context.makeImage()), as: .jpeg)
        let cut = try await ImageEffects.apply(.removeBackground, to: ball)
        #expect(try type(of: cut) == UTType.png.identifier, "needs transparency")
        #expect(try pixel(cut, 10, 10).a < 20)
        let middle = try pixel(cut, 256, 256)
        #expect(middle.a > 235 && middle.isNear(204, 26, 26, within: 20), "\(middle)")
        let image = try #require(Exporter.decode(cut))
        #expect(image.width == 512 && image.height == 512, "the picture's crop must still fit")
    }

    @Test func aBlankPictureHasNoSubject() async throws {
        let context = try canvas(256, 256)
        context.setFillColor(gray: 0.5, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
        let blank = try encoded(try #require(context.makeImage()))
        await #expect(throws: ImageEffects.Failure.noSubject) {
            try await ImageEffects.apply(.removeBackground, to: blank)
        }
    }
}
