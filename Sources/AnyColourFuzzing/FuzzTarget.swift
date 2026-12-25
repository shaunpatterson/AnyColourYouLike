import Foundation

/// One way into the app, tried with made-up input.
public struct FuzzTarget: Sendable {
    public let name: String
    /// Cases in the short run that is one of the ordinary tests.
    public let shortRun: Int
    let run: @MainActor (Choices, URL) async throws -> Void

    init(_ name: String, shortRun: Int, _ run: @escaping @MainActor (Choices, URL) async throws -> Void) {
        (self.name, self.shortRun, self.run) = (name, shortRun, run)
    }

    /// Runs one case with a folder of its own, which does not exist until it is written to.
    /// Throws `Broken` when something that must hold does not.
    @MainActor
    public func callAsFunction(_ choices: Choices) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "fuzz-\(UUID().uuidString)")
        defer { if access(folder.path, F_OK) == 0 { try? FileManager.default.removeItem(at: folder) } }
        try await run(choices, folder)
    }

    public static let all: [Self] = [
        Self("board", shortRun: 25, FileTargets.board), Self("render", shortRun: 12, RenderTargets.render),
        Self("history", shortRun: 6, FileTargets.history), Self("vault", shortRun: 6, VaultTarget.vault),
        Self("wire", shortRun: 40, SharingTargets.wire),
        Self("replicas", shortRun: 25, SharingTargets.replicas), Self("session", shortRun: 6, SharingTargets.session),
        Self("sync", shortRun: 3, SyncTargets.sync), Self("interchange", shortRun: 40, ImportTargets.interchange),
        Self("text", shortRun: 60, TextTargets.text), Self("knowledge", shortRun: 60, TextTargets.knowledge),
        Self("picture", shortRun: 25, ImportTargets.picture),
        Self("sequence", shortRun: 60, SequenceTarget.sequence),
        Self("arrival", shortRun: 60, ImportTargets.arrival), Self("settings", shortRun: 40, FileTargets.settings),
        Self("editor", shortRun: 30, EditingTargets.editor), Self("pointer", shortRun: 30, EditingTargets.pointer),
        Self("mermaid", shortRun: 60, MermaidTarget.mermaid), Self("graph", shortRun: 40, GraphTarget.graph),
        Self("shapes", shortRun: 10, ShapesTarget.shapes), Self("eraser", shortRun: 30, EraserTarget.eraser),
        Self("preferences", shortRun: 60, PreferencesTarget.preferences),
        Self("webpage", shortRun: 15, WebPageTarget.webPage), Self("print", shortRun: 40, PrintTarget.print),
        Self("passages", shortRun: 20, PassagesTarget.passages), Self("smaller", shortRun: 6, SmallerTarget.smaller),
        Self("examples", shortRun: 25, ExamplesTarget.examples), Self("rows", shortRun: 60, RowsTarget.rows),
    ]

    public static func named(_ name: String) -> Self? { all.first { $0.name == name } }
}
