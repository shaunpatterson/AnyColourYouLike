#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct ConnectedItemWindowTests {
        @Test func draggingALineToEmptyCanvasOffersItemsAtItsEnd() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            let canvas = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.editor.insert(.sticky(Sticky(frame: Rect(x: 100, y: 100, width: 150, height: 150))))
            controller.tool = .connector(arrow: true)
            var popover: NSWindow? { app.window.childWindows?.first(where: \.isVisible) }
            #expect(popover == nil)

            try await app.drag([(170, 170), (300, 300), (450, 350)], clicks: 1)
            try await app.until("the picker is open") { popover != nil }
            let end = app.window.convertPoint(toScreen: canvas.convert(NSPoint(x: 450, y: 350), to: nil))
            #expect(try #require(popover).frame.insetBy(dx: -20, dy: -20).contains(end), "it is by the line's end")

            let made = try #require(controller.addConnectedItem(.shape(.ellipse)))
            try await app.until("the picker has closed") { popover == nil }
            #expect(controller.editingItem == made, "closing the picker does not end the typing")
            await app.close()
        }
    }
#endif
