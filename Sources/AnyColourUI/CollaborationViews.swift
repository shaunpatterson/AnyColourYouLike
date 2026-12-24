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

/// The host's code, for others to type.
private struct JoinCodeView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let session = model.collaboration, let code = session.passcode {
                    Text("On the other device choose Share Live, then Join a Nearby Board, and enter")
                        .multilineTextAlignment(.center)
                    Text(code)
                        .font(.system(size: 44, weight: .bold, design: .monospaced))
                        .textSelection(.enabled)
                        .accessibilityIdentifier("joinCode")
                    Text(CollaborationItems.status(of: session))
                        .foregroundStyle(.secondary)
                    Button("Stop Sharing", role: .destructive) {
                        model.stopCollaboration()
                        dismiss()
                    }
                } else {
                    Text("Sharing has stopped.")
                }
            }
            .padding()
            .navigationTitle("Share Live")
            .toolbar { Button("Done") { dismiss() } }
        }
        .sheetSize(width: 340, height: 280)
    }
}

/// Picks a board somebody nearby is sharing and asks for its code.
private struct JoinView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var browser = CollaborationBrowser()
    @State private var chosen: NearbyBoard.ID?
    @State private var code = ""

    private var board: NearbyBoard? { browser.boards.first { $0.id == chosen } }

    var body: some View {
        NavigationStack {
            Form {
                nearby
                Section("Code shown on the host") {
                    TextField("Code", text: $code)
                        .autocorrectionDisabled()
                        #if os(iOS)
                            .textInputAutocapitalization(.characters)
                        #endif
                        .accessibilityIdentifier("joinCodeField")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Join a Nearby Board")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Join", action: join)
                        .disabled(
                            board == nil
                                || CollaborationNetwork.normalized(code).count != CollaborationNetwork.codeLength)
                }
            }
        }
        .sheetSize(width: 380, height: 360)
        .onAppear { browser.start() }
        .onDisappear { browser.stop() }
    }

    private var nearby: some View {
        Section("Nearby boards") {
            if let problem = browser.problem {
                Text(problem)
            } else if browser.boards.isEmpty {
                Text("Looking…").foregroundStyle(.secondary)
            }
            ForEach(browser.boards) { found in
                Button {
                    chosen = found.id
                } label: {
                    HStack {
                        Text(found.name)
                        Spacer()
                        // The selected trait below says the same to VoiceOver.
                        if chosen == found.id { Image(systemName: "checkmark").accessibilityHidden(true) }
                    }
                }
                .accessibilityAddTraits(chosen == found.id ? .isSelected : [])
            }
        }
    }

    private func join() {
        guard let board else { return }
        model.joinLive(board.endpoint, code: code)
        dismiss()
    }
}
