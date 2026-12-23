import AnyColourCore
import Foundation
import Testing

private func shape(_ stroke: Stroke) -> Shape? {
    if case .shape(let shape) = ShapeRecognizer.recognize(stroke) { shape } else { nil }
}

private func line(_ stroke: Stroke) -> Connector? {
    if case .connector(let line) = ShapeRecognizer.recognize(stroke) { line } else { nil }
}

private func closed(_ vertices: [Point], wobble: Double = 1.2) -> Stroke {
    drawn(vertices + vertices.prefix(1), wobble: wobble)
}

/// The ten points of a star, turned by `turn` degrees from pointing straight up.
private func star(turn: Double = 0, inner: Double = 0.45) -> [Point] {
    (0..<10).map { i in
        let angle = (Double(i) * 36 - 90 + turn) * .pi / 180
        let radius = i.isMultiple(of: 2) ? 90 : 90 * inner
        return at(200 + radius * cos(angle), 200 + radius * sin(angle))
    }
}

/// A rectangle with circular corners.
private func rounded(width: Double, height: Double, radius: Double) -> [Point] {
    let centres = [
        at(width - radius, radius), at(width - radius, height - radius), at(radius, height - radius),
        at(radius, radius),
    ]
    return centres.enumerated().flatMap { quarter, centre in
        (0...8).map { step in
            let angle = (Double(quarter - 1) + Double(step) / 8) * .pi / 2
            return at(centre.x + radius * cos(angle), centre.y + radius * sin(angle))
        }
    }
}

struct ShapeKindTests {
    @Test func trianglesKeepTheWayTheyPoint() throws {
        let up = try #require(shape(closed([at(100, 0), at(200, 150), at(0, 150)])))
        #expect(up.kind == .triangle && up.flipVertical == nil && up.fill == nil && up.stroke == .red)
        #expect(abs(up.frame.width - 200) < 8 && abs(up.frame.height - 150) < 8)
        let down = try #require(shape(closed([at(0, 0), at(200, 0), at(100, 150)])))
        #expect(down.kind == .triangle && down.flipVertical == true)
    }

    @Test(arguments: [(false, false), (true, false), (false, true), (true, true)])
    func rightTrianglesAreFlippedToMatch(horizontal: Bool, vertical: Bool) throws {
        let corners = [at(0, 0), at(180, 120), at(0, 120)].map { p in
            at(horizontal ? 180 - p.x : p.x, vertical ? 120 - p.y : p.y)
        }
        let found = try #require(shape(closed(corners)))
        #expect(found.kind == .rightTriangle)
        #expect(found.flipHorizontal == (horizontal ? true : nil))
        #expect(found.flipVertical == (vertical ? true : nil))
    }

    @Test func aLopsidedTriangleKeepsItsOwnCorners() throws {
        let found = try #require(shape(closed([at(20, 0), at(260, 90), at(0, 160)])))
        #expect(found.kind == .custom)
        let path = try #require(found.path)
        #expect(path.count == 4 && path.last == .close)
    }

    @Test func diamond() throws {
        let found = try #require(shape(closed([at(80, 0), at(160, 100), at(80, 200), at(0, 100)])))
        #expect(found.kind == .diamond)
    }

    @Test(arguments: [(200.0, 200.0, 50.0), (260.0, 140.0, 40.0), (220.0, 120.0, 34.0)])
    func roundedRectangles(width: Double, height: Double, radius: Double) throws {
        let found = try #require(shape(closed(rounded(width: width, height: height, radius: radius))))
        #expect(found.kind == .roundedRectangle)
    }

    @Test func sharpAndBarelySoftenedCornersStayRectangles() {
        let sharp = [at(0, 0), at(220, 0), at(220, 130), at(0, 130)]
        #expect(shape(closed(sharp, wobble: 3))?.kind == .rectangle)
        #expect(shape(closed(rounded(width: 220, height: 130, radius: 9)))?.kind == .rectangle)
    }

    @Test(arguments: [(160.0, 160.0), (240.0, 90.0)])
    func wobblyOvalsStayEllipses(width: Double, height: Double) {
        let oval = (0..<48).map { i in
            let angle = Double(i) / 48 * 2 * .pi
            return at(width / 2 * cos(angle), height / 2 * sin(angle))
        }
        #expect(shape(closed(oval, wobble: 3))?.kind == .ellipse)
    }

    /// The frame is chosen so that the star outline, which stops short of it, lands on what was drawn.
    @Test(arguments: [(0.0, false), (10.0, false), (180.0, true), (36.0, true)])
    func starOutlines(turn: Double, flipped: Bool) throws {
        let found = try #require(shape(closed(star(turn: turn))))
        #expect(found.kind == .star && (found.flipVertical == true) == flipped)
        #expect(abs(found.frame.midX - 200) < 8 && abs(found.frame.width - 180) < 20)
    }

