import AnyColourCore
import Foundation

public extension AppModel {
    // MARK: Assistant

    /// Puts ideas about `topic` on the board as a grid of sticky notes.
    func brainstorm(_ topic: String, with model: any AssistantModel) async {
        await assist(
            { try await Assistant(model: model).ideas(about: topic) },
            then: { controller, ideas, centre in
                controller.editor.addStickies(ideas, centredOn: centre, styles: controller.styles)
            })
    }

    func mindMap(_ topic: String, with model: any AssistantModel) async {
        await assist(
            { try await Assistant(model: model).outline(about: topic) },
            then: { controller, outline, centre in controller.editor.addMindMap(outline, centredOn: centre) })
    }

    /// Adds a note summarising all the text on the board.
    func summariseBoard(with model: any AssistantModel) async {
        guard let texts = editor?.assistantBoardTexts else { return }
        await assist(
            { try await Assistant(model: model).summary(of: texts) },
            then: { controller, points, centre in
                controller.editor.addSummary(points, centredOn: centre, styles: controller.styles)
            })
    }

    /// Adds a table of the tasks found in the selected notes. The notes stay.
    func makeTaskTable(with model: any AssistantModel) async {
        guard let notes = editor?.assistantNotes.map(\.text) else { return }
        await assist(
            { try await Assistant(model: model).tasks(from: notes) },
            then: { controller, tasks, centre in controller.editor.addTaskTable(tasks, centredOn: centre) })
    }

    /// Rewrites the text of the selected items. Returns `false` when the model found nothing to change.
    @discardableResult
    func rewriteSelection(_ style: RewriteStyle, with model: any AssistantModel) async -> Bool {
        guard let controller else { return true }
        let notes = controller.editor.assistantNotes.filter { controller.editor.board.isEditable($0) }
        do {
            let rewrites = try await Assistant(model: model).rewrite(notes, style)
            guard isStillWanted(controller) else { return true }
            // An open text field holds the old text and would write it back.
            controller.editingItem = nil
            controller.editor.apply(rewrites)
            return !rewrites.isEmpty
        } catch {
            report(error, on: controller)
            return true
        }
    }
}

private extension AppModel {
    /// Generates an answer, then places it unless the user cancelled or left the board meanwhile.
    func assist<Answer: Sendable>(
        _ generate: () async throws -> Answer,
        then place: (CanvasController, Answer, Point) -> Rect?
    ) async {
        guard let controller else { return }
        do {
            let answer = try await generate()
            guard isStillWanted(controller) else { return }
            controller.editingItem = nil
            controller.tool = .select
            if let area = place(controller, answer, visibleRect?.center ?? .zero) { bringIntoView(area) }
        } catch {
            report(error, on: controller)
        }
    }

    func isStillWanted(_ asked: CanvasController) -> Bool { !Task.isCancelled && controller === asked }

    func report(_ error: any Error, on asked: CanvasController) {
        guard isStillWanted(asked), !(error is CancellationError) else { return }
        self.error = error.localizedDescription
    }

    /// Scrolls, and zooms out if need be, so that `area` can be seen. Does nothing if it already can.
    func bringIntoView(_ area: Rect) {
        guard let visible = visibleRect else { return }
        let inside =
            area.minX >= visible.minX && area.minY >= visible.minY && area.maxX <= visible.maxX
            && area.maxY <= visible.maxY
        guard !inside else { return }
        // At least as large as the view is now, so this never zooms in.
        let width = max(visible.width, area.width + 80)
        let height = max(visible.height, area.height + 80)
        show(Rect(x: area.midX - width / 2, y: area.midY - height / 2, width: width, height: height))
    }
}
