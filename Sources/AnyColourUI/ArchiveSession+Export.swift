import AnyColourCanvas
import AnyColourCore
import Foundation

/// Exports of the whole library.
extension ArchiveSession {
    /// Writes every board to a new folder in the one chosen.
    func exportAll(to chosen: URL) async {
        guard let model else { return }
        await model.flush()
        let export = LibraryExport(library) { [weak model] board, store in
            await model?.export(of: board, in: store) ?? BoardExport(board)
        }
        do {
            let report = try await open(try ChosenFolder(chosen)) { url in
                try await self.work.run("Exporting All Boards…", isQuiet: false) { progress in
                    try await export.run(into: url, progress: progress)
                }
            }
            let notes = report.notes.map { "“\($0.title)”: \($0.notes.map(\.words).joined(separator: " "))" }
            work.notice = LongTask.Notice(
                title: "\(Self.count(report.exported)) Exported",
                message: (["They are in “\(report.folder.lastPathComponent)”."] + Self.lines(report.leftOut) + notes)
                    .joined(separator: "\n"))
        } catch is CancellationError {
            // The boards that were finished stay, as whoever stopped it can see.
        } catch {
            model.error =
                "The export stopped. \(error.localizedDescription) Boards that were finished are in the folder."
        }
    }
}
