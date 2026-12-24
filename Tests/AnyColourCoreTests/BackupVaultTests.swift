import Foundation
import Testing

@testable import AnyColourCore

struct BackupVaultTests {
    @Test func anEncryptedBoardStaysEncryptedAllTheWay() async throws {
        let vault = VaultFixture()
        defer { vault.remove() }
        let folder = FileManager.default.temporaryDirectory.appending(path: "backup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = try vault.library()
        let original = try await vault.locked(in: library)
        let engine = LibraryBackup(library)
        let options = LibraryBackup.Options(maker: UUID(), keep: 3, includesLocked: false)
        let backup = try await engine.make(in: folder, options) { _ in }
        #expect(backup.isComplete && backup.boards.count == 1 && backup.leftOut.isEmpty)
        // Its title is no secret: the library shows it.
        for (path, data) in try allFiles(in: folder) {
            for secret in VaultFixture.secrets.dropFirst() where data.contains(Data(secret.utf8)) {
                Issue.record("\(secret) can be read in \(path)")
            }
        }

        let report = try await engine.restore(backup, boards: [original.id]) { _ in }
        #expect(report.restored == 1 && report.damaged.isEmpty)
        let copy = try #require(await library.boards().first { $0.id != original.id })
        #expect(copy.encrypted == true && copy.locked == true && copy.title == original.title)
        await library.hold(copy.id)
        await #expect(throws: VaultError.locked) { try await library.open(copy.id) }
        try await library.unlock(copy.id, password: VaultFixture.password)
        var board = try await library.open(copy.id)
        #expect(board == original.called(copy.id))

        // Whatever is written on it does not end up on the board it was copied from.
        board.items.removeLast()
        try await library.save(board)
        let version = try #require(try await library.versions(of: copy.id).first { $0.label == "version-label" })
        #expect(try await library.restore(version: version.id, of: copy.id).id == copy.id)
        try await library.unlock(original.id, password: VaultFixture.password)
        #expect(try await library.open(original.id) == original)
    }
}
