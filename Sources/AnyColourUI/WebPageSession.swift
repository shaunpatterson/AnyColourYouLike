import AnyColourCanvas
import AnyColourCore
import Foundation
import Observation

/// A web page while the person decides what goes in it. It is written at once, because only then is its size known.
@MainActor
@Observable
final class WebPageSession {
    /// The board as it was when they began.
    struct Content {
        var export: BoardExport
        /// Pictures, by asset name.
        var files: [String: Data]
        /// Sound and video, by asset name.
        var clips: [String: WebClip]
    }

    enum Ending { case save, pdf }

    /// Sound and video larger than this are only included when asked for.
    static let clipLimit = 20_000_000
    /// Pages with more than this are slow to open, or do not open at all, on a phone.
    static let partLimit = 20_000
    static let sizeLimit = 100_000_000

    let scope: ExportScope
    /// How much larger sound and video make the page, in bytes.
    let clipSize: Int
    var includesClips: Bool { didSet { if includesClips != oldValue { write() } } }
    /// The page, once it is written.
    private(set) var file: ExportedFile?
    private(set) var size = 0
    /// Why there is no page.
    private(set) var problem: String?
    /// What was chosen; `nil` for neither.
    var ending: Ending?
    let work = LongTask()

    @ObservationIgnored private let content: Content
    @ObservationIgnored private let url: URL
    @ObservationIgnored private var writing: Task<Void, Never>?
    private let isLocked: Bool

    init(_ content: Content, scope: ExportScope, isLocked: Bool, at url: URL) {
        (self.content, self.scope, self.isLocked, self.url) = (content, scope, isLocked, url)
        clipSize = content.clips.values.reduce(0) { $0 + $1.size }
        includesClips = clipSize <= Self.clipLimit
        write()
    }

    var hasClips: Bool { !content.clips.isEmpty }

    /// What to know before the page is given away.
    var warnings: [String] {
        var lines: [String] = []
        if isLocked {
            lines.append("This board is locked, but the page is not encrypted: whoever has the file can see all of it.")
        }
        if isLarge {
            lines.append(
                "This is a lot for a browser. It may open slowly, or not at all on a phone. A PDF is easier to open.")
        }
        return lines
    }

    var isLarge: Bool { file != nil && (size > Self.sizeLimit || content.export.partCount > Self.partLimit) }

    /// Starts over with what is wanted now.
    private func write() {
        let last = writing
        last?.cancel()
        (file, problem) = (nil, nil)
        writing = Task {
            await last?.value
            await make()
        }
    }

    private func make() async {
        do {
            let clips = includesClips ? content.clips : [:]
            let notes = try await work.run("Making the Page…", isQuiet: false) { [content, url] progress in
                try await content.export.webPage(to: url, files: content.files, clips: clips, progress: progress)
            }
            // Not by the resource values of the address, which remember the last page.
            size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int ?? 0
            try Task.checkCancellation()
            file = ExportedFile(url, notes: notes.map(\.words))
        } catch is CancellationError {
            // Whoever called it off starts it again, or is done with it.
        } catch {
            problem = AppModel.words(for: error)
        }
    }

    /// Leaves no file behind.
    func discard() {
        writing?.cancel()
        Task {
            await writing?.value
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
    }
}
