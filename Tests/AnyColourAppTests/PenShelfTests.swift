#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct PenShelfTests {
        @Test func aPenIsKeptAndPickedUpAgainOnOneTouch() async throws {
            let screen = try await Screen { PenShelf(model: $0, controller: $1) }
            let controller = try #require(screen.model.controller)
            controller.tool = .pen
            controller.inkType = PenKind.marker.rawValue
            controller.inkColor = .red
            controller.inkWidth = 18
            controller.inkOpacity = 1
            try await screen.control("addFavoritePen").press()
            #expect(screen.model.favoritePens.all.map(\.title) == ["Red Marker, 18 pt"])
            controller.inkType = PenKind.pencil.rawValue
            try await screen.control("Red Marker, 18 pt").press()
            #expect(controller.inkType == PenKind.marker.rawValue && controller.inkWidth == 18)
            #expect(try await screen.control("Red Marker, 18 pt").isSelected)
            await screen.close()
        }

        @Test func favoritesAreThereAtTheNextLaunch() throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let first = try AppModel(root: root)
            first.changeFavoritePens { $0.add(PenSet()) }
            #expect(try AppModel(root: root).favoritePens == first.favoritePens)
            try Data("nonsense".utf8).write(to: root.appending(path: "favoritePens.json"))
            #expect(try AppModel(root: root).favoritePens.all.isEmpty)
        }
    }
#endif
