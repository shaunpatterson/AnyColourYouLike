import AnyColourCore
import SwiftUI

/// The rows of the outline, and the keys that work on them.
///
/// It reads the rows and nothing else of the board, as every update looks through all of them again.
struct OutlineList: View {
    let board: BoardContext
    let session: OutlineSession
    let focus: FocusState<OutlineField?>.Binding

    private var chosen: Binding<UUID?> {
        Binding(
            get: { session.chosen },
            set: { id in
                guard id != session.chosen else { return }
                session.choose(id)
                board.model.revealSelection()
            })
    }

    var body: some View {
        ScrollViewReader { scroll in
            List(selection: chosen) {
                ForEach(session.rows) { row in
                    OutlineRowView(board: board, session: session, row: row, focus: focus)
                }
            }
            .listStyle(.plain)
            .overlay { if session.rows.isEmpty { nothing } }
            .focused(focus, equals: .rows)
            .onKeyPress(.return) { rename() }
            .onKeyPress(.leftArrow) { open(false) }
            .onKeyPress(.rightArrow) { open(true) }
            .onKeyPress(.escape) {
                focus.wrappedValue = nil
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
