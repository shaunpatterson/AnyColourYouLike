import Foundation

/// A two-level mind map, as a model proposes it.
public struct AssistantOutline: Equatable, Sendable {
    public struct Branch: Equatable, Sendable {
        public var title: String
        public var points: [String]

        public init(title: String, points: [String] = []) {
            (self.title, self.points) = (title, points)
        }
    }

    public var topic: String
    public var branches: [Branch]

    public init(topic: String, branches: [Branch]) {
        (self.topic, self.branches) = (topic, branches)
    }
}

/// Something to do, found in the user's notes. `owner` and `due` are empty when the notes do not say.
public struct AssistantTask: Equatable, Sendable {
    public var task: String
    public var owner: String
    public var due: String

    public init(task: String, owner: String = "", due: String = "") {
        (self.task, self.owner, self.due) = (task, owner, due)
    }
}

public enum RewriteStyle: String, CaseIterable, Sendable { case proofread, shorter, friendlier }

/// The language model behind the assistant. Its answers are untrusted text: `Assistant` cleans them.
public protocol AssistantModel: Sendable {
    /// Why it cannot be used, in words for the user; `nil` when it can.
    var unavailableReason: String? { get }
    func brainstorm(_ topic: String) async throws -> [String]
    func mindMap(_ topic: String) async throws -> AssistantOutline
    func summarise(_ text: String) async throws -> [String]
    func tasks(from notes: String) async throws -> [AssistantTask]
    func rewrite(_ text: String, _ style: RewriteStyle) async throws -> String
}

public enum AssistantError: Error, Equatable, LocalizedError {
    case unavailable(String)
    case nothingToWorkWith
    case nothingUseful
    /// The model could not answer; the text says why.
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .unavailable(let reason), .failed(let reason): reason
        case .nothingToWorkWith: "There is no text for the Assistant to work with."
        case .nothingUseful: "The model gave nothing usable. Try again, or word it differently."
        }
    }
}
