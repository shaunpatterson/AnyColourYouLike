#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct FeatureTests {
        @Test func thumbnailsFollowTheBoard() async throws {
            let root = FileManager.default.temporaryDirectory.appending(path: "thumb-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            var info = try #require(model.boards.first)
            #expect(await model.thumbnail(for: info) == nil, "nothing to show yet")
            model.insertTable()
            await model.flush()
            info = try #require(model.boards.first)
            let image = try #require(await model.thumbnail(for: info))
            #expect(max(image.width, image.height) <= 320 && image.width > image.height)
        }

        @Test func aPickedColourKeepsItsComponents() {
            let picked = RGBA(Color(.sRGB, red: 0.2, green: 0.4, blue: 0.6, opacity: 0.5))
            for (got, want) in zip([picked.r, picked.g, picked.b, picked.a], [0.2, 0.4, 0.6, 0.5]) {
                #expect(abs(got - want) < 0.001)
            }
        }

        @Test func printingUsesTheBoardPDF() async throws {
            let root = FileManager.default.temporaryDirectory.appending(path: "print-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            model.insertTable()
            let operation = Printing.operation(
                for: try #require(await model.export(.pdf, of: .board)).url, named: "Plan", on: .a4)
            #expect(operation?.jobTitle == "Plan")
            #expect(Printing.operation(for: root.appending(path: "library.json"), named: "x", on: .a4) == nil)
        }
    }
#endif

#if canImport(AppKit)
    @MainActor @Suite(.oneWindow)
    struct OverlayTests {
        @Test func lassoAndLaserShowOnScreenWhileDragging() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let harness = try Harness(root: root)
            await harness.model.newBoard()
            harness.model.editor?.setShowsGrid(false)
            harness.model.controller?.tool = .laser
            _ = try await harness.canvas()
            try await harness.mouse(.leftMouseDown, 100, 100)
            try await harness.mouse(.leftMouseDragged, 300, 100)
            try await harness.mouse(.leftMouseDragged, 400, 100)
            let dot = try await harness.pixel(400, 100)
            #expect(dot.redComponent > 0.8 && dot.greenComponent < 0.5, "laser tip")
            try await harness.mouse(.leftMouseUp, 400, 100)
            harness.model.controller?.tool = .lasso
            try await harness.mouse(.leftMouseDown, 100, 200)
            try await harness.mouse(.leftMouseDragged, 400, 200)
            try await harness.mouse(.leftMouseDragged, 250, 400)
            #expect(harness.model.controller?.lassoPath.count == 3)
            try await harness.mouse(.leftMouseUp, 250, 400)
            await harness.close()
        }
    }
#endif
