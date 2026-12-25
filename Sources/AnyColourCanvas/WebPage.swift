import AnyColourCore
import CryptoKit
import Foundation
import UniformTypeIdentifiers

/// The page around the drawing. Everything is in the one file, and it may ask the network for nothing.
struct WebPage {
    let board: Board
    /// The part of the board to fit in the window.
    let area: Rect

    var head: String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="\(Self.policy)">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="referrer" content="no-referrer">
        <link rel="icon" href="data:,">
        <title>\(title)</title>
        <style>\(Self.style)main { background: \(color(of: board.background)) }</style>
        </head>
        <body>
        <header>
        <h1>\(title)</h1>
        <div id="tools" lang="en" hidden>
        \(places)<button id="out" aria-label="Zoom Out">&minus;</button>
        <button id="in" aria-label="Zoom In">+</button>
        <button id="fit">Fit</button>
        </div>
        </header>
        <main tabindex="0" aria-label="\(title)">
        <svg id="board" xmlns="http://www.w3.org/2000/svg" viewBox="\(Self.numbers(area))">
        \(SVGWriter.shadow)

        """
    }

    /// After the drawing. What plays comes after the script, so that nobody waits for it to look at the board.
    static let foot = """
        </svg>
        </main>
        <dialog id="player" lang="en">
        <h2 id="playing"></h2>
        <div id="screen"></div>
        <p id="trouble" hidden>This browser cannot play it. Save a copy, and open that in another app.</p>
        <div><a id="save" download>Save a Copy</a> <button id="close">Close</button></div>
        </dialog>
        <script>\(script)</script>

        """

    static let tail = """
        </body>
        </html>

        """

    /// Only this very script runs, whatever is written on the board, and nothing is fetched from anywhere.
    private static let policy: String = {
        let hash = Data(SHA256.hash(data: Data(script.utf8))).base64EncodedString()
        return "default-src 'none'; script-src 'sha256-\(hash)'; style-src 'unsafe-inline'; img-src data:; "
            + "media-src blob:; base-uri 'none'; form-action 'none'"
    }()

    private var title: String {
        let words = SVGWriter.escape(board.title)
        return words.allSatisfy(\.isWhitespace) ? "Board" : words
    }

    private func color(of color: RGBA) -> String {
        "rgb(" + [color.r, color.g, color.b].map { SVGWriter.number(min(max($0, 0), 1) * 255) }.joined(separator: " ")
            + ")"
    }

    private static func numbers(_ area: Rect) -> String {
        [area.x, area.y, area.width, area.height].map(SVGWriter.number).joined(separator: " ")
    }

    // MARK: Frames and scenes

    /// A menu that goes to the frames, as they are read, and to the scenes; nothing when there are none.
    private var places: String {
        let frames = Editor.inReadingOrder(board.visibleItems.filter(\.isContainer))
        let known = Set(frames.map(\.id))
        // A board made of some frames has them as its scenes too.
        let scenes = board.scenes.filter { !known.contains($0.id) }
        let lists = [
            ("Frames", frames.map { (FrameTitle.text(of: $0), $0.bounds.union(FrameTitle.box(of: $0, unit: 1))) }),
            ("Scenes", scenes.map { ($0.name, $0.rect) }),
        ].filter { !$0.1.isEmpty }
        guard !lists.isEmpty else { return "" }
        let name = lists.map(\.0).joined(separator: " and ")
        let options = lists.map { group, places in
            "<optgroup label=\"\(group)\">"
                + places.map { "<option value=\"\(Self.numbers($0.1))\">\(SVGWriter.escape($0.0))</option>" }.joined()
                + "</optgroup>"
        }
        return
            "<select id=\"places\" aria-label=\"Go to \(name)\"><option value=\"\">\(name)</option>\(options.joined())"
            + "</select>\n"
    }
}

/// Sound or video that a page can play.
public struct WebClip: Sendable {
    let type: String
    let data: Data

    /// `type` is what kind of file it is, such as `video/mp4`.
    public init(type: String, data: Data) { (self.type, self.data) = (type, data) }

    /// How many bytes it takes up in a page, where three become four letters.
    public var size: Int { (data.count + 2) / 3 * 4 }

    /// Many bytes at a time, in threes, so that the pieces join up.
    private static let step = 3 << 18

    /// Written where a browser reads past it, until it is asked for.
    func write(as number: Int, to sink: FileSink) throws {
        try sink.write("<script type=\"text/plain\" id=\"media\(number)\" data-type=\"\(SVGWriter.escape(type))\">")
        for start in stride(from: data.startIndex, to: data.endIndex, by: Self.step) {
            try Task.checkCancellation()
            let part = data[start..<min(start + Self.step, data.endIndex)]
            try autoreleasepool { try sink.write(part.base64EncodedString()) }
        }
        try sink.write("</script>\n")
    }
}

public extension BoardExport {
    /// One file that shows the board in any browser, with nothing to install and no network. `files` maps asset names
    /// to pictures, and `clips` to what can be played.
    @concurrent
    func webPage(
        to url: URL, files: [String: Data], clips: [String: WebClip], progress: @escaping ProgressReport
    ) async throws -> [ExportNote] {
        let content = try await content()
        let board = content.board
        let page = WebPage(board: board, area: try content.area())
        let playable = Set(board.fileCards.map(\.asset)).filter { clips[$0] != nil }.sorted()
        let numbers = Dictionary(uniqueKeysWithValues: zip(playable, 1...))
        var writer = SVGWriter(images: files.merging(content.made) { _, new in new })
        (writer.clips, writer.opensWindows, writer.canvas) = (numbers, true, board.background)
        let drawing = playable.isEmpty ? 1 : 0.5
        try await StagedFile.make(url) { staged in
            let sink = try FileSink(staged)
            try sink.write(page.head)
            writer.background(of: board, around: page.area, showsPaper: showsPaper)
            try Self.write(board, to: sink, with: &writer) { progress($0 * drawing) }
            try sink.write(WebPage.foot)
            for (index, asset) in playable.enumerated() {
                try clips[asset]?.write(as: index + 1, to: sink)
                progress(drawing + (1 - drawing) * Double(index + 1) / Double(playable.count))
            }
            try sink.write(WebPage.tail)
            try sink.finish()
        }
        return writer.notes
    }
}

extension Board {
    /// The files that show, some of which may be sound or video.
    var fileCards: [FileCard] {
        visibleItems.compactMap { if case .file(let card) = $0.content { card } else { nil } }
    }

    /// How much there is to draw, counting each stroke and each cell of a table.
    var partCount: Int {
        visibleItems.reduce(0) { sum, item in
            switch item.content {
            case .ink(let strokes): sum + strokes.count
            case .table(let table): sum + table.cells.count
            default: sum + 1
            }
        }
    }
}
