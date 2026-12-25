import AnyColourCore
import SwiftUI

public struct RootView: View {
    @Bindable private var model: AppModel
    @Environment(\.scenePhase) private var phase
    @State private var columns = NavigationSplitViewVisibility.automatic

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            LibraryView(model: model)
                // Room for the words of the To Do list.
                .navigationSplitViewColumnWidth(min: 220, ideal: 260)
                #if os(iOS)
                    .modifier(LibraryAudienceBar(model: model))
                #endif
        } detail: {
            if let controller = model.controller {
                BoardView(model: model, controller: controller, panels: BoardPanels())
                    .id(model.openID)
            } else {
                boards.safeAreaInset(edge: .top, spacing: 0) { AudienceBar(model: model) }
            }
        }
        .task {
            await model.refresh()
            // What the app did not get round to before it was last closed.
            model.readable.schedule()
        }
        .modifier(SyncPresentation(syncing: model.syncing))
        .modifier(VaultPresentation(model: model))
        .modifier(NewBoardPresentation(model: model))
        .modifier(ArchivePresentation(archive: model.archive))
        .modifier(CopyPresentation(copies: model.copies))
        .modifier(StoragePresentation(storage: model.storage))
        .modifier(LongTaskPresentation(tasks: [model.work, model.archive.work]))
        .modifier(UnsupportedDeviceNotice())
        .modifier(ToDoClockwork(model: model))
        .modifier(ClipboardWatch(model: model))
        .onChange(of: model.toDos.sight) { _, sight in show(sight) }
        #if os(iOS)
            // An open board gets the whole screen; the library is one tap away.
            .onChange(of: model.openID) { _, open in columns = open == nil ? .automatic : .detailOnly }
        #endif
        .onChange(of: phase) { _, next in
            // The day may have changed since, or what the system's settings allow.
            if next == .active { model.toDos.follow() }
            if next != .inactive { model.readable.note(isAway: next == .background) }
            #if os(iOS)
                // From now on, and not only once the task gets its turn.
                let time = BackgroundTime("Saving")
            #endif
            Task {
                if next == .background { await model.closeIfLocked() }
                await model.flush()
                await model.readable.leave()
                #if os(iOS)
                    time.end()
                #endif
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(model.error ?? "")
        }
    }

    /// What there is to do with no board open.
    @ViewBuilder private var boards: some View {
        if model.showsToDos {
            ToDoPage(model: model)
        } else if !model.boards.isEmpty, model.filter != .recentlyDeleted {
            BoardGrid(model: model)
        } else {
            ContentUnavailableView {
                Label("No Board Open", systemImage: "square.on.square.dashed")
            } actions: {
                Button("New Board") { Task { await model.askForNewBoard(in: .standard) } }
                    .accessibilityIdentifier("emptyNewBoard")
                if model.filter == .all, model.query.isEmpty {
                    Button("Start Here") { Task { await model.startHere() } }
                        .accessibilityIdentifier("emptyStartHere")
                }
            }
        }
    }

    private func show(_ sight: ToDoSession.Sight?) {
        guard let sight else { return }
        if sight.isList {
            // Beside an open board the list is in the library, which may be hidden.
            columns = model.openID == nil ? .automatic : .all
        } else {
            #if os(iOS)
                columns = .detailOnly
            #endif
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
                ForEach(editor.board.scenes) { row($0) }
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
        .sheetSize(width: 380, height: 320)
    }

    private func row(_ scene: BoardScene) -> some View {
        HStack {
            TextField("Name", text: Binding(get: { scene.name }, set: { editor.renameScene(scene.id, to: $0) }))
            Button("Show \(scene.name)", systemImage: "eye") {
                model.show(scene.rect)
                dismiss()
            }
            Button("Move \(scene.name) Up", systemImage: "arrow.up") { editor.moveScene(scene.id, by: -1) }
            Button("Move \(scene.name) Down", systemImage: "arrow.down") { editor.moveScene(scene.id, by: 1) }
            Button("Delete \(scene.name)", systemImage: "trash", role: .destructive) { editor.removeScene(scene.id) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}
