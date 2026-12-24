import AnyColourCore
import Foundation
import Observation

/// Why a password is being asked for.
struct VaultRequest: Identifiable {
    enum Purpose: Equatable {
        case open, encrypt, change
        /// Suggested for a board that is locked but not encrypted.
        case offer
    }

    let id = UUID()
    let purpose: Purpose
    let title: String

    /// Whether a password is being chosen, rather than checked.
    var isNew: Bool { purpose != .open }
}

/// The sheet that asks for a board's password, and the keys this device keeps.
@MainActor
@Observable
final class VaultSession {
    typealias Action = @MainActor (String) async throws -> Void

    private(set) var request: VaultRequest?
    private(set) var isWorking = false
    /// Why the last password was not taken.
    private(set) var problem: String?
    /// Replaced in tests, which must not touch the real keychain.
    @ObservationIgnored var keys: any BoardKeyKeeper = DeviceKeychain()
    @ObservationIgnored private var action: Action?
    @ObservationIgnored private var answer: CheckedContinuation<Bool, Never>?

    /// Shows the sheet until `action` takes a password without throwing, or the person gives up.
    func ask(_ purpose: VaultRequest.Purpose, title: String, _ action: @escaping Action) async -> Bool {
        guard !isWorking else { return false }
        cancel()
        return await withCheckedContinuation { continuation in
            (self.action, answer, problem) = (action, continuation, nil)
            request = VaultRequest(purpose: purpose, title: title)
        }
    }

    func submit(_ password: String) async {
        guard let action, !isWorking else { return }
        (isWorking, problem) = (true, nil)
        do {
            try await action(password)
            isWorking = false
            finish(true)
        } catch {
            isWorking = false
            problem = AppModel.words(for: error)
        }
    }

    func cancel() {
        if !isWorking { finish(false) }
    }

    private func finish(_ isDone: Bool) {
        let waiting = answer
        (request, action, answer, problem) = (nil, nil, nil, nil)
        waiting?.resume(returning: isDone)
    }

    /// Keeps a key where Face ID can reach it. Without that, the board asks for its password, so failing is fine.
    func keep(_ key: BoardKey?, for board: UUID) {
        if let key { try? keys.save(key.data, for: board) }
    }
}
