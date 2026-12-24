import AnyColourCore
import CoreGraphics
import Foundation

/// Writes boards as SVG: vectors and real text, with pictures embedded.
public enum SVGExporter {
    /// The visible items. `images` maps asset names to the stored picture bytes; missing ones show as grey.
    public static func svg(_ board: Board, images: [String: Data] = [:]) throws -> Data {
        guard let area = Exporter.contentRect(board) else { throw Exporter.Failure.nothingToExport }
        var writer = SVGWriter(images: images)
        for item in board.visibleItems { writer.add(board.captioned(item)) }
        writer.titles(board)
        return Data(writer.document(area, background: board.background).utf8)
    }
}

/// Builds the document as text.
struct SVGWriter {
    let images: [String: Data]
    var body = ""
    /// Data URIs already made, so a repeated picture is only encoded once. Empty when unreadable.
    var uris: [String: String] = [:]
    private var clipCount = 0

    init(images: [String: Data]) {
        self.images = images
    }

    func document(_ area: Rect, background: RGBA) -> String {
        let box = [area.x, area.y, area.width, area.height].map(Self.number).joined(separator: " ")
        let size = "width=\"\(Self.number(area.width))\" height=\"\(Self.number(area.height))\""
        return """
            <?xml version="1.0" encoding="UTF-8"?>
            <svg xmlns="http://www.w3.org/2000/svg" \(size) viewBox="\(box)">
            <defs><filter id="shadow" x="-20%" y="-20%" width="140%" height="150%">\
            <feDropShadow dx="0" dy="3" stdDeviation="4" flood-opacity="0.25"/></filter></defs>
            <rect\(Self.geometry(area))\(Self.paint("fill", background))/>
            \(body)</svg>

            """
    }

    mutating func add(_ item: Item) {
        var attributes = ""
        if item.rotation != 0, !item.isInk {
            let centre = item.frame.center
            let turn = [item.rotation * 180 / .pi, centre.x, centre.y].map(Self.number).joined(separator: " ")
            attributes += " transform=\"rotate(\(turn))\""
        }
        if let opacity = item.meta.opacity, opacity < 1 {
            attributes += " opacity=\"\(Self.number(max(0, opacity)))\""
        }
        body += "<g\(attributes)>"
        draw(item.content)
        body += "</g>\n"
        badges(item)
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
