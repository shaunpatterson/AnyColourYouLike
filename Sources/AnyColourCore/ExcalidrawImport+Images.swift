import Foundation

/// What an `.excalidraw` file holds. Its pictures still have to be checked and stored before they can be placed.
public struct ExcalidrawDrawing: Sendable {
    /// Bytes of the pictures on the drawing, by the file's own names for them. Not known to be pictures at all.
    public let files: [String: Data]
    /// Until they are placed, pictures carry the name of an entry of `files` instead of an asset.
    private let unplaced: [Item]
    /// How many pictures the drawing has, including those that cannot be read.
    private let pictures: Int

    init(_ elements: [ExcalidrawElement], files: [String: Data]) {
        self.files = files
        unplaced = ExcalidrawImporter(elements).items()
        pictures = elements.count { $0.type == "image" && $0.isDeleted != true }
    }

    /// The drawing as new board items, back to front, and the number of pictures left out for want of an asset.
    /// `assets` names the stored copies of `files`.
    public func items(placing assets: [String: String] = [:]) -> (items: [Item], skipped: Int) {
        var dropped: Set<UUID> = []
        var placed = 0
        var items = unplaced.compactMap { item -> Item? in
            guard case .picture(var picture) = item.content else { return item }
            guard let asset = assets[picture.asset] else {
                dropped.insert(item.id)
                return nil
            }
            placed += 1
            picture.asset = asset
            var item = item
            item.content = .picture(picture)
            return item
        }
        for index in items.indices {
            // An arrow to a missing picture stays where it was, pointing at nothing.
            guard case .connector(var line) = items[index].content else { continue }
            if let id = line.start.item, dropped.contains(id) { line.start.item = nil }
            if let id = line.end.item, dropped.contains(id) { line.end.item = nil }
            items[index].content = .connector(line)
        }
        return (items, pictures - placed)
    }
}

/// An entry of a drawing's `files`.
struct ExcalidrawFile: Decodable {
    private static let headingEnd = ";base64,"
    /// The longest `data:` heading to look through.
    private static let headingLength = 200

    var dataURL: String

    /// The bytes of a base64 `data:` address, unless there are too many.
    var bytes: Data? {
        let heading = dataURL.prefix(Self.headingLength)
        guard heading.hasPrefix("data:"), let end = heading.range(of: Self.headingEnd) else { return nil }
        let encoded = dataURL[end.upperBound...]
        // Four characters carry three bytes.
        guard !encoded.isEmpty, encoded.utf8.count / 4 * 3 <= ImportLimit.pictureBytes else { return nil }
        return Data(base64Encoded: String(encoded))
    }
}

extension ExcalidrawElement {
    /// The visible part of a picture, in pixels of the whole one.
    struct Crop: Decodable {
        var x, y, width, height, naturalWidth, naturalHeight: Double
    }
}

extension ExcalidrawImporter {
    func picture(_ element: ExcalidrawElement) -> Item.Content? {
        guard let file = element.fileId, let frame = frame(element) else { return nil }
        var picture = Picture(frame: frame, asset: file)
        if let crop = element.crop?.value.flatMap(Self.unit) { picture.crop = crop }
        if let scale = element.scale?.value, scale.count == 2 {
            if scale[0] < 0 { picture.flipHorizontal = true }
            if scale[1] < 0 { picture.flipVertical = true }
        }
        return .picture(picture)
    }

    /// The crop as fractions of the picture; `nil` when it leaves nothing to see.
    private static func unit(_ crop: ExcalidrawElement.Crop) -> Rect? {
        guard ImportLimit.allows(crop.x, crop.y, crop.width, crop.height, crop.naturalWidth, crop.naturalHeight),
            crop.naturalWidth >= 1, crop.naturalHeight >= 1, crop.width > 0, crop.height > 0
        else { return nil }
        func fraction(_ value: Double, of whole: Double) -> Double { min(max(value / whole, 0), 1) }
        let part = Rect(
            Point(x: fraction(crop.x, of: crop.naturalWidth), y: fraction(crop.y, of: crop.naturalHeight)),
            Point(
                x: fraction(crop.x + crop.width, of: crop.naturalWidth),
                y: fraction(crop.y + crop.height, of: crop.naturalHeight)))
        return part.width > 0 && part.height > 0 ? part : nil
    }
}
