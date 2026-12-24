import AnyColourCore
import Testing

@testable import AnyColourCanvas

@Suite struct ShapeUnionTests {
    private func box(_ x: Double) -> Shape {
        Shape(kind: .rectangle, frame: Rect(x: x, y: 0, width: 0.4, height: 0.4))
    }

    private func pieces(_ outline: [PathElement]) -> Int {
        outline.count { if case .move = $0 { true } else { false } }
    }

    @Test func overlappingShapesBecomeOneOutlineAndSeparateOnesStaySeparate() {
        #expect(pieces(Shape.outline(uniting: [box(0), box(0.3)])) == 1)
        #expect(pieces(Shape.outline(uniting: [box(0), box(0.6)])) == 2)
        #expect(pieces(Shape.outline(uniting: [box(0), box(0), box(0)])) == 1, "a repeated part adds nothing")
        #expect(Shape.outline(uniting: []).isEmpty)
    }
}
