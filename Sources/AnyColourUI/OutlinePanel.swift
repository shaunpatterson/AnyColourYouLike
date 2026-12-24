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
    let session: OutlineSession
    @FocusState private var focus: OutlineField?

    var body: some View {
        VStack(spacing: 0) {
            OutlineHeader(board: board, session: session, focus: $focus)
            Divider()
            OutlineList(board: board, session: session, focus: $focus)
        }
        .background(.background)
        .background { OutlineKeeper(board: board, session: session) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Outline")
        .onAppear { if focus == nil { focus = .rows } }
        .onChange(of: focus) { (session.isSearching, session.hasKeys) = (focus == .search, focus != nil) }
        .onChange(of: session.renaming) { if session.renaming == nil, focus == .name { focus = .rows } }
        .onDisappear { (session.isSearching, session.hasKeys) = (false, false) }
    }
}

/// Keeps the outline in step with the board. A view of its own, because it is updated at every change to the board,
/// and the list is not.
private struct OutlineKeeper: View {
    let board: BoardContext
    let session: OutlineSession

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .onChange(of: session.due) { session.refresh() }
            // What a cover hides has no words here either.
            .onChange(of: board.controller.openCovers) { session.refresh() }
            .onChange(of: board.editor.selection) { session.followSelection() }
            .task(id: session.due) {
                await board.model.readHandwriting()
                if !Task.isCancelled { session.read(board.model.inkText.drawings) }
            }
    }
}
