import AnyColourCore
import Foundation
import Synchronization

@testable import AnyColourUI

/// A keychain in memory, whose owner says yes unless told otherwise.
final class MemoryKeys: BoardKeyKeeper {
    private struct Contents {
        var keys: [UUID: Data] = [:]
        var refuses = false
        var isFull = false
        var asked = 0
    }

    struct Full: Error {}

    private let contents = Mutex(Contents())

    func save(_ key: Data, for board: UUID) throws {
        try contents.withLock {
            guard !$0.isFull else { throw Full() }
            $0.keys[board] = key
        }
    }

    func key(for board: UUID, reason _: String) async -> KeptKey {
        // As the real one, which waits for the person.
        await Task.yield()
        return contents.withLock {
            guard let key = $0.keys[board] else { return .missing }
            $0.asked += 1
            return $0.refuses ? .refused : .key(key)
        }
    }

    func remove(_ board: UUID) { contents.withLock { $0.keys[board] = nil } }

    /// How often the owner has been asked.
    var asked: Int { contents.withLock(\.asked) }

    /// Saves nothing any more.
    func fill() { contents.withLock { $0.isFull = true } }

    func set(refuses: Bool) { contents.withLock { $0.refuses = refuses } }

    subscript(_ board: UUID) -> Data? {
        get { contents.withLock { $0.keys[board] } }
        set { contents.withLock { $0.keys[board] = newValue } }
    }
}

let vaultPassword = "correct horse"

extension AppModel {
    /// Encrypts a board, keeping its key in memory rather than in the person's own keychain.
    @discardableResult
    func encryptForTest(_ id: UUID) async throws -> MemoryKeys {
        let keys = useMemoryKeys()
        try await encrypt(id, password: vaultPassword)
        await refresh()
        return keys
    }

    func useMemoryKeys() -> MemoryKeys {
        if let keys = vault.keys as? MemoryKeys { return keys }
        let keys = MemoryKeys()
        vault.keys = keys
        return keys
    }
}
