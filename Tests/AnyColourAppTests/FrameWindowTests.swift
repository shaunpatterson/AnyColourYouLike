#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    final class FrameWindowTests {
        private let root = temporaryRoot()

        deinit { try? FileManager.default.removeItem(at: root) }

        /// The app with a plain board open.
        private func window() async throws -> Harness {
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            app.model.editor?.setShowsGrid(false)
            return app
        }

        private func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
            Rect(x: x, y: y, width: width, height: height)
        }

        private func inspector() async throws -> Screen {
            try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
        }

        @Test func drawingAFrameAroundANoteAndDraggingItByItsTitle() async throws {
            let app = try await window()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            controller.viewport = Viewport()
            controller.snapsToItems = false
            let note = editor.insert(.sticky(Sticky(frame: box(250, 250, 100, 100), color: .red)))
            controller.tool = .frame
            try await app.drag([(200, 200), (400, 300), (600, 400)], clicks: 1)
            let frame = try #require(editor.selectedItems.first)
            #expect(frame.frame == box(200, 200, 400, 200) && editor.item(note)?.meta.container == frame.id)
            // The note is still in front.
            #expect(try await app.pixel(300, 300).greenComponent < 0.6)

            editor.selection = []
            try await app.drag([(220, 186), (300, 236), (320, 286)], clicks: 1)
            #expect(editor.item(frame.id)?.frame == box(300, 300, 400, 200))
            #expect(try await app.pixel(400, 400).greenComponent < 0.6)
            #expect(try await app.pixel(270, 270).greenComponent > 0.9, "nothing is left where it was")
            // A press on the space inside starts a selection box.
            editor.selection = []
            try await app.drag([(600, 480), (500, 440), (360, 360)], clicks: 1)
            #expect(editor.selection == [note])
            await app.close()
        }

        @Test func theFrameUnderADraggedNoteIsOutlined() async throws {
            let app = try await window()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            controller.viewport = Viewport()
            controller.snapsToItems = false
            let frame = editor.addFrame(box(200, 200, 400, 200))
            let note = editor.insert(.sticky(Sticky(frame: box(700, 300, 60, 60))))
            editor.selection = []
            func blueness() async throws -> Double {
                let color = try await app.pixel(200, 300)
                return color.blueComponent - color.redComponent
            }
            let before = try await blueness()
            try await app.mouse(.leftMouseDown, 730, 330)
            try await app.mouse(.leftMouseDragged, 660, 330)
            #expect(try await blueness() < before + 0.1)
            try await app.mouse(.leftMouseDragged, 400, 330)
            #expect(try await blueness() > before + 0.3)
            try await app.mouse(.leftMouseUp, 400, 330)
            #expect(try await blueness() < before + 0.1)
            #expect(editor.item(note)?.meta.container == frame)
            await app.close()
        }

        @Test func theTitleKeepsItsSizeOnScreenAndCanBeTypedOver() async throws {
            let app = try await window()
            let canvas = try await app.canvas()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            let frame = editor.addFrame(box(0, 0, 2_000, 1_000))
            editor.setText("MMMMMMMM", of: frame)
            editor.selection = []

            // Dark pixels above the frame, whose corner is always at 200, 200.
            func titleInk() throws -> Int {
                let bitmap = try #require(canvas.bitmapImageRepForCachingDisplay(in: canvas.bounds))
                canvas.cacheDisplay(in: canvas.bounds, to: bitmap)
                let scale = Double(bitmap.pixelsWide) / canvas.bounds.width
                var count = 0
                for y in stride(from: 170.0, to: 198, by: 1) {
                    for x in stride(from: 200.0, to: 360, by: 1) {
                        let color = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB)
                        if let color, color.redComponent < 0.6 { count += 1 }
                    }
                }
                return count
            }
            var amounts: [Int] = []
            for zoom in [0.1, 1, 4] {
                controller.viewport = Viewport(origin: Point(x: -200 / zoom, y: -200 / zoom), zoom: zoom)
                amounts.append(try titleInk())
            }
            #expect(amounts[1] > 300)
            #expect(abs(amounts[0] - amounts[1]) < amounts[1] / 4 && abs(amounts[2] - amounts[1]) < amounts[1] / 4)

            controller.viewport = Viewport(origin: Point(x: -200, y: -200), zoom: 1)
            try await app.drag([(220, 186)], clicks: 2)
            #expect(controller.editingItem == frame)
            #expect(try titleInk() < amounts[1] / 2, "hidden while it is being typed")
            await app.close()
        }

        @Test func aFrameIsZoomedToExportedAndMadeAScene() async throws {
            let screen = try await inspector()
            let editor = screen.editor
            let frame = editor.addFrame(box(1_000, 1_000, 400, 200))
            editor.insert(.sticky(Sticky(frame: box(1_020, 1_020, 60, 60), text: "held")))
            let picture = Exporter.decode(try await exported(screen.model, .png, of: .frames))
            #expect(picture.map { [$0.width, $0.height] } == [800, 400])
            editor.selection = [frame]
            try await screen.control("zoomToFrame").press()
            let visible = try #require(screen.model.visibleRect)
            #expect(visible.contains(Point(x: 1_000, y: 980)) && visible.contains(Point(x: 1_400, y: 1_200)))
            #expect(visible.width < 1_000)
            editor.setText("Kick-off", of: frame)
            try await screen.control("addSceneFromFrame").press()
            #expect(editor.board.scenes.map(\.name) == ["Kick-off"])
            #expect(editor.board.scenes.first?.rect == box(1_000, 1_000, 400, 200))
            screen.model.present(0)
            #expect(screen.model.presenting == 0)
            // The selection's picture has the contents too, with the usual margin.
            editor.selection = [frame]
            #expect(Exporter.decode(try await exported(screen.model, .png, of: .selection))?.width == 896)
            #expect(await screen.model.export(.pdf, of: .frames) != nil)
            editor.selection = []
            #expect(
                await screen.model.export(.pdf, of: .frames) == nil && screen.model.error == "Select a frame first.")
            // Another device may send a frame with no size.
            editor.selection = [frame]
            editor.change { board in
                for i in board.items.indices where board.items[i].id == frame { board.items[i].frame.width = 0 }
            }
            #expect(
                await screen.model.export(.png, of: .frames) == nil
                    && screen.model.error == "The frame could not be exported.")
            await screen.close()
        }

        @Test func theInspectorTidiesFramesAndRemovesFrames() async throws {
            let screen = try await inspector()
            let editor = screen.editor
            let notes = [(0.0, 0.0), (300, 20), (10, 200)].map {
                editor.insert(.sticky(Sticky(frame: box($0.0, $0.1, 100, 100), color: $0.0 > 100 ? .red : .green)))
            }
            editor.selection = Set(notes)
            try await screen.control("tidyUp").press()
            #expect(notes.map { editor.item($0)?.frame.x } == [0, 120, 0])
            try await screen.control("stackByColor").press()
            #expect(notes.map { editor.item($0)?.frame.y } == [0, 0, 120])
            try await screen.control("frameSelection").press()
            let frame = try #require(editor.selectedItems.first)
            #expect(frame.isContainer && editor.item(notes[2])?.meta.container == frame.id)
            try await screen.expect("frameTitle", shows: "Frame 1")
            try await screen.control("removeFrame").press()
            #expect(editor.item(frame.id) == nil && editor.board.items.count == 3)
            await screen.close()
        }

        @Test func voiceOverMeetsAFrameAtItsTitle() {
            let editor = Editor(board: Board(title: ""))
            let frame = editor.addFrame(box(100, 100, 400, 300))
            editor.setText("Plans", of: frame)
            editor.insert(.sticky(Sticky(frame: box(150, 150, 50, 50), text: "one")))
            let controller = CanvasController(editor: editor)
            let elements = CanvasElement.list(controller, size: CGSize(width: 800, height: 600), words: [:])
            #expect(elements.map(\.label) == ["Frame, Plans", "Sticky note, one, in Plans"])
            #expect(elements[0].frame.maxY <= 100, "it does not lie over what is in it")
        }
    }
#endif
