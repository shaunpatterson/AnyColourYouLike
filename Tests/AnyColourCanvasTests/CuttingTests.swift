import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

@MainActor
struct CuttingTests {
    private func line(_ ink: String = "pen") -> Stroke {
        Stroke(
            inkType: "com.apple.ink.\(ink)", color: .black, createdAt: 0, randomSeed: 1,
            points: (0...20).map {
                StrokePoint(
                    x: 40 + Double($0) * 15, y: 100, timeOffset: Double($0) / 60, width: 10, height: 10, opacity: 1,
                    force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
            })
    }

    /// Whether there is ink at places along the line.
    private func ink(_ stroke: Stroke?, at places: [Double]) throws -> [Bool] {
        guard let stroke else { return places.map { _ in false } }
        let canvas = Canvas(Board(title: "t", items: [Item(content: .ink([stroke]))], showsGrid: false))
        let bytes = try canvas.drawAfresh()
        return places.map { x in
            let (column, row) = (Int(x * 0.7 * 2), Int(100 * 0.7 * 2))
            return bytes[(row * Int(Canvas.size.width) * 2 + column) * 4] < 128
        }
    }

    private func mark(_ x: Double, to end: Double? = nil, radius: Double = 15) -> EraserMark {
        EraserMark(from: Point(x: x, y: 100), to: Point(x: end ?? x, y: 100), radius: radius)
    }

    @Test func theMiddleGoesAndBothEndsStay() throws {
        let cut = try #require(Stroke.cutter(line(), mark(200)))
        #expect(try ink(line(), at: [60, 200, 320]) == [true, true, true])
        #expect(try ink(cut, at: [60, 180, 200, 220, 320]) == [true, true, false, true, true])
        #expect(cut.points == line().points, "the points are never rebuilt")
        #expect(
            !cut.isHit(at: Point(x: 200, y: 100), tolerance: 1) && cut.isHit(at: Point(x: 300, y: 100), tolerance: 1))
        let twice = try #require(Stroke.cutter(cut, mark(80, to: 120)))
        #expect(
            try ink(twice, at: [50, 80, 100, 120, 150, 200, 320]) == [true, false, false, false, true, false, true])
        #expect(Stroke.cutter(twice, mark(30, to: 350)) == nil, "nothing is left of it")
    }

    @Test func rubbingWhereNothingIsLeftChangesNothing() throws {
        let cut = try #require(Stroke.cutter(line(), mark(200)))
        #expect(Stroke.cutter(cut, mark(200, radius: 10)) == cut, "nor is there anything to undo")
    }

    /// Close up the eraser is small, and a quick line has its points far apart.
    @Test func aSmallEraserCutsBetweenPointsFarApart() throws {
        var quick = line()
        quick.points = [quick.points[0], quick.points[20]]
        let editor = Editor(board: Board(title: "t", items: [Item(content: .ink([quick]))]))
        editor.erase(mark(60), onlyMarker: false, cutter: Stroke.cutter)
        editor.erase(mark(140, radius: 3), onlyMarker: false, cutter: Stroke.cutter)
        guard case .ink(let left) = editor.board.items[0].content else { return }
        #expect(try ink(left.first, at: [60, 120, 140, 160]) == [false, true, false, true])
    }

    @Test func aMovedAndTurnedLineIsCutWhereItIs() throws {
        var moved = line()
        // Turned upright and twice as large.
        moved.transform = .init(a: 0, b: 2, c: -2, d: 0, tx: 400, ty: -60)
        let cut = try #require(
            Stroke.cutter(moved, EraserMark(from: Point(x: 200, y: 340), to: Point(x: 200, y: 340), radius: 20)))
        #expect(
            !cut.isHit(at: Point(x: 200, y: 340), tolerance: 1) && cut.isHit(at: Point(x: 200, y: 100), tolerance: 1))
        var flat = line()
        flat.transform = .init(a: 0, b: 0, c: 0, d: 0, tx: 5, ty: 5)
        #expect(Stroke.cutter(flat, mark(5)) == nil)
    }

    /// Two pieces stay, and look the same after saving, sync and export.
    @Test func whatIsLeftSurvivesSavingAndExport() async throws {
        let cut = try #require(Stroke.cutter(line("crayon"), mark(200)))
        let board = Board(title: "t", items: [Item(content: .ink([cut]))])
        let read = try JSONDecoder().decode([Stroke].self, from: JSONEncoder().encode([cut]))
        #expect(read == [cut])
        let svg = try #require(String(data: try await svgData(board, images: [:]), encoding: .utf8))
        #expect(svg.contains("<clipPath"))
    }

    @Test func rubbingToAndFroStaysQuick() {
        var stroke: Stroke? = line()
        let clock = ContinuousClock()
        let time = clock.measure {
            for step in 0..<300 {
                let y = 100 + 9 * sin(Double(step) / 3)
                let x = 150 + Double(step % 60)
                let next = EraserMark(from: Point(x: x, y: y), to: Point(x: x + 1, y: y + 1), radius: 2)
                stroke = stroke.flatMap { Stroke.cutter($0, next) }
            }
        }
        #expect(time < .seconds(15), "\(time)")
        #expect(stroke?.mask.map { $0.elements.count < 5_000 } == true, "\(stroke?.mask?.elements.count ?? 0)")
    }
}
