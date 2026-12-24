import AnyColourCore
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension SVGWriter {
    mutating func draw(_ strokes: [Stroke]) {
        for stroke in strokes { draw(stroke) }
    }

    private mutating func draw(_ stroke: Stroke) {
        let points = stroke.boardPoints
        guard let first = points.first else { return }
        var clip = ""
        let t = stroke.transform
        // A partly erased stroke: the mask is in the stroke's own coordinates.
        if let mask = stroke.mask {
            let matrix = [t.a, t.b, t.c, t.d, t.tx, t.ty].map { String($0) }.joined(separator: " ")
            let rule = mask.evenOdd ? "evenodd" : "nonzero"
            clip = self.clip(
                "<path d=\"\(Self.data(mask.elements))\" transform=\"matrix(\(matrix))\" clip-rule=\"\(rule)\"/>")
        }
        var path = "M\(Self.number(first.x)) \(Self.number(first.y))"
        for point in points.dropFirst() { path += "L\(Self.number(point.x)) \(Self.number(point.y))" }
        // A single point is a dot, which needs a segment for its round cap to show.
        if points.count == 1 { path += "l0 0" }
        let count = Double(points.count)
        let width = stroke.points.reduce(0) { $0 + $1.width } / count * abs(t.a * t.d - t.b * t.c).squareRoot()
        var color = stroke.color
        color.a *= min(1, stroke.points.reduce(0) { $0 + $1.opacity } / count)
        if stroke.inkType.hasSuffix(".marker") { color.a *= 0.5 }
        body += "<path d=\"\(path)\" fill=\"none\"\(Self.paint("stroke", color))"
        body += " stroke-width=\"\(Self.number(width))\" stroke-linecap=\"round\" stroke-linejoin=\"round\"\(clip)/>"
    }

    mutating func draw(_ picture: Picture) {
        let frame = picture.frame
        var clip = ""
        if let mask = picture.mask {
            let outline = Self.data(Shape(kind: mask, frame: frame).cgPath.elements)
            clip = self.clip("<path d=\"\(outline)\"/>")
        }
        let crop = picture.crop
        let uri = uri(for: picture)
        if uri.isEmpty { unreadable += 1 }
        guard !uri.isEmpty, crop.width > 0, crop.height > 0 else {
            body += "<rect\(Self.geometry(frame)) fill=\"#d9d9d9\"\(clip)/>"
            return
        }
        let (x, y) = (Self.number(frame.midX), Self.number(frame.midY))
        let flip = "\(picture.flipHorizontal == true ? -1 : 1) \(picture.flipVertical == true ? -1 : 1)"
        let box = [crop.x, crop.y, crop.width, crop.height].map(Self.number).joined(separator: " ")
        // The nested viewport in unit coordinates is the crop.
        body += "<g\(clip)><g transform=\"translate(\(x) \(y)) scale(\(flip)) translate(\(-frame.midX) "
        body += "\(-frame.midY))\"><svg\(Self.geometry(frame)) viewBox=\"\(box)\" preserveAspectRatio=\"none\">"
        body += "<image width=\"1\" height=\"1\" preserveAspectRatio=\"none\" style=\"image-orientation:none\""
        body += " href=\""
        body += uri
        body += "\"/></svg></g></g>"
    }

    mutating func uri(for picture: Picture) -> String {
        let key = "\(picture.asset)#\(picture.page ?? 1)"
        if let latest, latest.key == key { return latest.uri }
        let made = images[picture.asset].flatMap { Self.dataURI($0, page: picture.page ?? 1) } ?? ""
        latest = (key, made)
        return made
    }

    /// Longest side in pixels of the image that stands for a PDF page, which SVG cannot hold.
    private static let pageSide = 2_048

    /// Formats every viewer reads are embedded as stored; others, such as HEIC, become PNG.
    private static func dataURI(_ data: Data, page: Int) -> String? {
        if let file = try? PDFFile(data) { return file.bitmap(ofPage: page, longest: pageSide).flatMap(pngURI) }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let identifier = CGImageSourceGetType(source) as String?, let type = UTType(identifier)
        else { return nil }
        if [UTType.png, .jpeg, .gif, .webP].contains(type), let mime = type.preferredMIMEType {
            return "data:\(mime);base64,\(data.base64EncodedString())"
        }
        return CGImageSourceCreateImageAtIndex(source, 0, nil).flatMap(pngURI)
    }

    private static func pngURI(_ image: CGImage) -> String? {
        let png = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return "data:image/png;base64,\((png as Data).base64EncodedString())"
    }
}
