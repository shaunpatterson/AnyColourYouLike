import Foundation
import Testing

@testable import AnyColourCore

private let bar = WebPlacement.Bar(minimumWidth: 200, height: 40)

private func link(_ frame: Rect, _ address: String = "https://example.com/a") -> Item {
    Item(content: .link(LinkCard(frame: frame, url: address, title: "t")))
}

@Suite
struct WebPageTests {
    // MARK: What may be opened

    @Test
    func onlyTheWebIsShown() {
        func verdict(_ address: String, _ place: WebPolicy.Place) -> WebPolicy.Verdict {
            WebPolicy.verdict(on: URL(string: address), in: place)
        }
        for place in [WebPolicy.Place.page, .frame] {
            #expect(verdict("https://example.com/x?y=1", place) == .show)
            #expect(verdict("HTTP://example.com", place) == .show)
            for address in [
                "file:///etc/passwd", "javascript:alert(1)", "data:text/html,hi", "mailto:a@example.com", "blob:x",
                "anycolour://new", "https:///nowhere", "",
            ] {
                #expect(verdict(address, place) == .refuse, "\(address)")
            }
        }
        #expect(verdict("about:blank", .frame) == .show && verdict("about:blank", .page) == .refuse)
    }

    @Test
    func aNewWindowGoesToTheBrowserOnceForEachTap() {
        let url = URL(string: "https://example.com")
        #expect(WebPolicy.verdict(on: url, in: .newWindow(afterTap: true)) == .browser)
        #expect(WebPolicy.verdict(on: url, in: .newWindow(afterTap: false)) == .refuse)
        let app = URL(string: "itms-apps://example.com")
        #expect(WebPolicy.verdict(on: app, in: .newWindow(afterTap: true)) == .refuse)

        var pass = TapPass()
        // Nobody has tapped, just after a tap, and again after the same tap.
        var allowed = [pass.use(at: 1)]
        pass.tap(at: 10)
        allowed += [pass.use(at: 10.5), pass.use(at: 10.6)]
        // Long after a tap.
        pass.tap(at: 20)
        allowed.append(pass.use(at: 60))
        #expect(allowed == [false, true, false, false])
    }

    // MARK: Where it goes

    @Test
    func thePageFillsItsCardBelowTheBarAtAnyZoom() throws {
        let card = link(Rect(x: 100, y: 50, width: 480, height: 360))
        for (origin, zoom) in [(Point.zero, 1.0), (Point(x: 60, y: 20), 2), (Point(x: -30, y: -10), 0.5)] {
            let viewport = Viewport(origin: origin, zoom: zoom)
            let place = WebPlacement(of: card, viewport: viewport, bar: bar, width: 1_200, height: 900)
            let page = try #require(place.page)
            let strip = try #require(place.bar)
            let corner = viewport.toView(Point(x: 100, y: 50))
            #expect(strip == Rect(x: corner.x, y: corner.y, width: 480 * zoom, height: 40))
            #expect(page == Rect(x: corner.x, y: corner.y + 40, width: 480 * zoom, height: 360 * zoom - 40))
            #expect(place.magnification == zoom, "the page is not laid out again")
        }
    }

    @Test
    func theBarStaysInReachWhileTheCardIsInSight() throws {
        func place(_ viewport: Viewport) -> WebPlacement {
            WebPlacement(
                of: link(Rect(x: 0, y: 0, width: 480, height: 360)), viewport: viewport, bar: bar, width: 800,
                height: 600)
        }
        let above = try #require(place(Viewport(origin: Point(x: 300, y: 200))).bar)
        #expect(above == Rect(x: 0, y: 0, width: 480, height: 40))
        #expect(place(Viewport(origin: Point(x: 481, y: 0))).bar == nil)
        let small = place(Viewport(zoom: 0.1))
        #expect(small.page == nil && small.bar?.width == 200, "too small to read, but it can still be closed")
        #expect(place(Viewport(origin: Point(x: 100, y: 100), zoom: 8)).page != nil)
        let huge = WebPlacement(
            of: link(Rect(x: 0, y: 0, width: 2_000, height: 1_000)), viewport: Viewport(zoom: 8), bar: bar,
            width: 800, height: 600)
        #expect(huge.page == nil && huge.bar?.width == 800)
    }

    @Test
    func aSmallCardIsEnlargedOnceAndUndone() throws {
        let small = link(Rect(x: 10, y: 20, width: 280, height: 64))
        let editor = Editor(board: Board(title: "t", items: [small]))
        editor.makeRoomForPage(on: small.id)
        let frame = try #require(editor.item(small.id)?.frame)
        #expect(frame == Rect(x: 10, y: 20, width: Editor.pageWidth, height: Editor.pageHeight))
        editor.makeRoomForPage(on: small.id)
        editor.undo()
        #expect(editor.item(small.id) == small && !editor.canUndo)

        var locked = small
        locked.locked = true
        let other = Editor(board: Board(title: "t", items: [locked]))
        other.makeRoomForPage(on: small.id)
        #expect(other.item(small.id) == locked)
    }

    // MARK: When it may stay

    @Test
    func aPageStaysOnlyWhileItsCardIsInSightAndPointsThere() {
        let card = link(Rect(x: 0, y: 0, width: 480, height: 360))
        var board = Board(title: "t", items: [card])
        let address = "https://example.com/a"
        #expect(board.canShowPage(address, on: card.id))
        #expect(!board.canShowPage("https://example.com/b", on: card.id))
        #expect(!board.canShowPage(address, on: UUID()))
        #expect(!board.canPlay(card.id), "a link is nothing to play")
        board.scenes = [BoardScene(name: "s", rect: Rect(x: 2_000, y: 0, width: 100, height: 100))]
        #expect(!board.canShowPage(address, on: card.id, presenting: 0))
        let layer = Layer(name: "l", hidden: true)
        board.layers = [layer]
        board.items[0].meta.layer = layer.id
        #expect(!board.canShowPage(address, on: card.id))
    }

    @Test
    func touchesGoToWhateverIsInFront() {
        let card = link(Rect(x: 0, y: 0, width: 480, height: 360))
        let note = Item(content: .sticky(Sticky(frame: Rect(x: 100, y: 100, width: 80, height: 80))))
        let controller = CanvasController(editor: Editor(board: Board(title: "t", items: [card, note])))
        func isForPage(_ x: Double, _ y: Double, presenting: Bool = false) -> Bool {
            controller.isForPage(Point(x: x, y: y), on: card.id, presenting: presenting)
        }
        #expect(isForPage(300, 200))
        #expect(!isForPage(140, 140), "the note is in front")
        controller.editor.select(card.id)
        #expect(!isForPage(480, 360), "a handle resizes the card")
        controller.tool = .pen
        #expect(!isForPage(300, 200), "a pen draws over the page")
        controller.tool = .laser
        #expect(isForPage(300, 200, presenting: true))
    }
}
