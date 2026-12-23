import AnyColourCore
import SwiftUI

public struct RootView: View {
    @Bindable private var model: AppModel
    @Environment(\.scenePhase) private var phase

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        NavigationSplitView {
            LibraryView(model: model)
        } detail: {
            if let controller = model.controller {
                BoardView(model: model, controller: controller)
                    .id(controller.editor.board.id)
            } else {
                ContentUnavailableView {
                    Label("No Board Open", systemImage: "square.on.square.dashed")
                } actions: {
                    Button("New Board") { Task { await model.newBoard() } }
                        .accessibilityIdentifier("emptyNewBoard")
                }
            }
        }
        .task { await model.refresh() }
        .onChange(of: phase) { Task { await model.flush() } }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(model.error ?? "")
        }
    }
}

struct ScenesView: View {
    let model: AppModel
    let editor: Editor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(editor.board.scenes) { scene in
                    HStack {
                        TextField(
                            "Name",
                            text: Binding(get: { scene.name }, set: { editor.renameScene(scene.id, to: $0) }))
                        Button("Show", systemImage: "eye") {
                            model.show(scene.rect)
                            dismiss()
                        }
                        Button("Move Up", systemImage: "arrow.up") { editor.moveScene(scene.id, by: -1) }
                        Button("Move Down", systemImage: "arrow.down") { editor.moveScene(scene.id, by: 1) }
                        Button("Delete", systemImage: "trash", role: .destructive) { editor.removeScene(scene.id) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }
            .navigationTitle("Scenes")
            .toolbar {
                Button("Add Scene") {
                    guard let rect = model.visibleRect else { return }
                    editor.addScene(named: "Scene \(editor.board.scenes.count + 1)", rect: rect)
                }
                .accessibilityIdentifier("addScene")
                Button("Done") { dismiss() }
            }
        }
        .frame(minWidth: 380, minHeight: 320)
    }
}
