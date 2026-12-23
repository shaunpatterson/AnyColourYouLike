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

    /// A copy of the open board to send elsewhere, without its history.
    func copyForSharing() async -> URL? {
        guard let board = editor?.board else { return nil }
        await flush()
        let source = library.packageURL(for: board.id)
        let name = board.title.components(separatedBy: CharacterSet(charactersIn: "/:")).joined(separator: "-")
        let folder = URL.temporaryDirectory.appending(path: "send-\(UUID().uuidString)", directoryHint: .isDirectory)
        let target = folder.appending(path: "\(name.isEmpty ? "Board" : name).anycolour", directoryHint: .isDirectory)
        do {
            let files = FileManager.default
            try files.createDirectory(at: target, withIntermediateDirectories: true)
            for part in ["manifest.json", "objects"] {
                try files.copyItem(at: source.appending(path: part), to: target.appending(path: part))
            }
            return target
        } catch {
            self.error = "Could not make a copy to send."
            return nil
        }
    }

    func importBoard(from url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        await attempt {
            let board = try await library.importPackage(at: url, folder: nil)
            await open(board.id)
        }
    }
}
