#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.serialized)
    struct EndToEndTests {
        @Test
        func drawnInkIsStillThereAfterRelaunch() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }

            let first = try Harness(root: root)
            await first.model.newBoard()
            _ = try await first.canvas()
            let controller = try #require(first.model.controller)
            controller.editor.setShowsGrid(false)
            controller.tool = .pen
            controller.inkWidth = 12
            try await first.drag((0...20).map { (100 + Double($0) * 10, 200) }, clicks: 1)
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
            try await app.drag([(100, 100), (220, 180)], clicks: 1)
            controller.tool = .sticky
            try await app.drag([(400, 100), (560, 260)], clicks: 1)
            editor.setText("Ship it", of: try #require(controller.editingItem))
            controller.editingItem = nil
            controller.tool = .connector(arrow: true)
            try await app.drag([(160, 140), (480, 180)], clicks: 1)
            #expect(editor.board.items.count == 3)
            #expect(try await app.canvas().accessibilityValue() as? String == "3 items: Ship it")

            guard case .connector(let before) = editor.board.items[2].content else {
                Issue.record("expected a connector")
                return
            }
            #expect(before.start.item == editor.board.items[0].id && before.end.item == editor.board.items[1].id)

            editor.selection = []
            try await app.drag([(130, 130), (130, 430)], clicks: 1)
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
            let pdf = try await exported(app.model, .pdf, of: .board)
            let provider = try #require(CGDataProvider(data: pdf as CFData))
            #expect(CGPDFDocument(provider)?.numberOfPages == 2)
            #expect(try await exported(app.model, .png, of: .board).starts(with: [0x89, 0x50, 0x4E, 0x47]))

            // An exported PDF comes back onto a board as one picture per page, once its pages are chosen.
            await app.model.insertFile(pdf)
            let asked = try #require(app.model.pdfs.waiting.first)
            await app.model.add([1, 2], .grid, of: asked)
            let pages = controller.editor.selectedItems.map(\.content)
            #expect(pages.count == 2 && pages.allSatisfy { if case .picture = $0 { true } else { false } })
            #expect(app.model.error == nil)
            await app.close()
        }

        @Test func keysScrollingAndOnScreenOverlays() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            let view = try await app.canvas()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            editor.setShowsGrid(false)
            editor.insert(.shape(Shape(kind: .rectangle, frame: Rect(x: 100, y: 100, width: 80, height: 80))))
            editor.insert(
                .shape(Shape(kind: .rectangle, frame: Rect(x: 300, y: 300, width: 80, height: 80))), select: false)

            // Handles are drawn at the corners of the selection.
            #expect(try await app.pixel(100, 100).brightnessComponent > 0.9)
            // Dragging in line with the other shape shows an orange guide across the canvas.
            try await app.mouse(.leftMouseDown, 140, 140)
            try await app.mouse(.leftMouseDragged, 340, 142)
            let guide = try await app.pixel(300, 600)
            #expect(guide.redComponent > 0.9 && guide.blueComponent < 0.75, "a one point line, blended with white")
            try await app.mouse(.leftMouseUp, 340, 142)
            // Dragging over empty canvas tints the marquee.
            editor.selection = []
            try await app.mouse(.leftMouseDown, 600, 500)
            try await app.mouse(.leftMouseDragged, 700, 600)
            #expect(try await app.pixel(650, 550).redComponent < 0.97)
            try await app.mouse(.leftMouseUp, 700, 600)

            editor.select(editor.board.items[0].id)
            let start = editor.board.items[0].frame
            try await app.press(.rightArrow, shift: true)
            try await app.press(.leftArrow, shift: false)
            try await app.press(.downArrow, shift: true)
            try await app.press(.upArrow, shift: false)
            #expect(editor.board.items[0].frame == start.offsetBy(Point(x: 9, y: 9)))
            try await app.press(.delete, shift: false)
            #expect(editor.board.items.count == 1)

            let scroll = try #require(
                CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: 40, wheel2: 20, wheel3: 0))
            view.scrollWheel(with: try #require(NSEvent(cgEvent: scroll)))
            #expect(controller.viewport.origin != .zero)
            scroll.flags = .maskCommand
            view.scrollWheel(with: try #require(NSEvent(cgEvent: scroll)))
            #expect(controller.viewport.zoom != 1)
            await app.close()
        }
    }
#endif
