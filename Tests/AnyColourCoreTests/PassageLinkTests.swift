import Foundation
import Testing

@testable import AnyColourCore

struct PassageLinkTests {
    // MARK: Where a page is

    @Test func aPlaceOnThePageIsFoundHoweverThePageIsShown() throws {
        var picture = PassageFixture.picture
        picture.frame = tableBox(100, 100, 200, 400)
        // The lower half of the page, turned a quarter clockwise: its top left corner is now at the top right.
        picture.crop = Rect(x: 0, y: 0.5, width: 1, height: 0.5)
        let turned = try #require(PagePlacement(Item(content: .picture(picture), rotation: .pi / 2)))
        #expect(isNear(turned.toPage(at(400, 200)), at(0, 0.5)) && isNear(turned.toPage(at(0, 400)), at(1, 1)))
        let box = Rect(x: 0, y: 0.5, width: 0.5, height: 0.25)
        #expect(isNear(turned.corners(turned.upright(box))[0], at(400, 200)))
        #expect(isNear(turned.corners(turned.upright(box))[2], at(200, 300)))

        picture.flipHorizontal = true
        let mirrored = try #require(PagePlacement(Item(content: .picture(picture))))
        #expect(mirrored.upright(box) == tableBox(200, 100, 100, 200))
        #expect(isNear(mirrored.toPage(at(300, 100)), at(0, 0.5)))
        #expect(mirrored.visible(Rect(x: 0, y: 0.25, width: 1, height: 0.5)) == tableBox(100, 100, 200, 200))
        #expect(mirrored.visible(Rect(x: 0, y: 0, width: 1, height: 0.4)) == nil, "cropped away")
    }

    @Test func aPageOfNoSizeOrBeyondAllNumbersIsNowhere() {
        for frame in [tableBox(0, 0, 0, 10), tableBox(0, 0, 10, -1), tableBox(1e308, 0, 1e308, 10)] {
            var picture = PassageFixture.picture
            picture.frame = frame
            #expect(PagePlacement(Item(content: .picture(picture))) == nil)
        }
    }

    // MARK: Files from strangers

    private func link(_ json: String) throws -> PassageLink? {
        let id = UUID().uuidString
        let whole = #"{"votes": 2, "source": \#(json.replacingOccurrences(of: "ID", with: id))}"#
        let meta = try JSONDecoder().decode(ItemMeta.self, from: Data(whole.utf8))
        #expect(meta.votes == 2, "the rest is still read")
        return meta.source
    }

    @Test func aLinkThatMakesNoSenseIsLeftOutAndTheItemStays() throws {
        let line = #"{"x": 0.1, "y": 0.1, "width": 0.5, "height": 0.1}"#
        #expect(try link(#"{"item": "ID", "asset": "a", "page": 1, "lines": [\#(line)], "new": {"a": 1}}"#) != nil)
        for wrong in [
            "7", "[]", "{}", #""later""#,
            #"{"item": "no", "asset": "a", "page": 1, "lines": [\#(line)]}"#,
            #"{"item": "ID", "asset": 5, "page": 1, "lines": [\#(line)]}"#,
            #"{"item": "ID", "asset": "a", "page": 0, "lines": [\#(line)]}"#,
            #"{"item": "ID", "asset": "a", "page": 9223372036854775807, "lines": [\#(line)]}"#,
            #"{"item": "ID", "asset": "a", "page": 1e300, "lines": [\#(line)]}"#,
            #"{"item": "ID", "asset": "a", "page": 1, "lines": []}"#,
            #"{"item": "ID", "asset": "a", "page": 1, "lines": [{"x": 5, "y": 0, "width": 1, "height": 1}]}"#,
            #"{"item": "ID", "asset": "a", "page": 1, "lines": [{"x": 0, "y": 0, "width": -1, "height": 1}]}"#,
        ] {
            #expect(try link(wrong) == nil, "\(wrong)")
        }
    }

