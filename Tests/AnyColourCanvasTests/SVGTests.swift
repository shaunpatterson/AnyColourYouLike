import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import AnyColourCanvas

/// What an XML reader sees: fails the test if the document is not well formed.
@MainActor
private final class Parsed: NSObject, XMLParserDelegate {
    var elements: [(name: String, attributes: [String: String])] = []
    var words = ""

    init(_ svg: Data) throws {
        super.init()
        let parser = XMLParser(data: svg)
        parser.delegate = self
        try #require(parser.parse(), "\(String(describing: parser.parserError))")
    }

    func all(_ name: String) -> [[String: String]] { elements.filter { $0.name == name }.map(\.attributes) }

    func parser(
        _: XMLParser, didStartElement elementName: String, namespaceURI _: String?, qualifiedName _: String?,
        attributes: [String: String]
    ) {
        elements.append((elementName, attributes))
    }

    func parser(_: XMLParser, foundCharacters string: String) { words += string }
}

private let nasty = "a<b & \"c\""

@MainActor
private func stroke(mask: Stroke.Mask? = nil) -> Stroke {
    let points = [0.0, 30, 60].map { x in
        StrokePoint(
            x: x, y: 5, timeOffset: 0, width: 6, height: 6, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    return Stroke(
        inkType: "com.apple.ink.pen", color: .red, createdAt: 0,
        transform: .init(a: 1, b: 0, c: 0, d: 1, tx: 10, ty: 200), mask: mask, randomSeed: 1, points: points)
}

@MainActor
private func pngBytes() throws -> Data {
    let black = Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 4, height: 4), fill: .black)
    return try Exporter.png(Board(title: "p", items: [Item(content: .shape(black))]))
}

@MainActor
private func box(_ x: Double, _ y: Double) -> Rect { Rect(x: x, y: y, width: 160, height: 90) }

@MainActor
@Test func everyKindOfItemIsWrittenAsWellFormedSVGWithItsTextEscaped() async throws {
    var line = Connector(
        start: .init(point: Point(x: 0, y: 300)), end: .init(point: Point(x: 200, y: 300), arrow: true))
    (line.label, line.dash) = ("label \(nasty)", .dashed)
    var table = Table(frame: box(0, 320), rows: 1, columns: 2)
    table.cells = ["cell<", "&two"]
    var picture = Picture(frame: box(200, 320), asset: "photo")
    (picture.mask, picture.flipHorizontal) = (.ellipse, true)
    let contents: [Item.Content] = [
        .shape(Shape(kind: .star, frame: box(0, 0), text: "shape \(nasty)")),
        .sticky(Sticky(frame: box(200, 0), text: "sticky \(nasty)")),
        .text(TextBox(frame: box(400, 0), text: "plain \(nasty)\u{0}\u{8}")),
        .picture(picture), .connector(line), .table(table), .ink([stroke()]),
        .link(LinkCard(frame: box(0, 440), url: "https://example.com/?a=1&b=2", title: "Link<")),
        .file(FileCard(frame: box(200, 440), asset: "f", name: "r&d.pdf")),
        .board(BoardCard(frame: box(400, 440), board: UUID(), title: "Other \"board\"")),
    ]
    let board = Board(title: "all", items: contents.map { Item(content: $0) })
    let svg = try await Parsed(svgData(board, images: ["photo": pngBytes()]))

    for expected in [
        "shape \(nasty)", "sticky \(nasty)", "plain \(nasty)", "label \(nasty)", "cell<", "&two", "Link<",
        "https://example.com/?a=1&b=2", "r&d.pdf", "Other \"board\"",
    ] {
        #expect(svg.words.contains(expected), "missing \(expected)")
    }
    #expect(svg.all("image").first?["href"]?.hasPrefix("data:image/png;base64,iVBOR") == true)
    #expect(svg.all("polyline").first?["stroke-dasharray"] == "8 6")
    #expect(svg.all("path").contains { $0["d"]?.hasPrefix("M200 300L") == true }, "no arrowhead at the end")
    let ink = svg.all("path").first { $0["d"] == "M10 205Q40 205 55 205L70 205" }
    #expect(ink?["stroke-width"] == "8", "as wide as PencilKit draws a point of 6")
    #expect(ink?["stroke"] == "#ed4236")
    #expect(svg.all("a").first?["href"] == "https://example.com/?a=1&b=2")
    let area = try #require(Exporter.contentRect(board))
    let viewBox = svg.all("svg").first?["viewBox"]?.split(separator: " ").compactMap { Double($0) }
    #expect(viewBox?.count == 4)
    #expect(abs((viewBox?.first ?? 0) - area.x) < 0.01 && abs((viewBox?.last ?? 0) - area.height) < 0.01)
}

@MainActor
@Test func rotationOpacityErasingAndHiddenLayersAreRespected() async throws {
    let hidden = Layer(name: "h", hidden: true)
    let turned = Item(
        content: .sticky(Sticky(frame: box(0, 0), text: "turned")), rotation: .pi / 2, meta: ItemMeta(opacity: 0.25))
    let secret = Item(content: .text(TextBox(frame: box(0, 100), text: "secret")), meta: ItemMeta(layer: hidden.id))
    let mask = Stroke.Mask(
        evenOdd: true, elements: [.move(x: 0, y: 0), .line(x: 30, y: 0), .line(x: 30, y: 10), .close])
    let erased = Item(content: .ink([stroke(mask: mask)]))
    let svg = try await Parsed(
        svgData(Board(title: "t", items: [turned, secret, erased], layers: [hidden]), images: [:]))

    #expect(svg.all("g").contains { $0["transform"] == "rotate(90 80 45)" && $0["opacity"] == "0.25" })
    #expect(!svg.words.contains("secret"))
    #expect(svg.all("clipPath").count == 1)
    #expect(svg.all("path").contains { $0["clip-path"] == "url(#clip1)" })
}

