import Foundation

/// Where a sticky note is: its top left corner, wherever turning the note has put that, and how far it is turned.
/// What is written on the note is placed from there, so a larger note leaves the writing as it was.
public struct NotePlace: Equatable, Sendable {
    let corner: Point
    /// In radians, clockwise.
    let angle: Double

    init(_ note: Item) {
        let frame = note.frame
        let upright = Point(x: frame.minX, y: frame.minY)
        corner = note.rotation == 0 ? upright : upright.rotated(by: note.rotation, around: frame.center)
        angle = note.rotation
    }
}

/// As `[x, y, angle]`, because every stroke on a note has one.
extension NotePlace: Codable {
    public init(from decoder: any Decoder) throws {
        var values = try decoder.unkeyedContainer()
        corner = Point(x: try values.decode(Double.self), y: try values.decode(Double.self))
        angle = try values.decode(Double.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.unkeyedContainer()
        for value in [corner.x, corner.y, angle] { try values.encode(value) }
    }
}

public extension Stroke {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        inkType = try values.decode(String.self, forKey: .inkType)
        color = try values.decode(RGBA.self, forKey: .color)
        createdAt = try values.decode(Double.self, forKey: .createdAt)
        transform = try values.decode(Transform.self, forKey: .transform)
        mask = try values.decodeIfPresent(Mask.self, forKey: .mask)
        randomSeed = try values.decode(UInt32.self, forKey: .randomSeed)
        points = try values.decode([StrokePoint].self, forKey: .points)
        // Without it the writing is taken to be where it belongs, which beats losing the board.
        onNote = try? values.decodeIfPresent(NotePlace.self, forKey: .onNote)
    }
}

extension Stroke {
    /// Only a file made by hand has writing further than this from where its note was.
    private static let nearby = 1e5

    /// Goes to where the note is now, from where it was when the stroke was last put in its place.
    mutating func follow(to place: NotePlace) {
        defer { onNote = place }
        guard let old = onNote, old != place else { return }
        let shift = place.corner - old.corner
        var moved = self
        if old.angle != place.angle { moved.rotate(by: place.angle - old.angle, around: old.corner) }
        (moved.transform.tx, moved.transform.ty) = (moved.transform.tx + shift.x, moved.transform.ty + shift.y)
        let isUsual = old.angle == place.angle && max(abs(shift.x), abs(shift.y)) < Self.nearby
        // It must not end up where no file or device would take it from.
        if isUsual || CollaborationCheck.isInReach(moved.bounds) { self = moved }
    }
}
