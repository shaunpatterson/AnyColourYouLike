#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// Geometry tools as they are chosen, seen and set.
    @MainActor @Suite(.oneWindow, .serialized)
    final class GeometryWindowTests {
        private let root = temporaryRoot()

        deinit { try? FileManager.default.removeItem(at: root) }

        /// The canvas as it is on screen, kept where `ANYCOLOUR_PICTURES` says, for people to look at.
        private func picture(_ app: Harness, _ name: String?) async throws -> NSBitmapImageRep {
            let view = try await app.canvas()
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            if let name, let folder = ProcessInfo.processInfo.environment["ANYCOLOUR_PICTURES"] {
                try bitmap.representation(using: .png, properties: [:])?
                    .write(to: URL(filePath: folder).appending(path: "geometry-\(name).png"))
            }
            return bitmap
        }

        private func brightness(_ bitmap: NSBitmapImageRep, _ x: Double, _ y: Double) throws -> Double {
            let scale = Double(bitmap.pixelsWide) / bitmap.size.width
            return try #require(bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB))
                .brightnessComponent
        }

        @Test(arguments: [false, true], GeometryTool.Kind.allCases)
        func everyToolIsSeenOnLightAndDarkBoards(isDark: Bool, kind: GeometryTool.Kind) async throws {
            let app = try Harness(root: root)
            app.window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            await app.model.newBoard()
            let canvas = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.editor.setShowsGrid(false)
            controller.editor.setScale(BoardScale(unit: .millimeters))
            let middle = Point(x: canvas.bounds.midX, y: canvas.bounds.midY)
            let blank = try await picture(app, nil)
            controller.toggleGeometry(kind, in: app.model.visibleRect)
            controller.setGeometryTurn(kind == .protractor ? 0 : 15)
            controller.setGeometryAngle(60)
            controller.setCompassRadius(50 * 72 / 25.4)
            if kind == .compass { controller.drawCircle() }
            let drawn = try await picture(app, "\(kind)-\(isDark ? "dark" : "light")")
            let paper = try brightness(blank, middle.x, middle.y)
            #expect(isDark ? paper < 0.3 : paper > 0.8)
            // Across the baseline there are marks that stand out from the board.
            let place = controller.viewport.toView(try #require(controller.geometry).place)
            let shades = try stride(from: -12.0, through: 12, by: 0.5).map { y in
                try brightness(drawn, place.x + 40, place.y + y)
            }
            #expect(shades.contains { abs($0 - paper) > 0.4 })
            controller.toggleGeometry(kind, in: nil)
            await app.close()
        }

        @Test func aMouseDragWithTheCompassDrawsWhatItShows() async throws {
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.editor.setShowsGrid(false)
            controller.viewport = Viewport()
            controller.toggleGeometry(.compass, in: Rect(x: 0, y: 0, width: 1_000, height: 600))
            controller.setCompassRadius(100)
            controller.inkWidth = 12
            try await app.mouse(.leftMouseDown, 644, 300)
            try await app.mouse(.leftMouseDragged, 600, 400)
            try await app.mouse(.leftMouseDragged, 500, 444)
            let half = 100 * 0.5.squareRoot()
            #expect(try await app.pixel(500 + half, 300 + half).brightnessComponent < 0.3, "seen while it is drawn")
            #expect(controller.editor.board.items.isEmpty)
            try await app.mouse(.leftMouseUp, 500, 444)
            #expect(controller.editor.board.items.count == 1)
            controller.toggleGeometry(.compass, in: nil)
            #expect(try await app.pixel(500 + half, 300 + half).brightnessComponent < 0.3, "and once it is done")
            // Clicking twice on a tool must not start a text box.
            controller.toggleGeometry(.setSquare45, in: Rect(x: 0, y: 0, width: 1_000, height: 600))
            try await app.drag([(440, 360), (440, 360)], clicks: 2)
            #expect(controller.editingItem == nil && controller.editor.board.items.count == 1)
            await app.close()
        }

        @Test func nothingOfTheToolIsExported() async throws {
            let app = try Harness(root: root)
            await app.model.newBoard()
            let controller = try #require(app.model.controller)
            controller.editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "Note")))
            let formats = [ExportFormat.png, .svg, .jsonCanvas, .markdown]
            var before: [Data] = []
            for format in formats { before.append(try await exported(app.model, format, of: .board)) }
            controller.toggleGeometry(.protractor, in: Rect(x: 0, y: 0, width: 100, height: 100))
            for (format, plain) in zip(formats, before) {
                #expect(try await exported(app.model, format, of: .board) == plain, "\(format)")
            }
            await app.close()
        }

        @Test func theBarSaysAndSetsWhatTheToolMeasures() async throws {
            let screen = try await Screen { GeometryBar(model: $0, controller: $1) }
            let (editor, controller) = (screen.editor, try #require(screen.model.controller))
            #expect(!screen.shows("geometryStatus"))
            controller.toggleGeometry(.protractor, in: nil)
            controller.setGeometryAngle(60)
            try await screen.expect("geometryStatus", shows: "angle 60 degrees, turned 0 degrees")
            try await screen.expect("size-Angle", shows: "60°")
            try await screen.expect("size-Turned", shows: "0°")
            editor.setScale(BoardScale(unit: .millimeters))
            controller.toggleGeometry(.compass, in: nil)
            controller.setCompassRadius(50 * 72 / 25.4)
            try await screen.expect("geometryStatus", shows: "radius 50 mm")
            try await screen.expect("size-Radius", shows: "50 mm")
            try await screen.control("geometryCircle").press()
            #expect(editor.board.items.count == 1)
            controller.toggleGeometry(.setSquare60, in: nil)
            try await screen.expect("geometryStatus", shows: "turned 0 degrees")
            try await screen.control("geometryDone").press()
            #expect(controller.geometry == nil)
            await screen.close()
        }

        @Test func aToolIsChosenAndPutAwayFromItsMenu() async throws {
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            let board = BoardContext(
                model: model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
            func command(_ title: String) throws -> MenuCommand {
                try #require(FoundCommand.all(board).first { $0.title == "Geometry Tools: \(title)" }).command
            }
            for word in ["protractor", "set square", "triangle", "compass", "angle", "circle"] {
                let found = FoundCommand.matching(word, on: board).prefix(7)
                #expect(found.contains { $0.title.hasPrefix("Geometry Tools: ") }, "\(word)")
            }
            try command("Protractor").run()
            #expect(controller.geometry?.kind == .protractor)
            #expect(try command("Protractor").state?.value == true)
            #expect(try command("Compass").state?.value == false)
            try command("Compass").run()
            #expect(controller.geometry?.kind == .compass)
            try command("Compass").run()
            #expect(controller.geometry == nil)
            controller.isReading = true
            #expect(try !command("Compass").isEnabled)
            await model.close()
        }
    }
#endif
