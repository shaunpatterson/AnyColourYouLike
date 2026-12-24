import AnyColourCore
import Foundation

/// An `anycolour://` link. Anyone can send one, so only these three forms, within bounds, are read.
package enum BoardLink: Equatable, Sendable {
    case new(title: String)
    case open(title: String)
    case note(text: String)

    static let scheme = "anycolour"
    package static let titleLimit = 200
    package static let noteLimit = 4_000
    private static let urlLimit = 40_000

    package init?(_ url: URL) {
        guard url.absoluteString.utf8.count <= Self.urlLimit,
            let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
            parts.scheme?.lowercased() == Self.scheme, parts.user == nil, parts.password == nil, parts.port == nil,
            parts.fragment == nil, parts.path.isEmpty || parts.path == "/"
        else { return nil }
        let host = parts.host?.lowercased()
        let query = parts.queryItems ?? []
        if host == "new", query.isEmpty {
            self = .new(title: "Untitled")
            return
        }
        guard query.count == 1, let value = query[0].value else { return nil }
        switch (host, query[0].name) {
        case ("new", "title"):
            guard let title = Self.title(value) else { return nil }
            self = .new(title: title)
        case ("open", "title"):
            guard let title = Self.title(value) else { return nil }
            self = .open(title: title)
        case ("note", "text"):
            guard let text = Self.note(value) else { return nil }
            self = .note(text: text)
        default: return nil
        }
    }

    /// A board title from outside: one short line.
    static func title(_ value: String) -> String? { bounded(value, limit: titleLimit, allowing: []) }

    /// The words of a note from outside.
    static func note(_ value: String) -> String? {
        bounded(value.replacingOccurrences(of: "\r\n", with: "\n"), limit: noteLimit, allowing: ["\n", "\t"])
    }

    private static func bounded(_ value: String, limit: Int, allowing: Set<Unicode.Scalar>) -> String? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        // Scalars, not characters: one character can carry any number of combining marks.
        guard !text.isEmpty, text.unicodeScalars.count <= limit,
            text.unicodeScalars.allSatisfy({ $0.properties.generalCategory != .control || allowing.contains($0) })
        else { return nil }
        return text
    }
}

public extension AppModel {
    /// Acts on an `anycolour://` link. A link only ever makes or shows boards and notes.
    func handle(_ url: URL) async {
        guard let link = BoardLink(url) else {
            if url.scheme?.lowercased() == BoardLink.scheme { error = "That link could not be understood." }
            return
        }
        switch link {
        case .new(let title): await openNewBoard(titled: title)
        case .open(let title): await openBoard(titled: title)
        case .note(let text): await addLinkedNote(text)
        }
    }

    private func openNewBoard(titled title: String) async {
        await attempt { await open(try await createBoard(titled: title).id) }
    }

    private func openBoard(titled title: String) async {
        let boards = await library.boards()
        guard
            let found = boards.first(where: { $0.title == title })
                ?? boards.first(where: { $0.title.localizedCaseInsensitiveCompare(title) == .orderedSame })
        else {
            error = "There is no board called “\(title)”."
            return
        }
        if editor?.board.id != found.id { await open(found.id) }
    }

    /// The note goes on the open board, else the last one worked on that is not locked, else a new one.
    private func addLinkedNote(_ text: String) async {
        if editor == nil {
            if let latest = await library.boards().first(where: { $0.locked != true }) {
                await open(latest.id)
            } else {
                await openNewBoard(titled: "Notes")
            }
        }
        guard let id = editor?.board.id, await mayOpen(id, reason: "Add a note to this board") else { return }
        await attempt { try await addNote(text, to: id) }
    }
}
