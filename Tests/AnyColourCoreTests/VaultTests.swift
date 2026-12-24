import Foundation
import Testing

@testable import AnyColourCore

private let password = VaultFixture.password

@Suite struct VaultTests {
    @Test func lockingLeavesNothingReadableOnDisk() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        let package = library.packageURL(for: board.id)
        let found = Set(try leaks(in: fixture.root).map { String($0.prefix { $0 != " " }) })
        #expect(found == Set(VaultFixture.secrets), "the search finds each of them before")
        let pictures = Set(board.assets)

        #expect(try await library.encrypt(board.id, password: password).isClean)
        #expect(try leaks(in: package).isEmpty)
        #expect(try leaks(in: fixture.root, except: ["Zanzibar"]).isEmpty)
        // Whoever has the same picture could look for its hash.
        #expect(try allFiles(in: package).keys.allSatisfy { path in !pictures.contains(where: path.contains) })

        // Nor do later changes.
        var edited = board
        edited.items.append(memo("salary-note"))
        try await library.save(edited)
        try await library.snapshot(board.id, label: "version-label")
        _ = try await library.store(for: board.id).addAsset(Data("picture-bytes, again".utf8))
        try await library.rename(board.id, to: "Zanzibar 2")
        #expect(try leaks(in: package).isEmpty)

