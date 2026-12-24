#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.serialized)
    struct AudienceTests {
        private static let screen = CGSize(width: 320, height: 180)

        /// The audience's screen as four numbers a pixel.
        private func picture(_ model: AppModel, _ controller: CanvasController) throws -> [UInt8] {
            let audience = CanvasPainter.Audience(
                area: try #require(model.audienceArea), size: Self.screen, pixelScale: 1, dark: false)
            return try screenPicture(Self.screen, pixelScale: 1) { context in
                CanvasPainter().paint(controller, images: [:], for: audience, in: context)
            }
        }

        private func isRed(_ picture: [UInt8], _ x: Int, _ y: Int) -> Bool {
            let start = (y * Int(Self.screen.width) + x) * 4
            return picture[start] > 200 && picture[start + 1] < 90
        }

        private func withBoard(_ body: @MainActor (AppModel, CanvasController) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            model.viewSize = CGSize(width: 640, height: 360)
            let controller = try #require(model.controller)
            controller.viewport = Viewport()
            controller.editor.setShowsGrid(false)
            let box = Rect(x: 300, y: 160, width: 40, height: 40)
            controller.editor.insert(.shape(Shape(kind: .rectangle, frame: box, fill: .red, stroke: nil)))
            try await body(model, controller)
            await model.close()
        }

        @Test func theAudienceSeesTheBoardButNotTheSelection() async throws {
            try await withBoard { model, controller in
                let whileEditing = try picture(model, controller)
                #expect(isRed(whileEditing, 160, 90) && !isRed(whileEditing, 20, 20))
                controller.editor.selection = []
                #expect(try picture(model, controller) == whileEditing)
            }
        }

        @Test func theAudienceFollowsWherePresenterLooksAndThenTheScene() async throws {
            try await withBoard { model, controller in
                controller.viewport.pan(by: Point(x: -300, y: -160))
                let followed = try picture(model, controller)
                #expect(isRed(followed, 10, 10) && !isRed(followed, 160, 90))
                controller.viewport = Viewport()
                controller.editor.addScene(named: "Box", rect: Rect(x: 300, y: 160, width: 40, height: 40))
                model.present(0)
                let scene = try picture(model, controller)
                #expect(isRed(scene, 100, 10) && isRed(scene, 220, 170), "the scene fills the screen")
            }
        }

        @Test func theWindowOpensOnceAndClosingItTurnsItOff() async throws {
            try await withBoard { model, _ in
                let audience = model.audience
                #expect(!audience.isOn)
                audience.toggle(for: model)
                let window = try #require(audience.window)
                #expect(window.isVisible)
                window.close()
                #expect(!audience.isOn && audience.window == nil)
                audience.toggle(for: model)
                audience.toggle(for: model)
                #expect(!audience.isOn && audience.window == nil)
            }
        }
    }
#endif
