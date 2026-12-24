import Foundation
import Testing

@testable import AnyColourCore

/// Attached lines end where what they lead to is drawn, not at the box around it.
struct LineOutlineTests {
    private func joined(_ content: Item.Content, rotation: Double = 0, from: Point) throws -> Point {
        var target = Item(content: content)
        target.rotation = rotation
        let start = Item(
            content: .shape(Shape(kind: .rectangle, frame: Rect(x: from.x - 10, y: from.y - 10, width: 20, height: 20)))
        )
        let line = Item(
            content: .connector(
                Connector(start: .init(item: start.id, point: .zero), end: .init(item: target.id, point: .zero))))
        let editor = Editor(board: Board(title: "t"))
        editor.change { $0.items = [start, target, line] }
        guard case .connector(let made) = editor.board.items[2].content else { throw CocoaError(.coderReadCorrupt) }
        return made.end.point
    }

    private func shape(_ kind: Shape.Kind) -> Item.Content {
        .shape(Shape(kind: kind, frame: Rect(x: -100, y: -50, width: 200, height: 100)))
    }

    @Test func aLineReachesTheOutline() throws {
        let corner = Point(x: 1_000, y: 1_000)
        // On |x|/100 + |y|/50 = 1 and on (x/100)² + (y/50)² = 1, where x = y.
        let diamond = try joined(shape(.diamond), from: corner)
        #expect(abs(diamond.x - 100.0 / 3) < 1e-6 && abs(diamond.y - 100.0 / 3) < 1e-6)
        let ellipse = try joined(shape(.ellipse), from: corner)
        #expect(abs(ellipse.x - 100 / 5.0.squareRoot()) < 1e-6 && abs(ellipse.y - ellipse.x) < 1e-6)
        #expect(try joined(shape(.rectangle), from: corner) == Point(x: 50, y: 50))
        #expect(try joined(shape(.triangle), from: Point(x: 0, y: -900)) == Point(x: 0, y: -50))
        var mirrored = Shape(kind: .rightTriangle, frame: Rect(x: -50, y: -50, width: 100, height: 100))
        #expect(try joined(.shape(mirrored), from: Point(x: 900, y: 0)) == Point(x: 0, y: 0))
        mirrored.flipHorizontal = true
        #expect(try joined(.shape(mirrored), from: Point(x: 900, y: 0)) == Point(x: 50, y: 0))
    }

    @Test func aTurnedItemIsMetWhereItIsNow() throws {
        let end = try joined(shape(.rectangle), rotation: .pi / 2, from: Point(x: 900, y: 0))
        #expect(abs(end.x - 50) < 1e-9 && abs(end.y) < 1e-9)
        let note = try joined(
            .sticky(Sticky(frame: Rect(x: -50, y: -50, width: 100, height: 100))), rotation: .pi / 4,
            from: Point(x: 900, y: 0))
        #expect(abs(note.x - 50 * 2.0.squareRoot()) < 1e-6)
    }

    @Test func everyShapeOfTheLibraryIsReachedFromEverySide() {
        for entry in ShapeLibrary.entries {
            let frame = Rect(x: -100, y: -60, width: 200, height: 120)
            let item = Item(content: .shape(ShapeLibrary.shape(entry, frame: frame)))
            for turn in 0..<8 {
                let angle = Double(turn) * .pi / 4 + 0.1
                let end = item.edge(from: .zero, toward: Point(x: cos(angle), y: sin(angle)))
                #expect(frame.insetBy(-1).contains(end), "\(entry.name)")
            }
        }
    }

    @Test func damagedShapesHaveAnEdgeToo() {
        for path: [PathElement]? in [nil, [], [.close], [.move(x: .nan, y: 0), .line(x: .infinity, y: 1)]] {
            let shape = Shape(kind: .custom, frame: Rect(x: 0, y: 0, width: 10, height: 10), path: path)
            let end = Item(content: .shape(shape)).edge(from: Point(x: 5, y: 5), toward: Point(x: 1, y: 0))
            #expect(end == Point(x: 10, y: 5))
        }
        let flat = Item(content: shape(.diamond))
        #expect(flat.edge(from: .zero, toward: .zero) == .zero)
    }

    @Test func linesBetweenTheSameTwoItemsLieBesideEachOther() {
        let editor = Editor(board: Board(title: "t"))
        let a = editor.insert(sharedBox(0, "a"))
        let b = editor.insert(sharedBox(400, "b"))
        func join(_ from: UUID, _ to: UUID) -> UUID {
            editor.insert(
                .connector(Connector(start: .init(item: from, point: .zero), end: .init(item: to, point: .zero))))
        }
        func heights(_ id: UUID) -> [Double] {
            guard case .connector(let line) = editor.item(id)?.content else { return [] }
            return [line.start.point.y, line.end.point.y]
        }
        let first = join(a, b)
        #expect(heights(first) == [25, 25], "one alone goes through the middle")
        let back = join(b, a)
        let (one, two) = (heights(first), heights(back))
        #expect(one[0] == one[1] && two[0] == two[1] && abs(one[0] - two[0]) >= 14, "\(one) \(two)")
        #expect((one + two).allSatisfy { (0...50).contains($0) })
        editor.selection = [back]
        editor.delete()
        #expect(heights(first) == [25, 25])
    }
}
