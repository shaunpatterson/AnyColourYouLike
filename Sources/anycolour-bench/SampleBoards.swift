import AnyColourCore
import Foundation
import PencilKit

/// Boards laid out on a grid, the same on every run.
enum SampleBoards {
    /// One handwriting-sized stroke per cell.
    private static let strokeSpacing = 40.0
    private static let cell = (width: 240.0, height: 200.0)
    private static let strokesPerDrawing = 8

    static func stroke(originX: Double, originY: Double) -> Stroke {
        Stroke(
            inkType: PKInk.InkType.pen.rawValue, color: RGBA(r: 0, g: 0, b: 0), createdAt: 1_700_000_000,
            randomSeed: 1,
            points: (0..<20).map { i in
                let t = Double(i)
                return StrokePoint(
                    x: originX + t * 1.5, y: originY + 10 + 8 * sin(t / 2), timeOffset: t / 120,
                    width: 3, height: 3, opacity: 1, force: 1, azimuth: 0.5, altitude: 1,
                    secondaryScale: 1, threshold: 0)
            })
    }

    /// A square-ish board of strokes, committed as items of `perItem` neighbouring strokes.
    static func ink(strokes count: Int, perItem: Int) -> Board {
        let side = Int(Double(perItem).squareRoot().rounded(.up))  // strokes per item edge
        let itemsPerRow = max(1, Int((Double(count) / Double(perItem)).squareRoot().rounded(.up)))
        let items = stride(from: 0, to: count, by: perItem).enumerated().map { index, start in
            let column = Double(index % itemsPerRow * side), row = Double(index / itemsPerRow * side)
            let strokes = (0..<min(perItem, count - start)).map { n in
                stroke(
                    originX: (column + Double(n % side)) * strokeSpacing,
                    originY: (row + Double(n / side)) * strokeSpacing)
            }
            return Item(content: .ink(strokes))
        }
        return Board(title: "\(count) strokes, \(perItem) per item (\(items.count) items)", items: items)
    }

    /// Graphs side by side, a few of them as dense as a curve can be.
    static func graphs(_ count: Int) -> Board {
        let formulas = [
            "y = sin(x)/x\ny = 1/x", "y = tan(x)", "x^2 + y^2 = 9\ny = x^2 - 3", "y = floor(x)", "y = sin(1000x)",
        ]
        let items = (0..<count).map { i in
            let frame = Rect(x: Double(i % 10) * 240, y: Double(i / 10) * 180, width: 230, height: 170)
            return Item(content: .shape(Shape(Graph(), of: [formulas[i % formulas.count]], in: frame)))
        }
        return Board(title: "\(count) graphs", items: items)
    }

    /// What a working board holds: notes, shapes, text, drawings, tables, cards, and arrows joining some of them.
    static func mixed(items count: Int) -> Board {
        let columns = Int(Double(count).squareRoot().rounded(.up))
        var items: [Item] = []
        items.reserveCapacity(count)
        for index in 0..<count {
            let frame = Rect(
                x: Double(index % columns) * cell.width, y: Double(index / columns) * cell.height, width: 160,
                height: 120)
            items.append(Item(content: content(index, frame, after: items)))
        }
        // Any change puts the ends of the arrows where they belong.
        let editor = Editor(board: Board(title: "", items: items))
        editor.rename("\(count) mixed items")
        return editor.board
    }

    private static func content(_ index: Int, _ frame: Rect, after items: [Item]) -> Item.Content {
        let text = "Item \(index): remember to ask about this"
        switch index % 10 {
        case 0, 5:
            return .ink(
                (0..<strokesPerDrawing).map { n in
                    stroke(
                        originX: frame.x + Double(n % 4) * strokeSpacing,
                        originY: frame.y + Double(n / 4) * strokeSpacing)
                })
        case 1, 6: return .sticky(Sticky(frame: frame, text: text))
        case 2, 7: return .shape(Shape(kind: .roundedRectangle, frame: frame, stroke: .black, text: text))
        case 3: return .text(TextBox(frame: frame, text: text))
        case 4: return .link(LinkCard(frame: frame, url: "https://example.com/\(index)", title: text))
        case 8:
            var table = Table(frame: frame, rows: 3, columns: 3)
            table.cells = (0..<9).map { "\($0)" }
            return .table(table)
        default:
            // From the note before last row's end to the shape beside it, so that moving either moves the arrow.
            return .connector(
                Connector(
                    start: .init(item: items[index - 3].id, point: items[index - 3].bounds.center),
                    end: .init(item: items[index - 7].id, point: items[index - 7].bounds.center, arrow: true)))
        }
    }
}
