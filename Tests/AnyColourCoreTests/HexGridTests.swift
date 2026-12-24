import Foundation
import Testing

@testable import AnyColourCore

struct HexGridTests {
    @Test func theNearestCellIsTheOneAPointIsIn() {
        let grid = HexGrid(spacing: 20)
        var centers: [Point] = []
        grid.centers(near: Rect(x: -300, y: -300, width: 600, height: 600)) { center, _ in centers.append(center) }
        var random = ShuffleGenerator(state: 4)
        for _ in 0..<2_000 {
            let p = Point(x: .random(in: -200...200, using: &random), y: .random(in: -200...200, using: &random))
            let found = grid.center(nearest: p)
            let closest = centers.map { $0.distance(to: p) }.min() ?? 0
            #expect(abs(found.distance(to: p) - closest) < 1e-9)
        }
    }

    @Test func everySideIsDrawnOnce() {
        let grid = HexGrid(spacing: 20)
        var sides: [String: Int] = [:]
        grid.centers(near: Rect(x: -200, y: -200, width: 400, height: 400)) { center, corners in
            for (a, b) in zip(corners, corners.dropFirst()) {
                let middle = Point(x: center.x + (a.x + b.x) / 2, y: center.y + (a.y + b.y) / 2)
                sides["\(Int((middle.x * 10).rounded())) \(Int((middle.y * 10).rounded()))", default: 0] += 1
            }
        }
        #expect(sides.values.allSatisfy { $0 == 1 })
        // The cell in the middle has all six.
        let around = (0..<6).map { i in
            let angle = Double(i) * .pi / 3
            return "\(Int((30 * cos(angle) * 10).rounded())) \(Int((30 * sin(angle) * 10).rounded()))"
        }
        #expect(around.allSatisfy { sides[$0] == 1 }, "\(around)")
    }

    @Test func aTokenLandsInTheMiddleOfItsCell() throws {
        var board = Board(title: "Map")
        board.paper = .hexagons
        let controller = CanvasController(editor: Editor(board: board))
        controller.snapsToGrid = true
        let id = controller.editor.insert(sharedBox(0, "Elf"))
        controller.pointerDown(at: Point(x: 25, y: 25), time: 0)
        controller.pointerMoved(to: Point(x: 210, y: 145), time: 0.1)
        controller.pointerUp(at: Point(x: 210, y: 145), time: 0.2)
        let middle = try #require(controller.editor.item(id)).frame.center
        #expect(HexGrid(spacing: 20).center(nearest: middle).distance(to: middle) < 1e-9)
        #expect(middle.distance(to: Point(x: 210, y: 145)) < 36)
    }

    @Test func aPatternFromLaterDoesNotKeepABoardShut() throws {
        let read = try JSONDecoder().decode([Paper].self, from: Data(#"["octagons","hexagons"]"#.utf8))
        #expect(read == [.dots, .hexagons])
    }
}
