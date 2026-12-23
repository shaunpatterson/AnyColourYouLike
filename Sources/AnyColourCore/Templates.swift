import Foundation

/// A ready-made arrangement of ordinary items, so everything in it can be edited like anything else.
public struct BoardTemplate: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: String
    private let build: @Sendable (inout TemplateBuilder) -> Void

    init(_ id: String, _ name: String, _ category: String, _ build: @escaping @Sendable (inout TemplateBuilder) -> Void)
    {
        (self.id, self.name, self.category, self.build) = (id, name, category, build)
    }

    /// The template's items with their top left corner near `origin`, with new identities on every call.
    public func items(at origin: Point) -> [Item] { builder(at: origin).items }

    /// Saved views of the template placed at `origin`: the whole of it first, then any sections.
    public func scenes(at origin: Point) -> [BoardScene] { builder(at: origin).scenes(named: name) }

    func builder(at origin: Point) -> TemplateBuilder {
        var builder = TemplateBuilder()
        build(&builder)
        builder.place(at: origin)
        return builder
    }
}

public enum Templates {
    public static let all: [BoardTemplate] = [
        BoardTemplate("kanban", "Kanban", "Planning", TemplateBuilder.kanban),
        BoardTemplate("weekly-planner", "Weekly Planner", "Planning", TemplateBuilder.weeklyPlanner),
        BoardTemplate("timeline", "Timeline", "Planning", TemplateBuilder.timeline),
        BoardTemplate("habit-tracker", "Habit Tracker", "Planning", TemplateBuilder.habitTracker),
        BoardTemplate("mind-map", "Mind Map", "Diagrams", TemplateBuilder.mindMap),
        BoardTemplate("flowchart", "Flowchart", "Diagrams", TemplateBuilder.flowchart),
        BoardTemplate("venn", "Venn Diagram", "Diagrams", TemplateBuilder.venn),
        BoardTemplate("swot", "SWOT Analysis", "Strategy", TemplateBuilder.swot),
        BoardTemplate("eisenhower", "Eisenhower Matrix", "Strategy", TemplateBuilder.eisenhower),
        BoardTemplate("cornell-notes", "Cornell Notes", "Notes", TemplateBuilder.cornellNotes),
        BoardTemplate("meeting-notes", "Meeting Notes", "Notes", TemplateBuilder.meetingNotes),
        BoardTemplate("retrospective", "Retrospective", "Team", TemplateBuilder.retrospective),
        BoardTemplate("user-story-map", "User Story Map", "Design", TemplateBuilder.userStoryMap),
        BoardTemplate("storyboard", "Storyboard", "Design", TemplateBuilder.storyboard),
    ]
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
