import Foundation

/// What an encrypted board keeps inside itself that is elsewhere for other boards.
struct BoardDetails: Codable, Equatable {
    var tags: [String]?
    /// What sync remembers of the board.
    var replica: Data?
}

/// Moments at which the app could be killed while a lock changes. Tests look at the disk at each.
enum VaultStep: Sendable { case wroteFile, swapped, listed, deletedOld }

/// Encrypting a board that is there already, and back.
///
/// A new package is made beside the old one, and the two change places in one step of the file system, so the
/// board can be opened at every moment. Every `BoardStore` user keeps the same store, so nobody is left holding
/// one that still writes readable files.
///
/// What this does not notice: whoever can write to the disk can put back an earlier `manifest.json.sealed` of the same
/// board and key, whose pictures and ink are still there, or delete versions. They learn nothing by it, but the
/// board opens as it once was. Telling would take a count kept where they cannot change it.
extension BoardStore {
    typealias Watcher = @Sendable (VaultStep) -> Void

    var isLocked: Bool {
        if case .locked = files.access { true } else { false }
    }

    /// The key, while the board is unlocked.
    var key: BoardKey? {
        if case .sealed(let seal) = files.access { seal.key } else { nil }
    }

    func unlock(password: String) throws -> BoardKey {
        let vault = try BoardVault(contentsOf: files.vaultURL)
        let found = try vault.key(password: password)
        files.access = .sealed(BoardSeal(found, board: vault.board))
        return found
    }

    func unlock(with key: BoardKey) throws {
        let vault = try BoardVault(contentsOf: files.vaultURL)
        guard vault.accepts(key) else { throw VaultError.wrongKey }
        files.access = .sealed(BoardSeal(key, board: vault.board))
    }

    /// A board restored from a backup, where it stayed encrypted, still calls itself what the one it was copied from
    /// is called. Now that it can be read, it takes the name of its package: it would be saved over the other one.
    func settle(as id: UUID) throws {
        do {
            // The vault goes on saying which board it was made for, because the encryption depends on that.
            // What sync remembers is about the other board.
            let details = BoardDetails(tags: try details().tags)
            try files.write(JSONEncoder().encode(details), to: BoardFiles.details, flush: F_BARRIERFSYNC)
            try readdress(to: id, among: [:])
        } catch {
            forgetKey()
            throw error
        }
    }

    func forgetKey() {
        guard key != nil else { return }
        files.access = .locked
        forgetSaved()
    }

    /// Makes a package that does not exist yet an encrypted one, so that nothing readable is ever written to it.
    func begin(_ vault: BoardVault, key: BoardKey) throws {
        try files.makeFolders()
        try write(vault, in: files.package)
        files.access = .sealed(BoardSeal(key, board: vault.board))
    }

    /// How to open a copy of this board that is to be called `board`, with the same password.
    func vault(for board: UUID) throws -> BoardVault {
        var vault = try BoardVault(contentsOf: files.vaultURL)
        vault.board = board
        return vault
    }

    func details() throws -> BoardDetails {
        guard try files.exists(BoardFiles.details) else { return BoardDetails() }
        return try JSONDecoder().decode(BoardDetails.self, from: files.read(BoardFiles.details))
    }

    /// Encrypts everything here. Returns where the readable package has gone, for the caller to delete.
    func encrypt(password: String, details: BoardDetails, watcher: Watcher) throws -> (key: BoardKey, old: URL) {
        guard case .plain = files.access else { throw VaultError.locked }
        return try seal(password: password, details: details, watcher: watcher)
    }

    /// Encrypts everything again with a new key. Whoever knew the old password could have worked out the old key,
    /// from this package or from a copy, and could otherwise read whatever is written from now on.
    func changePassword(to password: String, watcher: Watcher) throws -> (key: BoardKey, old: URL) {
        guard key != nil else { throw VaultError.locked }
        return try seal(password: password, details: try details(), watcher: watcher)
    }