        let relaunched = try fixture.library()
        let info = try #require(await relaunched.info(board.id))
        #expect((info.title, info.locked, info.encrypted, info.tags) == ("Zanzibar 2", true, true, nil))
        #expect(await relaunched.search("salary").isEmpty)
        #expect(await relaunched.search("zanzibar").map(\.id) == [board.id])
    }

    @Test func aLockedBoardNeedsItsKeyToBeReadOrWritten() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        let before = try allFiles(in: library.packageURL(for: board.id))
        await #expect(throws: VaultError.locked) { _ = try await library.open(board.id) }
        await #expect(throws: VaultError.locked) { try await library.save(board) }
        await #expect(throws: VaultError.locked) { try await library.setTags(board.id, ["tag-word"]) }
        await #expect(throws: VaultError.locked) { _ = try await library.store(for: board.id).addAsset(Data([1])) }
        await #expect(throws: VaultError.wrongPassword) {
            try await library.unlock(board.id, password: "correct horsf")
        }
        await #expect(throws: VaultError.wrongKey) { try await library.unlock(board.id, with: BoardKey()) }
        await #expect(throws: VaultError.locked) { _ = try await library.open(board.id) }
        #expect(try allFiles(in: library.packageURL(for: board.id)) == before)

        await library.hold(board.id)
        let key = try await library.unlock(board.id, password: password)
        #expect(try await library.open(board.id) == board)
        await library.release(board.id)
        await #expect(throws: VaultError.locked) { _ = try await library.open(board.id) }
        // The key as a keychain would return it, after a relaunch.
        let relaunched = try fixture.library()
        try await relaunched.unlock(board.id, with: try #require(BoardKey(data: key.data)))
        #expect(try await relaunched.open(board.id) == board)
        #expect(BoardKey(data: Data([1, 2, 3])) == nil)
    }

    @Test func theSamePasswordTypedOnAnotherKeyboardOpensTheBoard() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        await #expect(throws: VaultError.weakPassword) { _ = try await library.encrypt(board.id, password: "1234567") }
        #expect(try await library.open(board.id) == board, "refusing a password changes nothing")
        _ = try await library.encrypt(board.id, password: "caf\u{E9} cr\u{E8}me")
        await library.release(board.id)
        try await library.unlock(board.id, password: "cafe\u{301} cre\u{300}me")
    }

    @Test func historyAndTidyingWorkWhileEncrypted() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: password)
        let version = try #require(try await library.versions(of: board.id).first { $0.label == "version-label" })
        let used = try allFiles(in: library.packageURL(for: board.id)).count
        _ = try await library.store(for: board.id).addAsset(Data("never placed".utf8))

        let relaunched = try fixture.library()
        try await relaunched.unlock(board.id, password: password)
        #expect(try await relaunched.open(board.id) == board)
        #expect(try allFiles(in: library.packageURL(for: board.id)).count == used)
        #expect(try await relaunched.restore(version: version.id, of: board.id).items.map(\.text) == ["older-note"])
        let undo = try #require(try await relaunched.versions(of: board.id).first)
        #expect(try await relaunched.restore(version: undo.id, of: board.id) == board)
        for asset in board.assets {
            #expect(try await relaunched.store(for: board.id).asset(asset) == Data("picture-bytes".utf8))
        }
    }

    @Test func removingTheLockBringsEverythingBackAsItWas() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        let before = try allFiles(in: library.packageURL(for: board.id))
        _ = try await library.encrypt(board.id, password: password)
        try await library.decrypt(board.id)
        let after = try allFiles(in: library.packageURL(for: board.id))
        #expect(after == before)
        let relaunched = try fixture.library()
        let info = try #require(await relaunched.info(board.id))
        #expect((info.locked, info.encrypted, info.tags) == (nil, nil, ["tag-word"]))
        #expect(try await relaunched.open(board.id) == board)
        #expect(await relaunched.search("salary").map(\.id) == [board.id])
    }

    @Test func aBoardLockedTheOldWayStillOpensAndCanBeEncrypted() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let old = try fixture.library()
        let board = try await fixture.board(in: old)
        try await old.setLocked(board.id, true)
        let library = try fixture.library()
        let info = try #require(await library.info(board.id))
        #expect((info.locked, info.encrypted, info.tags) == (true, nil, ["tag-word"]))
        #expect(try await library.open(board.id) == board)
        #expect(try await library.duplicate(board.id).items == board.items)
        #expect(await library.boards().map(\.locked) == [true, true], "a copy is no way round the lock")

        _ = try await library.encrypt(board.id, password: password)
        #expect(try leaks(in: library.packageURL(for: board.id)).isEmpty)
        #expect(try await library.open(board.id) == board)
    }

    @Test func aCopySentElsewhereOpensWithItsPassword() async throws {
        let (fixture, other) = (VaultFixture(), VaultFixture())
        defer {
            fixture.remove()
            other.remove()
        }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        let sentKey = try await library.unlock(board.id, password: password)
        let package = fixture.root.appending(path: "sent.anycolour")
        try await library.copy(board.id, to: package)
        #expect(try leaks(in: package).isEmpty)
        #expect(try !allFiles(in: package).keys.contains { $0.hasPrefix("versions") || $0.hasPrefix("details") })

        let receiver = try other.library()
        await #expect(throws: VaultError.locked) { try await receiver.importPackage(at: package, folder: nil) }
        await #expect(throws: VaultError.wrongPassword) {
            try await receiver.importPackage(at: package, folder: nil, password: "wrong horse")
        }
        #expect(await receiver.boards().isEmpty)
        #expect(try allFiles(in: other.root).isEmpty)

        let arrived = try await receiver.importPackage(at: package, folder: nil, password: password)
        await receiver.release(arrived.id)
        #expect((arrived.items, arrived.title) == (board.items, "Zanzibar"))
        #expect(try leaks(in: receiver.packageURL(for: arrived.id)).isEmpty)
        let relaunched = try other.library()
        #expect(await relaunched.info(arrived.id)?.encrypted == true)
        #expect(try await relaunched.unlock(arrived.id, password: password) != sentKey)
        #expect(try await relaunched.open(arrived.id) == arrived)
        for asset in board.assets {
            #expect(try await relaunched.store(for: arrived.id).asset(asset) == Data("picture-bytes".utf8))
        }
    }

    @Test func aSentCopyLeavesOutPicturesThatOnlyTheHistoryHas() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        var board = try await fixture.board(in: library)
        try await library.snapshot(board.id, label: "with picture")
        board.items.removeAll { $0.text != "salary-note" }
        try await library.save(board)
        let package = fixture.root.appending(path: "sent.anycolour")
        try await library.copy(board.id, to: package)
        #expect(
            try Set(leaks(in: package).map { $0.prefix { $0 != " " } }).isDisjoint(with: ["picture-bytes", "ink-kind"]))
        #expect(try await library.importPackage(at: package, folder: nil).items == board.items)
    }
}
