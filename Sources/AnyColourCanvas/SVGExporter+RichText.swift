import AnyColourCore
import CoreGraphics
import Foundation

/// Formatted text, laid out just as it is on screen.
extension SVGWriter {
    mutating func formatted(_ rich: RichText, in frame: Rect, centred: Bool) {
        guard let layout = TextLayout(rich, in: frame, centred: centred) else { return }
        for (marker, start) in layout.markers { draw(marker, at: start) }
        for (mark, start) in layout.dues { draw(mark, at: start) }
        for line in layout.lines where !line.pieces.isEmpty {
            for piece in line.pieces {
                guard let color = piece.style.highlight else { continue }
                let box = TextLayout.highlight(of: piece, at: line.origin)
                body += "<rect\(Self.geometry(Rect(box)))\(Self.paint("fill", color))/>"
            }
            draw(line, alignment: layout.alignment)
        }
    }

    private mutating func draw(_ line: TextLayout.Line, alignment: TextStyle.Alignment) {
        let end = line.pieces.last.map { $0.x + $0.width } ?? line.origin.x
        // The reader's fonts may be wider or narrower, so the line is held where it is aligned.
        let (x, anchor) =
            switch alignment {
            case .leading: (line.origin.x, "start")
            case .center: ((line.origin.x + end) / 2, "middle")
            case .trailing: (end, "end")
            }
        body += "<text x=\"\(Self.number(x))\" y=\"\(Self.number(line.origin.y))\" text-anchor=\"\(anchor)\""
        body += " xml:space=\"preserve\">"
        for piece in line.pieces {
            linked(to: piece.link ?? "") {
                $0.body += "<tspan\(Self.attributes(piece.style))>\(Self.escape(piece.words))</tspan>"
            }
        }
        body += "</text>"
    }

    private mutating func draw(_ mark: DueMark, at start: CGPoint) {
        let (box, place) = (mark.box(at: start), mark.letters(at: start))
        body += "<rect\(Self.geometry(Rect(box))) rx=\"\(Self.number(box.height / 2))\""
        body += "\(Self.paint("fill", mark.background))/>"
        body += "<text x=\"\(Self.number(place.x))\" y=\"\(Self.number(place.y))\""
        body += "\(Self.attributes(mark.style)) xml:space=\"preserve\">\(Self.escape(mark.words))</text>"
    }

    private mutating func draw(_ marker: TextMarker, at start: CGPoint) {
        switch marker.sign {
        case .words(let words):
            body += "<text x=\"\(Self.number(start.x))\" y=\"\(Self.number(start.y))\""
            body += "\(Self.attributes(marker.style)) xml:space=\"preserve\">\(Self.escape(words))</text>"
        case .box(let checked):
            let line = marker.lineWidth
            let box = marker.box(at: start).insetBy(dx: line / 2, dy: line / 2)
            let width = " stroke-width=\"\(Self.number(line))\""
            body += "<rect\(Self.geometry(Rect(box))) rx=\"\(Self.number(box.width * TextMarker.boxCorner))\""
            body += "\(Self.paint("fill", checked ? marker.style.color : nil))"
            body += "\(Self.paint("stroke", marker.style.color))\(width)/>"
            guard checked else { return }
            let points = TextMarker.tick(in: box).map { "\(Self.number($0.x)),\(Self.number($0.y))" }
            body += "<polyline points=\"\(points.joined(separator: " "))\" fill=\"none\""
            body += "\(Self.paint("stroke", marker.tickColor))\(width) stroke-linecap=\"round\"/>"
        }
    }
}

private extension Rect {
    init(_ rect: CGRect) { self.init(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height) }
}
