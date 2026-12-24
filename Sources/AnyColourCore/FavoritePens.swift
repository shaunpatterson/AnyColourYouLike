import Foundation

/// A pen kept to be picked up again just as it is.
public struct FavoritePen: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var inkType: String
    public var pen: Pen

    public init(id: UUID = UUID(), inkType: String, pen: Pen) {
        (self.id, self.inkType, self.pen) = (id, inkType, pen)
    }
}

/// A person's favourite pens, in the order they arranged them. The same on every board.
public struct FavoritePens: Codable, Equatable, Sendable {
    /// More would no longer be quicker than the palette.
    public static let limit = 8

    public private(set) var all: [FavoritePen] = []

    public init() {
        // None to begin with.
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        all = Array(try values.decode([FavoritePen].self, forKey: .all).prefix(Self.limit))
    }

    /// The favourite that is exactly the pen in hand.
    public func matching(_ pens: PenSet) -> FavoritePen? {
        all.first { $0.inkType == pens.inkType && $0.pen == pens.current }
    }

    public func canAdd(_ pens: PenSet) -> Bool { all.count < Self.limit && matching(pens) == nil }

    /// Keeps the pen in hand, unless it is there already or there is no room.
    public mutating func add(_ pens: PenSet) {
        if canAdd(pens) { all.append(FavoritePen(inkType: pens.inkType, pen: pens.current)) }
    }

    /// Puts the pen in hand in the place of another.
    public mutating func replace(_ id: UUID, with pens: PenSet) {
        guard matching(pens) == nil, let i = all.firstIndex(where: { $0.id == id }) else { return }
        (all[i].inkType, all[i].pen) = (pens.inkType, pens.current)
    }

    public mutating func remove(_ id: UUID) { all.removeAll { $0.id == id } }

    /// Moves a pen along the row, as far as it goes.
    public mutating func move(_ id: UUID, by offset: Int) {
        guard let i = all.firstIndex(where: { $0.id == id }) else { return }
        all.insert(all.remove(at: i), at: min(max(i + offset, 0), all.count))
    }
}

public extension CanvasController {
    /// Takes a favourite in hand, ready to draw.
    func pickUp(_ favorite: FavoritePen) {
        var next = pens
        next.inkType = favorite.inkType
        next.current = favorite.pen
        pens = next
        if tool != .pen { tool = .pen }
    }
}
