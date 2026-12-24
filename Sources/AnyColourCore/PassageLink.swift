import Foundation

/// The lines of a PDF page that something on the board was taken from.
public struct PassageLink: Codable, Equatable, Sendable {
    /// Several times the lines on a page of small print.
    static let lineLimit = 1_000

    /// The page on the board. Another copy of it will do when it is gone.
    public internal(set) var item: UUID
    /// Which page of which PDF, as in `Picture`.
    public let asset: String
    public let page: Int
    /// The lines, in unit coordinates of the whole page from its top left, as in `Picture.crop`.
    public let lines: [Rect]

    /// `nil` when no line is on the page, or there can be no such page.
    init?(item: UUID, asset: String, page: Int, lines: [Rect]) {
        let sound = lines.prefix(Self.lineLimit).compactMap(\.onPage)
        guard !sound.isEmpty, (1...Picture.pageLimit).contains(page) else { return nil }
        (self.item, self.asset, self.page, self.lines) = (item, asset, page, sound)
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let read = try Self(
            item: values.decode(UUID.self, forKey: .item), asset: values.decode(String.self, forKey: .asset),
            page: values.decode(Int.self, forKey: .page), lines: values.decode([Rect].self, forKey: .lines))
        guard let read else {
            throw DecodingError.dataCorruptedError(forKey: .lines, in: values, debugDescription: "Not on a page")
        }
        self = read
    }

    /// Whether the picture is the page, whatever part of it is shown.
    func isFrom(_ picture: Picture) -> Bool { picture.asset == asset && picture.page == page }
}

private extension Rect {
    /// The part of it that lies on a page, in unit coordinates.
    var onPage: Self? {
        let (left, top) = (max(0, x), max(0, y))
        let (right, bottom) = (min(1, maxX), min(1, maxY))
        return right > left && bottom > top ? Self(x: left, y: top, width: right - left, height: bottom - top) : nil
    }
}

public extension ItemMeta {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        opacity = try values.decodeIfPresent(Double.self, forKey: .opacity)
        link = try values.decodeIfPresent(String.self, forKey: .link)
        layer = try values.decodeIfPresent(UUID.self, forKey: .layer)
        votes = try values.decodeIfPresent(Int.self, forKey: .votes)
        comment = try values.decodeIfPresent(String.self, forKey: .comment)
        cover = try values.decodeIfPresent(Bool.self, forKey: .cover)
        cell = try values.decodeIfPresent(CellAnchor.self, forKey: .cell)
        container = try values.decodeIfPresent(UUID.self, forKey: .container)
        // A link that makes no sense is no reason to lose the board.
        source = try? values.decodeIfPresent(PassageLink.self, forKey: .source)
        smaller = try? values.decodeIfPresent(SmallerCopy.self, forKey: .smaller)
        mapPart = try? values.decodeIfPresent(MapPart.self, forKey: .mapPart)
        part = try? values.decodeIfPresent(SequencePart.self, forKey: .part)
    }
}

public extension Item {
    /// Where its words are from. A highlight has a link too, but lies on its page already.
    var quoted: PassageLink? {
        if case .shape = content { nil } else { meta.source }
    }
}

public extension Editor {
    /// The page that an item's words are from, if it is still on the board and in sight. A copy will do when the page
    /// itself is gone: the nearest, if there are several.
    func sourcePage(of item: Item) -> Item? {
        guard let link = item.quoted else { return nil }
        let pages = board.visibleItems.compactMap { page -> (item: Item, picture: Picture)? in
            guard case .picture(let picture) = page.content else { return nil }
            return (page, picture)
        }
        // Changing the colors of a page turns it into an image, which is still where the words are.
        if let own = pages.first(where: {
            $0.item.id == link.item && ($0.picture.page == nil || link.isFrom($0.picture))
        }) {
            return own.item
        }
        let place = item.bounds.center
        return pages.filter { link.isFrom($0.picture) }
            .min { $0.item.bounds.center.distance(to: place) < $1.item.bounds.center.distance(to: place) }?
            .item
    }
}
