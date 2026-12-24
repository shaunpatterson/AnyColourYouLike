import AnyColourCore
import Foundation

public extension AppModel {
    /// Whether this board may be shown now: it is not locked, or its owner has just confirmed.
    /// An encrypted board can then be read until it is closed.
    func mayOpen(_ id: UUID, reason: String) async -> Bool {
        guard let info = await library.info(id), info.locked == true else { return true }
        return info.encrypted == true ? await unlock(info, reason: reason) : await authenticate(reason)
    }

    /// Tries the key kept on this device, and asks for the password if that does not open the board.
    private func unlock(_ info: BoardInfo, reason: String) async -> Bool {
        do {
            switch await vault.keys.key(for: info.id, reason: reason) {
            case .refused: return false
            case .key(let data):
                guard let key = BoardKey(data: data) else { break }
                try await library.unlock(info.id, with: key)
                return true
            case .missing: break
            }
        } catch VaultError.wrongKey {
            // Left from an earlier lock. The password gives the right one.
        } catch {
            self.error = Self.words(for: error)
            return false
        }
        return await vault.ask(.open, title: info.title) { [self] password in
            vault.keep(try await library.unlock(info.id, password: password), for: info.id)
        }
    }

    /// Does something with a board that needs its owner if it is locked.
    internal func withOwner(of id: UUID, reason: String, _ work: () async throws -> Void) async {
        await library.hold(id)
        if await mayOpen(id, reason: reason) { await attempt(work) }
        await library.release(id)
    }

    // MARK: Locking

    /// Asks for a password and encrypts the board with it.
    func lock(_ id: UUID) async {
        guard let info = await library.info(id), info.encrypted != true else { return }
        // Otherwise anyone could take over a board locked by its owner, by giving it a password of their own.
        guard await mayOpen(id, reason: "Encrypt this board") else { return }
        await encrypt(info, .encrypt)
    }

    /// Suggests, once, encrypting a board that was locked before boards could be.
    internal func offerEncryption(of id: UUID) async {
        guard let info = await library.info(id), info.locked == true, info.encrypted != true,
            info.encryptionOffered != true, editor?.board.id == id
        else { return }
        try? await library.noteEncryptionOffered(id)
        Task { await encrypt(info, .offer) }
    }

    private func encrypt(_ info: BoardInfo, _ purpose: VaultRequest.Purpose) async {
        guard
            await vault.ask(
                purpose, title: info.title,
                { [self] password in
                    do { try await encrypt(info.id, password: password) } catch VaultError.leftover {
                        // Encrypted all the same, so there is nothing to ask again.
                        error = VaultError.leftover.errorDescription
                    }
                })
        else { return }
        await refresh()
        guard syncing.folderName != nil else { return }
        // The board may still be in the folder, for anybody there to read.
        await syncing.syncNow()
        if let problem = syncing.problem {
            error = "The board is encrypted here, but its copy is still in the sync folder. \(problem)"
        }
    }

    /// Encrypts the board, along with everything the app keeps of it elsewhere.
    internal func encrypt(_ id: UUID, password: String) async throws {
        await flush()
        await library.hold(id)
        let result = await syncing.paused { [self] in
            let (key, isClean) = try await library.encrypt(
                id, password: password, replica: await syncing.engine.replica(of: id))
            vault.keep(key, for: id)
            forgetContents(of: id)
            forgetStyleWords()
            scratch.removePreviews()
            do { try await syncing.engine.forgetContents(of: id) } catch { throw VaultError.leftover }
            guard isClean else { throw VaultError.leftover }
        }
        await library.release(id)
        try result.get()
    }

    /// Forgets what is kept in memory of a board to show or search it while it is closed.
    internal func forgetContents(of id: UUID) {
        inkText.forgetReadings(of: id)
        thumbnails[id] = nil
    }

    func removeLock(_ id: UUID) async {
        guard let info = await library.info(id), info.locked == true else { return }
        await library.hold(id)
        if await mayOpen(id, reason: "Remove the lock from this board") {
            await attempt {
                if info.encrypted == true { try await decrypt(id) } else { try await library.setLocked(id, false) }
            }
        } else if info.encrypted != true {
            error = "Your identity could not be confirmed, so nothing changed."
        }
        await library.release(id)
    }

    private func decrypt(_ id: UUID) async throws {
        await flush()
        let result = await syncing.paused { [self] in
            if let replica = try await library.replica(of: id) {
                try await syncing.engine.restore(replica: replica, of: id)
            }
            do { try await library.decrypt(id) } catch {
                try? await syncing.engine.forgetContents(of: id)
                throw error
            }
            vault.keys.remove(id)
        }
        try result.get()
    }

    func changePassword(_ id: UUID) async {
        guard let info = await library.info(id), info.encrypted == true else { return }
        await library.hold(id)
        if await mayOpen(id, reason: "Change this board’s password") {
            _ = await vault.ask(.change, title: info.title) { [self] password in
                try await library.changePassword(id, to: password)
            }
        }
        await library.release(id)
    }

    /// Puts a locked board away when the app leaves the screen.
    func closeIfLocked() async {
        guard let id = editor?.board.id, await library.info(id)?.locked == true else { return }
        await close()
    }

    /// What to tell the person about `error`.
    nonisolated internal static func words(for error: any Error) -> String {
        (error as? any LocalizedError)?.errorDescription ?? String(describing: error)
    }
}