    @Test func aStarDrawnWithoutLiftingAcrossItself() {
        let tips = star().enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
        let pentagram = [0, 2, 4, 1, 3].map { tips[$0] }
        #expect(shape(closed(pentagram))?.kind == .star)
        #expect(shape(closed(pentagram, wobble: 2.5))?.kind == .star)
    }
}

struct ArrowRecognitionTests {
    private static let tail = at(0, 100)
    private static let tip = at(220, 100)
    private static let upper = at(180, 70)
    private static let lower = at(182, 128)

    @Test(arguments: [
        [tail, tip, upper, tip, lower],
        [tail, tip, lower, tip, upper],
        [tail, tip, upper, lower, tip],
        [tail, tip, upper, lower],
        [upper, tip, lower, tip, tail],
    ])
    func aLineWithAHeadBecomesAnArrow(vertices: [Point]) throws {
        let found = try #require(line(drawn(vertices)))
        #expect(found.end.arrow && !found.start.arrow && found.color == .red)
        #expect(found.start.point.distance(to: Self.tail) < 8 && found.end.point.distance(to: Self.tip) < 8)
    }

    @Test func arrowsPointWhereTheyWereDrawn() throws {
        let found = try #require(line(drawn([at(50, 300), at(50, 80), at(25, 120), at(50, 80), at(76, 118)])))
        #expect(found.end.arrow && found.end.point.y < 90 && found.start.point.y > 290)
    }

    @Test func aPlainLineHasNoHead() throws {
        let found = try #require(line(drawn([at(0, 0), at(240, 60)])))
        #expect(!found.end.arrow && !found.start.arrow)
    }

    @Test(arguments: [
        // A hook with a barb on one side only, as in a 1 or a 7.
        [at(0, 200), at(0, 0), at(-40, 40)],
        // A T: the bar is square to the stem, not swept back.
        [at(100, 200), at(100, 0), at(60, 0), at(140, 0)],
        // A head far too big for its shaft.
        [at(0, 100), at(100, 100), at(20, 20), at(100, 100), at(20, 180)],
        // Too small to be anything but writing.
        [at(0, 0), at(24, 0), at(18, -5), at(24, 0), at(18, 5)],
    ])
    func otherHooksStayInk(vertices: [Point]) {
        #expect(line(drawn(vertices, wobble: 0.3))?.end.arrow != true)
    }
}

struct HandwritingIsNotAShapeTests {
    static let letters: [String: [Point]] = [
        "m": [
            at(0, 60), at(0, 0), at(6, 30), at(15, 4), at(30, 8), at(32, 60), at(34, 20), at(48, 2), at(62, 10),
            at(64, 60),
        ],
        "w": [at(0, 0), at(20, 60), at(40, 10), at(60, 60), at(80, 0)],
        "z": [at(0, 0), at(60, 0), at(0, 60), at(60, 60)],
        "N": [at(0, 80), at(0, 0), at(60, 80), at(60, 0)],
        "A": [at(0, 100), at(40, 0), at(80, 100), at(64, 60), at(16, 60)],
        "4": [at(50, 100), at(50, 0), at(0, 66), at(70, 66)],
        "S": [at(60, 8), at(30, 0), at(4, 18), at(30, 45), at(58, 70), at(32, 92), at(0, 82)],
        "U": [at(0, 0), at(0, 60), at(20, 85), at(40, 85), at(60, 60), at(60, 0)],
        "loops": (0...80).map { i in
            let t = Double(i) / 80 * 8 * .pi
            return at(Double(i) * 3 + 20 * cos(t), 40 + 30 * sin(t))
        },
        "spiral": (0...80).map { i in
            let t = Double(i) / 80 * 6 * .pi
            return at((10 + Double(i)) * cos(t), (10 + Double(i)) * sin(t))
        },
    ]

    @Test(arguments: letters.keys.sorted())
    func lettersAndDoodlesStayAsInk(name: String) {
        #expect(ShapeRecognizer.recognize(drawn(Self.letters[name] ?? [], wobble: 0.5)) == nil)
    }

    @Test func aScribbleOverItselfStaysAsInk() {
        #expect(ShapeRecognizer.recognize(zigzag(Rect(x: 0, y: 0, width: 100, height: 60))) == nil)
    }

    @Test func letterSizedOutlinesAreNotTheLessCommonShapes() {
        let small = [
            [at(10, 0), at(20, 18), at(0, 18)], [at(9, 0), at(18, 10), at(9, 20), at(0, 10)],
        ]
        for outline in small {
            let kind = shape(closed(outline, wobble: 0.2))?.kind
            #expect(kind == nil || kind == .rectangle || kind == .ellipse)
        }
    }
}
