import AnyColourCore
import SwiftUI

/// Hiding parts of a board and showing them again: for quizzes, lessons and games.
struct CoverItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        let (editor, controller) = (board.editor, board.controller)
        SubMenu("Covers", systemImage: "eye.slash") {
            MenuCommand("Cover Selection") { editor.coverSelection() }
                .disabled(editor.selection.isEmpty)
                .accessibilityIdentifier("coverSelection")
            MenuCommand("Reveal Next") { board.model.revealNextCover() }
                .keyboardShortcut("r", modifiers: [.command, .option])
                .disabled(board.model.nextCover == nil)
                .accessibilityIdentifier("revealNext")
            MenuCommand("Reveal All") { controller.openAllCovers() }
                .disabled(!editor.board.hasCovers)
                .accessibilityIdentifier("revealAll")
            MenuCommand("Cover All") { controller.closeAllCovers() }
                .disabled(controller.openCovers.isEmpty)
                .accessibilityIdentifier("coverAll")
        }
    }
}

/// Makes the selected shapes and notes covers.
struct CoverSection: View {
    let editor: Editor

    var body: some View {
        let covers = editor.selectionCovers
        if !covers.isEmpty {
            Section {
                SharedToggle("Use as Cover", Shared(covers)) { editor.setCover($0) }
                    .accessibilityIdentifier("useAsCover")
            } footer: {
                Text(
                    """
                    Tap a cover to show what is under it, and again to hide it. Drag it to move it, or tap it twice \
                    to select it. A cover is not a lock: what is under it is still in the board's file.
                    """)
            }
        }
    }
}
