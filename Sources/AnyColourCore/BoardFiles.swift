import CryptoKit
import Foundation

/// Encrypts and decrypts the files of one board.
struct BoardSeal: Sendable {
    static let suffix = ".sealed"
    private static let magic = Data("ACYLSEAL1".utf8)

    let key: BoardKey
    private let contents: SymmetricKey
    private let names: SymmetricKey

    init(_ key: BoardKey, board: UUID) {
        func derive(_ use: String) -> SymmetricKey {
            HKDF<SHA256>.deriveKey(
                inputKeyMaterial: key.secret, salt: Data(board.uuidString.utf8), info: Data(use.utf8),
                outputByteCount: SHA256.byteCount)
        }
        (self.key, contents, names) = (key, derive("contents"), derive("names"))
    }

    /// `path` is bound to the bytes, so no file can be passed off as another.
    func seal(_ data: Data, as path: String) throws -> Data {
        let box = try AES.GCM.seal(data, using: contents, nonce: AES.GCM.Nonce(), authenticating: Data(path.utf8))
        guard let sealed = box.combined else { throw VaultError.damaged }
        return Self.magic + sealed
    }

    func open(_ data: Data, as path: String) throws -> Data {
        guard data.starts(with: Self.magic),
            let box = try? AES.GCM.SealedBox(combined: data.dropFirst(Self.magic.count)),
            let opened = try? AES.GCM.open(box, using: contents, authenticating: Data(path.utf8))
        else { throw VaultError.damaged }
        return opened
    }

    /// Where the file at `path` goes. Pictures and ink are named by their contents, and anyone who has the same
    /// picture could recognise that name, so it is replaced with one only the key can work out.
    func path(for path: String) -> String {
        let folder = BoardFiles.objects + "/"
        guard path.hasPrefix(folder), let dot = path.lastIndex(of: ".") else { return path + Self.suffix }
        let name = HMAC<SHA256>.authenticationCode(for: Data(path.utf8), using: names)
        return folder + BoardStore.hex(name) + path[dot...] + Self.suffix
    }
}

/// The files of a board package, encrypted or not. Paths are always those of a plain package.
struct BoardFiles {
    enum Access {
        case plain, locked
        case sealed(BoardSeal)
    }

    static let manifest = "manifest.json"
    static let vault = "vault.json"
    static let details = "details.json"
    static let objects = "objects"
    static let versions = "versions"

    let package: URL
    var access: Access

    var vaultURL: URL { package.appending(path: Self.vault) }

    init(_ package: URL) {
        self.init(package, access: Self.isEncrypted(package) ? .locked : .plain)
    }

    init(_ package: URL, access: Access) { (self.package, self.access) = (package, access) }

    /// Either file is enough, so that losing one does not make a board look like an empty plain one.
    static func isEncrypted(_ package: URL) -> Bool {
        [vault, manifest + BoardSeal.suffix].contains {
            FileManager.default.fileExists(atPath: package.appending(path: $0).path)
        }
    }

    /// Where a file is in this package.
    func location(_ path: String) throws -> String {
        switch access {
        case .plain: path
        case .sealed(let seal): seal.path(for: path)
        case .locked: throw VaultError.locked
        }
    }

    func url(_ path: String) throws -> URL { package.appending(path: try location(path)) }

    func exists(_ path: String) throws -> Bool { FileManager.default.fileExists(atPath: try url(path).path) }

    func read(_ path: String) throws -> Data { try read(at: location(path)) }

    /// Reads a file by where it is, for those whose plain path is only known from what they hold.
    func read(at location: String) throws -> Data {
        // Mapped, so that a large PDF need not all be in memory. Files here are never changed, only replaced.
        let data = try Data(contentsOf: package.appending(path: location), options: .mappedIfSafe)
        guard case .sealed(let seal) = access else { return data }
        return try seal.open(data, as: location)
    }

    func write(_ data: Data, to path: String, flush: Int32?) throws {
        let location = try location(path)
        var data = data
        if case .sealed(let seal) = access { data = try seal.seal(data, as: location) }
        try DurableFile.replace(package.appending(path: location), with: data, flush: flush)
    }

    func remove(_ path: String) throws { try FileManager.default.removeItem(at: url(path)) }

    /// Locations in a folder of the package.
    func list(_ folder: String) throws -> [String] {
        let url = package.appending(path: folder)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: url.path).map { "\(folder)/\($0)" }
    }

    func makeFolders() throws {
        for folder in [Self.objects, Self.versions] {
            try FileManager.default.createDirectory(
                at: package.appending(path: folder), withIntermediateDirectories: true)
        }
    }
}
