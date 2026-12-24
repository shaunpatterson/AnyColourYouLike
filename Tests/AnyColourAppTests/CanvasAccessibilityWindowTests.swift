#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct CanvasAccessibilityWindowTests {
        @Test func theCanvasInAWindowOffersEveryItemToVoiceOver() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            let view = try await app.canvas()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            controller.viewport = Viewport()
            let lower = editor.insert(.sticky(Sticky(frame: Rect(x: 100, y: 250, width: 120, height: 90), text: "two")))
            editor.insert(.text(TextBox(frame: Rect(x: 100, y: 40, width: 200, height: 44), text: "one")))
            editor.selection = []

            func children() throws -> [CanvasItemElement] {
                try #require(view.accessibilityChildren() as? [CanvasItemElement])
            }
            #expect(view.accessibilityIdentifier() == "canvas")
            #expect(view.accessibilityValue() as? String == "2 items: two, one")
            #expect(try children().map { $0.accessibilityLabel() } == ["Text box, one", "Sticky note, two"])

            let element = try children()[1]
            let onScreen = app.window.convertToScreen(
                view.convert(NSRect(x: 100, y: 250, width: 120, height: 90), to: nil))
            #expect(element.accessibilityFrame() == onScreen)
            let middle = NSPoint(x: onScreen.midX, y: onScreen.midY)
            #expect(view.accessibilityHitTest(middle) as? CanvasItemElement === element)

            #expect(element.accessibilityPerformPress())
            #expect(editor.selection == [lower])
            #expect(try children()[1] === element, "focus stays on the same element")
            #expect(element.isAccessibilitySelected())

            let actions = try #require(element.accessibilityCustomActions())
            let delete = try #require(actions.first { $0.name == "Delete" })
            #expect(delete.handler?() == true)
            #expect(try children().map { $0.accessibilityLabel() } == ["Text box, one"])

            controller.viewport.pan(by: Point(x: 0, y: -2_000))
            #expect(try children().isEmpty)
            await app.close()
        }

        @Test func aRotorBringsTheNextFrameIntoSight() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            let view = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.viewport = Viewport()
            for x in [0.0, 6_000] { controller.editor.addFrame(Rect(x: x + 100, y: 100, width: 300, height: 200)) }
            let rotor = try #require(view.accessibilityCustomRotors().first { $0.label == "Frames" })
            let search = NSAccessibilityCustomRotor.SearchParameters()
            search.searchDirection = .next
            var seen: [String?] = []
            while seen.count < 5, let found = rotor.itemSearchDelegate?.rotor(rotor, resultFor: search) {
                let element = try #require(found.targetElement as? CanvasItemElement)
                #expect(app.window.frame.intersects(element.accessibilityFrame()), "it can be seen")
                seen.append(element.accessibilityLabel())
                search.currentItem = found
            }
            #expect(seen == ["Frame, Frame 1", "Frame, Frame 2"])
            await app.close()
        }
    }
#endif
