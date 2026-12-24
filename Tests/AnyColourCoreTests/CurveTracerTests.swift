import Foundation
import Testing

@testable import AnyColourCore

struct CurveTracerTests {
    private static let size = (width: 400.0, height: 300.0)

    private func plot(_ text: String, _ graph: Graph = Graph(), width: Double = size.width) -> GraphPlot {
        GraphPlot(graph, of: [text], width: width, height: Self.size.height)
    }

    private func lines(_ text: String, x: GraphSpan? = nil, y: GraphSpan? = nil) throws -> [[Point]] {
        try #require(plot(text, Graph(x: x, y: y)).curves[0])
    }

    /// The tallest step between neighboring points, which a false line down a break would be.
    private func rise(_ lines: [[Point]]) -> Double {
        lines.flatMap { line in zip(line, line.dropFirst()).map { ($0.y - $1.y).magnitude } }.max() ?? 0
    }

    private let wide = GraphSpan(-10, 10)

    @Test func aLineIsWhereItShouldBe() throws {
        let line = try lines("y = 2x + 1", y: wide)
        #expect(line.count == 1)
        for p in line[0] { #expect(abs((10 - p.y / 15) - (2 * (p.x / 20 - 10) + 1)) < 1e-6) }
    }

    @Test func aCurveIsAsSmoothAsItIsDrawnLarge() throws {
        let curve = try lines("sin x", y: GraphSpan(-1, 1))
        #expect(curve.count == 1)
        for (a, b) in zip(curve[0], curve[0].dropFirst()) {
            let middle = Point(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            #expect(abs(middle.y - (1 - sin(middle.x / 20 - 10)) * 150) < 0.06)
        }
    }

    @Test func nothingJoinsTheTwoSidesOfABreak() throws {
        let pole = try lines("1/x", y: wide)
        #expect(
            pole.count == 2
                && pole.allSatisfy { line in line.allSatisfy { $0.x < 200 } || line.allSatisfy { $0.x > 200 } })
        // Each side goes on until it is out of sight.
        #expect(pole.flatMap(\.self).map(\.y).min() == -4 && pole.flatMap(\.self).map(\.y).max() == 304)
        #expect(try lines("tan x", y: wide).count == 7, "six breaks between -10 and 10")
        #expect(try lines("1/x^2", y: wide).count == 2)
        #expect(try lines("sec(5x)", y: wide).count == 33)
        #expect(try lines("tan(20x)", y: wide).count == 129)
    }

    @Test func stepsAreFlat() throws {
        for (text, count) in [("floor(x)", 20), ("floor(x + 0.123)", 21), ("round(x)", 21), ("x/|x|", 2)] {
            let steps = try lines(text, y: wide)
            #expect(steps.count == count && rise(steps) == 0, "\(text)")
        }
        // Up to the very place where it jumps.
        #expect(try abs(#require(lines("sign(x)", y: wide)[0].last).x - 200) < 1e-6)
    }

    @Test func aCurveBeginsWhereItHasItsFirstValue() throws {
        let root = try lines("sqrt(x)", y: wide)
        let start = try #require(root.first?.first)
        #expect(root.count == 1 && abs(start.x - 200) < 1e-3 && abs(start.y - 150) < 0.1)
        let circle = try lines("sqrt(4 - x^2)", y: wide)
        #expect(circle.count == 1 && abs(circle[0][0].x - 160) < 1e-3 && abs((circle[0].last?.x ?? 0) - 240) < 1e-3)
        #expect(try lines("ln x", y: wide)[0][0].y == 304, "down until it is out of sight")
        #expect(try lines("sqrt(-1 - x^2)").isEmpty)
    }

    @Test func aSteepCurveIsNotABreak() throws {
        for text in ["tanh(1000x)", "1000x", "x^9", "cbrt(x)", "sin(x)/x", "atan(100000x)", "|x|"] {
            #expect(try lines(text, y: wide).reduce(0) { $0 + $1.count } > 1, "\(text)")
            let isWhole = try lines(text, y: wide).count
            #expect(isWhole == 1 || text == "sin(x)/x" && isWhole == 2, "\(text) is in \(isWhole) parts")
        }
    }

    @Test(arguments: [
        "sin(1000x)", "sin(1/x)", "tan(1000x)", "floor(1000x)", "sin(exp(x))", "sin(1e x^5)", "sqrt(sin(300x))",
    ])
    func whatNothingCanShowIsABandOfFewPoints(text: String) throws {
        for width in [Self.size.width, 40, 1e6] {
            let curve = try #require(plot(text, Graph(y: wide), width: width).curves[0])
            #expect(curve.reduce(0) { $0 + $1.count } < 10_000)
            #expect(curve.allSatisfy { $0.allSatisfy { $0.y >= -4 && $0.y <= 304 && $0.x >= 0 && $0.x <= width } })
        }
    }

    @Test func aWaveTooFastToShowDoesNotLookLikeASlowOne() throws {
        for rate in [100, 1_000, 24 * Double.pi, 240 * Double.pi] {
            let wave = try lines("sin(\(rate)x)", y: GraphSpan(-1, 1))
            let points = wave.flatMap(\.self)
            for start in stride(from: 0.0, to: 400, by: 20) {
                let part = points.filter { $0.x >= start && $0.x < start + 20 }.map(\.y)
                #expect((part.min() ?? 300) < 30 && (part.max() ?? 0) > 270, "\(rate) at \(start)")
            }
        }
    }

    /// Core Graphics takes seconds for thousands of lines on top of each other.
    @Test func moreBreaksThanThereIsRoomForAreABand() throws {
        let band = try lines("tan(1000000x)", y: wide)
        #expect(band.count <= 800)
        for start in stride(from: 0.0, to: 400, by: 20) {
            let part = band.joined().filter { $0.x >= start && $0.x < start + 20 }.map(\.y)
            #expect((part.min() ?? 300) < 60 && (part.max() ?? 0) > 240, "at \(start)")
        }
        #expect(try lines("tan(x)", y: wide).count == 7, "where there is room, every break shows")
    }

    // MARK: Relations

    @Test func aCircleIsRoundAndClosed() throws {
        let plot = plot("x^2 + y^2 = 9")
        let circle = try #require(plot.curves[0])
        #expect(circle.count == 1 && circle[0].first == circle[0].last)
        #expect(plot.scale.y.to == 7.5, "both axes have the same scale")
        for p in circle[0] { #expect(abs(p.distance(to: Point(x: 200, y: 150)) - 60) < 0.05) }
    }

    @Test func relationsHaveNoFalseLines() throws {
        let upright = try lines("x = 2")
        #expect(upright.count == 1 && upright[0].allSatisfy { abs($0.x - 240) < 1e-6 })
        #expect(try lines("xy = 1").count == 2)
        // The left side jumps past zero at x = 0, and is never zero there.
        #expect(try lines("y/x = 1").allSatisfy { $0.allSatisfy { abs($0.x - 200 + ($0.y - 150)) < 0.1 } })
        #expect(try lines("floor(x) + 0.5 = 0y").isEmpty)
        #expect(try lines("x^2 + y^2 = -1").isEmpty)
        #expect(try lines("x^2 = y^2").allSatisfy { $0.count > 10 }, "two lines that cross")
    }

    @Test func hostileFormulasTakeLittleWork() {
        // As much as a formula can hold, six times.
        let long = String(repeating: "sin(1/x)+", count: 100) + "x"
        let formulas = Array(repeating: long, count: 5) + ["y^2 + " + long + " = sin(1000xy)"]
        let start = ContinuousClock.now
        let plot = GraphPlot(Graph(), of: formulas, width: 1e9, height: 1e9)
        #expect(plot.curves.count == 6 && !plot.curves.contains { $0 == nil })
        // Far more than it takes, for a busy machine without optimization. Work without a bound would take hours.
        #expect(ContinuousClock.now - start < .seconds(60))
    }
}
