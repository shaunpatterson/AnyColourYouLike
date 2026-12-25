import Foundation

/// How the page number of a PDF is stored.
///
/// It travels inside `crop.x`, two units for each page. Copies of the app from before PDF pages write back only the
/// fields they know, so a field of its own would be lost as soon as one of them saved or shared the board, and every
/// page would turn into the first. They show such a picture as an empty box, and leave its crop alone.
public extension Picture {
    /// The highest page number a stored picture may name.
    static let pageLimit = 100_000
    /// A crop starts between 0 and 1, so this leaves no doubt.
    private static let pageStep = 2.0

    private enum CodingKeys: String, CodingKey {
        case frame, asset, crop, flipHorizontal, flipVertical, mask, scale
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            frame: values.decode(Rect.self, forKey: .frame), asset: values.decode(String.self, forKey: .asset),
            crop: values.decode(Rect.self, forKey: .crop))
        flipHorizontal = try values.decodeIfPresent(Bool.self, forKey: .flipHorizontal)
        flipVertical = try values.decodeIfPresent(Bool.self, forKey: .flipVertical)
        mask = try values.decodeIfPresent(Shape.Kind.self, forKey: .mask)
        // A scale that makes no sense is no reason to lose the board.
        scale = try? values.decodeIfPresent(PictureScale.self, forKey: .scale)
        // Bounded before it is made an integer: boards come from strangers.
        if (Self.pageStep..<Self.pageStep * Double(Self.pageLimit + 1)).contains(crop.x) {
            let number = Int(crop.x / Self.pageStep)
            crop.x -= Double(number) * Self.pageStep
            page = number
        }
    }

    func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(frame, forKey: .frame)
        try values.encode(asset, forKey: .asset)
        var stored = crop
        if let page, (1...Self.pageLimit).contains(page) { stored.x += Double(page) * Self.pageStep }
        try values.encode(stored, forKey: .crop)
        try values.encodeIfPresent(flipHorizontal, forKey: .flipHorizontal)
        try values.encodeIfPresent(flipVertical, forKey: .flipVertical)
        try values.encodeIfPresent(mask, forKey: .mask)
        try values.encodeIfPresent(scale, forKey: .scale)
    }
}
