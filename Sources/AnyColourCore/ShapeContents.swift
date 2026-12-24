import Foundation

/// Why something cannot be kept as a shape, or a shape cannot be used, in words for the person.
public enum MyShapeError: Error, Equatable, LocalizedError {
    case nothingSelected, locked, page, file, missingPicture, picturesTooLarge, tooLarge, full
    case unreadable(String)
    case nothingToRead, setTooLarge

    public var errorDescription: String? {
        switch self {
        case .nothingSelected: "Select something on the board first."
        case .locked:
            "This board is locked, and My Shapes are not. Nothing on a locked board can be saved there."
        case .page: "PDF pages cannot be saved to My Shapes. Leave them out of the selection."
        case .file: "Videos, recordings and other files cannot be saved to My Shapes. Leave them out of the selection."
        case .missingPicture: "A picture in the selection is missing or damaged, so it cannot be saved to My Shapes."
        case .picturesTooLarge:
            """
            The pictures in the selection are too large for My Shapes. Together they may take up \
            \(ShapeContents.pictureLimit.formatted(.byteCount(style: .memory))).
            """
        case .tooLarge: "That is too much for one shape. Select less."
        case .full: "My Shapes is full. Delete a shape you no longer need first."
        case .unreadable(let name):
            "“\(name)” could not be read. It may be damaged, or made by a newer version of the app."
        case .nothingToRead: "There are no shapes in that file that this version of the app can read."
        case .setTooLarge: "All your shapes together are too large for one file. Export them one by one."
        }
    }
}

/// What a person's own shape is made of: whole items, and the pictures in them.
///
///     {"version": 1, "items": [{"id", "group", "rotation", "meta", "content"}], "pictures": {<sha256>: <base64>}}
///
/// It can come from a stranger, so whatever makes one of these checks it.
public struct ShapeContents: Equatable, Sendable {
    /// The bytes of all the pictures in a shape: enough for logos and drawings, and too little for photos, which
    /// would be sent to every device over and over.
    public static let pictureLimit = 2 << 20
    private static let itemLimit = 5_000
    /// The most a shape may be as a file, pictures included.
    static let sizeLimit = 16 << 20

    /// Back to front. They only refer to each other.
    public let items: [Item]
    /// By asset name.
    public let pictures: [String: Data]

    var area: Rect? { items.first.map { first in items.reduce(first.bounds) { $0.union($1.bounds) } } }

    /// Keeps `items`, without what ties them to the board they are from.
    init(_ items: [Item], pictures: [String: Data]) throws {
        try Self.checkKinds(items)
        guard items.count <= Self.itemLimit else { throw MyShapeError.tooLarge }
        let used = Set(Board(title: "", items: items).assets)
        guard used.allSatisfy({ name in pictures[name].map { BoardStore.hash($0) == name } == true }) else {
            throw MyShapeError.missingPicture
        }
        self.pictures = pictures.filter { used.contains($0.key) }
        guard self.pictures.values.reduce(0, { $0 + $1.count }) <= Self.pictureLimit else {
            throw MyShapeError.picturesTooLarge
        }
        let ids = Set(items.map(\.id))
        guard ids.count == items.count, items.allSatisfy(CollaborationCheck.isSafe) else {
            throw MyShapeError.tooLarge
        }
        self.items = items.map { $0.untied(from: ids) }
    }

    /// Whether these are things a shape can be made of, before anything is read for them.
    static func checkKinds(_ items: [Item]) throws {
        guard !items.isEmpty else { throw MyShapeError.nothingSelected }
        for item in items {
            switch item.content {
            case .file: throw MyShapeError.file
            case .picture(let picture) where picture.page != nil: throw MyShapeError.page
            default: break
            }
        }
    }

    // MARK: As a file

    init(_ data: Data) throws {
        guard data.count <= Self.sizeLimit, CollaborationCheck.numbersAreBounded(data) else {
            throw MyShapeError.tooLarge
        }
        self = try JSONDecoder().decode(Self.self, from: data)
    }

    /// The same contents always make the same bytes, so that they have the same name on every device.
    func encoded() throws -> Data {
        let data = try Self.encoder.encode(self)
        // Nothing may be kept that could not be read again.
        guard data.count <= Self.sizeLimit, CollaborationCheck.numbersAreBounded(data) else {
            throw MyShapeError.tooLarge
        }
        return data
    }

    static var encoder: JSONEncoder {
        let json = JSONEncoder()
        json.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return json
    }
}

extension ShapeContents: Codable {
    private static let formatVersion = 1

    private struct Entry: Codable {
        var id: UUID
        var group: UUID?
        var rotation: Double?
        var meta: ItemMeta?
        var content: Item.Content
    }

    private enum CodingKeys: CodingKey { case version, items, pictures }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard try values.decode(Int.self, forKey: .version) == Self.formatVersion else {
            throw DecodingError.dataCorruptedError(
                forKey: .version, in: values, debugDescription: "Made by a newer version of the app")
        }
        let items = try values.decode([Entry].self, forKey: .items).map { entry in
            Item(
                id: entry.id, content: entry.content, group: entry.group, rotation: entry.rotation ?? 0,
                meta: entry.meta ?? ItemMeta())
        }
        try self.init(items, pictures: values.decodeIfPresent([String: Data].self, forKey: .pictures) ?? [:])
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(Self.formatVersion, forKey: .version)
        try values.encode(
            items.map { item in
                Entry(
                    id: item.id, group: item.group, rotation: item.rotation == 0 ? nil : item.rotation,
                    meta: item.meta == ItemMeta() ? nil : item.meta, content: item.content)
            }, forKey: .items)
        if !pictures.isEmpty { try values.encode(pictures, forKey: .pictures) }
    }
}

private extension Item {
    /// The item without its lock, its layer, and what it says about items that are not in `kept`.
    func untied(from kept: Set<UUID>) -> Self {
        var item = self
        item.locked = false
        (item.meta.layer, item.meta.source) = (nil, nil)
        if item.meta.container.map(kept.contains) == false { item.meta.container = nil }
        if item.meta.cell.map({ kept.contains($0.table) }) == false { item.meta.cell = nil }
        if case .connector(var line) = item.content {
            // An end that was attached stays where it was.
            line.start.item = line.start.item.flatMap { kept.contains($0) ? $0 : nil }
            line.end.item = line.end.item.flatMap { kept.contains($0) ? $0 : nil }
            item.content = .connector(line)
        }
        return item
    }
}

public extension Library {
    /// What some items of a board are made of, to keep as a shape. Whatever is kept can be read without unlocking
    /// anything, so nothing on a locked board can be.
    func contents(of items: [Item], on board: UUID) async throws -> ShapeContents {
        guard info(board)?.locked != true else { throw MyShapeError.locked }
        try ShapeContents.checkKinds(items)
        let store = store(for: board)
        var pictures: [String: Data] = [:]
        var size = 0
        for asset in Set(Board(title: "", items: items).assets) {
            size += await store.assetSize(asset) ?? 0
            guard size <= ShapeContents.pictureLimit else { throw MyShapeError.picturesTooLarge }
            pictures[asset] = try? await store.asset(asset)
        }
        return try ShapeContents(items, pictures: pictures)
    }
}
