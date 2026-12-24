import AnyColourCore
import CoreGraphics
import Foundation

extension BoardRenderer {
    func draw(_ picture: GraphPicture, in frame: Rect, _ context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: frame.x, y: frame.y)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for line in picture.lines { draw(line, in: context) }
        context.saveGState()
        context.clip(to: picture.plot)
        for curve in picture.curves { draw(curve, in: context) }
        context.restoreGState()
        for label in picture.labels { context.drawUpright(label.line, at: label.start) }
    }

    private func draw(_ line: GraphPicture.Line, in context: CGContext) {
        context.addPath(line.path)
        context.setStrokeColor(line.color.cgColor)
        context.setLineWidth(line.width)
        context.strokePath()
    }
}

extension SVGWriter {
    mutating func draw(_ picture: GraphPicture, in frame: Rect) {
        body += "<g transform=\"translate(\(Self.number(frame.x)) \(Self.number(frame.y)))\""
        body += " fill=\"none\" stroke-linecap=\"round\" stroke-linejoin=\"round\">"
        for line in picture.lines { draw(line) }
        let plot = Rect(
            x: picture.plot.minX, y: picture.plot.minY, width: picture.plot.width, height: picture.plot.height)
        let clip = clip("<rect\(Self.geometry(plot))/>")
        body += "<g\(clip)>"
        for curve in picture.curves { draw(curve) }
        body += "</g>"
        for label in picture.labels {
            let anchor =
                switch label.anchor {
                case .leading: "start"
                case .center: "middle"
                case .trailing: "end"
                }
            body += "<text x=\"\(Self.number(label.place.x))\" y=\"\(Self.number(label.place.y))\""
            body += "\(Self.attributes(label.style)) text-anchor=\"\(anchor)\">\(Self.escape(label.words))</text>"
        }
        body += "</g>"
    }

    private mutating func draw(_ line: GraphPicture.Line) {
        body += "<path d=\"\(Self.data(line.path.elements))\"\(Self.paint("stroke", line.color))"
        body += " stroke-width=\"\(Self.number(line.width))\"/>"
    }
}
