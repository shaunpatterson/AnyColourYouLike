import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

/// Two ends of a connection inside one process, with the same size limits as the network.
@MainActor
final class InMemoryLink: CollaborationLink {
    var messageLimit = CollaborationMessage.sizeLimit
    var onMessage: ((Data) -> Void)?
    var onClose: (() -> Void)?
    private(set) var isClosed = false
    private(set) var received: [Data] = []
    private var other: InMemoryLink?

    static func pair() -> (host: InMemoryLink, guest: InMemoryLink) {
        let (a, b) = (InMemoryLink(), InMemoryLink())
        (a.other, b.other) = (b, a)
        return (a, b)
    }

    func send(_ message: Data) {
        guard !isClosed, let other, !other.isClosed else { return }
        guard message.count <= other.messageLimit else {
            other.hangUp()
            hangUp()
            return
        }
        other.received.append(message)
        other.onMessage?(message)
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        other?.hangUp()
    }

    private func hangUp() {
        guard !isClosed else { return }
        isClosed = true
        onClose?()
    }
}

/// The open boards look the same, whatever each library calls them.
@MainActor
func sameBoard(_ a: AppModel, _ b: AppModel) -> Bool {
    guard var mine = a.editor?.board, let theirs = b.editor?.board else { return false }
    mine.id = theirs.id
    return mine == theirs
}

@MainActor
func liveModel() throws -> AppModel {
    try AppModel(root: FileManager.default.temporaryDirectory.appending(path: "live-\(UUID().uuidString)"))
}

@MainActor
func hosting(_ title: String) async throws -> (AppModel, CollaborationSession) {
    let host = try liveModel()
    await host.newBoard()
    host.editor?.rename(title)
    let session = try #require(await host.hostSession())
    return (host, session)
}

@MainActor
@discardableResult
func join(_ session: CollaborationSession) async throws -> (AppModel, CollaborationSession) {
    let guest = try liveModel()
    let link = InMemoryLink.pair()
    session.admit(link.host)
    let joined = guest.joinSession(over: link.guest)
    try await eventually("the board arrives") { joined.phase == .joined }
    return (guest, joined)
}
