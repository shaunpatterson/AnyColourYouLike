import Foundation

/// Asks the model for something and hands back only what is fit to put on a board.
public struct Assistant: Sendable {
    /// New text for one item; `old` is what the model was shown.
    public struct Rewrite: Equatable, Sendable {
        public var id: UUID
        public var old: String
        public var new: String
    }

    /// Characters given to the model at once. Its context is small, so longer input goes in pieces.
    static let inputLimit = 3_000
    private static let topicLimit = 500

    public let model: any AssistantModel

    public init(model: any AssistantModel) {
        self.model = model
    }

    public func ideas(about topic: String) async throws -> [String] {
        let subject = try ask(about: topic)
        let ideas = AssistantText.lines(try await model.brainstorm(subject), limit: 120, count: 16)
        guard !ideas.isEmpty else { throw AssistantError.nothingUseful }
        return ideas
    }

    public func outline(about topic: String) async throws -> AssistantOutline {
        let subject = try ask(about: topic)
        let raw = try await model.mindMap(subject)
        var seen: Set<String> = []
        let branches = raw.branches.compactMap { branch -> AssistantOutline.Branch? in
            guard let title = AssistantText.line(branch.title, limit: 60), seen.insert(title.lowercased()).inserted
            else { return nil }
            return .init(title: title, points: AssistantText.lines(branch.points, limit: 60, count: 5))
        }
        guard !branches.isEmpty else { throw AssistantError.nothingUseful }
        return AssistantOutline(
            topic: AssistantText.line(raw.topic, limit: 60) ?? AssistantText.line(subject, limit: 60) ?? "Topic",
            branches: Array(branches.prefix(6)))
    }

    /// A few points covering all of `texts`. Long boards are summarised in pieces, then the pieces together.
    public func summary(of texts: [String]) async throws -> [String] {
        try ready()
        var chunks = AssistantText.chunks(texts.filter(AssistantText.isReadable), limit: Self.inputLimit)
        guard !chunks.isEmpty else { throw AssistantError.nothingToWorkWith }
        // Ends: a piece yields at most 6 points of 200 characters, so each round has fewer pieces.
        while true {
            var points: [String] = []
            for chunk in chunks {
                try Task.checkCancellation()
                points += AssistantText.lines(try await model.summarise(chunk), limit: 200, count: 6)
            }
            guard !points.isEmpty else { throw AssistantError.nothingUseful }
            if chunks.count == 1 { return points }
            chunks = AssistantText.chunks(points, limit: Self.inputLimit)
        }
    }

    public func tasks(from notes: [String]) async throws -> [AssistantTask] {
        try ready()
        let chunks = AssistantText.chunks(notes.filter(AssistantText.isReadable), limit: Self.inputLimit)
        guard !chunks.isEmpty else { throw AssistantError.nothingToWorkWith }
        var seen: Set<String> = []
        var tasks: [AssistantTask] = []
        for chunk in chunks {
            try Task.checkCancellation()
            for raw in try await model.tasks(from: chunk) {
                guard let task = AssistantText.line(raw.task, limit: 100), seen.insert(task.lowercased()).inserted
                else { continue }
                tasks.append(
                    AssistantTask(
                        task: task, owner: Self.stated(raw.owner, in: chunk), due: Self.stated(raw.due, in: chunk)))
            }
        }
        guard !tasks.isEmpty else { throw AssistantError.nothingUseful }
        return Array(tasks.prefix(50))
    }

    /// Rewrites the text of each item. Items the model leaves as they were are not listed.
    public func rewrite(_ items: [Item], _ style: RewriteStyle) async throws -> [Rewrite] {
        try ready()
        let notes = items.filter { AssistantText.isReadable($0.text) }
        guard !notes.isEmpty else { throw AssistantError.nothingToWorkWith }
        var rewrites: [Rewrite] = []
        var answered = false
        for note in notes {
            guard let new = try await rewritten(note.text, style) else { continue }
            answered = true
            if new != note.text { rewrites.append(Rewrite(id: note.id, old: note.text, new: new)) }
        }
        guard answered else { throw AssistantError.nothingUseful }
        return rewrites
    }

    /// `nil` when the answer is unreadable or has run away.
    private func rewritten(_ text: String, _ style: RewriteStyle) async throws -> String? {
        var parts: [String] = []
        let fits = text.count <= Self.inputLimit
        let pieces =
            fits ? [text] : AssistantText.chunks(text.components(separatedBy: "\n"), limit: Self.inputLimit)
        for piece in pieces {
            try Task.checkCancellation()
            var answer = try await model.rewrite(piece, style).trimmingCharacters(in: .whitespacesAndNewlines)
            if AssistantText.unquoted(piece) == piece { answer = AssistantText.unquoted(answer) }
            guard AssistantText.isReadable(answer), answer.count <= piece.count * 3 + 200 else { return nil }
            parts.append(answer)
        }
        return parts.joined(separator: "\n")
    }

    /// A name or date the model reports, kept only if the notes really contain it.
    private static func stated(_ detail: String, in source: String) -> String {
        let text = AssistantText.detail(detail, limit: 40)
        return text.isEmpty || !source.localizedCaseInsensitiveContains(text) ? "" : text
    }

    private func ready() throws {
        if let reason = model.unavailableReason { throw AssistantError.unavailable(reason) }
    }

    private func ask(about topic: String) throws -> String {
        try ready()
        let trimmed = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard AssistantText.isReadable(trimmed) else { throw AssistantError.nothingToWorkWith }
        return String(trimmed.prefix(Self.topicLimit))
    }
}
