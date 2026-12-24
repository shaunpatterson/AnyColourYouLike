import AnyColourCore
import SwiftUI

/// What takes the space on one board.
struct BoardStorageView: View {
    /// More than anybody would look through.
    private static let shown = 30

    let storage: StorageSession
    let board: UUID

    private var info: BoardInfo? { storage.info(board) }

    var body: some View {
        Form {
            if let info, storage.isHidden(info) {
                Text("This board is locked. Open it to see what takes the space.")
            } else if let found = storage.boards[board] {
                parts(found)
                Section {
                    NavigationLink("Make Smaller…", value: StorageSession.Page.smaller(board))
                        .disabled(storage.work.isRunning)
                        .accessibilityIdentifier("makeSmaller")
                }
                if !found.files.isEmpty { largest(found) }
            } else {
                ProgressView()
            }
        }
        .formStyle(.grouped)
        .navigationTitle(info?.title ?? "")
        .toolbar { DoneButton(storage: storage) }
        .task(id: storage.measurement) { await storage.look(into: board) }
    }

    private func parts(_ found: BoardStorage) -> some View {
        Section {
            LabeledContent("Total", value: StorageSession.words(found.total)).fontWeight(.semibold)
            ForEach(StoragePart.allCases.filter { found.parts[$0] != nil }, id: \.self) { part in
                LabeledContent {
                    Text(StorageSession.words(found.parts[part] ?? 0))
                } label: {
                    Label(part.title, systemImage: part.icon)
                }
            }
        } footer: {
            if found.parts[.versions] != nil {
                Text(
                    """
                    Earlier Versions counts files that only they still use, and what was undone since the board was \
                    opened.
                    """)
            }
        }
    }

    private func largest(_ found: BoardStorage) -> some View {
        Section("Largest Items") {
            ForEach(found.files.prefix(Self.shown)) { file in StoredFileRow(storage: storage, board: board, file: file)
            }
        }
    }
}

private struct StoredFileRow: View {
    private static let side = 44.0

    let storage: StorageSession
    let board: UUID
    let file: StoredFile
    @State private var picture: CGImage?

    /// A cover hides what it is called too.
    private var name: String {
        if file.isCovered { return "Covered Item" }
        if let words = file.names.first(where: { !$0.isEmpty }) { return words }
        return file.part == .pdfs ? "PDF" : "Picture"
    }

    var body: some View {
        HStack {
            Group {
                if let picture {
                    Image(decorative: picture, scale: 1).resizable().scaledToFill()
                } else {
                    Image(systemName: file.part.icon).foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .frame(width: Self.side, height: Self.side)
            .background(.quaternary)
            .clipShape(.rect(cornerRadius: 6))
            VStack(alignment: .leading) {
                Text(name).lineLimit(2)
                Text(details).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Show on Board") { Task { await storage.showOnBoard(file, board: board) } }
                .buttonStyle(.borderless)
                .hitTarget()
                .accessibilityLabel("Show \(name) on Board")
                .accessibilityIdentifier("showOnBoard")
        }
        .task(id: file.asset) { picture = await storage.picture(of: file, on: board) }
    }

    private var details: String {
        let size = StorageSession.words(file.bytes)
        return file.items.count == 1 ? size : "\(size), used \(file.items.count) times"
    }
}
