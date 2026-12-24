#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct PenWindowTests {
        private func snapshot(_ view: NSView) throws -> [UInt8] {
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let data = try #require(bitmap.bitmapData)
            return Array(UnsafeBufferPointer(start: data, count: bitmap.bytesPerRow * bitmap.pixelsHigh))
        }

        @Test(arguments: PenKind.allCases) func aStrokeLooksTheSameOnceItIsFinished(kind: PenKind) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            let canvas = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.editor.setShowsGrid(false)
            controller.snapsToShapes = false
            controller.tool = .pen
            controller.inkType = kind.rawValue
            (controller.inkWidth, controller.inkOpacity) = (14, 0.6)
            let blank = try snapshot(canvas)

            try await app.mouse(.leftMouseDown, 200, 200)
            for i in 1...20 {
                try await app.mouse(.leftMouseDragged, 200 + Double(i) * 9, 200 + 40 * sin(Double(i) / 3))
            }
            let drawing = try snapshot(canvas)
            try await app.mouse(.leftMouseUp, 380, 200 + 40 * sin(20.0 / 3))
            #expect(controller.liveStroke == nil && controller.editor.board.items.count == 1)
            let finished = try snapshot(canvas)
            #expect(drawing != blank)
            #expect(zip(drawing, finished).allSatisfy { abs(Int($0) - Int($1)) <= 4 })
            await app.close()
        }

        @Test func thePensAreAsTheyWereLeftAfterRelaunch() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let first = try Harness(root: root)
            await first.model.newBoard()
            let controller = try #require(first.model.controller)
            controller.inkWidth = 7
            controller.inkType = PenKind.crayon.rawValue
            (controller.inkColor, controller.inkOpacity) = (.purple, 0.5)
            try await first.until("the pens are saved") { first.model.savedPens() == controller.pens }
            await first.close()

            let second = try AppModel(root: root)
            await second.newBoard()
            let reopened = try #require(second.controller)
            #expect(reopened.pens.kind == .crayon && reopened.inkColor == .purple && reopened.inkOpacity == 0.5)
            reopened.inkType = PenKind.pen.rawValue
            #expect(reopened.inkWidth == 7)
            await second.close()
        }

        @Test func theInspectorSetsThePenInHand() async throws {
            let screen = try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
            let controller = try #require(screen.model.controller)
            controller.inkType = PenKind.marker.rawValue
            try await screen.expect("penKind", shows: "Marker")
            try await screen.expect("inkOpacity", shows: "0.8")
            try await screen.expect("inkWidth", shows: "20")
            try await screen.control("Ink Color-Red").press()
            #expect(controller.inkColor == .red)
            controller.inkType = PenKind.pen.rawValue
            try await screen.expect("inkWidth", shows: "4")
            #expect(try await screen.control("Ink Color-Black").isSelected)
            await screen.close()
        }
    }

    @MainActor @Suite(.oneWindow, .serialized)
    struct NeatenWindowTests {
        /// Five upright strokes of a pen, one of them written lower.
        private let writing = (0..<5).map { i in
            let points = (0...8).map { j in
                StrokePoint(
                    x: 100 + Double(i) * 16, y: 200 + Double(j) * 4 + (i == 3 ? 9 : 0), timeOffset: 0, width: 4,
                    height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
            }
            return Stroke(inkType: PenKind.pen.rawValue, color: .black, createdAt: 0, randomSeed: 1, points: points)
        }

        @Test func theBarShowsTheResultAndDoneKeepsIt() async throws {
            let screen = try await Screen { model, controller in
                VStack {
                    NeatenButton(controller: controller)
                    NeatenBar(controller: controller)
                    InspectorView(model: model, controller: controller, fingerDraws: .constant(true))
                }
            }
            let controller = try #require(screen.model.controller)
            #expect(try await !screen.control("neatenHandwriting").isEnabled)
            let id = screen.editor.insert(.ink(writing))
            let before = screen.editor.board
            controller.beginNeatening()
            try await screen.expect("neatenStrength", shows: "0.5")
            let shown = controller.shownBoard
            #expect(shown != before && screen.editor.board == before)
            try await screen.control("neatenDone").press()
            #expect(screen.editor.board == shown && controller.neatening == nil)
            guard case .ink(let strokes) = screen.editor.item(id)?.content else { return }
            #expect(strokes[3].points[8].y < writing[3].points[8].y - 2, "the low letter came up")
            await screen.close()
        }

        @Test func closingTheBoardKeepsWhatWasShown() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            controller.editor.insert(.ink(writing))
            controller.beginNeatening()
            let shown = controller.shownBoard
            await model.close()
            await model.open(shown.id)
            #expect(model.editor?.board.items == shown.items)
            await model.close()
        }
    }
#endif
