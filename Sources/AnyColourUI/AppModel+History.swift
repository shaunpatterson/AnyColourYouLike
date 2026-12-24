import AnyColourCanvas
import AnyColourCore
import Foundation

public extension AppModel {
    // MARK: Versions

    func versions() async -> [BoardVersion] {
        guard let id = editor?.board.id else { return [] }
        await flush()
        return (try? await library.versions(of: id)) ?? []
    }

    func saveVersion(named name: String) async {
        guard let id = editor?.board.id else { return }
        await flush()
        await attempt { try await library.snapshot(id, label: name.isEmpty ? nil : name) }
    }

    /// The board as it was; the present state is kept as a version too.
    func restore(_ version: BoardVersion) async {
        guard let id = editor?.board.id else { return }
        await flush()
        await attempt { try await library.restore(version: version.id, of: id) }
        await open(id)
    }

    // MARK: Whole boards as files

    /// A copy of the open board to send elsewhere, without its history. That of an encrypted board is
    /// encrypted too, and opens with the same password.
    func copyForSharing() async -> URL? {
        guard let board = editor?.board else { return nil }
        await flush()
        let name = board.title.components(separatedBy: CharacterSet(charactersIn: "/:")).joined(separator: "-")
        do {
            let target = try scratch.makeOutgoingFolder()
                .appending(path: "\(name.isEmpty ? "Board" : name).anycolour", directoryHint: .isDirectory)
            try await library.copy(board.id, to: target)
            return target
        } catch {
            self.error = "Could not make a copy to send."
            return nil
        }
    }

    func importBoard(from url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var made: UUID?
        var isWanted = true
        if Library.isEncrypted(url) {
            isWanted = await vault.ask(.open, title: url.deletingPathExtension().lastPathComponent) { [self] password in
                let id = try await library.importPackage(at: url, folder: nil, password: password).id
                vault.keep(await library.key(of: id), for: id)
                made = id
            }
        } else {
            await attempt { made = try await library.importPackage(at: url, folder: nil).id }
        }
        guard let made else { return }
        if isWanted {
            await openUnlocked(made)
        } else {
            // The app was left before it could be opened.
            await library.release(made)
            await refresh()
        }
    }
}
