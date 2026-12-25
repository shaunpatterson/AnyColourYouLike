import AnyColourCore
import CoreGraphics
import Foundation

public extension BoardExport {
    /// The visible items as SVG: vectors and real text, with pictures embedded. `files` maps asset names to the
    /// stored picture bytes; missing ones show as grey.
    @concurrent
    func svg(
        to url: URL, files: [String: Data], progress: @escaping ProgressReport
    ) async throws -> [ExportNote] {
        let content = try await content()
        let (board, area) = (content.board, try content.area())
        var writer = SVGWriter(images: files.merging(content.made) { _, new in new })
        writer.canvas = board.background
        try await StagedFile.make(url) { staged in
            let sink = try FileSink(staged)
            try sink.write(SVGWriter.head(area, background: board.background))
            try Self.write(board, to: sink, with: &writer, progress: progress)
            try sink.write(SVGWriter.tail)
            try sink.finish()
        }
        return writer.notes
    }

    /// Everything on the board, back to front.
    internal static func write(
        _ board: Board, to sink: FileSink, with writer: inout SVGWriter, progress: ProgressReport
    ) throws {
        let (items, grounds) = (board.visibleItems, board.grounds)
        for (index, item) in items.enumerated() {
            try Task.checkCancellation()
            try autoreleasepool {
                writer.add(board.captioned(item, on: grounds))
                try writer.flush(to: sink)
            }
            progress(Double(index + 1) / Double(items.count))
        }
        writer.titles(board)
        try writer.flush(to: sink)
    }
}

/// Builds the document as text, an item at a time.
struct SVGWriter {
    static let tail = "</svg>\n"
    static let shadow = """
        <defs><filter id="shadow" x="-20%" y="-20%" width="140%" height="150%">\
        <feDropShadow dx="0" dy="3" stdDeviation="4" flood-opacity="0.25"/></filter></defs>
        """

    let images: [String: Data]
    /// What has not been written to the file yet.
    var body = ""
    /// The names of pictures that are in the file already. Others that show the same refer to them, as a picture can
    /// be large and be there many times. `nil` for what cannot be read.
    var pictures: [String: String?] = [:]
    /// Pictures shown as grey.
    var unreadable = 0
    /// The numbers of the sounds and videos that can be played where this is shown, by asset name.
    var clips: [String: Int] = [:]
    /// Whether web links open beside what they are on.
    var opensWindows = false
    /// What the board is drawn on.
    var canvas = RGBA.white
    private var clipCount = 0

    init(images: [String: Data]) {
        self.images = images
    }

    /// What to tell the person about the file.
    var notes: [ExportNote] { unreadable == 0 ? [] : [.missingPictures(unreadable)] }

    static func head(_ area: Rect, background: RGBA) -> String {
        let box = [area.x, area.y, area.width, area.height].map(number).joined(separator: " ")
        let size = "width=\"\(number(area.width))\" height=\"\(number(area.height))\""
        return """
            <?xml version="1.0" encoding="UTF-8"?>
            <svg xmlns="http://www.w3.org/2000/svg" \(size) viewBox="\(box)">
            \(shadow)
            <rect\(geometry(area))\(paint("fill", background))/>

            """
    }

    mutating func flush(to sink: FileSink) throws {
        try sink.write(body)
        body.removeAll(keepingCapacity: body.utf8.count < 1 << 20)
    }

    mutating func add(_ item: Item) {
        var attributes = Self.turn(item)
        if let opacity = item.meta.opacity, opacity < 1 {
            attributes += " opacity=\"\(Self.number(max(0, opacity)))\""
        }
        body += "<g\(attributes)>"
        draw(item)
        body += "</g>\n"
        badges(item)
    }

    static func turn(_ item: Item) -> String {
        guard item.rotation != 0, !item.isInk else { return "" }
        let centre = item.frame.center
        let turn = [item.rotation * 180 / .pi, centre.x, centre.y].map(number).joined(separator: " ")
        return " transform=\"rotate(\(turn))\""
    }

    /// Starts a clip path holding `path`, and returns the attribute that applies it.
    mutating func clip(_ path: String) -> String {
        clipCount += 1
        body += "<clipPath id=\"clip\(clipCount)\">\(path)</clipPath>"
        return " clip-path=\"url(#clip\(clipCount))\""
    }

    // MARK: Values

    static func number(_ value: Double) -> String {
        guard value.isFinite else { return "0" }
        let rounded = (value * 1_000).rounded() / 1_000
        if let whole = Int(exactly: rounded) { return String(whole) }
        return rounded.isFinite ? String(rounded) : String(value)
    }

    /// `fill="#rrggbb"` or the same for `stroke`, with its opacity; `none` when there is no colour.
    static func paint(_ attribute: String, _ color: RGBA?) -> String {
        guard let color else { return " \(attribute)=\"none\"" }
        func byte(_ c: Double) -> Int { c.isFinite ? Int((min(max(c, 0), 1) * 255).rounded()) : 0 }
        let hex = String(format: "#%02x%02x%02x", byte(color.r), byte(color.g), byte(color.b))
        let alpha = color.a < 1 ? " \(attribute)-opacity=\"\(number(max(0, color.a)))\"" : ""
        return " \(attribute)=\"\(hex)\"\(alpha)"
    }

    static func geometry(_ rect: Rect) -> String {
        " x=\"\(number(rect.x))\" y=\"\(number(rect.y))\""
            + " width=\"\(number(max(0, rect.width)))\" height=\"\(number(max(0, rect.height)))\""
    }

    static func data(_ elements: [PathElement]) -> String {
        func join(_ command: String, _ values: Double...) -> String {
            command + values.map(number).joined(separator: " ")
        }
        return elements.map { element in
            switch element {
            case .move(let x, let y): join("M", x, y)
            case .line(let x, let y): join("L", x, y)
            case .quad(let cx, let cy, let x, let y): join("Q", cx, cy, x, y)
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y): join("C", c1x, c1y, c2x, c2y, x, y)
            case .close: "Z"
            }
        }.joined()
    }

    private static let entities: [Unicode.Scalar: String] = [
        "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&apos;",
    ]

    /// Escapes markup and drops the characters XML cannot hold at all.
    static func escape(_ string: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in string.unicodeScalars {
            if let entity = entities[scalar] {
                result.append(contentsOf: entity.unicodeScalars)
            } else if scalar.properties.generalCategory != .control || "\t\n\r".unicodeScalars.contains(scalar) {
                if scalar.value != 0xFFFE, scalar.value != 0xFFFF { result.append(scalar) }
            }
        }
        return String(result)
    }

    /// The address if a reader may safely follow it.
    static func webLink(_ string: String) -> String? {
        guard let scheme = URL(string: string)?.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme)
        else { return nil }
        return string
    }
}

private extension Item {
    var isInk: Bool {
        if case .ink = content { true } else { false }
    }
}
