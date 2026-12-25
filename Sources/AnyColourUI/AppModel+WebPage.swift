import AnyColourCanvas
import AnyColourCore
import Foundation
import UniformTypeIdentifiers

extension AppModel {
    /// Begins a web page of the open board or of part of it, as it is now. `nil` when there is nothing to make one of,
    /// or the person would rather not.
    func webPage(of scope: ExportScope) async -> WebPageSession? {
        guard let editor else { return nil }
        do {
            let (board, _) = try excerpt(scope, of: editor)
            guard !board.visibleItems.isEmpty else { throw Exporter.Failure.nothingToExport }
            guard let covers = await coverQuestion.choice(for: board) else { return nil }
            let export = BoardExport(board.asItLooks, images: images, covers: covers)
            let url = try scratch.makeExportFolder().appending(path: "\(FileName.safe(board.title, or: "Board")).html")
            let content = WebPageSession.Content(
                export: export, files: await pictureFiles(for: board),
                clips: await Self.clips(of: export, in: await library.store(for: board.id)))
            return WebPageSession(content, scope: scope, isLocked: openInfo?.locked == true, at: url)
        } catch {
            say(error, about: scope)
            return nil
        }
    }

    /// The sounds and videos that show in an export.
    @concurrent
    nonisolated static func clips(of export: BoardExport, in store: BoardStore) async -> [String: WebClip] {
        var clips: [String: WebClip] = [:]
        for card in export.fileCards where clips[card.asset] == nil {
            guard let type = MediaFiles.webType(of: card.name), let data = try? await store.asset(card.asset)
            else { continue }
            clips[card.asset] = WebClip(type: type, data: data)
        }
        return clips
    }
}
