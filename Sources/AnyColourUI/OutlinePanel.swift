import AnyColourCore
import SwiftUI

/// Where the keys go while the outline is used.
enum OutlineField: Hashable { case search, rows, name }

/// The outline beside the canvas, where there is room for both.
struct OutlineColumn: View {
    let board: BoardContext
    @Environment(\.horizontalSizeClass) private var width

    /// All the buttons beside each other, each big enough for a finger.
    private static let width = 330.0

    var body: some View {
        if let session = board.panels.outline, width != .compact, board.model.presenting == nil {
            OutlinePanel(board: board, session: session).frame(width: Self.width)
            Divider()
        }
    }
}

/// The outline over the canvas in a narrow window, and the picker of rows.
struct OutlinePresentation: ViewModifier {
    let board: BoardContext
    @Environment(\.horizontalSizeClass) private var width

    private var isSheet: Bool { width == .compact && board.panels.outline != nil }

    func body(content: Content) -> some View {
        content
            .sheet(
                isPresented: Binding(
                    get: { isSheet }, set: { if !$0, isSheet { OutlineActions(board: board).close() } })
            ) {
                if let session = board.panels.outline {
                    OutlinePanel(board: board, session: session)
                        .sheet(item: choice(isSheet)) { OutlinePicker(board: board, choice: $0) }
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                        // The board can be looked at and moved meanwhile.
                        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                }
            }
            .sheet(item: choice(!isSheet)) { OutlinePicker(board: board, choice: $0) }
    }

    /// Only one sheet can be shown from each place, so the picker comes from the outline when that is a sheet.
    private func choice(_ isHere: Bool) -> Binding<OutlineChoice?> {
        Binding(
            get: { isHere ? board.panels.choosing : nil },
            set: { if isHere, $0 == nil { board.panels.choosing = nil } })
    }
}

/// The board as a list. Everything here can be done with a keyboard, a switch or a voice.
struct OutlinePanel: View {
    let board: BoardContext
    @Bindable var session: OutlineSession
    @FocusState private var focus: OutlineField?

    private var actions: OutlineActions { OutlineActions(board: board) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            list
        }
        .background(.background)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Outline")
        .onAppear { if focus == nil { focus = .rows } }
        .onChange(of: session.due) { session.refresh() }
        .onChange(of: board.editor.selection) { session.followSelection() }
        .onChange(of: focus) { session.isSearching = focus == .search }
        .onChange(of: session.renaming) { if session.renaming == nil, focus == .name { focus = .rows } }
        .onDisappear { session.isSearching = false }
        .task(id: session.due) {
            await board.model.readHandwriting()
            if !Task.isCancelled { session.read(board.model.inkText.drawings) }
        }
    }

    // MARK: Above the list

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Outline").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Close Outline", systemImage: "xmark") { actions.close() }
                    .accessibilityIdentifier("closeOutline")
            }
            TextField("Search Outline", text: $session.query)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focus, equals: .search)
                .onSubmit { focus = .rows }
                .accessibilityIdentifier("outlineSearch")
            buttons
        }
        .buttonStyle(IconButtonStyle())
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        // Beyond this the buttons would not fit beside each other; holding one shows it large instead.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var buttons: some View {
        HStack(spacing: HitTarget.spacing) {
            Button("Add Note", systemImage: "note.text.badge.plus") { actions.addNote() }
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("outlineAddNote")
            Button("Add Frame", systemImage: "rectangle.dashed.badge.record") { actions.addFrame() }
                .keyboardShortcut("f", modifiers: [.command, .option])
                .accessibilityIdentifier("outlineAddFrame")
            Button("Move Earlier", systemImage: "arrow.up") { actions.move(.earlier) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!actions.canMove(.earlier))
                .accessibilityIdentifier("outlineEarlier")
            Button("Move Later", systemImage: "arrow.down") { actions.move(.later) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!actions.canMove(.later))
                .accessibilityIdentifier("outlineLater")
            Button("Move to Frame…", systemImage: "square.and.arrow.down.on.square") { actions.moveToFrame() }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .disabled(!actions.canChangeFrame)
                .accessibilityIdentifier("outlineMove")
            Button("Connect to…", systemImage: "arrow.right.square") { actions.connect() }
                .keyboardShortcut("l", modifiers: [.command, .option])
                .disabled(!actions.canConnect)
                .accessibilityIdentifier("outlineConnect")
        }
    }

    // MARK: The list

    private var chosen: Binding<UUID?> {
        Binding(
            get: { session.chosen },
            set: { id in
                guard id != session.chosen else { return }
                session.choose(id)
                board.model.revealSelection()
            })
    }

    private var list: some View {
        ScrollViewReader { scroll in
            List(selection: chosen) {
                ForEach(session.rows) { row in
                    OutlineRowView(board: board, session: session, row: row, focus: $focus)
                }
            }
            .listStyle(.plain)
            .overlay { if session.rows.isEmpty { nothing } }
            .focused($focus, equals: .rows)
            .onKeyPress(.return) { rename() }
            .onKeyPress(.leftArrow) { open(false) }
            .onKeyPress(.rightArrow) { open(true) }
            .onKeyPress(.escape) {
                board.panels.canvasFocus += 1
                return .handled
            }
            // A Mac's keyboard sends another character for Delete than SwiftUI has for it.
            .onKeyPress(keys: [.delete, .deleteForward, "\u{7F}"]) { _ in delete() }
            .onChange(of: session.chosen) { if let id = session.chosen { scroll.scrollTo(id) } }
            .accessibilityIdentifier("outlineRows")
        }
    }

    @ViewBuilder private var nothing: some View {
        if session.query.isEmpty {
            ContentUnavailableView(
                "Nothing Here Yet", systemImage: "list.bullet.indent", description: Text("Add a note to begin."))
        } else {
            ContentUnavailableView.search(text: session.query)
        }
    }

    private func rename() -> KeyPress.Result {
        guard session.renaming == nil, let id = session.chosen else { return .ignored }
        session.beginRenaming(id)
        // A table opens on the board, where each of its cells can be typed into.
        if session.renaming == nil { return board.model.press(.enter) ? .handled : .ignored }
        return .handled
    }

    private func open(_ open: Bool) -> KeyPress.Result {
        guard session.renaming == nil, let id = session.chosen else { return .ignored }
        session.setOpen(id, open)
        return .handled
    }

    private func delete() -> KeyPress.Result {
        guard session.renaming == nil else { return .ignored }
        session.delete()
        return .handled
    }
}
