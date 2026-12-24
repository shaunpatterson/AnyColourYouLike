import AnyColourCore
import SwiftUI

/// The search field of the outline, and what can be done with the row in hand, each a button that needs no dragging.
struct OutlineHeader: View {
    let board: BoardContext
    @Bindable var session: OutlineSession
    let focus: FocusState<OutlineField?>.Binding

    private var actions: OutlineActions { OutlineActions(board: board) }

    var body: some View {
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
                .focused(focus, equals: .search)
                .onSubmit {
                    session.chooseFirst()
                    board.model.revealSelection()
                    focus.wrappedValue = .rows
                }
                .accessibilityIdentifier("outlineSearch")
            HStack(spacing: HitTarget.spacing) {
                Group { adding }.disabled(!actions.canAdd)
                changing
            }
        }
        .buttonStyle(IconButtonStyle())
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        // Beyond this the buttons would not fit beside each other; holding one shows it large instead.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder private var adding: some View {
        Button("Add Note", systemImage: "note.text.badge.plus") { actions.addNote() }
            .keyboardShortcut("n", modifiers: [.command, .option])
            .help("Add Note")
            .accessibilityIdentifier("outlineAddNote")
        Button("Add Frame", systemImage: "rectangle.badge.plus") { actions.addFrame() }
            .keyboardShortcut("f", modifiers: [.command, .option])
            .help("Add Frame")
            .accessibilityIdentifier("outlineAddFrame")
    }

    @ViewBuilder private var changing: some View {
        Button("Move Earlier", systemImage: "arrow.up") { actions.move(.earlier) }
            .keyboardShortcut(.upArrow, modifiers: [.command, .option])
            .disabled(!actions.canMove(.earlier))
            .help("Move Earlier")
            .accessibilityIdentifier("outlineEarlier")
        Button("Move Later", systemImage: "arrow.down") { actions.move(.later) }
            .keyboardShortcut(.downArrow, modifiers: [.command, .option])
            .disabled(!actions.canMove(.later))
            .help("Move Later")
            .accessibilityIdentifier("outlineLater")
        Button("Move to Frame…", systemImage: "square.and.arrow.down.on.square") { actions.moveToFrame() }
            .keyboardShortcut("m", modifiers: [.command, .shift])
            .disabled(!actions.canChangeFrame)
            .help("Move to Frame…")
            .accessibilityIdentifier("outlineMove")
        Button("Connect to…", systemImage: "arrow.right.square") { actions.connect() }
            .keyboardShortcut("l", modifiers: [.command, .option])
            .disabled(!actions.canConnect)
            .help("Connect to…")
            .accessibilityIdentifier("outlineConnect")
    }
}
