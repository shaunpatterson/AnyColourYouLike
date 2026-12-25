import AnyColourCore
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension SVGWriter {
    mutating func draw(_ picture: Picture) {
        // One of which nothing shows must not be what later ones refer to.
        let isEmpty = !(picture.crop.width > 0 && picture.crop.height > 0)
        let image = isEmpty ? nil : image(for: picture)
        if image == nil, !isEmpty { unreadable += 1 }
        draw(picture, showing: image)
    }

    /// `image` is what `image(for:)` made for it.
    mutating func draw(_ picture: Picture, showing image: String?) {
        let frame = picture.frame
        var clip = ""
        if let mask = picture.mask {
            let outline = Self.data(Shape(kind: mask, frame: frame).cgPath.elements)
            clip = self.clip("<path d=\"\(outline)\"/>")
        }
        let crop = picture.crop
        guard let image else {
            body += "<rect\(Self.geometry(frame)) fill=\"#d9d9d9\"\(clip)/>"
            return
        }
        let (x, y) = (Self.number(frame.midX), Self.number(frame.midY))
        let flip = "\(picture.flipHorizontal == true ? -1 : 1) \(picture.flipVertical == true ? -1 : 1)"
        let box = [crop.x, crop.y, crop.width, crop.height].map(Self.number).joined(separator: " ")
        // The nested viewport in unit coordinates is the crop.
        body += "<g\(clip)><g transform=\"translate(\(x) \(y)) scale(\(flip)) translate(\(-frame.midX) "
        body += "\(-frame.midY))\"><svg\(Self.geometry(frame)) viewBox=\"\(box)\" preserveAspectRatio=\"none\">"
        body += image
        body += "</svg></g></g>"
    }

    /// All of the picture in a square of one by one, or `nil` if it cannot be read. It has to be written, as later ones
    /// may refer to it.
    mutating func image(for picture: Picture) -> String? {
        let key = "\(picture.asset)#\(picture.page ?? 1)"
        if let known = pictures[key] { return known.map { "<use href=\"#\($0)\"/>" } }
        guard let uri = images[picture.asset].flatMap({ Self.dataURI($0, page: picture.page ?? 1) }) else {
            pictures[key] = .some(nil)
            return nil
        }
        let name = "picture\(pictures.count + 1)"
        pictures[key] = name
        return "<image id=\"\(name)\" width=\"1\" height=\"1\" preserveAspectRatio=\"none\" href=\"\(uri)\"/>"
    }

    /// Longest side in pixels of the image that stands for a PDF page, which SVG cannot hold.
    private static let pageSide = 2_048
    /// Of photos written anew.
    private static let quality = 0.9

    /// Formats every browser reads are embedded as stored, but for the place a photo was taken. Others, such as HEIC,
    /// and photos that lie on their side are written anew.
    private static func dataURI(_ data: Data, page: Int) -> String? {
        if let file = try? PDFFile(data) {
            return file.bitmap(ofPage: page, longest: pageSide).flatMap { encoded($0, as: .png) }
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let identifier = CGImageSourceGetType(source), let type = UTType(identifier as String)
        else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let isUpright = (properties[kCGImagePropertyOrientation] as? Int ?? 1) == 1
        if isUpright, [UTType.png, .jpeg, .gif, .webP].contains(type) {
            if properties[kCGImagePropertyGPSDictionary] == nil { return uri(data, type) }
            if let clean = placeless(source, identifier) { return uri(clean, type) }
        }
        return Exporter.decode(data).flatMap { encoded($0, as: $0.isOpaque ? .jpeg : .png) }
    }

    private static func uri(_ data: Data, _ type: UTType) -> String? {
        type.preferredMIMEType.map { "data:\($0);base64,\(data.base64EncodedString())" }
    }

    /// The same file without the place, its picture untouched.
    private static func placeless(_ source: CGImageSource, _ type: CFString) -> Data? {
        let data = NSMutableData()
        let options = [kCGImageMetadataShouldExcludeGPS: true] as CFDictionary
        guard let destination = CGImageDestinationCreateWithData(data, type, 1, nil),
            CGImageDestinationCopyImageSource(destination, source, options, nil)
        else { return nil }
        return data as Data
    }

    private static func encoded(_ image: CGImage, as type: UTType) -> String? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? uri(data as Data, type) : nil
    }
}

private extension CGImage {
    var isOpaque: Bool { [.none, .noneSkipFirst, .noneSkipLast].contains(alphaInfo) }
}
