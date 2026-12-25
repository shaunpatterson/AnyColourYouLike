import AnyColourCanvas
import AnyColourCore
import Foundation

extension AppModel {
    // MARK: Sync

    /// Lets sync change the board on screen by way of its editor.
    var syncScreen: SyncScreen {
        SyncScreen { [weak self] merged, old in await self?.show(merged, replacing: old) ?? .notOpen }
    }

    private func show(_ merged: Board, replacing old: Board) async -> SyncScreen.Answer {
        guard let editor, editor.board.id == merged.id else { return .notOpen }
        let store = await library.store(for: merged.id)
        for case .picture(let picture) in merged.items.map(\.content) where !images.contains(picture.asset) {
            if let data = try? await store.asset(picture.asset) { images.add(data, as: picture.asset) }
        }
        guard editor === self.editor, editor.board == old else { return .changed }
        editor.integrate(merged)
        await flush()
        await loadPosters()
        return .taken
    }

    /// Shows what a sync has changed. A board deleted on another device does not stay open here.
    func showSynced() async {
        readable.schedule()
        await refresh()
        guard let board = editor?.board, await !library.boards().contains(where: { $0.id == board.id }) else { return }
        await close()
        error = "“\(board.title)” was deleted on another device, so it has been closed."
    }
}
