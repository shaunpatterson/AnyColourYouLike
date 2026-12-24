import AnyColourCore
import CoreGraphics
import Foundation

/// Writes every board to a folder, each as a PDF and as a package this app can open again.
public struct LibraryExport: Sendable {
    public struct Report: Sendable {
        /// The new folder everything is in.
        public var folder: URL
        public var leftOut: [LeftOutBoard]
        public var exported = 0
        /// Boards whose files are not quite what one would expect.
        public var notes: [(title: String, notes: [ExportNote])] = []
    }

    /// The pictures of a board that can be read, by asset name.
    public typealias Pictures = @Sendable (Board, BoardStore) async -> [String: CGImage]

    private static let pdf = ".pdf"
    private static let package = ".anycolour"

    private let library: Library
    private let pictures: Pictures

    public init(_ library: Library, pictures: @escaping Pictures) {
        (self.library, self.pictures) = (library, pictures)
    }

    /// Cancelling leaves the boards that are finished, and no part of any other.
    @concurrent
    public func run(into chosen: URL, progress: @escaping ProgressReport) async throws -> Report {
        let plan = await library.exportPlan(endings: [Self.pdf, Self.package])
        var report = Report(folder: try library.makeExportFolder(in: chosen), leftOut: plan.leftOut)
        for (index, entry) in plan.entries.enumerated() {
            do {
                let notes = try await export(entry, to: report.folder.appending(path: entry.folder)) {
                    progress((Double(index) + $0) / Double(plan.entries.count))
                }
                if let notes {
                    report.exported += 1
                    if !notes.isEmpty { report.notes.append((entry.board.title, notes)) }
                } else {
                    report.leftOut.append(LeftOutBoard(title: entry.board.title, reason: .damaged))
                }
            } catch {
                Self.removeEmpty(report.folder, entry.folder)
                throw error is CancellationError ? error : WriteError(error)
            }
        }
        progress(1)
        return report
    }

    /// Folders that nothing came to be in are of no use. This never deletes one that has something in it.
    private static func removeEmpty(_ top: URL, _ path: String) {
        var steps = path.split(separator: "/")
        while !steps.isEmpty {
            rmdir(top.appending(path: steps.joined(separator: "/")).path)
            steps.removeLast()
        }
        rmdir(top.path)
    }

    /// Returns `nil` when the board cannot be read.
    private func export(
        _ entry: ExportPlan.Entry, to folder: URL, progress: @escaping ProgressReport
    ) async throws -> [ExportNote]? {
        // Not the library's own store, which would keep the ink of every board in memory.
        let store = BoardStore(url: library.packageURL(for: entry.board.id))
        guard let board = try? await store.load() else { return nil }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try await library.copyPackage(of: entry.board.id, to: folder.appending(path: entry.name + Self.package))
        // An empty board has no pages.
        if board.items.isEmpty, board.scenes.isEmpty { return [] }
        let drawing = BoardExport(board, images: await pictures(board, store))
        do {
            return try await drawing.pdf(to: folder.appending(path: entry.name + Self.pdf), progress: progress)
        } catch is Exporter.Failure {
            return [.notDrawn]
        }
    }
}
