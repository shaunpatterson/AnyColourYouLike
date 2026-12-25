import AnyColourCore
import CoreGraphics
import Foundation

/// Mirrors `BoardRenderer`, element for element.
extension SVGWriter {
    mutating func draw(_ item: Item) {
        switch item.content {
        case .ink(let strokes): draw(strokes)
        case .shape(let shape): draw(shape)
        case .sticky(let sticky): draw(sticky)
        case .text(let box): text(box.text, box.style, box.formatting, in: box.frame, centred: false)
        case .picture(let picture):
            draw(picture)
            if let bar = ScaleBar(picture, locale: .current) { draw(bar) }
        case .connector(let connector): draw(connector, isOnMap: item.meta.mapPart != nil)
        case .table(let table): draw(table)
        case .link, .file, .board: drawCard(for: item.content)
        }
    }

    private mutating func drawCard(for content: Item.Content) {
        switch content {
        case .link(let link):
            linked(to: link.url) { $0.card(link.frame, "\(link.title)\n\(link.url)", tint: .blue) }
        case .file(let file): draw(file)
        case .board(let board): card(board.frame, "▦ \(board.title)", tint: .purple)
        default: break
        }
    }

    /// A video is shown by its poster, when one was supplied as the file's picture.
    private mutating func draw(_ file: FileCard) {
        if let clip = clips[file.asset] { body += "<g data-clip=\"\(clip)\" data-name=\"\(Self.escape(file.name))\">" }
        defer { if clips[file.asset] != nil { body += "</g>" } }
        let picture = Picture(frame: file.frame, asset: file.asset)
        guard let image = image(for: picture) else {
            card(file.frame, "📄 \(file.name)", tint: .black)
            return
        }
        draw(picture, showing: image)
        playBadge(on: file.frame)
    }

    private mutating func playBadge(on frame: Rect) {
        let r = min(28, min(frame.width, frame.height) / 4)
        let (x, y) = (frame.midX, frame.midY)
        body += "<circle cx=\"\(Self.number(x))\" cy=\"\(Self.number(y))\""
        body += " r=\"\(Self.number(r))\" fill-opacity=\"0.55\"/>"
        let left = Self.number(x - r * 0.3)
        body += "<path d=\"M\(left) \(Self.number(y - r * 0.45))L\(Self.number(x + r * 0.5)) \(Self.number(y))"
        body += "L\(left) \(Self.number(y + r * 0.45))Z\" fill=\"#ffffff\"/>"
    }

