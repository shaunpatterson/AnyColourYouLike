import AnyColourCore
import Foundation

/// Making, naming, filing and deleting boards.
public extension AppModel {
    func newBoard() async {
        await attempt {
            var folder: UUID?
            if case .folder(let id) = filter { folder = id }
            let board = try await library.create(title: "Untitled", folder: folder)
            query = ""
            if [.recentlyDeleted, .favorites, .toDo].contains(filter) { filter = .all }
            await open(board.id)
        }
    }

    func duplicate(_ id: UUID) async {
        await flush()
        await withOwner(of: id, reason: "Duplicate this board") {
            let copy = try await library.duplicate(id)
            vault.keep(await library.key(of: copy.id), for: copy.id)
            await library.release(copy.id)
        }
    }

    func rename(_ id: UUID, to title: String) async {
        if editor?.board.id == id {
            editor?.rename(title)
            await flush()
        } else {
            await withOwner(of: id, reason: "Rename this board") { try await library.rename(id, to: title) }
        }
    }

    func setFavorite(_ id: UUID, _ favorite: Bool) async {
        await attempt { try await library.setFavorite(id, favorite) }
    }

    func move(_ id: UUID, to folder: UUID?) async { await attempt { try await library.move(id, to: folder) } }

    func delete(_ id: UUID) async {
        if editor?.board.id == id { await close() }
        await attempt { try await library.delete(id) }
    }

    func restore(_ id: UUID) async { await attempt { try await library.restore(id) } }

    func deletePermanently(_ id: UUID) async {
        let isEncrypted = await library.info(id)?.encrypted == true
        await attempt { try await library.deletePermanently(id) }
        if isEncrypted { vault.keys.remove(id) }
        forgetPlace(on: id)
    }

    // MARK: Folders and tags

    /// Replaces a board's tags with the words in `text`.
    func setTags(_ id: UUID, from text: String) async {
        await attempt { try await library.setTags(id, [text]) }
    }

    func emptyRecentlyDeleted() async {
        for info in await library.boards(deleted: true) { await deletePermanently(info.id) }
    }

    func createFolder(named name: String) async {
        var parent: UUID?
        if case .folder(let id) = filter { parent = id }
        await attempt { try await library.createFolder(name: name, parent: parent) }
    }

    func renameFolder(_ id: UUID, to name: String) async {
        await attempt { try await library.renameFolder(id, to: name) }
    }

    func deleteFolder(_ id: UUID) async {
        if filter == .folder(id) { filter = .all }
        await attempt { try await library.deleteFolder(id) }
    }
}
