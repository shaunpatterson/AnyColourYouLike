import Foundation

/// What an encrypted board keeps inside itself that is elsewhere for other boards.
struct BoardDetails: Codable, Equatable {
    var tags: [String]?
    /// What sync remembers of the board.
    var replica: Data?
}

/// Moments at which the app could be killed while a lock changes. Tests look at the disk at each.
enum VaultStep: Sendable { case wroteFile, swapped, listed, deletedOld, changedPassword }

/// Encrypting a board that is there already, and back.
///
/// A new package is made beside the old one, and the two change places in one step of the file system, so the
/// board can be opened at every moment. Every `BoardStore` user keeps the same store, so nobody is left holding
/// one that still writes readable files.
extension BoardStore {
    /// Ends the name of a package being made, or of one just replaced. `Library` deletes any it finds.
    static let stagingSuffix = ".staging"

    /// Deletes what the app was making, or had replaced, when it was last killed.
    static func deleteStaging(in folder: URL) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where name.hasPrefix(".") && name.hasSuffix(stagingSuffix) {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }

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

    /// Atomic, and the board's key stays the same, so either the old password or the new one works.
    func changePassword(to password: String, watcher: Watcher) throws {
        guard let key else { throw VaultError.locked }
        let board = try BoardVault(contentsOf: files.vaultURL).board
        try write(try BoardVault(key, password: password, board: board), in: files.package)
        watcher(.changedPassword)
    }

    func details() throws -> BoardDetails {
        guard try files.exists(BoardFiles.details) else { return BoardDetails() }
        return try JSONDecoder().decode(BoardDetails.self, from: files.read(BoardFiles.details))
    }

    /// Encrypts everything here. Returns where the readable package has gone, for the caller to delete.
    func encrypt(password: String, details: BoardDetails, watcher: Watcher) throws -> (key: BoardKey, old: URL) {
        guard case .plain = files.access else { throw VaultError.locked }
        let board = try readManifest().id
        let made = BoardKey()
        let vault = try BoardVault(made, password: password, board: board)
        let old = try rebuild(access: .sealed(BoardSeal(made, board: board)), watcher: watcher) { next in
            try write(vault, in: next.package)
            for location in try contents() { try copy(at: location, into: next, watcher: watcher) { _ in location } }
            try next.write(try JSONEncoder().encode(details), to: BoardFiles.details, flush: nil)
        }
        return (made, old)
    }

    /// Makes the board readable again. Returns where the encrypted package has gone.
    func decrypt(watcher: Watcher) throws -> URL {
        guard key != nil else { throw VaultError.locked }
        return try rebuild(access: .plain, watcher: watcher) { next in
            for location in try contents() {
                let path = String(location.dropLast(BoardSeal.suffix.count))
                try copy(at: location, into: next, watcher: watcher) { data in
                    guard path.hasPrefix(BoardFiles.objects), let dot = path.lastIndex(of: ".") else { return path }
                    // Their real names are the hashes of what they hold.
                    return "\(BoardFiles.objects)/\(Self.hash(data))\(path[dot...])"
                }
            }
        }
    }

    /// Fills a package beside this one and puts it in this one's place.
    private func rebuild(access: BoardFiles.Access, watcher: Watcher, fill: (BoardFiles) throws -> Void) throws -> URL {
        let staging = files.package.deletingLastPathComponent()
            .appending(path: ".\(UUID().uuidString)\(Self.stagingSuffix)", directoryHint: .isDirectory)
        let next = BoardFiles(staging, access: access)
        do {
            try next.makeFolders()
            try fill(next)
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

    private func copy(
        at location: String, into next: BoardFiles, watcher: Watcher, naming: (Data) -> String
    ) throws {
        try autoreleasepool {
            let data = try files.read(at: location)
            let path = naming(data)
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
