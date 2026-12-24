import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import Synchronization

/// What a graph is drawn from, in points from the top left corner of its frame. The screen, PDF and SVG all draw this.
struct GraphPicture {
    /// All that decides how it looks.
    struct Key: Hashable {
        let graph: Graph
        let formulas: [String]
        let style: TextStyle
        let width: Double
        let height: Double
    }

    struct Line {
        var path: CGPath
        var color: RGBA
        var width: Double
    }

    struct Label {
        var words: String
        var style: TextStyle
        /// Where the line of text stands: its start, middle or end, as `anchor` says.
        var place: CGPoint
        var anchor: TextStyle.Alignment
        var line: CTLine
        var width: Double

        var start: CGPoint { CGPoint(x: place.x - width * anchor.share, y: place.y) }
        var box: CGRect { CGRect(x: start.x, y: place.y - style.size, width: width, height: style.size * 1.3) }
    }

    var scale: GraphScale
    /// The area of the curves, which they are cut off at.
    var plot: CGRect
    /// The grid, the axes, and the marks beside the formulas.
    var lines: [Line] = []
    var curves: [Line] = []
    var labels: [Label] = []

    /// Points in all of its paths, as a measure of the memory it takes.
    var weight = 0
}

private extension TextStyle.Alignment {
    /// How much of a text is before the place it is put at.
    var share: Double {
        switch self {
        case .leading: 0
        case .center: 0.5
        case .trailing: 1
        }
    }
}

// MARK: Remembering pictures

/// Graphs already worked out. Drawing one again, as every step of scrolling does, only follows its paths.
private final class GraphPictures: Sendable {
    /// Paths and lines of text never change, and may be used from any thread.
    private struct Made: @unchecked Sendable {
        let picture: GraphPicture
    }

    private struct Shelf {
        var pictures: [GraphPicture.Key: Made] = [:]
        var weight = 0
    }

    /// About 50 MB, and room for some hundred of the densest curves there can be. Resizing a graph passes through many.
    private static let limit = 2_000_000
    static let shared = GraphPictures()
    private let shelf = Mutex(Shelf())

    func picture(_ key: GraphPicture.Key, make: () -> GraphPicture) -> GraphPicture {
        if let known = shelf.withLock({ $0.pictures[key] }) { return known.picture }
        let new = Made(picture: make())
        shelf.withLock { shelf in
            if shelf.weight > Self.limit { shelf = Shelf() }
            shelf.pictures[key] = new
            shelf.weight += new.picture.weight + 1_000
        }
        return new.picture
    }
}

extension GraphPicture {
    private static let smallest = 40.0
    /// Of the letters.
    private static let sizes = 6.0...72.0

    /// `nil` for a shape that is no graph, or one too small to show anything.
    static func of(_ shape: Shape) -> GraphPicture? {
        guard let graph = shape.plot else { return nil }
        let (width, height) = (shape.frame.width, shape.frame.height)
        guard width >= smallest, height >= smallest, width < 1e6, height < 1e6 else { return nil }
        var style = shape.textStyle
        // Numbers have a place of their own, so what is said about paragraphs does not matter.
        (style.alignment, style.list, style.highlight) = (.leading, .plain, nil)
        style.size = min(max(style.size, sizes.lowerBound), sizes.upperBound)
        let key = Key(
            graph: graph, formulas: shape.formulas, style: style, width: width, height: height)
        return GraphPictures.shared.picture(key) { GraphPicture(key) }
    }
}

public extension BoardRenderer {
    /// The part of the plane a graph shows; `nil` for any other shape.
    static func graphScale(of shape: Shape) -> GraphScale? { GraphPicture.of(shape)?.scale }

    /// Whether nothing of any curve is in the part of the plane that a graph shows.
    static func isBlankGraph(_ shape: Shape) -> Bool {
        GraphPicture.of(shape)?.curves.allSatisfy(\.path.isEmpty) != false
    }

    /// Draws a shape by itself, with the corner of its frame at the origin, for a preview.
    func drawAlone(_ shape: Shape, in context: CGContext) {
        var item = Item(content: .shape(shape))
        item.frame = Rect(x: 0, y: 0, width: shape.frame.width, height: shape.frame.height)
        draw(dark ? Self.adapted(item) : item, in: context)
    }
}
