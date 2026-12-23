import AnyColourCore
import Foundation
import PencilKit
import Testing

@testable import AnyColourCanvas

private let canvas = CGRect(x: 0, y: 0, width: 140, height: 80)

@MainActor
private func pkStroke(_ type: PKInk.InkType, mask: PlatformBezierPath? = nil) -> PKStroke {
    let points = (0..<24).map { i in
        let t = Double(i)
        return PKStrokePoint(
            location: CGPoint(x: 10 + t * 5, y: 40 + 20 * sin(t / 3)), timeOffset: t / 120,
            size: CGSize(width: 6 + t / 6, height: 6), opacity: 0.9, force: 0.3 + t / 40,
            azimuth: t / 20, altitude: 0.6, secondaryScale: 1)
    }
    return PKStroke(
        ink: PKInk(type, color: PlatformColor(red: 0.8, green: 0.2, blue: 0.4, alpha: 1)),
        path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 1_700_000_000)),
        transform: CGAffineTransform(translationX: 3, y: -2).scaledBy(x: 0.95, y: 1.05),
        mask: mask, randomSeed: 12_345)
}

@MainActor
private func pixels(_ stroke: PKStroke) throws -> Data {
    let image = try #require(InkRenderer.image(PKDrawing(strokes: [stroke]), in: canvas, scale: 2))
    return try #require(image.dataProvider?.data) as Data
}

/// PencilKit quantises point values each time it builds a stroke, so a rebuilt stroke can differ
/// from the original by a few colour levels. Anything lost (mask, colour, transform) differs far more.
@MainActor
private func looksTheSame(_ a: Data, _ b: Data) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { abs(Int($0) - Int($1)) <= 4 }
}

/// What a save and reload does to a captured stroke.
@MainActor
private func persisted(_ stroke: PKStroke) throws -> PKStroke {
    let data = try JSONEncoder().encode(Stroke(stroke))
    return try JSONDecoder().decode(Stroke.self, from: data).pkStroke
}

@MainActor
@Test(arguments: ["pen", "pencil", "marker", "monoline", "fountainpen", "watercolor", "crayon", "reedcalligraphy"])
func reloadedInkDrawsTheSamePixels(name: String) throws {
    let type = try #require(PKInk.InkType(rawValue: "com.apple.ink.\(name)"))
    let original = pkStroke(type)
    let drawn = try pixels(original)
    #expect(drawn.contains { $0 != 0 }, "nothing was drawn, so equality would prove nothing")
    #expect(try looksTheSame(pixels(persisted(original)), drawn))
}

/// Exact, with no rebuild and so no drift: every captured value is the one PencilKit reported.
@MainActor
@Test func capturedStrokeKeepsEveryValue() throws {
    let mask = PlatformBezierPath(cgPath: CGPath(rect: CGRect(x: 0, y: 0, width: 60, height: 80), transform: nil))
    let original = pkStroke(.pen, mask: mask)
    let stored = Stroke(original)
    #expect(stored.points.count == original.path.count)
    for (saved, p) in zip(stored.points, original.path) {
        #expect([saved.x, saved.y] == [Double(p.location.x), Double(p.location.y)])
        #expect([saved.width, saved.height] == [Double(p.size.width), Double(p.size.height)])
        #expect(saved.timeOffset == p.timeOffset && saved.opacity == p.opacity && saved.force == p.force)
        #expect(saved.azimuth == p.azimuth && saved.altitude == p.altitude)
        #expect(saved.secondaryScale == p.secondaryScale && saved.threshold == p.threshold)
    }
    let t = original.transform
    #expect(stored.transform == .init(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty))
    #expect(stored.inkType == original.ink.inkType.rawValue && stored.randomSeed == original.randomSeed)
    #expect(stored.createdAt == original.path.creationDate.timeIntervalSince1970)
    // PencilKit may start a rectangle at any corner, so compare what is traced, not the order.
    let traced = try #require(stored.mask)
    var corners: Set<[Double]> = []
    var edges = 0
    var closes = 0
    for element in traced.elements {
        switch element {
        case .move(let x, let y): corners.insert([x, y])
        case .line(let x, let y):
            corners.insert([x, y])
            edges += 1
        case .close: closes += 1
        case .quad, .cubic: Issue.record("a rectangle has no curves")
        }
    }
    #expect(corners == [[0, 0], [60, 0], [60, 80], [0, 80]])
    #expect(edges == 3 && closes == 1 && !traced.evenOdd)
    #expect(try JSONDecoder().decode(Stroke.self, from: JSONEncoder().encode(stored)) == stored)
}

/// Persistence itself adds no pixel difference at all.
@MainActor
@Test func savingAddsNoDifferenceToARebuiltStroke() throws {
    let stored = Stroke(pkStroke(.pen))
    #expect(try pixels(stored.pkStroke) == pixels(persisted(pkStroke(.pen))))
}

@MainActor
@Test func partialErasureSurvivesReload() throws {
    let mask = PlatformBezierPath(cgPath: CGPath(rect: CGRect(x: 0, y: 0, width: 60, height: 80), transform: nil))
    let erased = pkStroke(.pen, mask: mask)
    #expect(try !looksTheSame(pixels(erased), pixels(pkStroke(.pen))), "mask had no visible effect")
    #expect(try looksTheSame(pixels(persisted(erased)), pixels(erased)))
}
