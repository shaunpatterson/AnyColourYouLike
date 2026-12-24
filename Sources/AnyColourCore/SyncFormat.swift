import Compression
import Foundation

/// A dictionary stored as a JSON object. Without this, UUID keys make an array in no fixed order.
@propertyWrapper
struct KeyedByID<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    var wrappedValue: [UUID: Value]

    init(wrappedValue: [UUID: Value]) { self.wrappedValue = wrappedValue }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        wrappedValue = [:]
        for (key, value) in try container.decode([String: Value].self) {
            guard let id = UUID(uuidString: key) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an identifier")
            }
            wrappedValue[id] = value
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Dictionary(uniqueKeysWithValues: wrappedValue.map { ($0.key.uuidString, $0.value) }))
    }
}

/// How far each device's changes have been taken in.
struct SyncVector: Codable, Equatable, Sendable {
    /// Far more changes than anybody makes, with room to count on.
    static let counts = 0..<1 << 48

    @KeyedByID var clocks: [UUID: Int] = [:]

    var isSound: Bool { clocks.values.allSatisfy(Self.counts.contains) }

    var isEmpty: Bool { clocks.isEmpty }

    func covers(_ stamp: CollaborationStamp) -> Bool { clocks[stamp.peer].map { $0 >= stamp.clock } ?? false }

    func covers(_ other: Self) -> Bool { other.clocks.allSatisfy { clocks[$0.key, default: -1] >= $0.value } }

    mutating func join(_ other: Self) { clocks.merge(other.clocks, uniquingKeysWith: max) }

    /// Counts one more change by `device`.
    mutating func bump(_ device: UUID) { clocks[device, default: 0] += 1 }
}

/// What a device says it has put in the shared folder for one board.
struct SyncCopy: Codable, Equatable, Sendable {
    /// Hash of the file holding the board's `CollaborationState`.
    var file: String
    var assets: [String]
    var seen: SyncVector
    /// Writes that lost to another made at the same time, so that whoever made them can keep them.
    var overruled: [CollaborationStamp]

    var isSound: Bool { BoardStore.isObjectName(file) && assets.allSatisfy(BoardStore.isObjectName) }
}

/// The one file of a device that is ever replaced. Everything else is named by its contents.
struct SyncIndex: Codable, Sendable {
    static let formatVersion = 1

    struct Version: Decodable { var version: Int }

    var version = formatVersion
    var catalog: SyncCatalog
    @KeyedByID var boards: [UUID: SyncCopy]
    /// The person's own shapes. Earlier versions of the app neither write nor miss it.
    var shapes: ShapeCatalog?

    /// Every file in the shared folder of assets that this device needs there.
    var assets: Set<String> { boards.values.reduce(into: shapes?.files ?? []) { $0.formUnion($1.assets) } }
}

/// Bytes on their way to and from the shared folder. What comes back can be cut short, damaged or hostile.
enum SyncFile {
    enum Failure: Error { case damaged, tooLarge, newerVersion }

    /// The most a file may hold once expanded.
    static let sizeLimit = 256 * 1_024 * 1_024
    private static let pageSize = 1 << 16

    static func pack(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let json = try encoder.encode(value)
        guard json.count <= sizeLimit else { throw Failure.tooLarge }
        var packed = Data()
        let filter = try OutputFilter(.compress, using: .zlib) { page in
            if let page { packed.append(page) }
        }
        try filter.write(json)
        try filter.finalize()
        return packed
    }

    static func unpack(_ data: Data) throws -> Data {
        var rest = data[...]
        let filter = try InputFilter<Data>(.decompress, using: .zlib) { count in
            defer { rest = rest.dropFirst(count) }
            return rest.isEmpty ? nil : Data(rest.prefix(count))
        }
        var json = Data()
        while let page = try filter.readData(ofLength: pageSize), !page.isEmpty {
            json.append(page)
            guard json.count <= sizeLimit else { throw Failure.tooLarge }
        }
        guard CollaborationCheck.numbersAreBounded(json) else { throw Failure.damaged }
        return json
    }

    static func state(in data: Data, named name: String) throws -> CollaborationState {
        guard BoardStore.hash(data) == name else { throw Failure.damaged }
        // Whole, but with something in it this version does not know.
        guard let state = try? JSONDecoder().decode(CollaborationState.self, from: unpack(data)) else {
            throw Failure.newerVersion
        }
        guard CollaborationCheck.isSafe(state) else { throw Failure.damaged }
        return state
    }

    /// The hash comes first, so that an index cut short is recognised.
    static func seal(_ index: SyncIndex) throws -> Data {
        let body = try pack(index)
        return Data(BoardStore.hash(body).utf8) + body
    }

    static func index(in data: Data) throws -> SyncIndex {
        let hash = data.prefix(BoardStore.hashLength)
        let body = Data(data.dropFirst(BoardStore.hashLength))
        guard Data(BoardStore.hash(body).utf8) == hash else { throw Failure.damaged }
        let json = try unpack(body)
        let decoder = JSONDecoder()
        guard try decoder.decode(SyncIndex.Version.self, from: json).version == SyncIndex.formatVersion else {
            throw Failure.newerVersion
        }
        let index = try decoder.decode(SyncIndex.self, from: json)
        guard index.boards.values.allSatisfy(\.isSound), index.catalog.isSound else { throw Failure.damaged }
        return index
    }
}
