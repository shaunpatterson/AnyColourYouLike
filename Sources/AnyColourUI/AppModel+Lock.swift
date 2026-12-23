import AnyColourCore
import Foundation

public extension AppModel {
    /// Whether this board may be shown now: it is not locked, or its owner has just confirmed.
    func mayOpen(_ id: UUID, reason: String) async -> Bool {
        let live = await library.boards()
        let deleted = await library.boards(deleted: true)
        guard (live + deleted).first(where: { $0.id == id })?.locked == true else { return true }
        return await authenticate(reason)
    }

    /// Locks or unlocks a board. Either way the owner confirms first, so a lock is never set
    /// on a device that cannot open it again.
    func setLocked(_ id: UUID, _ locked: Bool) async {
        guard await authenticate(locked ? "Lock this board" : "Remove the lock from this board") else {
            error = "Your identity could not be confirmed, so nothing changed."
            return
        }
        await attempt { try await library.setLocked(id, locked) }
    }

    /// Puts a locked board away when the app leaves the screen.
    func closeIfLocked() async {
        guard let id = editor?.board.id, boards.first(where: { $0.id == id })?.locked == true else { return }
        await close()
    }
}
