import AnyColourCore
import Foundation
import Observation

/// Finds or draws the shape somebody describes. The library comes first; the model only fills its gaps.
@MainActor
@Observable
final class ShapeDescriber {
    private static let lengthLimit = 200

    let model: any ShapeOutlineModel
    /// What was last asked for; empty until something has been.
    private(set) var asked = ""
    private(set) var matches: [ShapeLibrary.Entry] = []
    private(set) var drawing: DrawnShape?
    private(set) var isDrawing = false
    /// What went wrong, for the person.
    private(set) var message: String?
    private var task: Task<Void, Never>?

    init(model: any ShapeOutlineModel) {
        self.model = model
    }

    /// Looks in the library, and draws something new only when nothing there fits.
    @discardableResult
    func find(_ description: String) -> Task<Void, Never>? {
        let text = String(description.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.lengthLimit))
        guard !text.isEmpty else { return nil }
        cancel()
        (asked, drawing, message) = (text, nil, nil)
        matches = ShapeLibrary.matches(for: text)
        return matches.isEmpty ? draw() : nil
    }

    /// Draws what was asked for, whatever the library has.
    @discardableResult
    func draw() -> Task<Void, Never>? {
        guard !asked.isEmpty else { return nil }
        cancel()
        // The view gives the reason wherever drawing would be offered.
        guard model.unavailableReason == nil else { return nil }
        (isDrawing, drawing, message) = (true, nil, nil)
        let running = Task { [model, asked] in
            var result: (drawing: DrawnShape?, message: String?)
            do {
                result.drawing = DrawnShape(try await model.outline(of: asked))
                if result.drawing == nil { throw AssistantError.nothingUseful }
            } catch {
                result.message = error.localizedDescription
            }
            // Something else may have been asked for since.
            guard !Task.isCancelled else { return }
            (isDrawing, drawing, message) = (false, result.drawing, result.message)
        }
        task = running
        return running
    }

    func cancel() {
        task?.cancel()
        (task, isDrawing) = (nil, false)
    }
}

extension AppModel {
    /// Puts a drawn shape in the middle of the view.
    func insert(_ drawn: DrawnShape) {
        controller?.tool = .select
        editor?.insert(.shape(drawn.shape(in: centred(width: 160, height: 160))))
    }
}
