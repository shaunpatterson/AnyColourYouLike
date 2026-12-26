import AnyColourCore
import SwiftUI

/// Which live sharing sheet is open over the board.
enum CollaborationSheet: String, Identifiable {
    case code, join
    var id: String { rawValue }
}

/// Kept on the board, not the toolbar, which may fold its items away.
struct CollaborationPresentation: ViewModifier {
    let model: AppModel
    @Binding var sheet: CollaborationSheet?

    func body(content: Content) -> some View {
        content.sheet(item: $sheet) { sheet in
            switch sheet {
            case .code: JoinCodeView(model: model)
            case .join: JoinView(model: model)
            }
        }
    }
}

/// The toolbar's live sharing menu.
struct CollaborationMenu: View {
    let model: AppModel
    let panels: BoardPanels

    var body: some View {
        Menu {
            CollaborationItems(model: model, panels: panels)
        } label: {
            label
        }
        .accessibilityIdentifier("shareLive")
    }

    @ViewBuilder private var label: some View {
        if let session = model.collaboration {
            Label("\(session.participants)", systemImage: "person.2.wave.2.fill")
                .labelStyle(.titleAndIcon)
                .accessibilityLabel("Share Live, " + CollaborationItems.status(of: session))
        } else {
            Label("Share Live", systemImage: "person.2.wave.2")
        }
    }
}

/// Share or join, who is here, and how to stop.
struct CollaborationItems: MenuContent {
    let model: AppModel
    let panels: BoardPanels

    var entries: [MenuEntry] {
        if let session = model.collaboration {
            live(session)
        } else {
            MenuCommand("Share This Board") {
                Task {
                    await model.shareLive()
                    if model.collaboration?.passcode != nil { panels.collaboration = .code }
                }
            }
            .accessibilityIdentifier("shareBoard")
            MenuCommand("Join a Nearby Board…") { panels.collaboration = .join }
                .accessibilityIdentifier("joinBoard")
        }
    }

    @MenuBuilder private func live(_ session: CollaborationSession) -> [MenuEntry] {
        Self.status(of: session)
        if session.passcode != nil {
            MenuCommand("Show Join Code") { panels.collaboration = .code }
        }
        MenuCommand(session.isHost ? "Stop Sharing" : "Leave") { model.stopCollaboration() }.destructive()
            .named("Stop Sharing or Leave")
            .accessibilityIdentifier("stopSharing")
    }

    static func status(of session: CollaborationSession) -> String {
        if session.phase == .joining { return "Connecting…" }
        return session.participants == 1 ? "1 person on this board" : "\(session.participants) people on this board"
    }
}
