import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var model: AppModel
    @State private var renaming: BoardInfo?
    @State private var renamingFolder: Folder?
    @State private var addingFolder = false
    @State private var name = ""
    @State private var importingBoard = false
    @State private var tagging: BoardInfo?
    @State private var confirmingEmpty = false
    @State private var showingAbout = false
    @State private var training = false

    var body: some View {
        list
            .searchable(text: $model.query, prompt: "Search boards")
            .safeAreaInset(edge: .bottom, spacing: 0) { CopyLineButton(copies: model.copies) }
            .fileImporter(isPresented: $importingBoard, allowedContentTypes: [.folder, .package]) { result in
                if case .success(let url) = result { Task { await model.importBoard(from: url) } }
            }
            .toolbar {
                Button("New Board", systemImage: "square.and.pencil") {
                    Task { await model.askForNewBoard(in: .standard) }
                }
                .accessibilityIdentifier("newBoard")
                options
            }
            .sheet(isPresented: $training) { GymView(coach: model.writing) }
            .sheet(isPresented: $showingAbout) { AboutSheet() }
            .alert("Tags", isPresented: presence($tagging), presenting: tagging) { info in
                TextField("Words separated by spaces", text: $name)
                Button("Save") { Task { await model.setTags(info.id, from: name) } }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Delete everything in Recently Deleted?", isPresented: $confirmingEmpty) {
                Button("Delete", role: .destructive) { Task { await model.emptyRecentlyDeleted() } }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Rename Board", isPresented: presence($renaming), presenting: renaming) { info in
                TextField("Name", text: $name)
                Button("Rename") { Task { await model.rename(info.id, to: name) } }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Rename Folder", isPresented: presence($renamingFolder), presenting: renamingFolder) { folder in
                TextField("Name", text: $name)
                Button("Rename") { Task { await model.renameFolder(folder.id, to: name) } }
                Button("Cancel", role: .cancel) {}
            }
            .alert("New Folder", isPresented: $addingFolder) {
                TextField("Name", text: $name)
                Button("Create") { Task { await model.createFolder(named: name) } }
                Button("Cancel", role: .cancel) {}
            }
    }

    // Apart, as the compiler gives up on all of it in one expression.
    private var list: some View {
        List {
            if model.copies.isSuggesting { CopySuggestion(model: model) }
            Section("Library") {
                filterRow("All Boards", "square.grid.2x2", .all)
                filterRow("Favorites", "star", .favorites)
                filterRow("To Do", "checklist", .toDo).accessibilityIdentifier("toDo")
                filterRow("Recently Deleted", "trash", .recentlyDeleted)
                ForEach(model.folders) { folder in
                    filterRow(path(folder), "folder", .folder(folder.id))
                        .contextMenu {
                            Button("Rename Folder") {
                                name = folder.name
                                renamingFolder = folder
                            }
                            Button("Delete Folder", role: .destructive) {
                                Task { await model.deleteFolder(folder.id) }
                            }
                        }
                }
            }
            if !model.showsToDos {
                Section("Boards") {
                    ForEach(model.boards) { info in boardRow(info) }
                }
            } else if model.openID != nil {
                // With no board open it has the whole of the window beside this.
                ToDoSections(model: model)
            }
        }
    }

    private var options: some View {
        Menu("Library Options", systemImage: "ellipsis") {
            NewFromTemplateItem(model: model)
            Button("Import Board…") { importingBoard = true }
            Button("Empty Recently Deleted", role: .destructive) { confirmingEmpty = true }
            Button("New Folder") {
                name = ""
                addingFolder = true
            }
            Picker("Sort By", selection: $model.sort) {
                Text("Last Modified").tag(BoardSort.modified)
                Text("Title").tag(BoardSort.title)
            }
            Divider()
            ArchiveItems(archive: model.archive)
            StorageItem(storage: model.storage)
            Divider()
            Button("Sync…") { model.syncing.isShowingSettings = true }.accessibilityIdentifier("sync")
            StartHereItem(model: model)
            Button("Handwriting Gym…") { training = true }.accessibilityIdentifier("gym")
            Button("About Any Colour You Like") { showingAbout = true }.accessibilityIdentifier("about")
        }
    }

    private func presence<T>(_ value: Binding<T?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    private func path(_ folder: Folder) -> String {
        guard let parent = model.folders.first(where: { $0.id == folder.parent }) else { return folder.name }
        return "\(path(parent)) / \(folder.name)"
    }

    private func filterRow(_ title: String, _ icon: String, _ filter: LibraryFilter) -> some View {
        Button {
            model.filter = filter
        } label: {
            Label(title, systemImage: icon).fontWeight(model.filter == filter ? .bold : .regular)
        }
        .buttonStyle(.plain)
    }

    private func boardRow(_ info: BoardInfo) -> some View {
        Button {
            if info.deleted == nil { Task { await model.open(info.id) } }
        } label: {
            HStack {
                Thumbnail(model: model, info: info)
                    .frame(width: 44, height: 32)
                VStack(alignment: .leading) {
                    Text(info.title).fontWeight(model.isOpen(info.id) ? .bold : .regular)
                    Text(info.modified, style: .date).font(.caption).foregroundStyle(.secondary)
                    if let tags = info.tags {
                        Text(tags.map { "#\($0)" }.joined(separator: " ")).font(.caption).foregroundStyle(.tint)
                    }
                }
                Spacer()
                LockBadge(info: info)
                if info.favorite {
                    Image(systemName: "star.fill").foregroundStyle(.yellow).accessibilityLabel("Favorite")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("board-\(info.title)")
        .contextMenu { boardActions(info) }
    }

    @ViewBuilder private func boardActions(_ info: BoardInfo) -> some View {
        if info.deleted == nil {
            Button("Rename") {
                name = info.title
                renaming = info
            }
            Button("Tags…") {
                name = (info.tags ?? []).joined(separator: " ")
                tagging = info
            }
            // They are encrypted too, and come back when the lock is removed.
            .disabled(info.encrypted == true)
            Button("Duplicate") { Task { await model.duplicate(info.id) } }
            LockItems(model: model, info: info)
            Button(info.favorite ? "Remove Favorite" : "Favorite") {
                Task { await model.setFavorite(info.id, !info.favorite) }
            }
            Menu("Move to") {
                Button("No Folder") { Task { await model.move(info.id, to: nil) } }
                ForEach(model.folders) { folder in
                    Button(path(folder)) { Task { await model.move(info.id, to: folder.id) } }
                }
            }
            Button("Delete", role: .destructive) { Task { await model.delete(info.id) } }
        } else {
            Button("Restore") { Task { await model.restore(info.id) } }
            Button("Delete Permanently", role: .destructive) { Task { await model.deletePermanently(info.id) } }
        }
    }
}
