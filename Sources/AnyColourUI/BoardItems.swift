import AnyColourCore
import SwiftUI

struct UndoItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Undo", systemImage: "arrow.uturn.backward") { model.editor?.undo() }.keyboardShortcut(for: .undo)
            .disabled(model.editor?.canUndo != true)
        MenuCommand("Redo", systemImage: "arrow.uturn.forward") { model.editor?.redo() }
            .keyboardShortcut(for: .redo)
            .disabled(model.editor?.canRedo != true)
    }
}

struct FindItem: MenuContent {
    let panels: BoardPanels?

    var entries: [MenuEntry] {
        MenuCommand("Find on Board…", systemImage: "magnifyingglass") { panels?.finding.toggle() }
            .keyboardShortcut(for: .find)
            .disabled(panels == nil)
    }
}

struct InspectorItem: MenuContent {
    let panels: BoardPanels?

    var entries: [MenuEntry] {
        MenuCommand(panels?.inspector == true ? "Hide Format Inspector" : "Show Format Inspector") {
            panels?.inspector.toggle()
        }
        .keyboardShortcut("i", modifiers: [.command, .option])
        .named("Show or Hide Format Inspector")
        .disabled(panels == nil)
    }
}

struct StartHereItem: MenuContent {
    let model: AppModel
    /// Whether the same command is in another menu, which has its key.
    var isSecond = false

    var entries: [MenuEntry] {
        MenuCommand("Start Here Board") { Task { await model.startHere() } }
            .keyRule(isSecond ? .never : .changeable)
            .accessibilityIdentifier("startHere")
    }
}

/// Looks at the board without the tools, and without changing anything by accident.
struct ReadingItem: MenuContent {
    let controller: CanvasController?
    let panels: BoardPanels?

    var entries: [MenuEntry] {
        MenuCommand("Reading View") {
            controller?.isReading.toggle()
            panels?.inspector = false
        }
        .keyboardShortcut("r", modifiers: [.command, .shift])
        .ticked(controller?.isReading == true)
        .disabled(controller == nil)
        .accessibilityIdentifier("readingView")
    }
}

struct NewBoardItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        // Whoever knows the keys wants to start at once, so only the buttons ask first.
        MenuCommand("New Board") { Task { await model.newBoard() } }.keyboardShortcut("n")
        NewFromTemplateItem(model: model)
    }
}

/// Opens the sheet even for somebody who always starts blank, who can change that there.
struct NewFromTemplateItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("New Board from Template…") { model.starting.isChoosing = true }
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .accessibilityIdentifier("newFromTemplate")
    }
}

/// The settings of the board are in the inspector, but only while nothing is selected, which is easy to miss.
struct BoardSettingsItem: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuCommand("Paper and Board Settings…") {
            board.controller.editingItem = nil
            board.editor.selection = []
            board.panels.inspector = true
        }
        .accessibilityIdentifier("boardSettings")
    }
}
