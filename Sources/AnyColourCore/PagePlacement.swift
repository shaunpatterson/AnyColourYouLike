import Foundation

public extension Picture {
    /// The crop, or everything if a stranger's file asks for next to nothing or for more than there is.
    var pageCrop: Rect {
        let valid = 0.0...1.0
        return valid.contains(crop.x) && valid.contains(crop.y) && (0.01...1).contains(crop.width)
            && (0.01...1).contains(crop.height) ? crop : Rect(x: 0, y: 0, width: 1, height: 1)
    }
}

/// Where a page lies on the board, however it is cropped, mirrored and turned.
///
/// Places on the page are in unit coordinates from its top left, as in `Picture.crop`.
struct PagePlacement {
    /// All that is shown of the page, before it was turned.
    let frame: Rect
    private let crop: Rect
    private let isMirrored: (x: Bool, y: Bool)
    private let rotation: Double

    /// `nil` for anything but a picture, and for one that takes up no room.
    init?(_ item: Item) {
        guard case .picture(let picture) = item.content, picture.frame.width > 0, picture.frame.height > 0,
            picture.frame.maxX.isFinite, picture.frame.maxY.isFinite, item.rotation.isFinite
        else { return nil }
        (frame, crop, rotation) = (picture.frame, picture.pageCrop, item.rotation)
        isMirrored = (picture.flipHorizontal == true, picture.flipVertical == true)
    }

    /// The box on the page before it was turned.
    func upright(_ box: Rect) -> Rect {
        func along(_ value: Double, from start: Double, _ length: Double, mirrored: Bool) -> Double {
            let part = (value - start) / length
            return mirrored ? 1 - part : part
        }
        func place(_ x: Double, _ y: Double) -> Point {
            Point(
                x: frame.x + frame.width * along(x, from: crop.x, crop.width, mirrored: isMirrored.x),
                y: frame.y + frame.height * along(y, from: crop.y, crop.height, mirrored: isMirrored.y))
        }
        return Rect(place(box.minX, box.minY), place(box.maxX, box.maxY))
    }

    /// The part of the box that is not cropped away, before the page was turned.
    func visible(_ box: Rect) -> Rect? {
        let whole = upright(box)
        guard whole.overlap(with: frame) > 0 else { return nil }
        return Rect(
            Point(x: max(whole.minX, frame.minX), y: max(whole.minY, frame.minY)),
            Point(x: min(whole.maxX, frame.maxX), y: min(whole.maxY, frame.maxY)))
    }

    /// Turns a point as the page is turned.
    func turned(_ p: Point) -> Point { p.rotated(by: rotation, around: frame.center) }

    /// The corners on the board of a box from `upright` or `visible`, clockwise from its top left.
    func corners(_ upright: Rect) -> [Point] {
        [Handle.topLeft, .topRight, .bottomRight, .bottomLeft].map { turned($0.point(in: upright)) }
    }

    /// The box around what those corners surround.
    func bounds(_ upright: Rect) -> Rect {
        let all = corners(upright)
        return all.dropFirst().reduce(Rect(all[0], all[0])) { $0.union(Rect($1, $1)) }
    }

    /// The place on the page under a point of the board, or beside it.
    func toPage(_ p: Point) -> Point {
        let own = p.rotated(by: -rotation, around: frame.center)
        var part = Point(x: (own.x - frame.x) / frame.width, y: (own.y - frame.y) / frame.height)
        if isMirrored.x { part.x = 1 - part.x }
        if isMirrored.y { part.y = 1 - part.y }
        return Point(x: crop.x + part.x * crop.width, y: crop.y + part.y * crop.height)
    }

    /// Whether the word can be seen, going by its middle.
    func shows(_ box: Rect) -> Bool { frame.contains(upright(box).center) }

    /// The part of the source that is shown.
    var visibleSource: Rect { crop }

    /// How far a step across the page goes compared with one down it.
    var aspect: Double { (frame.width / crop.width) / (frame.height / crop.height) }
}
