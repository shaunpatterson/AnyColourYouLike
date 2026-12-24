import Foundation

@testable import AnyColourCore

func tableBox(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
    Rect(x: x, y: y, width: width, height: height)
}

/// A 3 by 2 table of 100 by 40 cells at the origin, with a picture-sized shape elsewhere.
struct TableFixture {
    let editor: Editor
    let table: UUID
    let shape: UUID

    init() { self.init(shape: Rect(x: 500, y: 500, width: 160, height: 120)) }

    init(shape size: Rect) {
        editor = Editor(board: Board(title: ""))
        table = editor.insert(.table(Table(frame: tableBox(0, 0, 200, 120), rows: 3, columns: 2)))
        shape = editor.insert(.shape(Shape(kind: .rectangle, frame: size)))
    }

    var grid: Table {
        guard case .table(let value) = editor.item(table)?.content else { preconditionFailure("the table is gone") }
        return value
    }

    func frame(_ id: UUID) -> Rect { editor.item(id)?.frame ?? tableBox(0, 0, 0, 0) }

    func put(_ id: UUID, row: Int, column: Int) {
        editor.selection = [id]
        editor.put(in: CellAnchor(table: table, row: row, column: column))
    }
}

func pen(_ points: [Point]) -> Stroke {
    Stroke(
        inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
        points: points.map {
            StrokePoint(
                x: $0.x, y: $0.y, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                secondaryScale: 1, threshold: 0)
        })
}

func isClose(_ a: Point, _ b: Point) -> Bool { a.distance(to: b) < 0.001 }
