#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing
    import WebKit

    @testable import AnyColourUI

    /// A board with one link card, off the network: what would be fetched is only noted down.
    @MainActor
    private final class Fixture {
        let model: AppModel
        let editor: Editor
        let card: UUID
        private(set) var fetched: [URL] = []
        private(set) var browsed: [URL] = []
        private let root = temporaryRoot()

        init(_ address: String = "https://example.com/page") async throws {
            model = try AppModel(root: root)
            await model.newBoard()
            editor = try #require(model.editor)
            let frame = Rect(x: 0, y: 0, width: 280, height: 64)
            card = editor.insert(.link(LinkCard(frame: frame, url: address, title: "Example")))
            model.web.load = { [weak self] _, url in self?.fetched.append(url) }
            model.web.openInBrowser = { [weak self] url in self?.browsed.append(url) }
        }

        /// Lets changes made so far reach whoever is watching the board.
        func settle() async { for _ in 0..<20 { await Task.yield() } }

        func finish() async {
            await model.close()
            try? FileManager.default.removeItem(at: root)
        }
    }

    @MainActor
    private func holder(in view: NSView) -> WebPageHolder? {
        (view as? WebPageHolder) ?? view.subviews.lazy.compactMap(holder).first
    }

    @MainActor
    @Suite(.oneWindow, .serialized)
    struct WebVisitTests {
        @Test
        func nothingLoadsUntilAskedEachTimeTheBoardOpens() async throws {
            let app = try await Fixture()
            app.editor.select(app.card)
            await app.settle()
            #expect(app.fetched.isEmpty && app.model.web.visit == nil)
            #expect(app.model.selectedLink == app.card)
            app.model.showWebPage(on: app.card)
            #expect(app.fetched.map(\.absoluteString) == ["https://example.com/page"])
            #expect(app.editor.item(app.card)?.frame.height ?? 0 >= 360, "there is room to read it")
            let view = try #require(app.model.web.visit?.view)

            let id = app.editor.board.id
            await app.model.close()
            #expect(app.model.web.visit == nil && view.navigationDelegate == nil)
            await app.model.open(id)
            await app.settle()
            #expect(app.model.web.visit == nil && app.fetched.count == 1)
            await app.finish()
        }

        @Test
        func thePageIsKeptApart() async throws {
            let app = try await Fixture()
            app.model.showWebPage(on: app.card)
            let settings = try #require(app.model.web.visit?.view.configuration)
            #expect(!settings.websiteDataStore.isPersistent)
            #expect(settings.userContentController.userScripts.isEmpty)
            #expect(!settings.preferences.javaScriptCanOpenWindowsAutomatically)
            #expect(settings.mediaTypesRequiringUserActionForPlayback == .all)
            await app.finish()
        }

        @Test
        func addressesOffTheWebAreRefused() async throws {
            for address in ["file:///etc/passwd", "javascript:alert(1)", "ftp://example.com/a", "localhost", ""] {
                let app = try await Fixture(address)
                app.model.showWebPage(on: app.card)
                #expect(app.model.web.visit == nil && app.fetched.isEmpty && app.model.error != nil, "\(address)")
                await app.finish()
            }
        }

        @Test
        func onlyOnePageIsLive() async throws {
            let app = try await Fixture()
            let other = app.editor.insert(
                .link(LinkCard(frame: Rect(x: 900, y: 0, width: 600, height: 400), url: "example.org", title: "b")))
            app.model.showWebPage(on: app.card)
            app.model.showWebPage(on: other)
            #expect(app.model.web.visit?.item == other)
            #expect(app.fetched.last?.absoluteString == "https://example.org")
            await app.finish()
        }

        /// Shows a page written here in place of the one the card points at.
        private func visit(_ page: String, _ app: Fixture) async throws -> WebVisit {
            app.model.web.load = { view, url in view.loadHTMLString(page, baseURL: url) }
            app.model.showWebPage(on: app.card)
            let visit = try #require(app.model.web.visit)
            try await eventually("the page is there") {
                !visit.view.isLoading && !visit.isLoading && visit.view.url != nil
            }
            return visit
        }

        @Test
        func aPageCannotLeaveTheWeb() async throws {
            let app = try await Fixture()
            let framed = """
                <title>here</title><script>onmessage = () => { document.title = "let in" }</script>
                <iframe src="data:text/html,<script>parent.postMessage(1, '*')</script>"></iframe>
                """
            var shown = try await visit(framed, app)
            #expect(try await shown.view.evaluateJavaScript("document.title") as? String == "here")
            shown = try await visit("<title>here</title><script>location.href = 'anycolour://new'</script>", app)
            #expect(shown.view.url?.host() == "example.com" && shown.host == "example.com" && shown.problem == nil)
            await app.finish()
        }

        @Test
        func aWindowOpensInTheBrowserOnlyAfterATap() async throws {
            let app = try await Fixture()
            let shown = try await visit(
                """
                <a id="a" target="_blank" href="https://example.org/ad">x</a>
                <script>window.open("https://example.org/pop"); document.getElementById("a").click()</script>
                """, app)
            #expect(app.browsed.isEmpty, "a page may not open windows by itself")
            // Scripts run from here have the standing of a tap as far as WebKit is concerned.
            func openWindow() async throws {
                _ = try await shown.view.evaluateJavaScript("window.open('https://example.org/more'); 1")
            }
            try await openWindow()
            #expect(app.browsed.isEmpty, "nobody has touched the page")
            shown.tapped()
            try await openWindow()
            try await openWindow()
            #expect(app.browsed.map(\.absoluteString) == ["https://example.org/more"], "one for each tap")
            await app.finish()
        }

        @Test
        func aPageThatFailsSaysSoAndCanBeTriedAgain() async throws {
            let app = try await Fixture()
            app.model.showWebPage(on: app.card)
            let visit = try #require(app.model.web.visit)
            visit.webView(visit.view, didFailProvisionalNavigation: nil, withError: URLError(.cancelled))
            #expect(visit.problem == nil, "stopping is not failing")
            visit.webView(visit.view, didFailProvisionalNavigation: nil, withError: URLError(.notConnectedToInternet))
            #expect(visit.problem != nil && !visit.isLoading)
            visit.reload()
            #expect(app.fetched.count == 2)
            await app.finish()
        }

        // MARK: Stopping

        @Test
        func itClosesWhenItsCardGoesAndNotOtherwise() async throws {
            let leaving: [@MainActor (Fixture) -> Void] = [
                { app in
                    app.editor.selection = [app.card]
                    app.editor.delete()
                },
                { app in
                    let layer = Layer(name: "l", hidden: true)
                    app.editor.change { board in
                        board.layers = [layer]
                        board.items[0].meta.layer = layer.id
                    }
                },
                { app in
                    app.editor.update(app.card) { content in
                        guard case .link(var link) = content else { return }
                        link.url = "https://example.net"
                        content = .link(link)
                    }
                },
                { app in
                    app.editor.addScene(named: "away", rect: Rect(x: 5_000, y: 0, width: 100, height: 100))
                    app.model.present(0)
                },
            ]
            for (i, leave) in leaving.enumerated() {
                let app = try await Fixture()
                app.model.showWebPage(on: app.card)
                app.editor.selection = [app.card]
                app.editor.move(by: Point(x: 40, y: 0))
                app.editor.setText("Renamed", of: app.card)
                await app.settle()
                #expect(app.model.web.visit != nil, "\(i): moving and renaming keep it")
                leave(app)
                await app.settle()
                #expect(app.model.web.visit == nil, "\(i)")
                await app.finish()
            }
        }

        @Test
        func exportsShowTheCard() async throws {
            let app = try await Fixture()
            app.model.showWebPage(on: app.card)
            let live = try await exported(app.model, .png, of: .board)
            app.model.closeWebPage()
            #expect(try await exported(app.model, .png, of: .board) == live)
            await app.finish()
        }

        // MARK: On screen

        @Test
        func thePageFollowsItsCardAndLeavesTheRestToTheBoard() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let harness = try Harness(root: root)
            harness.model.web.load = { _, _ in }
            await harness.model.newBoard()
            let canvas = try await harness.canvas()
            let controller = try #require(harness.model.controller)
            controller.viewport = Viewport()
            let editor = controller.editor
            let card = editor.insert(
                .link(
                    LinkCard(
                        frame: Rect(x: 100, y: 100, width: 480, height: 360), url: "https://example.com", title: "x")))
            editor.selection = []
            harness.model.showWebPage(on: card)
            let content = try #require(harness.window.contentView)
            try await harness.until("the page is on its card") { holder(in: content)?.window != nil }
            let page = try #require(holder(in: content))
            let bar = WebPageBar.size.height

            func isPlaced() -> Bool {
                let frame = page.convert(page.bounds, to: canvas)
                let (corner, zoom) = (controller.viewport.toView(Point(x: 100, y: 100)), controller.viewport.zoom)
                return abs(frame.minX - corner.x) < 1 && abs(frame.minY - corner.y - bar) < 1
                    && abs(frame.width - 480 * zoom) < 1 && abs(frame.height - 360 * zoom + bar) < 1
            }
            try await harness.until("the page fills its card") { isPlaced() }
            controller.viewport = Viewport(origin: Point(x: 40, y: 30), zoom: 0.75)
            try await harness.until("the page has moved with the board") { isPlaced() }
            #expect(harness.model.web.visit?.view.pageZoom == 0.75)

            let note = editor.insert(
                .sticky(Sticky(frame: Rect(x: 150, y: 250, width: 80, height: 80))), select: false)
            func click(_ x: Double, _ y: Double) async throws {
                let spot = controller.viewport.toView(Point(x: x, y: y))
                try await harness.mouse(.leftMouseDown, spot.x, spot.y)
                try await harness.mouse(.leftMouseUp, spot.x, spot.y)
            }
            try await click(190, 290)
            #expect(editor.selection == [note], "what is in front of the page can be picked")
            editor.selection = []
            try await click(450, 300)
            #expect(editor.selection.isEmpty, "the page took the click")
            controller.tool = .pen
            try await harness.drag([(200, 200), (260, 230), (300, 240)], clicks: 1)
            #expect(editor.board.items.contains { if case .ink = $0.content { true } else { false } })
            harness.model.closeWebPage()
            try await harness.until("the card shows again") { holder(in: content) == nil }
            await harness.close()
        }

        @Test
        func theBarReloadsOpensTheBrowserAndCloses() async throws {
            var browsed: [URL] = []
            var fetched = 0
            let screen = try await Screen { model, controller in
                // A window shrinks around a view that shows nothing at first.
                WebPageLayer(model: model, controller: controller).frame(width: 320, height: 600)
            }
            screen.model.web.load = { _, _ in fetched += 1 }
            screen.model.web.openInBrowser = { browsed.append($0) }
            screen.model.controller?.viewport = Viewport()
            let card = screen.editor.insert(
                .link(
                    LinkCard(frame: Rect(x: 0, y: 0, width: 300, height: 400), url: "example.com/a", title: "x")))
            screen.model.showWebPage(on: card)
            try await screen.control("webReload").press()
            try await screen.control("webBrowser").press()
            #expect(fetched == 2 && browsed.map(\.absoluteString) == ["https://example.com/a"])
            try await screen.control("webClose").press()
            #expect(screen.model.web.visit == nil)
            await screen.close()
        }
    }
#endif
