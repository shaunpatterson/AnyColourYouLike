import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

private let area = Rect(x: 0, y: 0, width: 200, height: 200)

/// Red, green and blue at a board point of `items` rendered at 2x.
@MainActor
private func sample(
    _ items: [Item], _ points: [(Double, Double)], images: Artwork = [:]
) throws -> [[UInt8]] {
    let png = try Exporter.png(Board(title: "t", items: items), rect: area, images: images)
    let image = try #require(Exporter.decode(png))
    let bytes = try #require(image.dataProvider?.data) as Data
    return points.map { x, y in
        let i = Int(y * 2) * image.bytesPerRow + Int(x * 2) * 4
        return Array(bytes[i..<(i + 3)])
    }
}

private func isWhite(_ rgb: [UInt8]) -> Bool { rgb.allSatisfy { $0 > 240 } }

@MainActor
@Suite struct DecorationTests {
    @Test func dashedAndDottedLinesHaveGaps() throws {
        for dash in [LineDash.dashed, .dotted] {
            var line = Connector(
                start: .init(point: Point(x: 10, y: 100)), end: .init(point: Point(x: 190, y: 100)), lineWidth: 4)
            line.dash = dash
            let row = try sample([Item(content: .connector(line))], (20..<180).map { (Double($0), 100) })
            #expect(row.contains(where: isWhite) && row.contains { !isWhite($0) }, "\(dash)")
        }
    }

    /// Core Graphics takes four times as long over twice the dots, and a file can ask for millions of them.
    @Test(arguments: [(0.0, 180.0), (0.5, 1e5)])
    func aLineOfAnyLengthHasACountableNumberOfDots(width: Double, length: Double) async throws {
        let gap = try #require(try await dottedLine(width, length).firstMatch(of: /stroke-dasharray="0.01 ([0-9.]+)"/))
        #expect(length / (try #require(Double(gap.1))) < 10_000)
    }

    @Test func aLineToTheEndOfTheWorldHasNoDots() async throws {
        #expect(try await !dottedLine(2, 1e7).contains("dasharray"))
        let shape = Shape(
            kind: .custom, frame: Rect(x: 0, y: 0, width: 400, height: 400), stroke: .red, lineWidth: 4)
        var far = shape
        far.dash = .dashed
        far.path = [.move(x: 0.2, y: 0.2), .cubic(c1x: 0.4, c1y: 0, c2x: 0.5, c2y: 1, x: 1e6, y: 0.8), .close]
        let start = ContinuousClock.now
        _ = try sample([Item(content: .shape(far))], [(1, 1)])
        #expect(start.duration(to: .now) < .seconds(5))
    }

    private func dottedLine(_ width: Double, _ length: Double) async throws -> String {
        var line = Connector(
            start: .init(point: Point(x: 10, y: 100)), end: .init(point: Point(x: 10 + length, y: 100)),
            lineWidth: width)
        line.dash = .dotted
        let svg = try await svgData(Board(title: "t", items: [Item(content: .connector(line))]), images: [:])
        return try #require(String(bytes: svg, encoding: .utf8))
    }

    @Test func tableCellsAreDrawnAtTheirOwnSizesAndColours() throws {
        var table = Table(frame: Rect(x: 0, y: 0, width: 200, height: 100), rows: 2, columns: 2)
        table.setWidth(40, ofColumn: 0)
        table.restyle([1]) { $0.fill = .blue }
        let seen = try sample([Item(content: .table(table))], [(30, 45), (50, 45), (50, 55)])
        #expect(isWhite(seen[0]) && !isWhite(seen[1]) && isWhite(seen[2]))
    }

    @Test func aVideoShowsItsPosterUnderAPlayButton() throws {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let poster = try #require(context.makeImage())
        let card = FileCard(frame: Rect(x: 20, y: 20, width: 160, height: 160), asset: "clip", name: "clip.mov")
        // A corner, the button's rim, and the triangle in its middle.
        let seen = try sample(
            [Item(content: .file(card))], [(30, 30), (100, 78), (100, 100)], images: ["clip": poster])
        #expect(seen[0][0] > 240 && seen[0][1] < 20, "the poster")
        #expect(seen[1][0] < 160 && seen[1][1] < 20, "the poster darkened by the button")
        #expect(isWhite(seen[2]), "the triangle")
    }

