import Foundation
import LocalAuthentication
import Security

/// Where a device keeps the keys of its encrypted boards. Replaced in tests.
protocol BoardKeyKeeper: Sendable {
    func save(_ key: Data, for board: UUID) throws
    /// Asks the device owner to prove who they are, then looks the key up.
    func key(for board: UUID, reason: String) async -> KeptKey
    func remove(_ board: UUID)
}

enum KeptKey: Equatable, Sendable {
    case key(Data)
    /// There is none, or this device can no longer read it. The password is needed.
    case missing
    /// The person turned the question down.
    case refused
}

/// The system keychain. Keys never leave the device, and go when its passcode is turned off.
///
/// A Mac app that is not signed with an identity, such as one started by `swift run`, may not keep keys that
/// need the owner. Nothing is saved then, and the board asks for its password each time.
struct DeviceKeychain: BoardKeyKeeper {
    struct Failure: Error { var status: OSStatus }

    private static let service = "io.github.shaunpatterson.anycolour.board-key"

    private func query(_ board: UUID) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service,
            kSecAttrAccount: board.uuidString, kSecUseDataProtectionKeychain: true,
        ]
    }

    /// Face ID, Touch ID or the passcode, whichever the person uses.
    private static var ownerOnly: SecAccessControl? {
        SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .userPresence, nil)
    }

    func save(_ key: Data, for board: UUID) throws {
        guard let ownerOnly = Self.ownerOnly else { throw Failure(status: errSecParam) }
        remove(board)
        var item = query(board)
        item[kSecAttrAccessControl] = ownerOnly
        item[kSecValueData] = key
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    func remove(_ board: UUID) { SecItemDelete(query(board) as CFDictionary) }

    func key(for board: UUID, reason: String) async -> KeptKey {
        let quiet = LAContext()
        quiet.interactionNotAllowed = true
        // Without this look first, people would be asked for Face ID and then for the password as well.
        guard read(board, quiet).status != errSecItemNotFound, let ownerOnly = Self.ownerOnly else { return .missing }
        let context = LAContext()
        do {
            guard
                try await context.evaluateAccessControl(ownerOnly, operation: .useItem, localizedReason: reason)
            else { return .refused }
        } catch LAError.userCancel, LAError.appCancel, LAError.systemCancel {
            return .refused
        } catch {
            return .missing
        }
        return read(board, context).key.map(KeptKey.key) ?? .missing
    }

    private func read(_ board: UUID, _ context: LAContext) -> (status: OSStatus, key: Data?) {
        var item = query(board)
        item[kSecReturnData] = true
        item[kSecUseAuthenticationContext] = context
        var found: CFTypeRef?
        let status = SecItemCopyMatching(item as CFDictionary, &found)
        return (status, found as? Data)
    }
}
