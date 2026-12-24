import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Why a shortcut could not do its work, in words Shortcuts shows.
enum IntentFailure: Error, Equatable, CustomLocalizedStringResourceConvertible {
    case locked, missing, invalidTitle, invalidText, emptyBoard

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .locked: "That board is locked, so Shortcuts cannot use it. Remove its lock in Any Colour You Like first."
        case .missing: "That board no longer exists."
        case .invalidTitle: "A board name needs 1 to 200 characters on one line."
        case .invalidText: "A note needs 1 to 4,000 characters of text."
        case .emptyBoard: "That board is empty, so there is nothing to export."
        }
    }
}

/// What the shortcuts and links do. Shortcuts run with nobody there to unlock a board, so
/// `appendNote` and `pdf(ofBoard:)` refuse locked ones.
extension AppModel {
    func createBoard(titled title: String) async throws -> Board {
        guard let name = BoardLink.title(title) else { throw IntentFailure.invalidTitle }
        let board = try await library.create(title: name)
        await refresh()
        return board
    }

    func appendNote(_ text: String, to id: UUID) async throws {
        _ = try await unlockedBoard(id)
        guard let note = BoardLink.note(text) else { throw IntentFailure.invalidText }
        try await addNote(note, to: id)
    }

    /// Adds a sticky note where it hides no other, and returns once it is saved. The caller has
    /// already made sure the board may be changed.
    func addNote(_ text: String, to id: UUID) async throws {
        if let editor, editor.board.id == id {
            let middle = visibleRect?.center ?? .zero
            var frame = Rect(x: middle.x - 100, y: middle.y - 100, width: 200, height: 200)
            while editor.board.items.contains(where: { $0.frame.x == frame.x && $0.frame.y == frame.y }) {
                (frame.x, frame.y) = (frame.x + 24, frame.y + 24)
            }
            editor.insert(.sticky(noteSticky(text, frame)))
            await flush()
        } else {
            await library.hold(id)
            defer { Task { await library.release(id) } }
            var board = try await library.open(id)
            // Below everything already there.
            let area = Exporter.contentRect(board)
            let frame = Rect(x: area.map { $0.x + 24 } ?? -100, y: area?.maxY ?? -100, width: 200, height: 200)
            board.items.append(Item(content: .sticky(noteSticky(text, frame))))
            try await library.save(board)
            await refresh()
        }
    }

    private func noteSticky(_ text: String, _ frame: Rect) -> Sticky {
        var sticky = savedStyles().sticky ?? Sticky(frame: frame)
        (sticky.frame, sticky.text) = (frame, text)
        return sticky
    }

    func pdf(ofBoard id: UUID) async throws -> (data: Data, filename: String) {
        let info = try await unlockedBoard(id)
        let board: Board
        var pictures = images
        if let editor, editor.board.id == id {
            board = editor.board
        } else {
            board = try await library.open(id)
            let store = await library.store(for: id)
            pictures = [:]
            for case .picture(let picture) in board.items.map(\.content) {
                pictures[picture.asset] = Exporter.decode(try await store.asset(picture.asset))
            }
            pictures.merge(await posters(for: board, in: store)) { picture, _ in picture }
        }
        guard !board.items.isEmpty || !board.scenes.isEmpty else { throw IntentFailure.emptyBoard }
        let name = info.title.components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters))
            .joined(separator: "-")
        let filename = "\(name.isEmpty ? "Board" : String(name.prefix(100))).pdf"
        return (try Exporter.pdf(board, images: pictures), filename)
    }

    /// A board that is not in Recently Deleted and has no lock.
    private func unlockedBoard(_ id: UUID) async throws -> BoardInfo {
        guard let info = await library.boards().first(where: { $0.id == id }) else { throw IntentFailure.missing }
        guard info.locked != true else { throw IntentFailure.locked }
        return info
    }
}
