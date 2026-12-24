import Foundation

/// A ready-made arrangement of ordinary items, so everything in it can be edited like anything else.
public struct BoardTemplate: Identifiable, Sendable {
    public let id: String
    public let name: String
    /// What it is good for, in a few words.
    public let summary: String
    /// The pattern of a board that starts with it; `nil` is dots.
    private(set) var paper: Paper?
    private let build: @Sendable (inout TemplateBuilder) -> Void

    init(
        _ id: String, _ name: String, _ summary: String,
        _ build: @escaping @Sendable (inout TemplateBuilder) -> Void
    ) {
        (self.id, self.name, self.summary, self.build) = (id, name, summary, build)
    }

    func on(_ paper: Paper) -> Self {
        var copy = self
        copy.paper = paper
        return copy
    }

    /// The template's items with their top left corner near `origin`, with new identities on every call.
    public func items(at origin: Point) -> [Item] { builder(at: origin).items }

    /// Saved views of the template placed at `origin`: the whole of it first, then any sections.
    public func scenes(at origin: Point) -> [BoardScene] { builder(at: origin).scenes(named: name) }

    /// Puts the template and its paper on an empty board. `examples` are the items that only show what the rest is for.
    public func fill(_ board: Board) -> (board: Board, examples: Set<UUID>) {
        let built = builder(at: .zero)
        var next = board
        (next.items, next.scenes) = (built.items, built.scenes(named: name))
        (next.paper, next.showsGrid) = (paper, true)
        return (next, built.examples)
    }

    func builder(at origin: Point) -> TemplateBuilder {
        var builder = TemplateBuilder()
        build(&builder)
        builder.place(at: origin)
        return builder
    }
}

public enum Templates {
    /// Offered first for a new board.
    public static let starters: [BoardTemplate] = [
        BoardTemplate(
            "cornell-notes", "Lesson or Lecture", "Notes, questions beside them, and a summary",
            TemplateBuilder.cornellNotes),
        BoardTemplate("mind-map", "Mind Map", "One idea, and all that belongs to it", TemplateBuilder.mindMap),
        BoardTemplate(
            "weekly-planner", "Plan a Week", "Seven days, and what matters most", TemplateBuilder.weeklyPlanner),
        BoardTemplate("meeting-notes", "Meeting", "What to discuss, and who does what", TemplateBuilder.meetingNotes),
        BoardTemplate(
            "problem", "Work Through a Problem", "Math and science, step by step on grid paper", TemplateBuilder.problem
        )
        .on(.grid),
        BoardTemplate(
            "mood-board", "Mood Board", "Pictures, colors and words that go together", TemplateBuilder.moodBoard),
        BoardTemplate("trip", "Trip", "Each day, the places, and what to pack", TemplateBuilder.trip),
        BoardTemplate("game-map", "Game Map", "Land and tokens on hexagon paper", TemplateBuilder.gameMap)
            .on(.hexagons),
    ]

    public static let others: [BoardTemplate] = [
        BoardTemplate(
            "knowledge-map", "Knowledge Map", "Things, and what they have to do with each other",
            TemplateBuilder.knowledgeMap),
        BoardTemplate("kanban", "Kanban", "Work to do, doing and done", TemplateBuilder.kanban),
        BoardTemplate("timeline", "Timeline", "Dates in a row, and what happens on them", TemplateBuilder.timeline),
        BoardTemplate("habit-tracker", "Habit Tracker", "Tick off each day of the week", TemplateBuilder.habitTracker),
        BoardTemplate("flowchart", "Flowchart", "Steps, and the choices between them", TemplateBuilder.flowchart),
        BoardTemplate(
            "sequence", "Sequence Diagram", "Who says what to whom, and in which order", TemplateBuilder.sequence),
        BoardTemplate("venn", "Venn Diagram", "What two things share", TemplateBuilder.venn),
        BoardTemplate("swot", "SWOT Analysis", "Strengths, weaknesses, chances and risks", TemplateBuilder.swot),
        BoardTemplate(
            "eisenhower", "Eisenhower Matrix", "What is urgent, and what is important", TemplateBuilder.eisenhower),
        BoardTemplate(
            "retrospective", "Retrospective", "What went well, and what to change", TemplateBuilder.retrospective),
        BoardTemplate(
            "user-story-map", "User Story Map", "What people do, and when you build it", TemplateBuilder.userStoryMap),
        BoardTemplate("storyboard", "Storyboard", "A story in six pictures", TemplateBuilder.storyboard),
    ]

    public static let all = starters + others
}

public extension Editor {
    /// Adds the template's items and scenes as one undo step and selects the items.
    func insert(_ template: BoardTemplate, at origin: Point) {
        let built = template.builder(at: origin)
        change { board in
            board.items.append(contentsOf: built.items)
            board.scenes.append(contentsOf: built.scenes(named: template.name))
        }
        selection = Set(built.items.map(\.id))
    }
}
