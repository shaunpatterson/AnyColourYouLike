import AnyColourCanvas
import AnyColourCore
import Foundation
import Network

#if os(iOS)
    import UIKit
#endif

public extension AppModel {
    // MARK: Live collaboration

    /// Makes the open board joinable through whatever links are then handed to the session.
    @discardableResult
    func hostSession() async -> CollaborationSession? {
        guard let editor else { return nil }
        if let current = collaboration, current.isHost, current.editor === editor { return current }
        stopCollaboration()
        let store = await library.store(for: editor.board.id)
        guard editor === self.editor, collaboration == nil else { return nil }
        let session = CollaborationSession(hosting: editor, store: store)
        attach(session)
        return session
    }

    /// Shares the open board with nearby devices that type the code.
    func shareLive() async {
        guard let session = await hostSession(), session.passcode == nil else { return }
        open(session, code: CollaborationNetwork.makeCode(), name: serviceName)
    }

    /// Lets in whoever knows the code, whether they found the board by its name or were told the address.
    internal func open(_ session: CollaborationSession, code: String, name: String?) {
        do {
            let listener = try CollaborationListener(code: code, name: name)
            session.passcode = code
            session.whenEnded { listener.stop() }
            listener.start(
                onReady: { [weak session] port in session?.port = port.rawValue },
                onLink: { [weak session] link in session?.admit(link) },
                onProblem: { [weak self] problem in self?.error = problem })
        } catch {
            stopCollaboration()
            self.error = "Could not share the board."
        }
    }

    /// Joins the board hosted at the other end of `link`. It arrives as a new board in this library.
    @discardableResult
    func joinSession(over link: any CollaborationLink) -> CollaborationSession {
        stopCollaboration()
        // The new board, until all of it has arrived.
        var partial: UUID?
        var created: UUID?
        let destination = CollaborationSession.Destination(
            prepare: { [self] title in
                let board = try await library.create(title: title)
                (partial, created) = (board.id, board.id)
                await refresh()
                return await library.store(for: board.id)
            },
            open: { [self] board in
                var copy = board
                copy.id = created ?? board.id
                try await library.store(for: copy.id).save(copy)
                partial = nil
                await open(copy.id)
                guard let editor, editor.board.id == copy.id else { throw CocoaError(.fileReadUnknown) }
                return editor
            })
        let session = CollaborationSession(joining: link, to: destination)
        session.whenEnded { [weak self] in
            guard let self, let id = partial else { return }
            Task { await self.deletePermanently(id) }
        }
        attach(session)
        return session
    }

    /// Stops sharing, or leaves the shared board. The board stays in the library.
    func stopCollaboration() {
        collaboration?.stop()
        collaboration = nil
    }

    /// Joins the board shared at an address somebody typed or pasted, on the same terms as one found nearby.
    internal func joinLive(at typed: String, code: String) throws(HostAddress.Trouble) {
        let address = try HostAddress(typed)
        guard let endpoint = address.endpoint else { throw .notAnAddress }
        joinAddress = address.description
        joinLive(endpoint, code: code)
    }

    internal func joinLive(_ endpoint: NWEndpoint, code: String) {
        let link = NetworkLink(NWConnection(to: endpoint, using: CollaborationNetwork.parameters(code: code)))
        joinSession(over: link)
        link.start()
    }

    private func attach(_ session: CollaborationSession) {
        session.onAsset = { [weak self] name, data in
            if self?.images.add(data, as: name) == false { Task { await self?.loadPosters() } }
        }
        session.onProblem = { [weak self] problem in self?.error = problem }
        session.whenEnded { [weak self, weak session] in
            guard let self, let session, collaboration === session else { return }
            collaboration = nil
            if let reason = session.endReason { error = reason }
        }
        collaboration = session
    }

    /// What others see in their list of boards to join; Bonjour allows 63 bytes.
    private var serviceName: String {
        #if os(iOS)
            let device = UIDevice.current.name
        #else
            let device = Host.current().localizedName ?? "Mac"
        #endif
        var name = "\(editor?.board.title.prefix(30) ?? "Board") · \(device)"
        while name.utf8.count > 63 { name.removeLast() }
        return name
    }
}
