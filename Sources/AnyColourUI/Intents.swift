import AnyColourCore
import AppIntents
import Foundation
import UniformTypeIdentifiers

/// Lets the app target find the intents inside this package.
public struct AnyColourIntentsPackage: AppIntentsPackage {}

/// A board as Shortcuts knows it: its name and identity, never its contents.
public struct BoardEntity: AppEntity {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Board"
    public static let defaultQuery = BoardQuery()

    public let id: UUID
    public let name: String

    public var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

public struct BoardQuery: EntityStringQuery {
    @Dependency var model: AppModel

    public init() {
        // Shortcuts makes queries itself.
    }

    @MainActor
    public func entities(for identifiers: [UUID]) async -> [BoardEntity] {
        await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    @MainActor
    public func entities(matching string: String) async -> [BoardEntity] {
        await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }

    @MainActor
    public func suggestedEntities() async -> [BoardEntity] {
        await model.library.boards().map { BoardEntity(id: $0.id, name: $0.title) }
    }
}

public struct CreateBoardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Create Board"
    public static let description = IntentDescription("Creates a new, empty board.")

    @Parameter(title: "Name")
    var name: String

    @Dependency var model: AppModel

    public init() {
        // Shortcuts fills in the parameters.
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ReturnsValue<BoardEntity> {
        let board = try await model.createBoard(titled: name)
        return .result(value: BoardEntity(id: board.id, name: board.title))
    }
}

public struct AddNoteIntent: AppIntent {
    public static let title: LocalizedStringResource = "Add Note to Board"
    public static let description = IntentDescription("Adds a sticky note to a board.")
    public static var parameterSummary: some ParameterSummary { Summary("Add \(\.$text) to \(\.$board)") }

    @Parameter(title: "Text")
    var text: String

    @Parameter(title: "Board")
    var board: BoardEntity

    @Dependency var model: AppModel

    public init() {
        // Shortcuts fills in the parameters.
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await model.appendNote(text, to: board.id)
        return .result()
    }
}

public struct ExportBoardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Export Board as PDF"
    public static let description = IntentDescription("Makes a PDF of a board.")
    public static var parameterSummary: some ParameterSummary { Summary("Export \(\.$board) as PDF") }

    @Parameter(title: "Board")
    var board: BoardEntity

    @Dependency var model: AppModel

    public init() {
        // Shortcuts fills in the parameters.
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let url = try await model.pdf(ofBoard: board.id)
        return .result(value: IntentFile(fileURL: url, filename: url.lastPathComponent, type: .pdf))
    }
}
