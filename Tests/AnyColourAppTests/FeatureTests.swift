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
            let operation = Printing.operation(for: try #require(model.exportPDF()), named: "Plan")
            #expect(operation?.jobTitle == "Plan")
            #expect(Printing.operation(for: Data("no".utf8), named: "x") == nil)
        }
    }
#endif
