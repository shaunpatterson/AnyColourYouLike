import AnyColourCore
import CoreGraphics

public extension Shape {
    /// One outline around everything `shapes` cover, in the coordinates of their frames.
    static func outline(uniting shapes: [Self]) -> [PathElement] {
        guard let first = shapes.first else { return [] }
        return shapes.dropFirst().reduce(first.cgPath) { $0.union($1.cgPath) }.elements
    }
}
