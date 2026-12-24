import CommonCrypto
import CryptoKit
import Foundation

/// Why an encrypted board stays shut, in words for the person.
public enum VaultError: Error, Equatable, LocalizedError {
    case locked, wrongPassword, wrongKey, weakPassword
    /// Cut short, altered, or put there from another board.
    case damaged
    case unsupported
    /// Settings no copy of this app would have written, such as billions of rounds.
    case unsafeSettings
    /// It is encrypted, but what it was made from is still there.
    case leftover

    public var errorDescription: String? {
        switch self {
        case .locked: "This board is locked. Open it with its password first."
        case .wrongPassword: "That password does not open this board."
        case .wrongKey: "The key kept on this device does not open this board."
        case .weakPassword: "Choose a password of at least \(BoardVault.shortestPassword) characters."
        case .damaged: "This board’s encrypted files are damaged or have been changed, so it cannot be opened."
        case .unsupported: "This board was encrypted by a newer version of the app. Update this one to open it."
        case .unsafeSettings: "This board’s encryption settings are not safe to use, so it was not opened."
        case .leftover:
            "The board is encrypted, but a readable copy of it could not be deleted yet. "
                + "The app will try again the next time it starts."
        }
    }
}

/// The random key that everything on one board is encrypted with.
public struct BoardKey: Equatable, Sendable {
    private static let length = 32

    let secret: SymmetricKey

    init() { secret = SymmetricKey(size: .bits256) }

    public init?(data: Data) {
        guard data.count == Self.length else { return nil }
        secret = SymmetricKey(data: data)
    }

    public var data: Data { secret.withUnsafeBytes { Data($0) } }
}

/// `vault.json`: the board's key, wrapped by its password. This is the only readable file of an encrypted
/// board, and says nothing about what is on it. It may come from a stranger.
struct BoardVault: Codable {
    static let shortestPassword = 8
    static let rounds = 600_000

    private static let formatVersion = 1
    private static let algorithm = "PBKDF2-HMAC-SHA256"
    /// Fewer would be too weak, and more could keep the app busy for minutes.
    private static let allowedRounds = rounds...5_000_000
    private static let saltLength = 16
    /// Nonce, key and tag.
    private static let wrappedLength = 12 + 32 + 16
    private static let sizeLimit = 1 << 14
    private static let purpose = Data("AnyColour board key 1".utf8)

    private struct Version: Decodable { var version: Int }

    struct Stretching: Codable, Equatable {
        var algorithm: String
        var rounds: Int
        var salt: Data
    }

    private var version = formatVersion
    /// The board this is for. Its files are encrypted for it alone, even if another board has the same key.
    var board: UUID
    var stretching: Stretching
    private(set) var wrappedKey: Data
    /// Recognises the key, so that a wrong one is not taken for damage.
    private(set) var keyCheck: Data

    init(_ key: BoardKey, password: String, board: UUID) throws {
        guard password.count >= Self.shortestPassword else { throw VaultError.weakPassword }
        self.board = board
        // A new key is random bytes from the system, which is also what a salt has to be.
        let salt = SymmetricKey(size: SymmetricKeySize(bitCount: Self.saltLength * UInt8.bitWidth))
            .withUnsafeBytes { Data($0) }
        stretching = Stretching(algorithm: Self.algorithm, rounds: Self.rounds, salt: salt)
        let box = try AES.GCM.seal(
            key.data, using: Self.stretch(password, stretching), nonce: AES.GCM.Nonce(), authenticating: Self.purpose)
        guard let wrapped = box.combined else { throw VaultError.damaged }
        (wrappedKey, keyCheck) = (wrapped, Self.check(key))
    }

    init(contentsOf url: URL) throws {
        let data: Data
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            data = try handle.read(upToCount: Self.sizeLimit + 1) ?? Data()
        } catch { throw VaultError.damaged }
        guard data.count <= Self.sizeLimit else { throw VaultError.damaged }
        let decoder = JSONDecoder()
        // Check the version first: a newer layout may not decode at all.
        guard let format = try? decoder.decode(Version.self, from: data) else { throw VaultError.damaged }
        guard format.version == Self.formatVersion else { throw VaultError.unsupported }
        guard let vault = try? decoder.decode(Self.self, from: data) else { throw VaultError.damaged }
        guard vault.stretching.algorithm == Self.algorithm else { throw VaultError.unsupported }
        guard Self.allowedRounds.contains(vault.stretching.rounds), vault.stretching.salt.count == Self.saltLength,
            vault.wrappedKey.count == Self.wrappedLength
        else { throw VaultError.unsafeSettings }
        self = vault
    }

    /// Slow on purpose, so that passwords cannot be tried quickly.
    func key(password: String) throws -> BoardKey {
        let secret = try Self.stretch(password, stretching)
        guard let box = try? AES.GCM.SealedBox(combined: wrappedKey),
            let data = try? AES.GCM.open(box, using: secret, authenticating: Self.purpose)
        else { throw VaultError.wrongPassword }
        guard let found = BoardKey(data: data), accepts(found) else { throw VaultError.damaged }
        return found
    }

    func accepts(_ key: BoardKey) -> Bool { Self.check(key) == keyCheck }

    private static func check(_ key: BoardKey) -> Data {
        Data(HMAC<SHA256>.authenticationCode(for: Data("AnyColour key check".utf8), using: key.secret))
    }

    private static func stretch(_ password: String, _ settings: Stretching) throws -> SymmetricKey {
        // The same letters can be typed as different characters on different keyboards.
        let typed = password.precomposedStringWithCompatibilityMapping
        var derived = [UInt8](repeating: 0, count: SHA256.byteCount)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2), typed, typed.utf8.count, Array(settings.salt), settings.salt.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(settings.rounds), &derived, derived.count)
        guard status == kCCSuccess else { throw VaultError.unsafeSettings }
        return SymmetricKey(data: derived)
    }
}