    private func seal(password: String, details: BoardDetails, watcher: Watcher) throws -> (key: BoardKey, old: URL) {
        let board = try readManifest().id
        let made = BoardKey()
        let vault = try BoardVault(made, password: password, board: board)
        let old = try rebuild(access: .sealed(BoardSeal(made, board: board)), watcher: watcher) { next in
            try write(vault, in: next.package)
            try next.write(try JSONEncoder().encode(details), to: BoardFiles.details, flush: nil)
        }
        return (made, old)
    }

    /// Makes the board readable again. Returns where the encrypted package has gone.
    func decrypt(watcher: Watcher) throws -> URL {
        guard key != nil else { throw VaultError.locked }
        return try rebuild(access: .plain, watcher: watcher) { _ in }
    }

    /// Makes a package beside this one with the same contents, and puts it in this one's place. `extras` writes what
    /// this one does not have. Nothing fails once they have changed places, so an error means nothing has changed.
    private func rebuild(
        access: BoardFiles.Access, watcher: Watcher, extras: (BoardFiles) throws -> Void
    ) throws -> URL {
        let staging = files.package.deletingLastPathComponent()
            .appending(path: ".\(UUID().uuidString)\(DurableFile.stagingSuffix)", directoryHint: .isDirectory)
        let next = BoardFiles(staging, access: access)
        do {
            try next.makeFolders()
            try extras(next)
            let needed = try Set(Self.objects(usedBy: readManifest()).map(files.location))
            for location in try contents() {
                do {
                    try copy(at: location, into: next, watcher: watcher)
                } catch VaultError.damaged where !needed.contains(location) {
                    // Part of an old version, which no key opens any more. The board itself is whole without it.
                    continue
                }
            }
            // Last, with the flush that makes everything before it permanent too.
            try next.write(files.read(BoardFiles.manifest), to: BoardFiles.manifest, flush: F_FULLFSYNC)
            watcher(.wroteFile)
            try DurableFile.swap(staging, files.package)
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
        files.access = access
        watcher(.swapped)
        return staging
    }

    /// Locations of the ink, pictures and versions. Nothing else belongs to a board, apart from its manifest.
    private func contents() throws -> [String] {
        let kinds = [".json", ".bin"].map { key == nil ? $0 : $0 + BoardSeal.suffix }
        return try files.list(BoardFiles.objects)
            .filter { file in kinds.contains(where: file.hasSuffix) && Self.isCollectable(file) }
            + files.list(BoardFiles.versions).filter(isVersion)
    }

    /// The path in a plain package of a file found here.
    private func plainPath(of location: String, holding data: Data) -> String {
        guard key != nil else { return location }
        let path = String(location.dropLast(BoardSeal.suffix.count))
        guard path.hasPrefix(BoardFiles.objects), let dot = path.lastIndex(of: ".") else { return path }
        // Their real names are the hashes of what they hold.
        return "\(BoardFiles.objects)/\(Self.hash(data))\(path[dot...])"
    }

    private func copy(at location: String, into next: BoardFiles, watcher: Watcher) throws {
        try autoreleasepool {
            let data = try files.read(at: location)
            let path = plainPath(of: location, holding: data)
            try next.write(data, to: path, flush: nil)
            // The original is about to go, so make sure this can take its place.
            guard try next.read(path) == data else { throw VaultError.damaged }
        }
        watcher(.wroteFile)
    }

    private func write(_ vault: BoardVault, in package: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try DurableFile.replace(
            package.appending(path: BoardFiles.vault), with: encoder.encode(vault), flush: F_FULLFSYNC)
    }

    /// Copies the board as it now is, without its history or any picture that only the history has.
    /// The copy of an encrypted board is encrypted too, and has the same password.
    func copy(to package: URL) throws {
        try FileManager.default.createDirectory(
            at: package.appending(path: BoardFiles.objects), withIntermediateDirectories: true)
        var locations = try [files.location(BoardFiles.manifest)]
        let used = Set(Self.objects(usedBy: try readManifest()))
        for path in used where try Self.isCollectable(path) && files.exists(path) {
            locations.append(try files.location(path))
        }
        if key != nil { locations.append(BoardFiles.vault) }
        for location in locations {
            try FileManager.default.copyItem(
                at: files.package.appending(path: location), to: package.appending(path: location))
        }
    }
}
