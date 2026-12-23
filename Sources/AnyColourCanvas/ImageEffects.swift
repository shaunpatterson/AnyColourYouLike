import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// A change made to the pixels of a picture.
public enum PictureEffect: Equatable, Sendable {
    /// `brightness` is added to every channel; `contrast` and `saturation` multiply. `(0, 1, 1)` changes nothing.
    case adjust(brightness: Double, contrast: Double, saturation: Double)
    case blackAndWhite
    case sepia
    case invert
    /// A quarter turn clockwise.
    case rotate
    /// Makes everything but the subjects in the foreground transparent.
    case removeBackground
}

/// Applies `PictureEffect`s to the bytes of a picture, entirely on the device.
public enum ImageEffects {
    public enum Failure: Error { case cannotRender, noSubject }

    private static let jpegQuality = 0.92

    /// Works on gamma-encoded values, so that a brightness step looks the same in shadows and highlights.
    private static let context = CIContext(
        options: CGColorSpace(name: CGColorSpace.extendedSRGB).map { [.workingColorSpace: $0] })

    /// The changed picture as new image bytes: JPEG for a changed photograph, otherwise PNG.
    /// The pixels are taken as `Exporter.decode` reads them, which is how the board shows them.
    @concurrent
    public static func apply(_ effect: PictureEffect, to data: Data) async throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw Failure.cannotRender }
        let output: CIImage
        if effect == .removeBackground {
            output = try await foreground(of: image)
        } else {
            output = filtered(CIImage(cgImage: image), effect)
        }
        let lossy = [UTType.jpeg.identifier, UTType.heic.identifier].contains(CGImageSourceGetType(source) as String?)
        let type = lossy && effect != .removeBackground ? UTType.jpeg : UTType.png
        return try encode(output, as: type, like: image)
    }

    private static func filtered(_ input: CIImage, _ effect: PictureEffect) -> CIImage {
        let output: CIImage?
        switch effect {
        case .adjust(let brightness, let contrast, let saturation):
            let filter = CIFilter.colorControls()
            filter.inputImage = input
            filter.brightness = Float(brightness)
            filter.contrast = Float(contrast)
            filter.saturation = Float(saturation)
            output = filter.outputImage
        case .blackAndWhite:
            let filter = CIFilter.photoEffectMono()
            filter.inputImage = input
            output = filter.outputImage
        case .sepia:
            let filter = CIFilter.sepiaTone()
            filter.inputImage = input
            filter.intensity = 1
            output = filter.outputImage
        case .invert:
            let filter = CIFilter.colorInvert()
            filter.inputImage = input
            output = filter.outputImage
        case .rotate:
            output = input.oriented(.right)
        case .removeBackground:
            output = nil
        }
        return output ?? input
    }

    private static func foreground(of image: CGImage) async throws -> CIImage {
        let handler = ImageRequestHandler(image)
        guard let mask = try await handler.perform(GenerateForegroundInstanceMaskRequest()),
            !mask.allInstances.isEmpty
        else { throw Failure.noSubject }
        // Not cropped to the subjects: the picture's crop and frame still have to fit.
        return CIImage(cvPixelBuffer: try mask.generateMaskedImage(for: mask.allInstances, imageFrom: handler))
    }

    private static func encode(_ picture: CIImage, as type: UTType, like original: CGImage) throws -> Data {
        // Keep a wide-gamut photograph wide; anything that cannot be drawn into becomes sRGB.
        let kept = original.colorSpace.flatMap { $0.model == .rgb && $0.supportsOutput ? $0 : nil }
        let result = NSMutableData()
        guard let space = kept ?? CGColorSpace(name: CGColorSpace.sRGB),
            let image = context.createCGImage(picture, from: picture.extent, format: .RGBA8, colorSpace: space),
            let destination = CGImageDestinationCreateWithData(result, type.identifier as CFString, 1, nil)
        else { throw Failure.cannotRender }
        let options = [kCGImageDestinationLossyCompressionQuality: jpegQuality] as CFDictionary
        CGImageDestinationAddImage(destination, image, options)
        guard CGImageDestinationFinalize(destination) else { throw Failure.cannotRender }
        return result as Data
    }
}
