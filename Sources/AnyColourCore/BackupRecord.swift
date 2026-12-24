import Foundation

/// A board that is not in a copy of the library, and why.
public struct LeftOutBoard: Codable, Equatable, Sendable {
    public enum Reason: String, Codable, Sendable { case locked, damaged }

    public var title: String
    public var reason: Reason

    public init(title: String, reason: Reason) { (self.title, self.reason) = (title, reason) }
}

/// What a backup says about itself, in `backup.json`:
///
///     Any Colour You Like Backup 2027-01-31 at 18.05.09/
///       backup.json                 this
///       Boards/<uuid>.json          the files of one board, with their checksums
///       Boards/<uuid>.anycolour/    the board as it is in the library, with its versions
///       Shapes/<sha256>.json        what one of the person's own shapes is made of
///
/// Until it is finished and has been read back, "(Incomplete)" is part of the folder's name.
struct BackupRecord: Codable, Sendable {
    enum State: String, Codable { case writing, finished, removing }

    static let file = "backup.json"
    static let folder = "Boards"
    static let format = "any-colour-you-like-backup"
    static let formatVersion = 1
    static let unfinished = " (Incomplete)"

    var format = Self.format
    var version = Self.formatVersion
    /// The library that made it, which only deletes its own.
    var maker: UUID
    /// The folder's own name. A person who renames a backup wants to keep it.
    var name: String
    var date: Date
    var state = State.writing
    var boards: [BoardInfo]
    var folders: [Folder]
    var leftOut: [LeftOutBoard] = []
    /// Titles of boards with pictures or files that were missing or damaged already.
    var missingFiles: [String] = []
    /// `nil` when there were none.
    var shapes: ShapeCatalog?

    static func list(of board: UUID) -> String { "\(folder)/\(board.uuidString).json" }
    static func package(of board: UUID) -> String { "\(folder)/\(board.uuidString).anycolour" }
    static func shape(_ file: String) -> String { "\(ShapeShelf.folder)/\(file).json" }

    /// Anyone could have written the file.
    init?(_ data: Data) {
        let limit = 32 << 20
        guard data.count <= limit, let record = try? JSONDecoder().decode(Self.self, from: data),
            record.format == Self.format, record.version == Self.formatVersion
        else { return nil }
        self = record
    }

    init(maker: UUID, name: String, date: Date, boards: [BoardInfo], folders: [Folder]) {
        (self.maker, self.name, self.date, self.boards, self.folders) = (maker, name, date, boards, folders)
    }

    func write(in folder: URL) throws {
        try DurableFile.replace(
            folder.appending(path: Self.file), with: JSONEncoder().encode(self), flush: F_FULLFSYNC)
    }
}

/// `Boards/<uuid>.json`
struct BackupFiles: Codable, Sendable {
    /// SHA-256 of each file, by its path in the package.
    var files: [String: String]

    /// Anyone could have written the file, and what it lists is copied and deleted.
    init?(_ data: Data) {
        let limit = 64 << 20
        guard data.count <= limit, let list = try? JSONDecoder().decode(Self.self, from: data),
            list.files.keys.allSatisfy(PackageFiles.isSafe)
        else { return nil }
        self = list
    }

    init(files: [String: String]) { self.files = files }
}

/// A backup in a folder somebody chose.
public struct Backup: Identifiable, Sendable {
    public let url: URL
    let record: BackupRecord

    public var id: URL { url }
    public var date: Date { record.date }
    public var boards: [BoardInfo] { record.boards }
    public var leftOut: [LeftOutBoard] { record.leftOut }
    public var missingFiles: [String] { record.missingFiles }
    /// The person's own shapes, by name.
    public var shapes: [MyShape] { record.shapes?.shapes ?? [] }
    /// Whether it was finished, rather than stopped part-way.
    public var isFinished: Bool { record.state == .finished }
    /// Finished, with every board but those that are locked and not encrypted.
    public var isComplete: Bool { isFinished && !leftOut.contains { $0.reason == .damaged } }

    /// Whether the folder still has the name it was made with.
    var hasOwnName: Bool { [record.name, record.name + BackupRecord.unfinished].contains(url.lastPathComponent) }
}
