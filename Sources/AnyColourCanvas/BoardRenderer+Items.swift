import AnyColourCore
import CoreGraphics
import Foundation

extension BoardRenderer {
    func draw(_ item: Item, in context: CGContext) {
        let showsText = item.id != editing
        context.saveGState()
        defer { context.restoreGState() }
        Self.turn(context, for: item)
        switch item.content {
        // A frame's title goes above it: see `drawTitles`.
        case .shape(let shape): draw(shape, showsText: showsText && shape.container != true, in: context)
        case .sticky(let sticky): draw(sticky, showsText: showsText, in: context)
        case .text(let box):
            if showsText {
                drawText(box.text, box.style, box.formatting, in: box.frame, centred: false, context: context)
            }
        case .picture(let picture):
            draw(picture, in: context)
            drawBar(on: picture, in: context)
        // A file card with a picture to show is a video.
        case .file(let file) where images[file.asset] != nil:
            draw(Picture(frame: file.frame, asset: file.asset), in: context)
            drawPlayBadge(on: file.frame, in: context)
        case .connector(let connector):
            draw(connector, isOnMap: item.meta.mapPart != nil, showsText: showsText, in: context)
        case .table(let table): draw(table, showsText: showsText, in: context)
        case .link, .file, .board: drawCard(for: item.content, in: context)
        case .ink: break
        }
    }

    private func draw(_ sticky: Sticky, showsText: Bool, in context: CGContext) {
        setShadow(drop: 3, blur: 8, strength: 0.25, in: context)
        context.setFillColor(sticky.color.cgColor)
        context.fill(sticky.frame.cgRect)
        context.setShadow(offset: .zero, blur: 0, color: nil)
        guard showsText else { return }
        drawText(
            sticky.text, sticky.textStyle, sticky.formatting, in: sticky.frame, centred: false, context: context)
    }

    private func setShadow(drop: Double, blur: Double, strength: Double, in context: CGContext) {
        context.setShadow(
            offset: CGSize(width: 0, height: drop * shadowUnit.height), blur: blur * abs(shadowUnit.width),
            color: CGColor(gray: 0, alpha: strength))
    }

    private func drawCard(for content: Item.Content, in context: CGContext) {
        switch content {
        case .link(let link): drawCard(link.frame, "\(link.title)\n\(link.url)", tint: .blue, in: context)
        case .file(let file): drawCard(file.frame, "📄 \(file.name)", tint: .black, in: context)
        case .board(let card): drawCard(card.frame, "▦ \(card.title)", tint: .purple, in: context)
        default: break
        }
    }

    private func drawCard(_ frame: Rect, _ text: String, tint: RGBA, in context: CGContext) {
        context.setFillColor(CGColor(gray: 0.95, alpha: 1))
        context.setStrokeColor(RGBA.gray.cgColor)
        context.addPath(CGPath(roundedRect: frame.cgRect, cornerWidth: 10, cornerHeight: 10, transform: nil))
        context.drawPath(using: .fillStroke)
        drawText(text, TextStyle(size: 14, color: tint), in: frame, centred: false, context: context)
    }

    /// What the gaps in a line are measured by. Usually its width, but a line longer than any other on a board has
    /// longer ones: the time it takes grows with the square of their number. `nil` for one with an end so far away that
    /// it takes seconds only to measure it, which has no gaps.
    static func dashUnit(width: Double, along line: CGRect) -> Double? {
        let length = line.width + line.height
        return length < 1e6 ? max(width, length / 20_000) : nil
    }

    private static func setDash(_ dash: LineDash?, width lineWidth: Double, along line: CGRect, in context: CGContext) {
        guard let width = dashUnit(width: lineWidth, along: line) else { return }
        switch dash {
        case .dashed: context.setLineDash(phase: 0, lengths: [width * 4, width * 3])
        case .dotted:
            context.setLineCap(.round)
            context.setLineDash(phase: 0, lengths: [0.01, width * 2.5])
        case .solid, nil: break
        }
    }

    private func draw(_ shape: Shape, showsText: Bool, in context: CGContext) {
        context.saveGState()
        if shape.shadow == true {
            setShadow(drop: 4, blur: 10, strength: 0.3, in: context)
        }
        if let fill = shape.fill {
            context.addPath(shape.cgPath)
            context.setFillColor(fill.cgColor)
            context.fillPath()
        }
        if let ruling = shape.ruling { draw(ruling, in: shape.frame, context) }
        if let stroke = shape.stroke {
            context.addPath(shape.cgPath)
            context.setStrokeColor(stroke.cgColor)
            context.setLineWidth(shape.lineWidth)
            context.setLineJoin(.round)
            Self.setDash(shape.dash, width: shape.lineWidth, along: shape.cgPath.boundingBox, in: context)
            context.strokePath()
        }
        context.restoreGState()
        if shape.plot != nil {
            if let picture = GraphPicture.of(shape) { draw(picture, in: shape.frame, context) }
            return
        }
        guard showsText else { return }
        drawText(shape.text, shape.textStyle, shape.formatting, in: shape.frame, centred: true, context: context)
    }

