import Foundation
import Testing

@testable import AnyColourCore

@Suite struct ShapeLibraryTests {
    private let entries = ShapeLibrary.entries

    @Test func offersAtLeast150DistinctShapesInEveryCategory() {
        #expect(entries.count >= 150)
        #expect(Set(entries.map(\.id)).count == entries.count)
        #expect(Set(entries.map { String(describing: $0.path) }).count == entries.count)
        #expect(Set(entries.map(\.category)) == Set(ShapeLibrary.categories))
    }

    @Test(arguments: ShapeLibrary.entries)
    func outlineIsClosedAndStaysInItsFrame(_ entry: ShapeLibrary.Entry) {
        guard case .move = entry.path.first else {
            Issue.record("\(entry.id) does not start with a move")
            return
        }
        #expect(entry.path.last == .close)
        for (element, next) in zip(entry.path, entry.path.dropFirst()) {
            if case .move = next { #expect(element == .close, "\(entry.id) leaves a subpath open") }
        }
        let values = entry.path.flatMap(\.coordinates)
        #expect(values.allSatisfy { (-0.01...1.01).contains($0) }, "\(entry.id) leaves the frame")
    }

    @Test(arguments: ["Ring", "Frame", "Map Pin", "Check Circle"])
    func holesStayEmptyWhenFilled(_ name: String) throws {
        let entry = try #require(entries.first { $0.name == name })
        let areas = subpathAreas(entry.path)
        #expect(areas.contains { $0 > 0 })
        #expect(areas.contains { $0 < 0 })
    }

    @Test func searchFindsByNameIgnoringCase() {
        #expect(ShapeLibrary.search("LIGHT bulb").map(\.name) == ["Light Bulb"])
        #expect(ShapeLibrary.search("heart").contains { $0.name == "Broken Heart" })
        #expect(ShapeLibrary.search("zzzz").isEmpty)
        #expect(ShapeLibrary.search("  ") == entries)
    }

    @Test func searchFindsByCategoryIgnoringCase() {
        let found = ShapeLibrary.search("flowCHART")
        #expect(found == entries.filter { $0.category == "Flowchart" })
        #expect(!found.isEmpty)
    }

    @Test func placesACustomShapeInTheFrame() throws {
        let entry = try #require(entries.first)
        let frame = Rect(x: 10, y: 20, width: 300, height: 200)
        let shape = ShapeLibrary.shape(entry, frame: frame)
        #expect(shape.kind == .custom)
        #expect(shape.frame == frame)
        #expect(shape.path == entry.path)
    }

    /// Signed area of each subpath's control polygon: the sign is its winding direction.
    private func subpathAreas(_ path: [PathElement]) -> [Double] {
        path.split(separator: .close).map { subpath in
            let values = subpath.flatMap(\.coordinates)
            let points = stride(from: 0, to: values.count, by: 2).map { (values[$0], values[$0 + 1]) }
            return zip(points, points.dropFirst() + points.prefix(1)).reduce(0) {
                $0 + $1.0.0 * $1.1.1 - $1.1.0 * $1.0.1
            }
        }
    }
}
