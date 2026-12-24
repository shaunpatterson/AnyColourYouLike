import Foundation
import Testing

@testable import AnyColourCore

private let password = VaultFixture.password

/// What the app finds when it was killed at any step of changing a lock.
@Suite struct VaultCrashTests {
    /// Opens the board in a library left behind by a crash, with whichever of the passwords works.
    private func recover(_ root: URL, _ id: UUID, passwords: [String]) async throws -> (board: Board, info: BoardInfo) {
        let library = try Library(root: root)
        let info = try #require(await library.info(id))
        if info.encrypted == true {
            for guess in passwords { _ = try? await library.unlock(id, password: guess) }
            #expect(try leaks(in: root, except: ["Zanzibar"]).isEmpty, "encrypted, with nothing readable left over")
            #expect(info.locked == true && info.tags == nil)
            #expect(try await library.store(for: id).details().tags == ["tag-word"])
        } else {
            #expect(info.tags == ["tag-word"])
        }
        let left = try FileManager.default.contentsOfDirectory(atPath: root.path)
        #expect(Set(left) == ["library.json", "\(id.uuidString).anycolour"])
        #expect(try await library.versions(of: id).contains { $0.label == "version-label" })
        return (try await library.open(id), info)
    }

    @Test func lockingCanBeCutShortAnywhere() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        let camera = try CrashCamera(root: fixture.root)
        await library.film(with: camera)
        _ = try await library.encrypt(board.id, password: password)
        let crashes = try camera.pictures
        // Three pieces of ink or pictures and versions, the manifest, the swap, and tidying up.
        #expect(crashes.count > 6)
        var outcomes: Set<Bool> = []
        for crash in crashes {
            let (found, info) = try await recover(crash, board.id, passwords: [password])
            #expect(found == board)
            outcomes.insert(info.encrypted == true)
        }
        #expect(outcomes == [true, false], "some were early enough for the board to be as before")
    }

    @Test func removingTheLockCanBeCutShortAnywhere() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: password)
        let camera = try CrashCamera(root: fixture.root)
        await library.film(with: camera)
        try await library.decrypt(board.id)
        var outcomes: Set<Bool> = []
        for crash in try camera.pictures {
            let (found, info) = try await recover(crash, board.id, passwords: [password])
            #expect(found == board)
            outcomes.insert(info.encrypted == true)
        }
        #expect(outcomes == [true, false])
    }

    @Test func changingThePasswordCanBeCutShortAnywhere() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        await #expect(throws: VaultError.locked) { try await library.changePassword(board.id, to: "battery staple") }
        let key = try await library.unlock(board.id, password: password)
        let camera = try CrashCamera(root: fixture.root)
        camera.take()
        await library.film(with: camera)
        await #expect(throws: VaultError.weakPassword) { try await library.changePassword(board.id, to: "short") }
        try await library.changePassword(board.id, to: "battery staple")
        #expect(try camera.pictures.count == 2)
        for crash in try camera.pictures {
            #expect(try await recover(crash, board.id, passwords: [password, "battery staple"]).board == board)
        }

        let relaunched = try fixture.library()
        await #expect(throws: VaultError.wrongPassword) { try await relaunched.unlock(board.id, password: password) }
        #expect(try await relaunched.unlock(board.id, password: "battery staple") == key, "a kept key still works")
        #expect(try await relaunched.open(board.id) == board)
    }

    @Test func aLockThatFailsLeavesTheBoardAsItWas() async throws {
        let fixture = VaultFixture()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fixture.root.path)
            fixture.remove()
        }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        let before = try allFiles(in: fixture.root)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: fixture.root.path)
        await #expect(throws: (any Error).self) { _ = try await library.encrypt(board.id, password: password) }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fixture.root.path)
        #expect(try allFiles(in: fixture.root) == before)
        #expect(await library.info(board.id)?.locked == nil)
        var edited = board
        edited.title = "Still here"
        try await library.save(edited)
        #expect(try await fixture.library().open(board.id) == edited)
    }

    @Test func aStoreAlreadyInUseGoesOnEncrypted() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.board(in: library)
        await library.hold(board.id)
        let store = await library.store(for: board.id)
        _ = try await library.encrypt(board.id, password: password)
        // Such as a picture still being adjusted, or a guest's picture arriving.
        let late = try await store.addAsset(Data("picture-bytes, late".utf8))
        #expect(try leaks(in: library.packageURL(for: board.id)).isEmpty)
        #expect(try await store.asset(late) == Data("picture-bytes, late".utf8))
        await library.release(board.id)
        await #expect(throws: VaultError.locked) { _ = try await store.addAsset(Data("too late".utf8)) }
    }
}
