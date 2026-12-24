import AnyColourCore
import SwiftUI

/// The toolbar's Assistant menu. When the model cannot be used it says why.
struct AssistantMenu: View {
    let model: AppModel
    let editor: Editor
    let session: AssistantSession

    var body: some View {
        Menu("Assistant", systemImage: "sparkles") {
            let reason = session.model.unavailableReason
            if let reason {
                Section { Text(reason) }
            }
            AssistantActions(model: model, editor: editor, session: session)
                .disabled(reason != nil || session.working != nil)
            if session.working != nil {
                Button("Stop") { session.cancel() }
            }
        }
        .accessibilityIdentifier("assistant")
    }
}

/// What the assistant can do with the board. Apart from the menu, so that a change to the board does not make the
/// menu ask the system again whether the model is there.
private struct AssistantActions: View {
    let model: AppModel
    let editor: Editor
    let session: AssistantSession

    var body: some View {
        Button("Brainstorm…", systemImage: "square.grid.2x2") { session.asking = .brainstorm }
        Button("Mind Map…", systemImage: "point.3.connected.trianglepath.dotted") { session.asking = .mindMap }
        Button("Summarise Board", systemImage: "text.alignleft") {
            session.run("Summarising…") { language in
                await model.summariseBoard(with: language)
                return nil
            }
        }
        .disabled(!editor.board.items.contains { !$0.text.isEmpty })
        Section("Selected Notes") {
            let selected = !editor.assistantNotes.isEmpty
            Button("Make Task Table", systemImage: "checklist") {
                session.run("Finding tasks…") { language in
                    await model.makeTaskTable(with: language)
                    return nil
                }
            }
            .disabled(!selected)
            Menu("Rewrite", systemImage: "pencil.and.outline") {
                rewrite("Proofread", .proofread)
                rewrite("Shorter", .shorter)
                rewrite("Friendlier", .friendlier)
            }
            .disabled(!selected)
        }
    }

    private func rewrite(_ title: String, _ style: RewriteStyle) -> some View {
        Button(title) {
            session.run("Rewriting…") { language in
                await model.rewriteSelection(style, with: language) ? nil : "No changes needed."
            }
        }
    }
}

/// The topic prompt and the progress chip. Kept on the board, not the toolbar, which may fold its items away.
struct AssistantPresentation: ViewModifier {
    let model: AppModel
    @Bindable var session: AssistantSession
    @State private var topic = ""

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) { chip }
            .alert(
                session.asking?.rawValue ?? "",
                isPresented: Binding(get: { session.asking != nil }, set: { if !$0 { session.asking = nil } }),
                presenting: session.asking
            ) { kind in
                TextField("Topic", text: $topic)
                    .accessibilityIdentifier("assistantTopic")
                Button("Create") { create(kind) }
                Button("Cancel", role: .cancel) { topic = "" }
            } message: { _ in
                Text("Generated on this device.")
            }
            .onDisappear { session.cancel() }
    }

    @ViewBuilder private var chip: some View {
        if let label = session.working ?? session.notice {
            HStack(spacing: 12) {
                if session.working != nil {
                    ProgressView().controlSize(.small)
                    Text(label)
                    Button("Stop") { session.cancel() }
                } else {
                    Text(label)
                    Button("OK") { session.notice = nil }
                }
            }
            .padding(12)
            .background(.regularMaterial, in: Capsule())
            .padding(.bottom, 16)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("assistantStatus")
        }
    }

    private func create(_ kind: AssistantTopic) {
        let subject = topic
        topic = ""
        session.run("Thinking…") { language in
            switch kind {
            case .brainstorm: await model.brainstorm(subject, with: language)
            case .mindMap: await model.mindMap(subject, with: language)
            }
            return nil
        }
    }
}