    /// Makes what `content` draws a link, when the address is safe to follow.
    mutating func linked(to address: String, _ content: (inout Self) -> Void) {
        let href = Self.webLink(address)
        if let href {
            let isPage = opensWindows && !href.lowercased().hasPrefix("mailto")
            body += "<a href=\"\(Self.escape(href))\"\(isPage ? " target=\"_blank\" rel=\"noopener noreferrer\"" : "")>"
        }
        content(&self)
        if href != nil { body += "</a>" }
    }

    private static func dash(_ dash: LineDash?, width lineWidth: Double, along line: CGRect) -> String {
        guard let width = BoardRenderer.dashUnit(width: lineWidth, along: line) else { return "" }
        return switch dash {
        case .dashed: " stroke-dasharray=\"\(number(width * 4)) \(number(width * 3))\""
        case .dotted: " stroke-dasharray=\"0.01 \(number(width * 2.5))\""
        case .solid, nil: ""
        }
    }

    private mutating func draw(_ shape: Shape) {
        let outline = Self.data(shape.cgPath.elements)
        var attributes = Self.paint("fill", shape.fill) + Self.paint("stroke", shape.stroke)
        if shape.stroke != nil {
            attributes += " stroke-width=\"\(Self.number(shape.lineWidth))\" stroke-linejoin=\"round\""
            attributes += Self.dash(shape.dash, width: shape.lineWidth, along: shape.cgPath.boundingBox)
            if shape.dash == .dotted { attributes += " stroke-linecap=\"round\"" }
        }
        if shape.shadow == true { attributes += " filter=\"url(#shadow)\"" }
        body += "<path d=\"\(outline)\"\(attributes)/>"
        if let lines = shape.ruling?.lines(in: shape.frame), !lines.isEmpty {
            let path = lines.map { Self.data([.move(x: $0.from.x, y: $0.from.y), .line(x: $0.to.x, y: $0.to.y)]) }
                .joined(separator: " ")
            body += "<path d=\"\(path)\" fill=\"none\"\(Self.paint("stroke", Ruling.color))"
            body += " stroke-width=\"\(Self.number(Ruling.lineWidth))\"/>"
        }
        // A frame's title goes above it: see `titles`.
        if shape.plot != nil {
            if let picture = GraphPicture.of(shape) { draw(picture, in: shape.frame) }
        } else if shape.container != true {
            text(shape.text, shape.textStyle, shape.formatting, in: shape.frame, centred: true)
        }
    }

    private mutating func draw(_ sticky: Sticky) {
        body += "<rect\(Self.geometry(sticky.frame))\(Self.paint("fill", sticky.color)) filter=\"url(#shadow)\"/>"
        text(sticky.text, sticky.textStyle, sticky.formatting, in: sticky.frame, centred: false)
    }

    private mutating func card(_ frame: Rect, _ words: String, tint: RGBA) {
        body += "<rect\(Self.geometry(frame)) rx=\"10\" fill=\"#f2f2f2\"\(Self.paint("stroke", .gray))/>"
        text(words, TextStyle(size: 14, color: tint), in: frame, centred: false)
    }

    private mutating func draw(_ connector: Connector, isOnMap: Bool) {
        let points = connector.polyline
        let width = connector.lineWidth
        let shaft = isOnMap ? ArrowHead.shaft(of: connector, points) : points
        let line = shaft.map { "\(Self.number($0.x)),\(Self.number($0.y))" }.joined(separator: " ")
        body += "<polyline points=\"\(line)\" fill=\"none\"\(Self.paint("stroke", connector.color))"
        body += " stroke-width=\"\(Self.number(width))\" stroke-linecap=\"round\" stroke-linejoin=\"round\""
        body += "\(Self.dash(connector.dash, width: width, along: Item(content: .connector(connector)).frame.cgRect))/>"
        let length = ArrowHead.length(width, isOnMap: isOnMap)
        let hasOwnTip = connector.tip != nil && connector.tip != .filled
        if hasOwnTip { draw(tipsOf: connector) }
        if !hasOwnTip, connector.end.arrow {
            arrowhead(at: points[points.count - 1], from: points[points.count - 2], length, connector.color)
        }
        if !hasOwnTip, connector.start.arrow { arrowhead(at: points[0], from: points[1], length, connector.color) }
        if connector.labelBeside == true {
            draw(beside: connector)
        } else if let label = connector.label, !label.isEmpty {
            draw(LabelPlate(label, at: connector.middle, onMap: isOnMap ? canvas : nil))
        }
    }

    private mutating func arrowhead(at tip: Point, from previous: Point, _ length: Double, _ color: RGBA) {
        let angle = atan2(tip.y - previous.y, tip.x - previous.x)
        let sides = [-1.0, 1.0].map { side in
            let a = angle + .pi - side * ArrowHead.angle
            return "L\(Self.number(tip.x + length * cos(a))) \(Self.number(tip.y + length * sin(a)))"
        }
        body += "<path d=\"M\(Self.number(tip.x)) \(Self.number(tip.y))\(sides.joined())Z\""
        body += "\(Self.paint("fill", color))/>"
    }

    private mutating func draw(_ plate: LabelPlate) {
        body += "<rect\(Self.geometry(plate.ground)) rx=\"\(Self.number(plate.corner))\""
        body += "\(Self.paint("fill", plate.color))/>"
        text(plate.label, plate.style, in: plate.words, centred: true)
    }

    private mutating func draw(_ table: Table) {
        body += "<rect\(Self.geometry(table.frame)) fill=\"#ffffff\"\(Self.paint("stroke", table.lineColor))/>"
        // A damaged board may claim more cells than it holds.
        let (count, overflow) = table.rows.multipliedReportingOverflow(by: table.columns)
        guard !overflow, table.rows > 0, table.columns > 0, count == table.cells.count else { return }
        let grid = TableGrid(table)
        for row in 0..<table.rows {
            for column in 0..<table.columns {
                let cell = grid.frame(row: row, column: column)
                let index = row * table.columns + column
                let fill = table.fill(ofCell: index).map { Self.paint("fill", $0) } ?? " fill=\"none\""
                body += "<rect\(Self.geometry(cell))\(fill)\(Self.paint("stroke", table.lineColor))/>"
                text(table.cells[index], table.textStyle(ofCell: index), in: cell, centred: false)
            }
        }
    }

    /// Markers for votes, comments and links at the item's corners.
    mutating func badges(_ item: Item) {
        let votes = item.meta.votes.flatMap { $0 > 0 ? $0 : nil }
        guard votes != nil || item.meta.comment != nil || item.meta.link != nil else { return }
        let box = item.bounds
        if let votes { badge("\(votes)", at: Point(x: box.maxX, y: box.minY), fill: .red) }
        if item.meta.comment != nil { badge("💬", at: Point(x: box.minX, y: box.minY), fill: .orange) }
        if let link = item.meta.link {
            linked(to: link) { $0.badge("↗", at: Point(x: box.maxX, y: box.maxY), fill: .blue) }
        }
    }

    private mutating func badge(_ words: String, at corner: Point, fill: RGBA) {
        let (x, y) = (Self.number(corner.x), Self.number(corner.y))
        body += "<circle cx=\"\(x)\" cy=\"\(y)\" r=\"12\"\(Self.paint("fill", fill))/>"
        body += "<text x=\"\(x)\" y=\"\(y)\" font-family=\"sans-serif\" font-size=\"12\" font-weight=\"bold\""
        body += " fill=\"#ffffff\" text-anchor=\"middle\" dominant-baseline=\"central\">\(words)</text>\n"
    }
}
