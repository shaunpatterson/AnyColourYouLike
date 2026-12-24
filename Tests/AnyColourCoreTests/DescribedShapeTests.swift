import Foundation
import Testing

@testable import AnyColourCore

private func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> [PathElement] {
    [
        .move(x: x, y: y), .line(x: x + width, y: y), .line(x: x + width, y: y + height), .line(x: x, y: y + height),
        .close,
    ]
}

@Suite struct DrawnShapeTests {
    @Test func aSoundOutlineFillsItsFrameWithoutBeingStretched() throws {
        let drawn = try #require(DrawnShape(box(0.25, 0.4, 0.5, 0.25)))
        #expect(drawn.path == box(0, 0, 1, 1))
        let shape = drawn.shape(in: Rect(x: 100, y: 100, width: 160, height: 160))
        #expect(shape.kind == .custom && shape.path == drawn.path)
        #expect(shape.frame == Rect(x: 100, y: 140, width: 160, height: 80))
        let tall = try #require(DrawnShape(box(0, 0, 0.25, 1)))
        #expect(tall.shape(in: Rect(x: 0, y: 0, width: 100, height: 100)).frame.width == 25)
    }

    @Test func anOpenOutlineIsClosed() throws {
        let drawn = try #require(DrawnShape([.move(x: 0, y: 0), .line(x: 1, y: 0), .line(x: 0, y: 1)]))
        #expect(drawn.path.last == .close)
    }

    @Test func aSpeckOrStrayLineIsDroppedAndTheRestIsKept() throws {
        let line: [PathElement] = [.move(x: 0, y: 0), .line(x: 1, y: 1), .close]
        let drawn = try #require(DrawnShape(line + box(0.5, 0.5, 0.25, 0.25) + box(0.1, 0.1, 0.01, 0.01)))
        #expect(drawn.path == box(0, 0, 1, 1))
    }

    @Test(
        arguments: [
            [], [.close], [.move(x: 0.5, y: 0.5)],
            // Nothing to start from.
            [.line(x: 1, y: 0), .line(x: 0, y: 1), .close],
            // Lines and points enclose nothing.
            [.move(x: 0, y: 0), .line(x: 1, y: 1), .close],
            [.move(x: 0, y: 0.5), .line(x: 0.5, y: 0.5), .line(x: 1, y: 0.5), .close],
            box(0.5, 0.5, 0, 0), box(0, 0, 1, 0.01),
            // Out of the square, or not numbers.
            box(0, 0, 1.5, 1), box(-0.5, 0, 1, 1),
            [.move(x: 0, y: 0), .line(x: .nan, y: 0), .line(x: 0, y: 1), .close],
            [.move(x: 0, y: 0), .line(x: .infinity, y: 0), .line(x: 0, y: 1), .close],
            [.move(x: 0, y: 0), .quad(cx: 90, cy: 0, x: 1, y: 1), .line(x: 0, y: 1), .close],
            (0..<100).flatMap { _ in box(0, 0, 1, 1) },
        ] as [[PathElement]])
    func anOutlineThatCannotBeDrawnIsRefused(_ outline: [PathElement]) {
        #expect(DrawnShape(outline) == nil)
    }
}

@Suite struct ShapeDescribingTests {
    private func best(_ description: String) -> String? { ShapeLibrary.matches(for: description).first?.name }

    @Test(arguments: [
        ("heart", "Heart"), ("A HEART shape, please", "Heart"), ("hearts", "Heart"), ("cherries", "Cherries"),
        ("five pointed star", "5 Point Star"), ("a pine tree on a hill", "Pine Tree"), ("L-shape", "L Shape"),
        ("evergreen", "Pine Tree"), ("a tall evergreen", "Pine Tree"), ("spanner", "Wrench"), ("bunnies", "Rabbit"),
        ("stop sign", "Octagon"), ("glasses", "Glasses"), ("bus", "Bus"), ("crosses", "Cross"), ("wifi", "Wi-Fi"),
    ])
    func findsWhatIsMeantFirst(description: String, name: String) {
        #expect(best(description) == name)
    }

    @Test func similarShapesFollowTheClosest() {
        let trees = ShapeLibrary.matches(for: "tree").map(\.name)
        #expect(trees.first == "Tree" && trees.contains("Palm Tree") && !trees.contains("Leaf"))
        let sad = ShapeLibrary.matches(for: "a sad cat").map(\.name)
        #expect(sad.first == "Cat" && sad.contains("Sad Face"))
    }

    @Test(arguments: ["teapot", "a dinosaur", "", "  ", "a shape", "?!", "catalogue"])
    func offersNothingRatherThanSomethingUnrelated(_ description: String) {
        #expect(ShapeLibrary.matches(for: description).isEmpty)
    }

    @Test func everySynonymLeadsToAShapeThatExists() {
        let names = Set(ShapeLibrary.entries.map(\.name))
        for (word, targets) in ShapeLibrary.synonymNames {
            #expect(names.isSuperset(of: targets), "\(word) leads nowhere")
            #expect(!ShapeLibrary.matches(for: word).isEmpty, "\(word) is never understood")
        }
    }
}
