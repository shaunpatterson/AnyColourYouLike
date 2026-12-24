import Foundation
import Testing

@testable import AnyColourCore

private let password = VaultFixture.password

@Suite struct VaultTamperTests {
    enum Damage: CaseIterable {
        case truncated, emptied, altered, replacedByPlain
    }

    @Test(arguments: ["manifest", "objects"], Damage.allCases)
    func damagedFilesAreRefused(_ part: String, _ damage: Damage) async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        let package = library.packageURL(for: board.id)
        let names = try allFiles(in: package).keys.filter { $0.hasPrefix(part) }
        #expect(!names.isEmpty)
        for name in names {
            let url = package.appending(path: name)
            var data = try Data(contentsOf: url)
            switch damage {
            case .truncated: data.removeLast(5)
            case .emptied: data = Data()
            case .altered: data[data.count / 2] ^= 1
            case .replacedByPlain: data = Data("{}".utf8)
            }
            try data.write(to: url)
        }
        try await library.unlock(board.id, password: password)
        await #expect(throws: VaultError.damaged) { _ = try await library.open(board.id) }
        await #expect(throws: VaultError.damaged) {
            _ = try await library.store(for: board.id).asset(try #require(board.assets.first))
            _ = try await library.open(board.id)
        }
        await #expect(throws: VaultError.damaged) { try await library.decrypt(board.id) }
        #expect(await library.info(board.id)?.tags == nil)
        #expect(VaultError.damaged.localizedDescription.contains("damaged"))
    }

    @Test func aDamagedVersionIsLeftOutOfTheHistory() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        let package = library.packageURL(for: board.id)
        try await library.unlock(board.id, password: password)
        try await library.snapshot(board.id, label: "second")
        let names = try allFiles(in: package).keys.filter { $0.hasPrefix("versions") }.sorted()
        #expect(names.count > 1)
        // One version passed off as another.
        try Data(contentsOf: package.appending(path: names[0])).write(to: package.appending(path: names[1]))
        #expect(try await library.versions(of: board.id).count == names.count - 1)
        #expect(try await library.open(board.id) == board)

        // Nobody can read it any more, so it must not keep the password from being changed, or the lock on.
        try await library.changePassword(board.id, to: "another password")
        #expect(try await library.versions(of: board.id).count == names.count - 1)
        try await library.decrypt(board.id)
        #expect(try await library.open(board.id) == board)
    }

    /// `true`: the boards have the same key and password, one being a copy of the other.
    @Test(arguments: [true, false])
    func filesCannotBeSwappedBetweenBoards(_ isCopy: Bool) async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let a = try await fixture.locked(in: library)
        try await library.unlock(a.id, password: password)
        let b = isCopy ? try await library.duplicate(a.id) : try await fixture.locked(in: library)
        try await library.unlock(b.id, password: password)
        #expect(try await library.open(b.id).items.count == a.items.count)
        let (from, to) = (library.packageURL(for: b.id), library.packageURL(for: a.id))
        #expect(try leaks(in: from).isEmpty)

        let name = "manifest.json.sealed"
        try Data(contentsOf: from.appending(path: name)).write(to: to.appending(path: name))
        await #expect(throws: VaultError.damaged) { _ = try await library.open(a.id) }
        // With its key file as well it is the other board, but its pictures and ink are not there.
        try Data(contentsOf: from.appending(path: "vault.json")).write(to: to.appending(path: "vault.json"))
        try await library.unlock(a.id, password: password)
        await #expect(throws: (any Error).self) { _ = try await library.open(a.id) }
    }

    @Test func picturesCannotBeSwappedWithinABoard() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: password)
        let store = await library.store(for: board.id)
        let other = try await store.addAsset(Data("another".utf8))
        let first = try #require(board.assets.first)
        let (a, b) = (
            try await store.files.url(BoardStore.assetPath(first)),
            try await store.files.url(BoardStore.assetPath(other))
        )
        try Data(contentsOf: b).write(to: a)
        await #expect(throws: VaultError.damaged) { _ = try await store.asset(first) }
    }

    @Test func aReadableManifestPlantedInAnEncryptedBoardIsIgnored() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        let planted = library.packageURL(for: board.id).appending(path: "manifest.json")
        try Data("{}".utf8).write(to: planted)
        let relaunched = try fixture.library()
        #expect(await relaunched.info(board.id)?.encrypted == true)
        await #expect(throws: VaultError.locked) { _ = try await relaunched.open(board.id) }
        try await relaunched.unlock(board.id, password: password)
        #expect(try await relaunched.open(board.id) == board)
    }

    /// A change to one setting in `vault.json`, and what is said about it.
    struct Setting {
        var key: String
        var value: String
        var error: VaultError

        init(_ key: String, _ value: String, _ error: VaultError) {
            (self.key, self.value, self.error) = (key, value, error)
        }
    }

    static let settings = [
        Setting("rounds", "0", .unsafeSettings),
        Setting("rounds", "-1", .unsafeSettings),
        Setting("rounds", "1000", .unsafeSettings),
        Setting("rounds", "4000000000", .unsafeSettings),
        Setting("rounds", "1e300", .damaged),
        Setting("rounds", "700000", .wrongPassword),
        Setting("salt", "\"\"", .unsafeSettings),
        Setting("salt", "\"AAAA\"", .unsafeSettings),
        Setting("salt", "7", .damaged),
        Setting("algorithm", "\"MD5\"", .unsupported),
        Setting("version", "2", .unsupported),
        Setting("version", "null", .damaged),
        Setting("wrappedKey", "\"AAAA\"", .unsafeSettings),
        Setting("keyCheck", "\"AAAA\"", .damaged),
        Setting("board", "\"x\"", .damaged),
        Setting("padding", "\"\(String(repeating: "x", count: 1 << 20))\"", .damaged),
    ]

    @Test func absurdSettingsAreRefusedAtOnce() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        let url = library.packageURL(for: board.id).appending(path: "vault.json")
        let text = try String(contentsOf: url, encoding: .utf8)
        for setting in Self.settings {
            let (key, value) = (setting.key, setting.value)
            let old = try Regex("\"\(key)\":(\"[^\"]*\"|[0-9]+)")
            let new = "\"\(key)\":\(value)"
            let changed = text.contains(old) ? text.replacing(old, with: new) : "{\(new)," + text.dropFirst()
            try Data(changed.utf8).write(to: url)
            await #expect(throws: setting.error, "\(key) \(value.prefix(20))") {
                try await library.unlock(board.id, password: password)
            }
        }
        for broken in ["", "{", String(text.dropLast(20))] {
            try Data(broken.utf8).write(to: url)
            await #expect(throws: VaultError.damaged) { try await library.unlock(board.id, password: password) }
        }
        try FileManager.default.removeItem(at: url)
        let relaunched = try fixture.library()
        #expect(await relaunched.info(board.id)?.encrypted == true, "still known to be encrypted")
        await #expect(throws: VaultError.damaged) { try await library.unlock(board.id, password: password) }

        try Data(text.utf8).write(to: url)
        try await library.unlock(board.id, password: password)
        #expect(try await library.open(board.id) == board)
    }

    /// Reading one of them whole could end the app.
    @Test(arguments: ["vault.json", "manifest.json.sealed", "objects/\(String(repeating: "a", count: 64)).bin.sealed"])
    func anEnormousFileIsNotImported(_ name: String) async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: password)
        let package = fixture.root.appending(path: "sent.anycolour")
        try await library.copy(board.id, to: package)
        let url = package.appending(path: name)
        if !FileManager.default.fileExists(atPath: url.path) { try Data().write(to: url) }
        let handle = try FileHandle(forWritingTo: url)
        // Takes no room on the disk.
        try handle.truncate(atOffset: 1 << 31)
        try handle.close()
        await #expect(throws: BoardStoreError.unsafePackage(url.lastPathComponent)) {
            try await library.importPackage(at: package, folder: nil, password: password)
        }
    }

    @Test func aPackageWithALinkForItsKeyFileIsNotImported() async throws {
        let fixture = VaultFixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.locked(in: library)
        try await library.unlock(board.id, password: password)
        let package = fixture.root.appending(path: "sent.anycolour")
        try await library.copy(board.id, to: package)
        let (vault, outside) = (package.appending(path: "vault.json"), fixture.root.appending(path: "outside"))
        try FileManager.default.moveItem(at: vault, to: outside)
        try FileManager.default.createSymbolicLink(at: vault, withDestinationURL: outside)
        await #expect(throws: BoardStoreError.unsafePackage("vault.json")) {
            try await library.importPackage(at: package, folder: nil, password: password)
        }
    }
}
