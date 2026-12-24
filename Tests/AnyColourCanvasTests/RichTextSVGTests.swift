import AnyColourCore
import Foundation
import Testing

@testable import AnyColourCanvas

private let area = Rect(x: 0, y: 0, width: 300, height: 200)

/// The elements of an SVG in order, with the words directly inside each.
private final class Elements: NSObject, XMLParserDelegate {
    struct Element {
        let name: String
        let attributes: [String: String]
        var words = ""
    }

    private(set) var all: [Element] = []
    private var open: [Int] = []

    init(_ rich: RichText) async throws {
        super.init()
        var content = Item.Content.text(TextBox(frame: area))
        content.richText = rich
        let parser = XMLParser(data: try await svgData(Board(title: "t", items: [Item(content: content)]), images: [:]))
        parser.delegate = self
        try #require(parser.parse(), "\(String(describing: parser.parserError))")
    }

    /// The attributes of whatever holds exactly these words.
    func around(_ words: String) -> [String: String] { all.first { $0.words == words }?.attributes ?? [:] }

    func parser(
        _: XMLParser, didStartElement name: String, namespaceURI _: String?, qualifiedName _: String?,
        attributes: [String: String]
    ) {
        open.append(all.count)
        all.append(Element(name: name, attributes: attributes))
    }

    func parser(_: XMLParser, didEndElement _: String, namespaceURI _: String?, qualifiedName _: String?) {
        open.removeLast()
    }

    func parser(_: XMLParser, foundCharacters words: String) { if let last = open.last { all[last].words += words } }
}

@Suite
struct RichTextSVGTests {
    @Test func partsOfTheTextKeepTheirLook() async throws {
        var rich = RichText("plain b<ld struck marked")
        rich.restyle(6..<10) { ($0.bold, $0.size, $0.font, $0.color) = (true, 24, "Georgia", .red) }
        rich.restyle(11..<17) { ($0.strikethrough, $0.underline, $0.italic) = (true, true, true) }
        rich.restyle(18..<24) { $0.highlight = RGBA(r: 1, g: 1, b: 0) }
        let svg = try await Elements(rich)
        let bold = svg.around("b<ld")
        #expect(bold["font-weight"] == "bold" && bold["font-size"] == "24" && bold["fill"] == "#ed4236")
        #expect(bold["font-family"]?.hasPrefix("'Georgia'") == true)
        #expect(svg.around("struck")["text-decoration"] == "underline line-through")
        #expect(svg.around("struck")["font-style"] == "italic")
        #expect(svg.around("plain ")["font-weight"] == nil && svg.around("plain ")["font-size"] == "17")
        let mark = try #require(svg.all.last { $0.name == "rect" && $0.attributes["fill"] == "#ffff00" })
        #expect(Double(mark.attributes["width"] ?? "").map { $0 > 40 && $0 < 80 } == true)
    }

    @Test func webLinksCanBeFollowedAndOthersCannot() async throws {
        var rich = RichText("good bad")
        rich.setLink("https://a.example/?a=1&b=2", in: 0..<4)
        rich.setLink("javascript:alert(1)", in: 5..<8)
        let svg = try await Elements(rich)
        #expect(svg.all.filter { $0.name == "a" }.map(\.attributes) == [["href": "https://a.example/?a=1&b=2"]])
        #expect(svg.around("bad")["text-decoration"] == "underline")
    }

    @Test func listsHaveTheirMarkersBesideTheWords() async throws {
        var rich = RichText("dot\nfirst\nsecond\ndone\nopen")
        rich.setList(.bullet, lines: 0...0)
        rich.setList(.numbered, lines: 1...2)
        rich.setList(.checklist, lines: 3...4)
        rich.toggleCheck(line: 3)
        let svg = try await Elements(rich)
        #expect(!svg.around("• ").isEmpty && !svg.around("1. ").isEmpty && !svg.around("2. ").isEmpty)
        let boxes = svg.all.filter { $0.name == "rect" && $0.attributes["rx"] != nil }
        #expect(boxes.map { $0.attributes["fill"] } == ["#000000", "none"])
        #expect(svg.all.count { $0.name == "polyline" } == 1, "one of the two is ticked")
        let left = try #require(boxes[0].attributes["x"].flatMap(Double.init))
        let words = try #require(svg.all.last { $0.name == "text" }?.attributes["x"].flatMap(Double.init))
        #expect(words > left + 15)
    }

    @Test func alignedLinesAreHeldWhereTheyAreAligned() async throws {
        for (alignment, anchor, x) in [(TextStyle.Alignment.center, "middle", 150.0), (.trailing, "end", 292)] {
            var rich = RichText("some words", style: TextStyle(alignment: alignment))
            rich.restyle(0..<4) { $0.bold = true }
            let line = try #require(try await Elements(rich).all.first { $0.name == "text" }?.attributes)
            #expect(line["text-anchor"] == anchor)
            #expect(line["x"].flatMap(Double.init).map { abs($0 - x) < 1 } == true)
        }
    }

    @Test func theDateOfALineIsWrittenBesideIt() async throws {
        var rich = RichText("tea & milk\neggs")
        rich.setList(.checklist, lines: 0...1)
        let due = try #require(DueDate(year: 2_001, month: 9, day: 23))
        rich.setDue(due, line: 0)
        let elements = try await Elements(rich)
        let (date, words) = (elements.around(due.words), try #require(elements.all.last { $0.name == "text" }))
        let (x, y) = (try #require(Double(date["x"] ?? "")), try #require(Double(date["y"] ?? "")))
        let next = try #require(Double(words.attributes["y"] ?? ""))
        #expect(x > 100 && y < next && next - y < 25)
        #expect(due.words.contains("2001") && elements.all.count { $0.words == due.words } == 1)
    }
}
