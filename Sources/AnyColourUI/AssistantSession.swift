import AnyColourCore
import Foundation
import Observation

/// What a topic is being asked for.
enum AssistantTopic: String {
    case brainstorm = "Brainstorm"
    case mindMap = "Mind Map"
}

/// The assistant's state for one open board: what it is doing, and how to stop it. One request at a time.
@MainActor
@Observable
final class AssistantSession {
    let model: any AssistantModel
    /// Set while the user is being asked for a topic.
    var asking: AssistantTopic?
    /// What is being done now.
    private(set) var working: String?
    /// Something to tell the user that is not an error.
    var notice: String?
    private var task: Task<Void, Never>?

    init(model: any AssistantModel) {
        self.model = model
    }

    convenience init() {
        self.init(model: OnDeviceAssistant())
    }

    /// Runs `action` unless something is already running. A returned string is shown to the user.
    @discardableResult
    func run(_ label: String, _ action: @escaping (any AssistantModel) async -> String?) -> Task<Void, Never>? {
        guard working == nil else { return nil }
        (working, notice) = (label, nil)
        let running = Task {
            let result = await action(model)
            // A cancelled request must not end the one that replaced it.
            guard !Task.isCancelled else { return }
            (working, notice) = (nil, result)
        }
        task = running
        return running
    }

    func cancel() {
        task?.cancel()
        (task, working) = (nil, nil)
    }
}
