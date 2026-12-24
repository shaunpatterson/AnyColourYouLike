import Foundation

/// Knows what is still to be done on every board, and reads a board again only when it has changed.
///
/// It is kept in memory alone, so there is no file of it to go out of date or to give away what a locked board says.
public actor ToDoIndex {
    private struct Entry {
        let modified: Date
        /// `nil` if the board could not be read.
        let toDos: [ToDo]?
    }

    private let library: Library
    private var known: [UUID: Entry] = [:]
    /// How many boards have been read from disk so far.
    public private(set) var readings = 0

    public init(library: Library) { self.library = library }

    /// What is to be done now. `open` is the board on screen, which may be ahead of its file. Boards that are locked,
    /// or in Recently Deleted, are not looked into.
    public func list(open: Board?) async -> ToDoList {
        let all = await library.boards()
        let boards = all.filter { !$0.isLocked }
        let listed = Set(boards.map(\.id))
        known = known.filter { listed.contains($0.key) }
        var list = ToDoList()
        list.lockedBoards = all.count - boards.count
        for info in boards {
            if let open, open.id == info.id {
                list.toDos += open.toDos
            } else if let entry = await entry(for: info) {
                if let toDos = entry.toDos { list.toDos += toDos } else { list.unreadableBoards += 1 }
            } else {
                list.lockedBoards += 1
            }
        }
        return list
    }

    /// `nil` for a board that has been locked in the meantime.
    private func entry(for info: BoardInfo) async -> Entry? {
        if let entry = known[info.id], entry.modified == info.modified { return entry }
        readings += 1
        let entry = Entry(modified: info.modified, toDos: try? await library.store(for: info.id).toDos())
        guard await library.info(info.id)?.isLocked != true else {
            known[info.id] = nil
            return nil
        }
        known[info.id] = entry
        return entry
    }

    /// Remembers nothing of a board that has been locked.
    public func forget(_ board: UUID) { known[board] = nil }
}

extension BoardInfo {
    /// Whether anything of what is on it may only be shown to its owner.
    var isLocked: Bool { locked == true || encrypted == true }
}

extension BoardStore {
    /// What is still to be done, without reading the ink.
    func toDos() throws -> [ToDo] {
        let manifest = try readManifest()
        let items = manifest.items.map { entry in
            Item(
                id: entry.id, content: entry.content ?? .ink([]), locked: entry.locked, meta: entry.meta ?? ItemMeta())
        }
        return Board(id: manifest.id, title: manifest.title, items: items, layers: manifest.layers ?? []).toDos
    }

    /// Changes the board on disk, keeping the old state as a version if the newest is over five minutes old.
    /// Returns the new revision, or `nil` if `body` finds nothing to change.
    func change(at date: Date, _ body: @Sendable (Board) -> Board?) throws -> String? {
        defer { forgetSaved() }
        guard let next = body(try load()) else { return nil }
        try snapshotIfStale(at: date)
        try save(next)
        return try revision()
    }
}

extension Library {
    /// Changes a board that nobody has open, in one step. `false` if somebody is working on it just now, or if `body`
    /// finds nothing to change.
    @preconcurrency
    public func change(_ id: UUID, _ body: @escaping @Sendable (Board) -> Board?) async throws -> Bool {
        guard held[id] == nil, let info = info(id), !info.isLocked, info.deleted == nil else { return false }
        let (store, date, before) = (store(for: id), now(), replacing[id])
        let work = Task {
            _ = try? await before?.value
            return try await store.change(at: date, body)
        }
        replacing[id] = work
        defer { finished(work, on: id) }
        guard try await work.value != nil else { return false }
        try edit(id) { $0.modified = now() }
        return true
    }

    /// Another change of the board may be waiting for this one already.
    func finished(_ work: Task<String?, any Error>, on id: UUID) {
        if replacing[id] == work { replacing[id] = nil }
    }
}
