#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// Setting the scale of a picture as somebody at a Mac does.
    @MainActor @Suite(.oneWindow, .serialized)
    final class PictureScaleWindowTests {
        private let root = temporaryRoot()

        deinit { try? FileManager.default.removeItem(at: root) }

        /// A plan 80 pixels wide and 40 high.
        private func plan() throws -> Data {
            let bitmap = try #require(
                NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: 80, pixelsHigh: 40, bitsPerSample: 8, samplesPerPixel: 4,
                    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            return try #require(bitmap.representation(using: .png, properties: [:]))
        }

        private func scale(_ editor: Editor, _ id: UUID) -> PictureScale? {
            guard case .picture(let picture) = editor.item(id)?.content else { return nil }
            return picture.scale
        }

        /// The mouse for the points, the keyboard for the distance.
        @Test func twoPointsAndADistanceSetTheScale() async throws {
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            await app.model.insertFile(try plan())
            let id = try #require(editor.selection.first)
            controller.viewport = Viewport()
            // Stretched to a square, which its pixels say it is not.
            editor.resize(to: Rect(x: 300, y: 200, width: 400, height: 400))
            app.model.setScaleOfPicture()
            let points = try #require(controller.scalePoints)
            #expect(points.first == Point(x: 400, y: 400) && points.second == Point(x: 600, y: 400))
            try await app.drag([(400, 400), (350, 450), (300, 400)], clicks: 1)
            try await app.drag([(600, 400), (650, 450), (700, 400)], clicks: 1)
            #expect(try await app.pixel(500, 400).blueComponent > 0.8, "a line joins the points")
            try await app.until("the bar is there") {
                app.window.contentView.flatMap { Control(node: $0).find("scaleDistance") } != nil
            }
            let content = try #require(app.window.contentView)
            func control(_ name: String) throws -> Control { try #require(Control(node: content).find(name)) }
            #expect(try !control("scaleDone").isEnabled, "nothing is typed yet")
            let field = try #require(try control("scaleDistance").field(in: content))
            app.window.makeFirstResponder(field)
            try Keyboard(window: app.window).type("8 km")
            try await app.until("it can be done") { (try? control("scaleDone").isEnabled) == true }
            #expect(try control("scaleUnit").value == "kilometers")
            try control("scaleDone").press()
            try await app.until("the bar has gone") { controller.scaling == nil }
            let made = try #require(scale(editor, id))
            #expect(abs(made.width - 8_000) < 0.001 && abs(made.height - 4_000) < 0.001 && made.unit == .kilometers)
            #expect(editor.selection == [id])
            editor.undo()
            #expect(scale(editor, id) == nil && editor.item(id) != nil)
            await app.close()
        }

        @Test func theBarFollowsTheScaleThatIsThereUntilItIsCancelled() async throws {
            let screen = try await Screen { PictureScaleBar(model: $0, controller: $1) }
            let controller = try #require(screen.model.controller)
            #expect(!screen.shows("scaleStatus"))
            let id = screen.editor.insert(
                .picture(Picture(frame: Rect(x: 0, y: 0, width: 400, height: 200), asset: "a")))
            screen.editor.setPictureScale(PictureScale(width: 40, height: 20, unit: .meters), of: id)
            let before = screen.editor.board
            controller.beginScaling(proportions: 2)
            try await screen.expect("scaleDistance", shows: "20")
            controller.moveScalePoint(.first, by: Point(x: 100, y: 0))
            try await screen.expect("scaleDistance", shows: "10")
            try await screen.control("scaleDone").press()
            #expect(controller.scaling == nil && screen.editor.board == before, "nothing new was said")
            controller.beginScaling(proportions: 2)
            try await screen.control("scaleCancel").press()
            #expect(controller.scaling == nil && screen.editor.board == before && screen.editor.selection == [id])
            await screen.close()
        }

        @Test func theCommandsAreFoundAndWorkOnASelectedPicture() async throws {
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            let editor = controller.editor
            let board = BoardContext(
                model: model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
            func command(_ title: String) throws -> MenuCommand {
                try #require(FoundCommand.all(board).first { $0.title == title }).command
            }
            #expect(try !command("Set Scale of Picture…").isEnabled && !command("Remove Scale").isEnabled)
            await model.insertFile(try plan())
            let id = try #require(editor.selection.first)
            for word in ["map", "floor plan", "distance", "measure", "calibrate", "blueprint", "ruler"] {
                let found = FoundCommand.matching(word, on: board).prefix(7)
                #expect(found.contains { $0.title == "Set Scale of Picture…" }, "\(word)")
            }
            try command("Set Scale of Picture…").run()
            #expect(controller.scaling?.item == id)
            controller.finishScaling(meters: 12, unit: .meters)
            #expect(try command("Scale Bar: None").state?.value == true)
            try command("Scale Bar: Bottom Left").run()
            #expect(scale(editor, id)?.bar == .bottomLeft)
            #expect(try command("Scale Bar: Bottom Left").state?.value == true)
            // A quarter turn of the pixels turns what they stand for.
            let old = try #require(scale(editor, id))
            await model.apply(.rotate, to: id)
            let turned = try #require(scale(editor, id))
            #expect(turned == PictureScale(width: old.height, height: old.width, unit: .meters, bar: .bottomLeft))
            try command("Remove Scale").run()
            #expect(scale(editor, id) == nil)
            await model.close()
        }

        @Test func aLengthInMilesIsTypedForALineOnAMap() async throws {
            let screen = try await Screen { _, controller in LineSize(controller: controller) }
            let editor = screen.editor
            let id = editor.insert(.picture(Picture(frame: Rect(x: 0, y: 0, width: 400, height: 200), asset: "a")))
            editor.setPictureScale(PictureScale(width: 4_000, height: 2_000, unit: .kilometers), of: id)
            editor.insert(
                .connector(
                    Connector(start: .init(point: Point(x: 50, y: 50)), end: .init(point: Point(x: 150, y: 50)))))
            try await screen.expect("size-Length", shows: "1 km")
            await screen.close()
        }
    }

    private struct LineSize: View {
        let controller: CanvasController

        var body: some View {
            Form { SizeSection(editor: controller.editor, items: controller.editor.selectedItems) }
        }
    }

    private extension Control {
        /// The field on screen where this is.
        @MainActor
        func field(in view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable, let window = field.window,
                window.convertToScreen(field.convert(field.bounds, to: nil)).intersects(frame)
            {
                return field
            }
            return view.subviews.lazy.compactMap(field).first
        }
    }
#endif
