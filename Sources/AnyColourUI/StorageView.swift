import AnyColourCore
import SwiftUI

/// The way to the Storage page, for the library's menu and the menu bar.
struct StorageItem: MenuContent {
    let storage: StorageSession

    var entries: [MenuEntry] {
        MenuCommand("Storage…") { storage.isShown = true }.accessibilityIdentifier("storage")
    }
}

/// The Storage sheet. On the window, because the library may be hidden behind a board.
struct StoragePresentation: ViewModifier {
    @Bindable var storage: StorageSession

    func body(content: Content) -> some View {
        content.sheet(isPresented: $storage.isShown, onDismiss: storage.closed) { StorageView(storage: storage) }
    }
}

/// What each board takes, largest first.
private struct StorageView: View {
    @Bindable var storage: StorageSession
    @State private var confirmingEmpty = false

    #if os(macOS)
        private static let device = "This Mac"
    #else
        private static let device = "This iPad"
    #endif

    var body: some View {
        NavigationStack(path: $storage.path) {
            // Boards are looked into as they come into sight, which a list does row by row.
            List {
                if let found = storage.found { sections(found) } else { ProgressView("Measuring…") }
            }
            .navigationTitle("Storage")
            .navigationDestination(for: StorageSession.Page.self) { page in
                switch page {
                case .board(let id): BoardStorageView(storage: storage, board: id)
                case .smaller(let id): MakeSmallerView(storage: storage, board: id)
                }
            }
            .toolbar { DoneButton(storage: storage) }
        }
        .sheetSize(width: 480, height: 560)
        .task { await storage.refresh() }
        .alert("Delete everything in Recently Deleted?", isPresented: $confirmingEmpty) {
            Button("Delete", role: .destructive) { Task { await storage.emptyRecentlyDeleted() } }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func sections(_ found: LibraryStorage) -> some View {
        Section {
            LabeledContent("On \(Self.device)", value: StorageSession.words(found.total))
                .accessibilityIdentifier("storageTotal")
            if let free = storage.freeSpace() { LabeledContent("Free Space", value: StorageSession.words(free)) }
        }
        Section("Boards") {
            if storage.rows.isEmpty { Text("There are no boards yet.").foregroundStyle(.secondary) }
            ForEach(storage.rows) { row in
                if storage.isHidden(row.info) {
                    BoardRow(storage: storage, row: row)
                } else {
                    NavigationLink(value: StorageSession.Page.board(row.id)) { BoardRow(storage: storage, row: row) }
                        .accessibilityIdentifier("storage-\(row.info.title)")
                }
            }
        }
        Section {
            if !storage.deleted.isEmpty { recentlyDeleted }
            LabeledContent("Everything Else", value: StorageSession.words(found.rest + unlisted(found)))
        } footer: {
            Text("Everything Else is My Shapes, settings, and what sync remembers.")
        }
    }

    private var recentlyDeleted: some View {
        HStack {
            LabeledContent(
                "Recently Deleted", value: StorageSession.words(storage.deleted.reduce(0) { $0 + $1.bytes }))
            Button("Empty", role: .destructive) { confirmingEmpty = true }
                .hitTarget()
                .buttonStyle(.borderless)
                .accessibilityLabel("Empty Recently Deleted")
                .accessibilityIdentifier("storageEmpty")
        }
    }

    /// Packages the library does not know of.
    private func unlisted(_ found: LibraryStorage) -> Int {
        let known = (storage.rows + storage.deleted).reduce(0) { $0 + $1.bytes }
        return max(0, found.boards.values.reduce(0, +) - known)
    }
}

/// A way out of every page of the sheet.
struct DoneButton: ToolbarContent {
    let storage: StorageSession

    var body: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { storage.isShown = false }.accessibilityIdentifier("storageDone")
        }
    }
}

private struct BoardRow: View {
    let storage: StorageSession
    let row: StorageSession.Row

    var body: some View {
        LabeledContent {
            Text(StorageSession.words(row.bytes))
        } label: {
            HStack {
                Text(row.info.title).lineLimit(2)
                LockBadge(info: row.info)
            }
            if storage.isHidden(row.info) {
                Text("Open it to see what takes the space.")
            } else if let board = storage.boards[row.id] {
                Text(Self.summary(board))
            }
        }
        .task(id: storage.measurement) { await storage.look(into: row.id) }
    }

    private static func summary(_ board: BoardStorage) -> String {
        board.parts.sorted { $0.value > $1.value }
            .map { "\($0.key.title) \(StorageSession.words($0.value))" }
            .joined(separator: " · ")
    }
}

extension StoragePart {
    var title: String {
        switch self {
        case .video: "Video"
        case .sound: "Sound"
        case .pictures: "Pictures"
        case .pdfs: "PDFs"
        case .files: "Other Files"
        case .drawing: "Drawing and Text"
        case .versions: "Earlier Versions"
        }
    }

    var icon: String {
        switch self {
        case .video: "film"
        case .sound: "waveform"
        case .pictures: "photo"
        case .pdfs: "doc.richtext"
        case .files: "doc"
        case .drawing: "pencil.tip"
        case .versions: "clock.arrow.circlepath"
        }
    }
}