    private func draw(_ ruling: Ruling, in box: Rect, _ context: CGContext) {
        context.setStrokeColor(Ruling.color.cgColor)
        context.setLineWidth(max(Ruling.lineWidth, Ruling.lineWidth / scale))
        for line in ruling.lines(in: box) {
            context.strokeLineSegments(between: [
                CGPoint(x: line.from.x, y: line.from.y), CGPoint(x: line.to.x, y: line.to.y),
            ])
        }
    }

    private func draw(_ picture: Picture, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        if let mask = picture.mask {
            context.addPath(Shape(kind: mask, frame: picture.frame).cgPath)
            context.clip()
        }
        let centre = picture.frame.center
        context.translateBy(x: centre.x, y: centre.y)
        context.scaleBy(x: picture.flipHorizontal == true ? -1 : 1, y: picture.flipVertical == true ? -1 : 1)
        context.translateBy(x: -centre.x, y: -centre.y)
        if !drawContents(of: picture, in: context) {
            context.setFillColor(CGColor(gray: 0.85, alpha: 1))
            context.fill(picture.frame.cgRect)
        }
    }

    private func draw(_ connector: Connector, isOnMap: Bool, showsText: Bool, in context: CGContext) {
        let points = connector.polyline.map { CGPoint(x: $0.x, y: $0.y) }
        context.setStrokeColor(connector.color.cgColor)
        context.setFillColor(connector.color.cgColor)
        context.setLineWidth(connector.lineWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.saveGState()
        let line = Item(content: .connector(connector)).frame.cgRect
        Self.setDash(connector.dash, width: connector.lineWidth, along: line, in: context)
        context.addLines(
            between: (isOnMap ? ArrowHead.shaft(of: connector, connector.polyline) : connector.polyline).map {
                CGPoint(x: $0.x, y: $0.y)
            })
        context.strokePath()
        context.restoreGState()
        let length = ArrowHead.length(connector.lineWidth, isOnMap: isOnMap)
        func head(at tip: CGPoint, from previous: CGPoint) {
            let angle = atan2(tip.y - previous.y, tip.x - previous.x)
            context.move(to: tip)
            for side in [-1.0, 1.0] {
                let a = angle + .pi - side * ArrowHead.angle
                context.addLine(to: CGPoint(x: tip.x + length * cos(a), y: tip.y + length * sin(a)))
            }
            context.fillPath()
        }
        let hasOwnTip = connector.tip != nil && connector.tip != .filled
        if hasOwnTip { draw(tipsOf: connector, in: context) }
        if !hasOwnTip, connector.end.arrow { head(at: points[points.count - 1], from: points[points.count - 2]) }
        if !hasOwnTip, connector.start.arrow { head(at: points[0], from: points[1]) }
        if connector.labelBeside == true {
            if showsText { draw(beside: connector, in: context) }
        } else if showsText, let label = connector.label {
            draw(LabelPlate(label, at: connector.middle, onMap: isOnMap ? canvas : nil), in: context)
        }
    }

    private func draw(_ plate: LabelPlate, in context: CGContext) {
        context.setFillColor(plate.color.cgColor)
        context.addPath(
            CGPath(
                roundedRect: plate.ground.cgRect, cornerWidth: plate.corner, cornerHeight: plate.corner, transform: nil)
        )
        context.fillPath()
        drawText(plate.label, plate.style, in: plate.words, centred: true, context: context)
    }

    private func draw(_ table: Table, showsText: Bool, in context: CGContext) {
        let grid = TableGrid(table)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(table.frame.cgRect)
        context.setStrokeColor(table.lineColor.cgColor)
        context.setLineWidth(1)
        for row in 0..<table.rows {
            for column in 0..<table.columns {
                let cell = grid.frame(row: row, column: column)
                let index = row * table.columns + column
                if let fill = table.fill(ofCell: index) {
                    context.setFillColor(fill.cgColor)
                    context.fill(cell.cgRect)
                }
                context.stroke(cell.cgRect)
                guard showsText || index != editingCell else { continue }
                drawText(
                    table.cells[index], table.textStyle(ofCell: index), in: cell, centred: false, context: context)
            }
        }
    }

    /// Small markers for votes, comments and links, drawn upright at the item's corners.
    func drawBadges(_ item: Item, in context: CGContext) {
        let box = item.bounds
        func badge(_ text: String, at corner: Point, fill: RGBA) {
            let circle = Rect(x: corner.x - 12, y: corner.y - 12, width: 24, height: 24)
            context.setFillColor(fill.cgColor)
            context.fillEllipse(in: circle.cgRect)
            drawText(
                text, TextStyle(size: 12, bold: true, alignment: .center, color: .white), in: circle.insetBy(-8),
                centred: true, context: context)
        }
        if let votes = item.meta.votes, votes > 0 {
            badge("\(votes)", at: Point(x: box.maxX, y: box.minY), fill: .red)
        }
        if item.meta.comment != nil { badge("💬", at: Point(x: box.minX, y: box.minY), fill: .orange) }
        if item.meta.link != nil { badge("↗", at: Point(x: box.maxX, y: box.maxY), fill: .blue) }
    }
}
