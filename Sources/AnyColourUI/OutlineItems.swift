import AnyColourCore
import SwiftUI

/// What can be done with the row in hand, which is what is selected on the board. Works with the outline open or not.
@MainActor
struct OutlineActions {
    let board: BoardContext

    private var model: AppModel { board.model }
    private var editor: Editor { board.editor }
    private var session: OutlineSession? { board.panels.outline }
    private var row: BoardOutline.Row? { editor.outline.row(selected: editor.selection) }

    /// Whether what is selected can have `action` done to it. Working out the outline takes longer than one frame of a
    /// drag on a very large board, so with the outline closed anything selected will do.
    func can(_ action: (UUID) -> Bool) -> Bool {
        guard canAdd, !editor.selection.isEmpty, !board.controller.isDragging, board.controller.editingItem == nil
        else { return false }
        guard let session else { return true }
        return session.outline.row(selected: editor.selection).map { action($0.id) } ?? false
    }

    /// Nothing is changed while the board is only looked at.
    var canAdd: Bool { !board.controller.isReading }
    func canMove(_ step: ReadingStep) -> Bool { can { editor.canMove($0, step) } }
    var canConnect: Bool { can(board.controller.canConnect) }
    var canChangeFrame: Bool { can { editor.canTakeOut($0) || !editor.frames(for: $0).isEmpty } }

    func toggle() {
        if session == nil {
            board.panels.outline = OutlineSession(controller: board.controller)
        } else {
            close()
        }
    }

    func close() {
        board.panels.outline = nil
        board.panels.canvasFocus += 1
    }

    func addNote() {
        guard canAdd else { return }
        if let session {
            session.addNote(in: model.visibleRect)
        } else {
            board.controller.editingItem = board.controller.addNote(in: model.visibleRect)
        }
        model.revealSelection()
    }

    func addFrame() {
        guard canAdd else { return }
        if let session {
            session.addFrame(in: model.visibleRect)
        } else {
            board.controller.editingItem = board.controller.addFrame(in: model.visibleRect)
        }
        model.revealSelection()
    }

    func move(_ step: ReadingStep) {
        guard let row, editor.canMove(row.id, step) else { return }
        // Things piled up on each other may have no order to speak of.
        guard editor.move(row.id, step) else {
            model.error = "These could not trade places. Choose Tidy Up first, then try again."
            return
        }
        model.revealSelection()
        let outline = editor.outline
        let order = outline.siblings(in: row.parent)
        if let place = order.firstIndex(of: row.id) {
            say("\(outline.name(of: row.id)), \(place + 1) of \(order.count)")
        }
    }

    func connect() { if let row, board.controller.canConnect(row.id) { board.panels.choosing = .connecting(row.id) } }

    func moveToFrame() {
        guard let row, editor.canTakeOut(row.id) || !editor.frames(for: row.id).isEmpty else { return }
        board.panels.choosing = .moving(row.id)
    }

    /// Carries out what the picker was opened for. `nil` is outside every frame.
    func choose(_ target: UUID?, for choice: OutlineChoice) {
        switch choice {
        case .connecting(let id):
            guard let target, board.controller.connect(id, to: target) != nil else { return }
            say("\(board.controller.outline.name(of: id)) leads to \(board.controller.outline.name(of: target))")
        case .moving(let id):
            editor.move(id, toFrame: target)
            model.revealSelection()
            say("Moved to \(target.map(board.controller.outline.name) ?? OutlineChoice.outside)")
        }
    }

    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }
}

/// What a row is being chosen for.
enum OutlineChoice: Identifiable, Equatable {
    case connecting(UUID), moving(UUID)

    static let outside = "Outside All Frames"

    var id: Self { self }
}

extension OutlineChoice: Hashable {}

/// The outline, and building a board without dragging. In the Board menu, and under More on iPad.
struct OutlineItems: MenuContent {
    let board: BoardContext

    private var actions: OutlineActions { OutlineActions(board: board) }

    /// A letter typed into a field is text first.
    private var listening: Bool { board.controller.editingItem == nil && !board.panels.isTyping }

    var entries: [MenuEntry] {
        MenuCommand(
            board.panels.outline == nil ? "Show Outline" : "Hide Outline", systemImage: "list.bullet.indent"
        ) {
            actions.toggle()
        }
        .keyboardShortcut("o", modifiers: [.command, .option])
        .accessibilityIdentifier("outline")
        SubMenu("Outline") {
            MenuSection {
                MenuCommand("Add Note") { actions.addNote() }
                    .keyboardShortcut("n", modifiers: [.command, .option])
                MenuCommand("Add Frame") { actions.addFrame() }
                    .keyboardShortcut("f", modifiers: [.command, .option])
            }
            .disabled(!actions.canAdd)
            OutlineRowItems(board: board)
            MenuSection {
                MenuCommand("Follow Line") { board.model.press(.follow(back: false)) }
                    .keyboardShortcut(listening ? KeyboardShortcut("j", modifiers: []) : nil)
                MenuCommand("Follow Line Back") { board.model.press(.follow(back: true)) }
                    .keyboardShortcut(listening ? KeyboardShortcut("j", modifiers: .shift) : nil)
            }
            .disabled(board.editor.selection.isEmpty)
        }
    }
}

/// What can be done with one row, in the menus and on the row itself.
struct OutlineRowItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        let actions = OutlineActions(board: board)
        MenuSection {
            MenuCommand("Move Earlier") { actions.move(.earlier) }
                .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                .disabled(!actions.canMove(.earlier))
            MenuCommand("Move Later") { actions.move(.later) }
                .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                .disabled(!actions.canMove(.later))
            MenuCommand("Move to Frame…") { actions.moveToFrame() }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .disabled(!actions.canChangeFrame)
                .accessibilityIdentifier("moveToFrame")
            MenuCommand("Connect to…") { actions.connect() }
                .keyboardShortcut("l", modifiers: [.command, .option])
                .disabled(!actions.canConnect)
                .accessibilityIdentifier("connectTo")
        }
    }
}
