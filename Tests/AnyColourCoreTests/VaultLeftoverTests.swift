import Foundation
import Testing

@testable import AnyColourCore

/// Nothing is left lying about when a lock is changed, or cannot be.
@Suite struct VaultLeftoverTests {
    private let fixture = VaultFixture()
    private let files = FileManager.default

    private func packages() throws -> [String] { try files.contentsOfDirectory(atPath: fixture.root.path).sorted() }

    @Test func aLockThatCannotBeRemovedLeavesNothingReadable() async throws {
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: VaultFixture.password)
        let objects = library.packageURL(for: board.id).appending(path: "objects")
        let names = try files.contentsOfDirectory(atPath: objects.path)
        try Data("damaged".utf8).write(to: objects.appending(path: try #require(names.max())))
        let before = try packages()
        await #expect(throws: VaultError.damaged) { try await library.decrypt(board.id) }
        #expect(try packages() == before)
        #expect(try leaks(in: fixture.root, except: ["Zanzibar"]).isEmpty)
        #expect(await library.info(board.id)?.encrypted == true)
    }

    @Test func theFilesOfTheOldPasswordAreGone() async throws {
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: VaultFixture.password)
        let before = try packages()
        try await library.changePassword(board.id, to: "another password")
        #expect(try packages() == before)
        #expect(try await library.open(board.id) == board)
    }

    @Test func aReadableBoardThatWasListedAsEncryptedIsPointedOut() async throws {
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        let package = library.packageURL(for: board.id)
        let kept = fixture.root.appending(path: "kept")
        try files.copyItem(at: package, to: kept)
        _ = try await library.encrypt(board.id, password: VaultFixture.password)
        // Such as a backup that put back the files and not the list.
        try files.removeItem(at: package)
        try files.moveItem(at: kept, to: package)
        let relaunched = try fixture.library()
        #expect(relaunched.foundReadable == ["Zanzibar"])
        #expect(await relaunched.info(board.id)?.encrypted == nil)
        #expect(try await relaunched.open(board.id) == board)
    }

    @Test func aDuplicateIsListedAsEncryptedAndAnExpiredBoardLosesItsKeyToo() async throws {
        defer { fixture.remove() }
        let library = try fixture.library()
        let plain = try await library.create(title: "Plain")
        try await library.noteEncryptionOffered(plain.id)
        #expect(try await fixture.library().info(plain.id)?.encryptionOffered == true, "asked once, not at every start")
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: VaultFixture.password)
        let copy = try await library.duplicate(board.id)
        let listed = try #require(await library.info(copy.id))
        #expect(listed.encrypted == true && listed.locked == true)

        for id in [plain.id, copy.id] { try await library.delete(id) }
        let later = try Library(root: fixture.root) { Date().addingTimeInterval(31 * 86_400) }
        #expect(later.purgedEncrypted == [copy.id], "so that its key can be deleted")
        #expect(await later.boards().map(\.id) == [board.id])
    }

    @Test func whetherABoardWasEverSharedIsKnownBoardByBoard() async throws {
        let shared = try SyncFixture()
        let ((ipad, _), id) = try await shared.pair()
        let other = try await ipad.library.create(title: "Not yet").id
        #expect(await ipad.engine.hasShared(id))
        #expect(await !ipad.engine.hasShared(other))
        let alone = try shared.device("alone")
        #expect(await !alone.engine.hasShared(id))
    }
}
