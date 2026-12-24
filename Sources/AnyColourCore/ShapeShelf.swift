import Foundation

/// A person's own shapes, kept beside their boards:
///
///     Shapes/shapes.json      their names, and which file each is in: `ShapeCatalog`
///     Shapes/<sha256>.json    what one of them is made of: `ShapeContents`
///
/// The contents never change once written, so another device or a backup can tell by the name whether it has them.
public actor ShapeShelf {
    private struct Saved: Codable { var shapes: ShapeCatalog }

    static let folder = "Shapes"
    /// More could not be looked through, and every one is sent to every device.
    static let limit = 1_000

    private let folder: URL
    private(set) var catalog = ShapeCatalog()

    init(in root: URL) {
        folder = root.appending(path: Self.folder, directoryHint: .isDirectory)
        DurableFile.deleteLeftovers(in: folder)
        let list = Self.list(in: folder)
        guard FileManager.default.fileExists(atPath: list.path) else { return }
        do { catalog = try JSONDecoder().decode(Saved.self, from: Data(contentsOf: list)).shapes } catch {
            // Out of the way, so that saving a shape does not wipe out what somebody may still be able to read.
            let aside = folder.appending(path: "shapes.damaged.json")
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: list, to: aside)
        }
    }

    /// By name.
    public var shapes: [MyShape] { catalog.shapes }

    // MARK: Changing

    /// Keeps something under a name, which others may have too.
    @discardableResult
    public func add(_ contents: ShapeContents, named name: String) throws -> MyShape {
        let data = try contents.encoded()
        let tidied = MyShape.tidied(name) ?? "Shape"
        let shape = MyShape(id: UUID(), name: tidied, file: BoardStore.hash(data))
        try add(shape, data)
        return shape
    }

    /// A blank name leaves the old one.
    public func rename(_ id: UUID, to name: String) throws {
        if let tidied = MyShape.tidied(name) { try change { $0.rename(id, to: tidied) } }
    }

    public func delete(_ id: UUID) throws { try change { $0.delete(id) } }

    private func add(_ shape: MyShape, _ data: Data) throws {
        guard catalog.count < Self.limit else { throw MyShapeError.full }
        try write(data, as: shape.file)
        try change { $0.add(shape) }
    }

    private func change(_ body: (inout ShapeCatalog) -> Void) throws {
        var next = catalog
        body(&next)
        guard next != catalog else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try DurableFile.replace(
            Self.list(in: folder), with: JSONEncoder().encode(Saved(shapes: next)), flush: F_BARRIERFSYNC)
        let unused = catalog.files.subtracting(next.files)
        catalog = next
        for file in unused { try? FileManager.default.removeItem(at: url(file)) }
    }

    // MARK: Contents

    public func contents(of shape: MyShape) throws -> ShapeContents {
        do { return try ShapeContents(data(of: shape.file)) } catch { throw MyShapeError.unreadable(shape.name) }
    }

    /// The bytes of a shape's contents, if they are whole.
    func data(of file: String) throws -> Data {
        guard BoardStore.isObjectName(file) else { throw BoardStoreError.invalidChunkName(file) }
        let data = try Data(contentsOf: url(file))
        guard BoardStore.hash(data) == file else { throw BoardStoreError.corruptChunk(file) }
        return data
    }

    /// `nil` when they are not here.
    func size(of file: String) -> Int? { try? url(file).resourceValues(forKeys: [.fileSizeKey]).fileSize }

    private func write(_ data: Data, as file: String) throws {
        if size(of: file) == data.count { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try DurableFile.replace(url(file), with: data, flush: F_BARRIERFSYNC)
    }

    private func url(_ file: String) -> URL { folder.appending(path: "\(file).json") }

    private static func list(in folder: URL) -> URL { folder.appending(path: "shapes.json") }

    // MARK: From elsewhere

    /// The files another device's shapes are in that have to be fetched before they can be taken in.
    func missing(from other: ShapeCatalog) -> Set<String> {
        var next = catalog
        next.join(other)
        return next.files.filter { size(of: $0) == nil }.intersection(other.files)
    }

    /// Takes in contents ahead of the catalog that names them, if they are what `file` says and can be read.
    func keep(_ data: Data, as file: String) throws {
        guard BoardStore.hash(data) == file else { throw SyncFile.Failure.damaged }
        // Whole, but with something in it that this version does not know.
        guard (try? ShapeContents(data)) != nil else { throw SyncFile.Failure.newerVersion }
        try write(data, as: file)
    }

    /// Takes in what has been added, renamed and deleted on another device.
    func join(_ other: ShapeCatalog) throws { try change { $0.join(other) } }

    /// Adds a shape from a backup or another person, unless it is here already. Returns whether it was added.
    func add(_ data: Data, named name: String, as id: UUID) throws -> Bool {
        _ = try ShapeContents(data)
        guard let tidied = MyShape.tidied(name) else { throw MyShapeError.nothingToRead }
        // One that was deleted stays deleted on every device, so it comes back as another.
        let next = catalog.entries[id] == nil ? id : UUID()
        let file = BoardStore.hash(data)
        if [id, next].contains(where: { catalog.has(MyShape(id: $0, name: tidied, file: file)) }) { return false }
        try add(MyShape(id: next, name: tidied, file: file), data)
        return true
    }
}
