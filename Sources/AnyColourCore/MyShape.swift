import Foundation

/// A shape somebody made, kept under a name to use on any board. What it is made of is only read when it is needed.
public struct MyShape: Hashable, Sendable, Identifiable {
    private static let nameLimit = 100
    /// A single character can be made of any number of parts.
    private static let nameSize = 4_096

    public let id: UUID
    public let name: String
    /// SHA-256 of its `ShapeContents`, which also names the file they are in.
    public let file: String

    /// A name as it is kept: on one line, and not too long. `nil` when nothing is left of it.
    public static func tidied(_ name: String) -> String? {
        // Trimmed at the end once more, as it may have been cut between two words.
        let words = name.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(nameLimit).trimmed
        return words.isEmpty || words.utf8.count > nameSize ? nil : String(words)
    }

    /// Those whose name contains every word of `query`. An empty query returns everything.
    public static func search(_ query: String, in shapes: [Self]) -> [Self] {
        shapes.filter { ShapeLibrary.matches(query, $0.name) }
    }
}

/// The names of a person's own shapes, and which file each is in. Joining the lists of several devices in any order,
/// any number of times, gives the same result.
struct ShapeCatalog: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable {
        /// Once a shape has been deleted this is all that is left of it, so that no copy elsewhere brings it back.
        static let deleted = Self(name: "", file: nil)
        private static let renameLimit = 1 << 30

        var name: String
        /// How often it has been given another name. The latest name counts.
        var renames: Int?
        var file: String?

        /// `nil` if nothing honest could have written it. Earlier versions could leave a space at the end of a name.
        var sound: Self? {
            guard let file else { return .deleted }
            guard BoardStore.isObjectName(file), let tidied = MyShape.tidied(name),
                name == tidied || name == tidied + " ",
                (0...Self.renameLimit).contains(renames ?? 0)
            else { return nil }
            return Self(name: tidied, renames: renames, file: file)
        }

        mutating func rename(to next: String) {
            (name, renames) = (next, min((renames ?? 0) + 1, Self.renameLimit))
        }

        mutating func join(_ other: Self) {
            guard let mine = file, let theirs = other.file else {
                self = .deleted
                return
            }
            if (other.renames ?? 0, other.name) > (renames ?? 0, name) {
                (name, renames) = (other.name, other.renames)
            }
            file = max(mine, theirs)
        }
    }

    @KeyedByID private(set) var entries: [UUID: Entry] = [:]

    init() {
        // Nothing has been kept yet.
    }

    /// An entry that makes no sense is no reason to lose the others, or to stop boards from syncing.
    init(from decoder: any Decoder) {
        let found = try? decoder.singleValueContainer().decode([String: Lossy<Entry>].self)
        for (key, entry) in found ?? [:] {
            if let id = UUID(uuidString: key), let sound = entry.value?.sound { entries[id] = sound }
        }
    }

    func encode(to encoder: any Encoder) throws { try _entries.encode(to: encoder) }

    /// Those that have not been deleted, by name.
    var shapes: [MyShape] {
        entries.compactMap { id, entry in entry.file.map { MyShape(id: id, name: entry.name, file: $0) } }
            .sorted { a, b in
                let order = a.name.localizedStandardCompare(b.name)
                return order == .orderedSame ? a.id < b.id : order == .orderedAscending
            }
    }

    var files: Set<String> { Set(entries.values.compactMap(\.file)) }

    var count: Int { entries.values.count { $0.file != nil } }

    /// Whether this is here, under its own name or as itself.
    func has(_ shape: MyShape) -> Bool {
        entries.contains { id, entry in entry.file == shape.file && (id == shape.id || entry.name == shape.name) }
    }

    /// The same without any trace of what was deleted.
    var living: Self {
        var result = self
        result.entries = entries.filter { $0.value.file != nil }
        return result
    }

    mutating func add(_ shape: MyShape) { entries[shape.id] = Entry(name: shape.name, file: shape.file) }

    mutating func rename(_ id: UUID, to name: String) {
        if entries[id]?.file != nil { entries[id]?.rename(to: name) }
    }

    mutating func delete(_ id: UUID) { if entries[id] != nil { entries[id] = .deleted } }

    /// Leaves out shapes that cannot be passed on, as if they had never been heard of.
    mutating func leaveOut(_ files: Set<String>) {
        entries = entries.filter { $0.value.file.map(files.contains) != true }
    }

    mutating func join(_ other: Self) {
        for (id, entry) in other.entries {
            if entries[id] == nil { entries[id] = entry } else { entries[id]?.join(entry) }
        }
    }
}
