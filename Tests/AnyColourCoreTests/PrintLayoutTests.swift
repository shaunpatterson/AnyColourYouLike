import AnyColourCore
import Foundation
import Testing

struct PrintLayoutTests {
    private let mm = 72 / 25.4

    @Test func aPageOfThePapersSizePrintsAtItsOwnSize() throws {
        for paper in PaperSize.printable {
            for sideways in [false, true] {
                let page = paper.rect(sideways: sideways).offsetBy(Point(x: 300, y: -90))
                let sheet = try #require(PrintLayout(paper: paper, way: .fitted).sheets(for: [page])?.first)
                #expect(abs(sheet.scale - 1) < 1e-9 && sheet.size == paper.rect(sideways: sideways))
                #expect(abs(sheet.place.x) < 1e-9 && abs(sheet.place.y) < 1e-9)
            }
        }
    }

    @Test func anythingElseIsAsLargeAsFitsInsideTheMargins() throws {
        let layout = PrintLayout(paper: .letter, way: .fitted)
        let areas = [
            Rect(x: 5, y: 5, width: 4_000, height: 90), Rect(x: 0, y: 0, width: 30, height: 700),
            Rect(x: -8, y: 2, width: 10, height: 10),
        ]
        let sheets = try #require(layout.sheets(for: areas))
        #expect(sheets.map(\.area) == areas)
        #expect(sheets.map { $0.size.width > $0.size.height } == [true, false, false])
        for sheet in sheets {
            #expect(sheet.place.x >= 23.9 && sheet.place.y >= 23.9)
            let gap = min(sheet.place.x, sheet.place.y)
            #expect(gap < 24.1, "one pair of sides reaches the margin")
            #expect(abs(sheet.place.midX - sheet.size.midX) < 1e-6 && abs(sheet.place.midY - sheet.size.midY) < 1e-6)
        }
    }

    /// Somebody printed a timeline of 30 feet by 3.
    @Test func aBannerTakesTheSheetsItNeedsAndMissesNothing() throws {
        let banner = Rect(x: -700, y: 40, width: 30 * 864, height: 3 * 864)
        for paper in PaperSize.printable {
            let sheets = try #require(PrintLayout(paper: paper, way: .poster(scale: 1)).sheets(for: [banner]))
            let part = try #require(sheets.first?.part)
            #expect(sheets.count == part.rows * part.columns)
            let (width, height) = (sheets[0].size.width - 48, sheets[0].size.height - 48)
            let strip = 72 / 2.54
            #expect(width + Double(part.columns - 1) * (width - strip) >= banner.width)
            #expect(width + Double(part.columns - 2) * (width - strip) < banner.width, "one fewer is not enough")
            #expect(height + Double(part.rows - 2) * (height - strip) < banner.height)
            // Something as wide as the strip is whole on one of the two sheets that share it.
            for at in stride(from: banner.x, to: banner.maxX - strip, by: 97) {
                let mark = Rect(x: at, y: banner.midY, width: strip, height: 5)
                #expect(sheets.contains { $0.area.insetBy(-0.001).encloses(mark) }, "\(paper.name) at \(at)")
            }
        }
    }

    @Test func theScaleOfAPosterIsKeptOnEverySheet() throws {
        let area = Rect(x: 0, y: 0, width: 100 * mm, height: 90 * mm)
        let small = try #require(PrintLayout(paper: .a4, way: .poster(scale: 1)).sheets(for: [area]))
        #expect(small.count == 1 && small[0].part == nil && abs(small[0].place.width - 100 * mm) < 1e-9)
        let large = try #require(PrintLayout(paper: .a4, way: .poster(scale: 4)).sheets(for: [area]))
        #expect(large.count == 4)
        #expect(large.allSatisfy { abs($0.place.width - $0.area.width * 4) < 1e-9 })
        #expect(large.compactMap(\.part?.label) == ["A1", "A2", "B1", "B2"])
    }

    @Test func anExactFitTakesNoSpareSheet() {
        let room = PaperSize.letter.rect(sideways: false).insetBy(24)
        let two = Rect(x: 0.1, y: 0.7, width: room.width, height: room.height * 2 - 72 / 2.54)
        #expect(PrintLayout(paper: .letter, way: .poster(scale: 1)).sheets(for: [two])?.count == 2)
    }

    @Test func rowsPastZGoOn() throws {
        let tall = Rect(x: 0, y: 0, width: 100, height: 28 * 700)
        let sheets = try #require(PrintLayout(paper: .letter, way: .poster(scale: 1)).sheets(for: [tall]))
        #expect(sheets.compactMap(\.part?.label).dropFirst(25).prefix(3) == ["Z1", "AA1", "AB1"])
    }

    @Test func whatNobodyCanMeanIsRefused() {
        let poster = PrintLayout(paper: .a4, way: .poster(scale: 1))
        #expect(poster.sheets(for: [Rect(x: 0, y: 0, width: 1e8, height: 1e8)]) == nil)
        #expect(poster.sheets(for: [Rect(x: 0, y: 0, width: .infinity, height: 5)]) == nil)
        #expect(poster.sheets(for: [Rect(x: .nan, y: 0, width: 5, height: 5)]) == nil)
        #expect(PrintLayout(paper: .a4, way: .fitted).sheets(for: [Rect(x: 0, y: 0, width: 0, height: 5)]) == nil)
        let speck = Rect(x: 1e8, y: 0, width: 1e-9, height: 5)
        #expect(poster.sheets(for: [speck]) == nil, "it is too thin to be told from nothing")
        let many = [Rect](repeating: Rect(x: 0, y: 0, width: 5, height: 5), count: 501)
        #expect(PrintLayout(paper: .a4, way: .fitted).sheets(for: many) == nil)
    }

    @Test func theUsualPaperDependsOnTheCountry() {
        #expect(PaperSize.usual(in: .unitedStates) == .letter && PaperSize.usual(in: .mexico) == .letter)
        #expect(PaperSize.usual(in: .germany) == .a4 && PaperSize.usual(in: nil) == .a4)
    }

    @Test func rulingsStayOnThePageAndAreFewOnAHugeOne() {
        for ruling in Ruling.all {
            for side in [600.0, 5e8] {
                let page = Rect(x: 50, y: -20, width: side, height: side)
                let lines = ruling.lines(in: page)
                #expect(lines.count > 2 && lines.count < 900, "\(ruling.rawValue)")
                #expect(lines.allSatisfy { page.contains($0.from) && page.contains($0.to) })
            }
        }
        let spaces = Ruling.lined.lines(in: PaperSize.a4.rect(sideways: false)).map(\.from.y)
        #expect(zip(spaces, spaces.dropFirst()).allSatisfy { abs($1 - $0 - 8 * mm) < 1e-9 })
        #expect(Ruling(rawValue: "from the future").lines(in: Rect(x: 0, y: 0, width: 9, height: 9)).isEmpty)
    }
}
