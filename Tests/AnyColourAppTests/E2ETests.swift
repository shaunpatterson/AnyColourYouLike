#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// The whole app in a real window, driven with real mouse and key events.
    @MainActor
    private final class Harness {
        let model: AppModel
        let window: NSWindow

        init(root: URL) throws {
            _ = NSApplication.shared
            model = try AppModel(root: root)
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1_200, height: 800), styleMask: [.titled],
                backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: RootView(model: model))
            window.makeKeyAndOrderFront(nil)
        }

        func canvas() async throws -> CanvasNSView {
            func find(_ view: NSView) -> CanvasNSView? {
                (view as? CanvasNSView) ?? view.subviews.lazy.compactMap(find).first
            }
            try await until("the canvas is on screen") {
                window.contentView.flatMap(find).map { $0.bounds.width > 200 } ?? false
            }
            return try #require(window.contentView.flatMap(find))
        }

        func until(_ what: String, _ condition: () -> Bool) async throws {
            let deadline = ContinuousClock.now + .seconds(5)
            while !condition() {
                try #require(ContinuousClock.now < deadline, "timed out waiting until \(what)")
                // Not a fixed wait: SwiftUI has no "view appeared" callback, so poll, with a deadline.
                // nosemgrep: acyl-test-no-sleep
                try await Task.sleep(for: .milliseconds(5))
            }
        }

        /// Presses at the first point, drags through the rest and releases. Canvas coordinates.
        func drag(_ points: [(Double, Double)], clicks: Int = 1) async throws {
            let view = try await canvas()
            func send(_ type: NSEvent.EventType, _ p: (Double, Double)) throws {
                let location = view.convert(NSPoint(x: p.0, y: p.1), to: nil)
                let event = try #require(
                    NSEvent.mouseEvent(
                        with: type, location: location, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: clicks, pressure: 1))
                window.sendEvent(event)
            }
            try send(.leftMouseDown, points[0])
            for p in points.dropFirst() { try send(.leftMouseDragged, p) }
            try send(.leftMouseUp, points[points.count - 1])
        }

        /// Colour of the canvas as drawn on screen.
        func pixel(_ x: Double, _ y: Double) async throws -> NSColor {
            let view = try await canvas()
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let scale = Double(bitmap.pixelsWide) / view.bounds.width
            return try #require(bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB))
        }

        func close() async {
            await model.close()
            window.close()
        }
    }

    private func temporaryRoot() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "e2e-\(UUID().uuidString)")
    }

    @MainActor @Suite(.serialized)
    struct EndToEndTests {
        @Test func drawnInkIsStillThereAfterRelaunch() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }

            let first = try Harness(root: root)
            await first.model.newBoard()
            _ = try await first.canvas()
            let controller = try #require(first.model.controller)
            controller.editor.setShowsGrid(false)
            controller.tool = .pen
            controller.inkWidth = 12
            try await first.drag((0...20).map { (100 + Double($0) * 10, 200) })
            #expect(try await first.pixel(200, 200).brightnessComponent < 0.3, "ink is visible while open")
            await first.close()

            let second = try Harness(root: root)
            await second.model.refresh()
            try await second.until("the library lists the board") { second.model.boards.count == 1 }
            await second.model.open(second.model.boards[0].id)
            let reopened = try #require(second.model.controller)
            guard case .ink(let strokes) = try #require(reopened.editor.board.items.first).content else {
                Issue.record("expected ink")
                return
            }
            #expect(strokes.count == 1 && strokes[0].points.count > 10)
            // The reopened board is scrolled to its content; find the ink where the viewport puts it.
            let middle = reopened.viewport.toView(Point(x: strokes[0].bounds.midX, y: strokes[0].bounds.midY))
            #expect(try await second.pixel(middle.x, middle.y).brightnessComponent < 0.3, "ink is drawn again")
            await second.close()
        }

        @Test func buildingADiagramPersistsAndTheArrowFollows() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            controller.snapsToItems = false

            controller.tool = .shape(.rectangle)
            try await app.drag([(100, 100), (220, 180)])
            controller.tool = .sticky
            try await app.drag([(400, 100), (560, 260)])
            editor.setText("Ship it", of: try #require(controller.editingItem))
            controller.editingItem = nil
            controller.tool = .connector(arrow: true)
            try await app.drag([(160, 140), (480, 180)])
            #expect(editor.board.items.count == 3)
            #expect(try await app.canvas().accessibilityValue() as? String == "3 items: Ship it")

            guard case .connector(let before) = editor.board.items[2].content else {
                Issue.record("expected a connector")
                return
            }
            #expect(before.start.item == editor.board.items[0].id && before.end.item == editor.board.items[1].id)

            editor.selection = []
            try await app.drag([(130, 130), (130, 430)])
            guard case .connector(let after) = editor.board.items[2].content else { return }
            #expect(editor.board.items[0].frame == Rect(x: 100, y: 400, width: 120, height: 80))
            #expect(after.start.point.y > before.start.point.y + 200, "the arrow moved with its shape")
            #expect(try await app.pixel(115, 415).blueComponent > 0.8, "shape drawn at its new place")

            editor.undo()
            #expect(editor.board.items[0].frame.y == 100, "one drag is one undo step")
            editor.redo()

            let expected = editor.board
            await app.close()
            let relaunched = try AppModel(root: root)
            await relaunched.open(expected.id)
            #expect(relaunched.editor?.board == expected)
        }

        @Test func doubleClickAddsTextAndScenesExportAsPages() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)

            try await app.drag([(300, 300)], clicks: 2)
            let text = try #require(controller.editingItem)
            controller.editor.setText("Hello", of: text)
            controller.editingItem = nil
            #expect(controller.editor.item(text)?.text == "Hello")

            let visible = try #require(app.model.visibleRect)
            controller.editor.addScene(named: "One", rect: visible)
            controller.editor.addScene(named: "Two", rect: visible)
            let pdf = try #require(app.model.exportPDF())
            let provider = try #require(CGDataProvider(data: pdf as CFData))
            #expect(CGPDFDocument(provider)?.numberOfPages == 2)
            #expect(app.model.exportPNG()?.starts(with: [0x89, 0x50, 0x4E, 0x47]) == true)

            // An exported PDF comes back onto a board as one picture per page.
            await app.model.insertFile(pdf)
            #expect(app.model.images.count == 1 || app.model.images.count == 2)
            #expect(app.model.error == nil)
            await app.close()
        }

        @Test func libraryOrganisesDeletesAndRestoresBoards() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)

            await model.newBoard()
            let id = try #require(model.editor?.board.id)
            await model.rename(id, to: "Roadmap")
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "pelican")))
            await model.flush()

            await model.createFolder(named: "Work")
            await model.move(id, to: try #require(model.folders.first).id)
            await model.setFavorite(id, true)
            await model.duplicate(id)
            #expect(Set(model.boards.map(\.title)) == ["Roadmap", "Roadmap copy"])

            model.query = "pelican"
            await model.refresh()
            #expect(model.boards.count == 2, "text on boards is searchable")
            model.query = ""

            await model.delete(id)
            #expect(model.boards.map(\.title) == ["Roadmap copy"])
            model.filter = .recentlyDeleted
            await model.refresh()
            #expect(model.boards.map(\.title) == ["Roadmap"])
            await model.restore(id)
            model.filter = .favorites
            await model.refresh()
            #expect(model.boards.map(\.title) == ["Roadmap"])
            #expect(model.error == nil)
        }

        @Test func insertingFoldersAndErrorsBehave() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            #expect(model.exportPDF() == nil && model.visibleRect == nil)
            await model.newBoard()
            #expect(model.exportPNG() == nil)
            #expect(model.error == "Nothing to export.")
            model.error = nil

            model.insertTable()
            model.insertLink("example.com/page")
            #expect(model.editor?.board.items.map(\.text) == ["", "example.com https://example.com/page"])
            model.insertLink("http://")
            #expect(model.error == "That is not a web address.")
            model.error = nil
            await model.insertFile(Data("not a picture".utf8))
            #expect(model.error == "That file is not an image or PDF.")

            let before = model.controller?.viewport.zoom ?? 0
            model.zoom(by: 2)
            #expect(model.controller?.viewport.zoom == before * 2)
            model.zoomToFit()
            let shown = try #require(model.visibleRect)
            #expect(model.editor?.board.items.allSatisfy { shown.contains($0.frame.center) } == true)

            // Pictures, settings and order survive closing and reopening.
            await model.insertFile(try #require(model.exportPNG()))
            let board = try #require(model.editor?.board)
            await model.close()
            model.sort = .title
            await model.open(board.id)
            #expect(model.editor?.board == board && model.images.count == 1)

            await model.createFolder(named: "A")
            let folder = try #require(model.folders.first)
            await model.renameFolder(folder.id, to: "B")
            model.filter = .folder(folder.id)
            await model.createFolder(named: "inner")
            await model.newBoard()
            await model.refresh()
            #expect(model.boards.count == 1 && model.folders.contains { $0.parent == folder.id && $0.name == "inner" })
            await model.deleteFolder(folder.id)
            #expect(model.filter == .all)

            let id = try #require(model.editor?.board.id)
            await model.delete(id)
            #expect(model.editor == nil)
            await model.deletePermanently(id)
            model.filter = .recentlyDeleted
            await model.refresh()
            #expect(model.boards.isEmpty)
            await model.rename(board.id, to: "Closed rename")
            model.filter = .all
            await model.refresh()
            #expect(model.boards.map(\.title) == ["Closed rename"])
        }
    }
#endif
