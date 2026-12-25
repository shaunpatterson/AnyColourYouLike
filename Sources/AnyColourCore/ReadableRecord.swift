import Foundation

/// What a readable copy of a board can be, for other apps to open.
public enum CopyFormat: String, Codable, CaseIterable, Sendable {
    case pdf, markdown, webPage

    var ending: String {
        switch self {
        case .pdf: ".pdf"
        case .markdown: ".md"
        case .webPage: ".html"
        }
    }
}

/// The files the app has written in the folder with readable copies. Only these are ever replaced or deleted, and only
/// while what is in them is what the app wrote. It is kept with the library, not in the folder.
struct ReadableRecord: Codable, Equatable, Sendable {
    struct File: Codable, Equatable, Sendable {
        var name: String
        /// SHA-256 of what the app wrote. While it is being replaced it may be either the old or the new.
        var sums: [String]
    }

    struct Copy: Codable, Equatable, Sendable {
        /// The name of the board as a file can have it. The file may have a number after it.
        var title: String
        /// When the board was changed last before it was copied.
        var modified: Date
        var format: CopyFormat
        /// `nil` for a board with nothing on it.
        var file: File?
    }

    /// What a copy is called until it is whole.
    var staged = ".\(UUID().uuidString).tmp"
    var copies: [UUID: Copy] = [:]
    /// Files that are of no use any more, or not yet known to be: they are deleted the next time the folder is open.
    var leftovers: [File] = []

    /// Names in use, as disks compare them.
    var names: Set<String> { Set((copies.values.compactMap(\.file) + leftovers).map { FileName.key($0.name) }) }

    init() {
        // Nothing has been written yet.
    }

    /// `nil` if it is damaged. The app then takes no file there for its own.
    init?(_ data: Data) {
        guard let record = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        let files = record.copies.values.compactMap(\.file) + record.leftovers
        guard (files.map(\.name) + [record.staged]).allSatisfy(Self.isName) else { return nil }
        self = record
    }

    /// Whether a name stays in the folder it is meant for.
    private static func isName(_ name: String) -> Bool { !["", ".", ".."].contains(name) && !name.contains("/") }
}
