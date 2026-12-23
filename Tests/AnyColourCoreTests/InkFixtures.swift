import AnyColourCore
import Foundation

/// A point written as a pair, to keep drawn outlines readable.
func at(_ x: Double, _ y: Double) -> Point { Point(x: x, y: y) }

/// A hand-drawn stroke along `vertices`: a sample every few units, drifting a little off the line as a hand does.
public func drawn(
    _ vertices: [Point], wobble: Double = 1.2, seconds: Double = 0.8, ink: String = "com.apple.ink.pen"
) -> Stroke {
    var path: [Point] = []
    for (a, b) in zip(vertices, vertices.dropFirst()) {
        let steps = max(1, Int(a.distance(to: b) / 4))
        path += (0..<steps).map { i in
            let t = Double(i) / Double(steps)
            return at(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
        }
    }
    path += vertices.suffix(1)
    let points = path.enumerated().map { i, p in
        StrokePoint(
            x: p.x + wobble * sin(Double(i) * 0.45), y: p.y + wobble * cos(Double(i) * 0.65),
            timeOffset: seconds * Double(i) / Double(max(1, path.count - 1)), width: 3, height: 3, opacity: 1,
            force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
    }
    return Stroke(inkType: ink, color: .red, createdAt: 0, randomSeed: 1, points: points)
}

/// A scribble back and forth across `box`, sweeping sideways `passes` times while working down it.
public func zigzag(_ box: Rect, passes: Int = 8, seconds: Double = 0.8, ink: String = "com.apple.ink.pen") -> Stroke {
    let vertices = (0...passes).map { i in
        at(i.isMultiple(of: 2) ? box.minX : box.maxX, box.minY + box.height * Double(i) / Double(passes))
    }
    return drawn(vertices, seconds: seconds, ink: ink)
}