    @Test func aLineLabelAndCardsAreDrawn() throws {
        var line = Connector(start: .init(point: Point(x: 10, y: 20)), end: .init(point: Point(x: 190, y: 20)))
        line.label = "because"
        let frame = Rect(x: 10, y: 60, width: 180, height: 50)
        let cards: [Item.Content] = [
            .connector(line),
            .link(LinkCard(frame: frame, url: "https://example.com", title: "Example")),
            .file(FileCard(frame: frame.offsetBy(Point(x: 0, y: 60)), asset: "a", name: "report.pdf")),
            .board(BoardCard(frame: frame.offsetBy(Point(x: 0, y: 120)), board: UUID(), title: "Child")),
        ]
        let seen = try sample(cards.map { Item(content: $0) }, [(185, 80), (185, 140), (185, 185)])
        // The card fill is a light grey, just off the white board.
        #expect(seen.allSatisfy { $0[0] < 250 }, "each card has a background")
        // Glyphs reach above the line, where an unlabelled line leaves the board blank.
        let above = (70..<130).flatMap { x in (14..<19).map { y in (Double(x), Double(y)) } }
        #expect(try sample([Item(content: .connector(line))], above).contains { !isWhite($0) })
        line.label = nil
        #expect(try sample([Item(content: .connector(line))], above).allSatisfy(isWhite))
    }

    @Test func votesCommentsAndLinksShowAsBadges() throws {
        let shape = Item.Content.shape(
            Shape(kind: .rectangle, frame: Rect(x: 50, y: 50, width: 100, height: 100), fill: .white))
        let meta = ItemMeta(link: "https://example.com", votes: 3, comment: "note")
        let corners = [(143.0, 50.0), (43.0, 50.0), (143.0, 150.0)]
        #expect(try sample([Item(content: shape)], corners).allSatisfy(isWhite))
        #expect(try sample([Item(content: shape, meta: meta)], corners).allSatisfy { !isWhite($0) })
    }

    @Test func maskedAndFlippedPicturesKeepInsideTheMask() throws {
        // A 2x1 picture: black on the left, white on the right.
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 2, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 1, y: 0, width: 1, height: 1))
        let image = try #require(context.makeImage())
        var picture = Picture(frame: Rect(x: 0, y: 0, width: 200, height: 200), asset: "a")
        (picture.mask, picture.flipHorizontal) = (.ellipse, true)
        let board = Board(title: "t", items: [Item(content: .picture(picture))])
        let png = try Exporter.png(board, rect: area, images: ["a": image])
        let out = try #require(Exporter.decode(png))
        let bytes = try #require(out.dataProvider?.data) as Data
        func level(_ x: Int, _ y: Int) -> UInt8 { bytes[y * 2 * out.bytesPerRow + x * 2 * 4] }
        #expect(level(170, 100) < 40, "flipped: black is now on the right")
        #expect(level(30, 100) > 215)
        #expect(level(197, 3) > 215, "the corner beside the black half is clipped too")
        #expect(level(3, 3) > 215, "outside the ellipse shows the board, not the black half")
    }
}

@MainActor
@Suite struct PaperTests {
    @Test(arguments: Paper.allCases)
    func eachPaperDrawsItsOwnPattern(paper: Paper) throws {
        var board = Board(title: "p")
        board.paper = paper
        let size = CGSize(width: 100, height: 100)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        BoardRenderer().draw(board, visible: Rect(x: 0, y: 0, width: size.width, height: size.height), in: context)
        let bytes = try #require(context.makeImage()?.dataProvider?.data) as Data
        let marked = stride(from: 0, to: bytes.count, by: 4).count { bytes[$0] < 250 }
        // Dots cover very little; ruled papers cover much more.
        let expected: ClosedRange<Int> = paper == .dots ? 20...600 : 300...4_000
        #expect(expected.contains(marked), "\(paper): \(marked)")
    }
}
