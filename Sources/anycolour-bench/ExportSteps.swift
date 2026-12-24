import AnyColourCanvas
import AnyColourCore
import Foundation

/// Writing a whole board to a file: how long it takes, and how much memory at worst.
@MainActor
enum ExportSteps {
    static func report(_ board: Board) async throws {
        print("\n\(board.title), exports")
        let export = BoardExport(board)
        try await step("PDF") { try await export.pdf(to: $0) { _ in } }
        try await step("PNG") { try await export.png(to: $0) { _ in } }
        try await step("SVG") { try await export.svg(to: $0, files: [:]) { _ in } }
        try await step("Web page") { try await export.webPage(to: $0, files: [:], clips: [:]) { _ in } }
    }

    private static func step(_ name: String, _ write: (URL) async throws -> [ExportNote]) async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "bench-\(UUID()).out")
        defer { try? FileManager.default.removeItem(at: url) }
        let before = footprintMB()
        var time = 0.0
        var notes: [ExportNote] = []
        let peak = try await PeakMemory.during {
            time = try await seconds { notes = try await write(url) }
        }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        print(
            "  export " + name
                + String(
                    format: " %8.1f s   peak %6.0f MB   (%.0f before)   file %6.1f MB  ", time, peak, before,
                    Double(size) / 1_048_576), notes)
    }
}