    @Test func linesAreKeptOnThePageAndToANumber() throws {
        let far = #"{"x": -1e308, "y": 0.5, "width": 1e308, "height": 1e308}"#
        let wide = #"{"x": -1e300, "y": 0.5, "width": 1.7e308, "height": 1e308}"#
        let read = try link(#"{"item": "ID", "asset": "a", "page": 1, "lines": [\#(far), \#(wide)]}"#)
        #expect(read?.lines == [Rect(x: 0, y: 0.5, width: 1, height: 0.5)])
        let many = Array(repeating: wide, count: 5_000).joined(separator: ",")
        let bounded = try link(#"{"item": "ID", "asset": "a", "page": 1, "lines": [\#(many)]}"#)
        #expect(bounded?.lines.count == PassageLink.lineLimit)
    }

    @Test func aNoteKeepsItsLinkOnDiskAndWithOthers() async throws {
        let fixture = PassageFixture()
        let note = try fixture.note()
        fixture.editor.change { board in
            board.items[1].meta.votes = 3
            board.items[1].meta.comment = "c"
            board.items[1].meta.link = "https://example.com"
            board.items[1].meta.opacity = 0.5
        }
        let folder = URL.temporaryDirectory.appending(path: "passages-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try await BoardStore(url: folder).save(fixture.editor.board)
        let read = try await BoardStore(url: folder).load()
        #expect(read == fixture.editor.board && read.items.last?.meta.source?.item == fixture.page)
        let guest = try Replica(joining: Replica(sharing: read))
        #expect(guest.editor.item(note)?.meta.source?.page == 3)
    }

    // MARK: Which page

    @Test func theNearestCopyStandsInForAPageThatIsGone() throws {
        let fixture = PassageFixture()
        let editor = fixture.editor
        let note = try #require(editor.item(try fixture.note()))
        func copy(_ x: Double, page: Int) -> UUID {
            var picture = PassageFixture.picture
            (picture.frame.x, picture.page) = (x, page)
            return editor.insert(.picture(picture))
        }
        let other = copy(500, page: 4)
        let far = copy(5_000, page: 3)
        let near = copy(900, page: 3)
        #expect(editor.sourcePage(of: note)?.id == fixture.page)
        for (gone, next) in [(fixture.page, near), (near, far), (far, nil)] {
            editor.selection = [gone]
            editor.delete()
            #expect(editor.sourcePage(of: note)?.id == next)
        }
        #expect(editor.item(other) != nil && !fixture.go(note.id), "another page of the same file will not do")
        #expect(fixture.controller.spotlight == nil)
    }

    @Test func aPageOnAHiddenLayerIsNotGoneTo() throws {
        let fixture = PassageFixture()
        let note = try #require(fixture.editor.item(try fixture.note()))
        let layer = fixture.editor.addLayer(named: "Papers")
        fixture.change { $0.meta.layer = layer }
        #expect(fixture.editor.sourcePage(of: note) != nil)
        fixture.editor.setLayer(layer, hidden: true)
        #expect(fixture.editor.sourcePage(of: note) == nil)
    }

    @Test func aCopiedNoteQuotesTheSamePageUnlessThePageIsCopiedWithIt() throws {
        let fixture = PassageFixture()
        let editor = fixture.editor
        let note = try fixture.note()
        editor.selection = [note]
        editor.copy()
        editor.paste()
        #expect(editor.selectedItems.first?.id != note)
        #expect(editor.selectedItems.first?.meta.source == editor.item(note)?.meta.source)

        editor.selection = [fixture.page, note]
        editor.duplicate()
        let copies = editor.selectedItems
        let page = try #require(copies.first { $0.quoted == nil })
        let quote = try #require(copies.first { $0.quoted != nil })
        #expect(page.id != fixture.page && editor.sourcePage(of: quote)?.id == page.id)
        #expect(editor.item(note)?.meta.source?.item == fixture.page)
    }
}
