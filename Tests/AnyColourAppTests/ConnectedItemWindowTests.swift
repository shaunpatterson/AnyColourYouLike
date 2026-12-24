#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// Acts at the moment a popover shows. The windows of other tests may close it again right after.
    @MainActor
    private final class PopoverWatch: NSObject {
        private let onShow: (NSWindow) -> Void
        private let parent: NSWindow

        init(_ parent: NSWindow, onShow: @escaping (NSWindow) -> Void) {
            (self.parent, self.onShow) = (parent, onShow)
            super.init()
            NotificationCenter.default.addObserver(
                self, selector: #selector(shown), name: NSPopover.didShowNotification, object: nil)
        }

        @objc
        private func shown(_ note: Notification) {
            let popover = (note.object as? NSPopover)?.contentViewController?.view.window
            if let popover, popover.parent === parent { onShow(popover) }
        }
    }

    @MainActor @Suite(.oneWindow)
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
            var (place, made): (NSRect?, UUID?)
            let watch = PopoverWatch(app.window) { popover in
                place = popover.frame
                made = controller.addConnectedItem(.shape(.ellipse))
            }

            try await app.drag([(170, 170), (300, 300), (450, 350)], clicks: 1)
            defer { withExtendedLifetime(watch) {} }
            try await app.until("the picker has shown") { place != nil }
            let end = app.window.convertPoint(toScreen: canvas.convert(NSPoint(x: 450, y: 350), to: nil))
            #expect(try #require(place).insetBy(dx: -20, dy: -20).contains(end), "it is by the line's end")
            #expect(made != nil)
            try await app.until("the picker has closed") {
                controller.connectedItemOffer == nil && app.window.childWindows?.contains(where: \.isVisible) != true
            }
            #expect(controller.editingItem == made, "closing the picker does not end the typing")
            await app.close()
        }
    }
#endif
