import Foundation
import Testing

@testable import AnyColourCore

/// A picture as copies of the app from before PDF pages read and write it.
private struct OldPicture: Codable, Equatable {
    var frame: Rect
    var asset: String
    var crop: Rect
    var flipHorizontal: Bool?
    var flipVertical: Bool?
    var mask: Shape.Kind?
}

private let frame = Rect(x: 1, y: 2, width: 300, height: 400)
private let asset = String(repeating: "a", count: 64)

private func through<A: Encodable, B: Decodable>(_ value: A, as _: B.Type) throws -> B {
    try JSONDecoder().decode(B.self, from: JSONEncoder().encode(value))
}

@Suite
struct PicturePageTests {
    @Test
    func anOlderCopyOfTheAppHandsThePageBackUnharmed() throws {
        var page = Picture(frame: frame, asset: asset, crop: Rect(x: 0.25, y: 0.5, width: 0.5, height: 0.25), page: 37)
        page.flipVertical = true
        page.mask = .ellipse
        var old = try through(page, as: OldPicture.self)
        #expect(old.asset == asset && old.frame == frame)
        // Moved there, and saved.
        old.frame.x = 50
        let back = try through(old, as: Picture.self)
        page.frame.x = 50
        #expect(back == page)
    }

    @Test
    func picturesFromBeforeAreUnchanged() throws {
        let old = OldPicture(
            frame: frame, asset: asset, crop: Rect(x: 0.4, y: 0, width: 0.6, height: 1), flipHorizontal: true)
        let picture = try through(old, as: Picture.self)
        #expect(picture.page == nil && picture.crop == old.crop && picture.flipHorizontal == true)
        #expect(try through(picture, as: OldPicture.self) == old)
    }

    @Test
    func aStrangersPageNumbersAreBounded() throws {
        for x in [1e300, -1e300, 2 * Double(Picture.pageLimit + 1), -4] {
            let strange = OldPicture(frame: frame, asset: asset, crop: Rect(x: x, y: 0, width: 1, height: 1))
            #expect(try through(strange, as: Picture.self).page == nil, "\(x)")
        }
        let last = Picture(frame: frame, asset: asset, page: Picture.pageLimit)
        #expect(try through(last, as: Picture.self) == last)
        #expect(try through(Picture(frame: frame, asset: asset, page: -3), as: Picture.self).page == nil)
    }

    @Test
    func pagesAreSavedAndShared() async throws {
        let folder = URL.temporaryDirectory.appending(path: "pages-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let items = [1, 2].map { Item(content: .picture(Picture(frame: frame, asset: asset, page: $0))) }
        let board = Board(title: "p", items: items)
        let store = BoardStore(url: folder)
        try await store.save(board)
        #expect(try await BoardStore(url: folder).load() == board)

        let guest = try Replica(joining: Replica(sharing: board))
        #expect(guest.editor.board.items == items)
    }

    // MARK: Choosing pages

    @Test
    func rangesAreReadTheWayPeopleTypeThem() {
        func pages(_ text: String) -> [Int]? { PageChoice.some(text).pages(of: 12) }
        #expect(pages("1-3, 7") == [1, 2, 3, 7])
        #expect(pages(" 7 ,2–3;3,") == [2, 3, 7], "in order, each once, whatever the dash")
        #expect(pages("12") == [12])
        for wrong in ["", " ", "0", "13", "3-1", "1-13", "-2", "4-", "a", "1-2-3", "1.5", "99999999999999999999"] {
            #expect(pages(wrong) == nil, "\(wrong)")
        }
    }

    @Test
    func noMorePagesThanABoardCanTakeAtOnce() {
        let limit = PageChoice.limit
        #expect(PageChoice.all.pages(of: limit)?.count == limit)
        #expect(PageChoice.all.pages(of: limit + 1) == nil)
        #expect(PageChoice.all.pages(of: .max) == nil)
        #expect(PageChoice.some("1-\(Int.max)").pages(of: .max) == nil)
        #expect(PageChoice.some("1-\(limit), \(limit + 5)").pages(of: 1_000) == nil)
        #expect(PageChoice.one(3).pages(of: 3) == [3])
        #expect(PageChoice.one(4).pages(of: 3) == nil && PageChoice.one(0).pages(of: 3) == nil)
    }

    @Test
    func pagesAreLaidOutInReadingOrderWithoutOverlapping() {
        let sizes = [(100.0, 200.0), (200, 100), (100, 200), (100, 200), (100, 200)]
            .map { Rect(x: 0, y: 0, width: $0, height: $1) }
        let centre = Point(x: 40, y: 50)
        for arrangement in PageArrangement.allCases {
            let frames = arrangement.frames(for: sizes, width: 400, around: centre)
            #expect(frames.count == sizes.count && frames[0].center == centre)
            #expect(zip(frames, sizes).allSatisfy { $0.width == $1.width * 2 && $0.height == $1.height * 2 })
            for (i, one) in frames.enumerated() {
                #expect(frames[(i + 1)...].allSatisfy { $0.overlap(with: one) == 0 }, "\(arrangement)")
            }
        }
        let column = PageArrangement.column.frames(for: sizes, width: 400, around: centre)
        #expect(column.allSatisfy { $0.midX == centre.x } && column.map(\.y) == column.map(\.y).sorted())
        let grid = PageArrangement.grid.frames(for: sizes, width: 400, around: centre)
        #expect(grid[0].y == grid[2].y && grid[3].y > grid[0].maxY && grid[3].midX == centre.x, "three to a row")
        #expect(PageArrangement.grid.frames(for: [], width: 400, around: centre).isEmpty)
    }
}