@MainActor
@Test func longTextWrapsAndSpillsOverAsOnTheBoardAndDamagedContentStillExports() async throws {
    var table = Table(frame: box(0, 200), rows: 1, columns: 1)
    table.rows = .max
    let words = Array(repeating: "wrap", count: 30).joined(separator: " ")
    let board = Board(
        title: "t",
        items: [
            Item(content: .sticky(Sticky(frame: box(0, 0), text: words))), Item(content: .table(table)),
            Item(content: .picture(Picture(frame: box(200, 0), asset: "gone"))),
        ])
    let svg = try await Parsed(svgData(board, images: ["gone": Data("not a picture".utf8)]))

    let lines = svg.all("tspan").compactMap { Double($0["y"] ?? "") }
    #expect(lines.count > 1 && (lines.last ?? 0) > 90, "a note too small for its text hides none of it")
    #expect(svg.words.components(separatedBy: "wrap").count == 31)
    #expect(svg.all("image").isEmpty)
}

@MainActor
@Test func tableCellsKeepTheirSizeColourAndStyle() async throws {
    var table = Table(frame: box(0, 0), rows: 1, columns: 2)
    table.setWidth(30, ofColumn: 0)
    table.restyle([1]) { $0.fill = .red }
    table.restyleText([1]) { $0.bold = true }
    table.cells = ["a", "b"]
    let board = Board(title: "t", items: [Item(content: .table(table))])
    let svg = try await Parsed(svgData(board, images: [:]))
    #expect(svg.all("rect").contains { $0["width"] == "30" && $0["fill"] == "none" })
    let bold = svg.all("text").filter { $0["font-weight"] == "bold" }
    #expect(bold.count == 1)
}

@MainActor
@Test func anEmptyBoardHasNothingToExport() async {
    await #expect(throws: Exporter.Failure.self) { try await svgData(Board(title: "empty"), images: [:]) }
}

/// A photo as a phone takes it: red above blue, lying on its side, with the place it was taken.
private func photo(orientation: Int) throws -> Data {
    let picture = try Raster(width: 40, height: 40) { context in
        context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 20, width: 40, height: 20))
    }
    let data = NSMutableData()
    let image = try #require(picture.png.flatMap(Exporter.decode))
    let file = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
    let place = [kCGImagePropertyGPSLatitude: 48.85, kCGImagePropertyGPSLatitudeRef: "N"] as [CFString: Any]
    let properties =
        [kCGImagePropertyOrientation: orientation, kCGImagePropertyGPSDictionary: place] as [CFString: Any]
    CGImageDestinationAddImage(file, image, properties as CFDictionary)
    try #require(CGImageDestinationFinalize(file))
    return data as Data
}

@Test(arguments: [1, 6, 3])
func photosStandUpAndDoNotSayWhereTheyWereTaken(_ orientation: Int) async throws {
    let stored = try photo(orientation: orientation)
    let picture = Picture(frame: Rect(x: 0, y: 0, width: 40, height: 40), asset: "a")
    let svg = try await svgData(Board(title: "t", items: [Item(content: .picture(picture))]), images: ["a": stored])
    let href = try #require(try await Parsed(svg).all("image").first?["href"])
    let data = try #require(href.split(separator: ",").last.flatMap { Data(base64Encoded: String($0)) })
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    #expect(
        properties[kCGImagePropertyGPSDictionary] == nil && (properties[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
    let shown = try Raster(try #require(CGImageSourceCreateImageAtIndex(source, 0, nil)))
    let board = try Raster(try #require(Exporter.decode(stored)))
    #expect(shown.share(unlike: board, by: 40) < 0.1, "the same way up as on the board")
}

/// A photo that was duplicated twenty times would make the file twenty times as large otherwise.
@MainActor
@Test func aPictureThatIsThereSeveralTimesIsStoredOnce() async throws {
    var places = [box(0, 400), box(0, 0), box(200, 0), box(400, 0)].map { Picture(frame: $0, asset: "photo") }
    // Nothing of this one shows, so the others cannot be drawn from it.
    places[0].crop.width = 0
    var items = places.map { Item(content: .picture($0)) }
    items.append(Item(content: .picture(Picture(frame: box(0, 200), asset: "other"))))
    items.append(Item(content: .file(FileCard(frame: box(200, 200), asset: "photo", name: "clip.mov"))))
    let photos = try ["photo": pngBytes(), "other": photo(orientation: 1)]
    let svg = try await Parsed(svgData(Board(title: "t", items: items), images: photos))
    #expect(svg.all("image").count == 2)
    let name = try #require(svg.all("image").first?["id"])
    #expect(svg.all("use").map { $0["href"] } == ["#\(name)", "#\(name)", "#\(name)"])
}

/// Browsers would pass over the whole list of fonts otherwise.
@MainActor
@Test func aFontWithAQuoteInItsNameLeavesTheOthersToFallBackOn() async throws {
    let words = TextBox(frame: box(0, 0), text: "a", style: TextStyle(font: "Kid's \\ \"Hand\""))
    let svg = try await Parsed(svgData(Board(title: "t", items: [Item(content: .text(words))]), images: [:]))
    #expect(svg.all("text")[0]["font-family"] == "'Kids  Hand', -apple-system, Helvetica, Arial, sans-serif")
}
