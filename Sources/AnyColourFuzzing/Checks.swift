import AnyColourCore
import Foundation

/// What has to be true of every board, wherever it came from.
@MainActor
enum Checks {
    /// Numbers that are not finite cannot be written to a file, so from then on nothing would be saved.
    static func canBeKept(_ board: Board, _ moment: String) throws {
        for item in board.items {
            let (frame, bounds) = (item.frame, item.bounds)
            let sum = abs(frame.x) + abs(frame.y) + abs(frame.width) + abs(frame.height)
            try require(sum.isFinite, "a frame is not finite \(moment): \(kind(item)) \(frame)")
            let turned = abs(bounds.x) + abs(bounds.y) + abs(bounds.width) + abs(bounds.height)
            try require(turned.isFinite, "the box of a turned item is not finite \(moment): \(kind(item)) \(bounds)")
            try require(item.rotation.isFinite, "a rotation is not finite \(moment)")
        }
        do { _ = try PackageFiles(board, assets: [:]) } catch { throw Broken("cannot be written \(moment): \(error)") }
    }

    /// No editing takes a board that is in order past the numbers that are read from files and other devices.
    static func canBeRead(_ board: Board, _ moment: String) throws {
        try canBeKept(board, moment)
        let files = try PackageFiles(board, assets: [:])
        let isRead = ([files.manifest] + files.chunks.values).allSatisfy(BoardStore.isBounded)
        try require(isRead, "has numbers that are not read again \(moment)")
    }

    /// What follows from a change has been done, so doing it again changes nothing.
    static func isSettled(_ editor: Editor, _ moment: String) throws {
        let (before, revision) = (editor.board, editor.revision)
        editor.change { _ in }
        try require(editor.revision == revision, "not settled \(moment): \(difference(before, editor.board))")
    }

    /// The index says where the items are now.
    static func isIndexed(_ editor: Editor, _ moment: String) throws {
        let items = editor.board.items
        let index = editor.index
        for (i, item) in items.enumerated() where index.position(of: item.id) == i {
            try require(
                index.extents[i] == item.extent,
                "the index has an item in the wrong place \(moment): \(kind(item)) \(index.extents[i]) \(item.extent)")
        }
        try require(index.extents.count == items.count, "the index has lost count \(moment)")
        let shown = editor.outline.rows.filter { $0.position != nil }.count
        // What is written on a note is some of what the note says, and has no row.
        let visible = editor.board.visibleItems
        let notes = Set(visible.filter(\.isNote).map(\.id))
        let writing = editor.board.writing.filter { notes.contains($0.key) }.values.joined()
        let ids = Set(visible.map(\.id)).subtracting(writing.map { items[$0].id })
        try require(shown == ids.count, "the outline shows \(shown) of \(ids.count) items \(moment)")
    }

    /// Mostly without going to the disk, which would allow only a few cases a second.
    static func survivesSaving(_ board: Board, _ choices: Choices, in folder: URL) async throws {
        let place = folder.appending(path: UUID().uuidString)
        let usesDisk = choices.once(in: 100)
        let files: PackageFiles
        do {
            files = try PackageFiles(board, assets: [:])
            if usesDisk { try await BoardStore(url: place).save(board) }
        } catch { throw Broken("cannot be saved: \(error)") }
        let loaded: Board
        do { loaded = usesDisk ? try await BoardStore(url: place).load() : try files.board() } catch {
            throw Broken("cannot be opened again: \(error)")
        }
        try require(try same(loaded, board), "saving changed the board: \(difference(board, loaded))")
    }

    /// Whether they are the same once written down. The page of a PDF is stored in its crop, which costs the last
    /// digit of that.
    static func same(_ a: Board, _ b: Board) throws -> Bool {
        func written(_ board: Board) throws -> Board { try PackageFiles(board, assets: [:]).board() }
        return try a == b || written(a) == written(b)
    }

    static func kind(_ item: Item) -> String { String(describing: item.content).prefix { $0 != "(" }.description }

    /// The first thing that is not the same, in few words.
    static func difference(_ a: Board, _ b: Board) -> String {
        if a.items.map(\.id) != b.items.map(\.id) {
            return "the items or their order, \(a.items.count) and \(b.items.count)"
        }
        for (x, y) in zip(a.items, b.items) where x != y {
            let parts = [
                x.frame == y.frame ? "" : "frame \(x.frame) \(y.frame)", x.meta == y.meta ? "" : "meta",
                x.rotation == y.rotation ? "" : "rotation \(x.rotation) \(y.rotation)",
                x.group == y.group ? "" : "group",
                x.content == y.content ? "" : "content",
            ]
            return "\(kind(x)): \(parts.filter { !$0.isEmpty }.joined(separator: ", "))"
        }
        if a.layers != b.layers { return "layers" }
        if a.scenes != b.scenes { return "scenes" }
        return a.title == b.title ? "background, grid or paper" : "title"
    }
}
