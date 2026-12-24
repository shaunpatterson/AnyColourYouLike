import AnyColourCanvas
import AnyColourCore
import Foundation

/// Making, naming, filing and deleting boards.
public extension AppModel {
    /// Makes a blank board and opens it, without a question.
    func newBoard() async { await makeBoard(titled: "Untitled") }

    /// Asks what the new board should start with, unless the person always wants a blank one.
    internal func askForNewBoard(in defaults: UserDefaults) async {
        if defaults.bool(forKey: BoardStart.alwaysBlankKey) { await newBoard() } else { starting.isChoosing = true }
    }

    /// Makes the board that was asked for; `nil` is a blank one. A second tap while the sheet closes makes no other.
    internal func start(with template: BoardTemplate?, on day: Date) async {
        guard starting.isChoosing else { return }
        starting.isChoosing = false
        guard let template else {
            await newBoard()
            return
        }
        var examples: Set<UUID> = []
        await makeBoard(titled: BoardStart.title(of: template, on: day, in: .current)) { board in
            (board, examples) = template.fill(board)
        }
        guard let controller, !examples.isEmpty else { return }
        controller.examples = Examples(examples, on: controller.editor.board)
        starting.framed = nil
        frameNewBoard()
    }

    private func makeBoard(titled title: String, _ fill: ((inout Board) -> Void)? = nil) async {
        await attempt {
            var folder: UUID?
            if case .folder(let id) = filter { folder = id }
            var board = try await library.create(title: title, folder: folder)
            if let fill {
                fill(&board)
                try await library.save(board)
            }
            query = ""
            if [.recentlyDeleted, .favorites, .toDo].contains(filter) { filter = .all }
            await open(board.id)
        }
    }

    /// Shows all of a new board above the question about its examples. The canvas may only find out how large it is
    /// once it is on screen, so this is asked again then, but it leaves a board alone that the person has moved.
    internal func frameNewBoard() {
        guard let controller, starting.framed == nil || starting.framed == controller.viewport,
            let area = Exporter.contentRect(controller.editor.board)
        else { return }
        let (width, height) = (viewSize.width, viewSize.height)
        let free = max(height / 2, height - ExamplesBar.room)
        let zoom = min(1, width / area.width, free / area.height)
        show(
            Rect(
                x: area.midX - width / zoom / 2, y: area.midY - free / zoom / 2, width: width / zoom,
                height: height / zoom))
        starting.framed = controller.viewport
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
