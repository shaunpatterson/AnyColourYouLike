#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import CoreGraphics
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// An app with a board open that has a red box on it, selected.
    @MainActor
    private final class Desk {
        let root = temporaryRoot()
        let model: AppModel

        init() async throws {
            model = try AppModel(root: root.appending(path: "library"))
            await model.newBoard()
            model.editor?.insert(redBox)
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        func keep(_ name: String) async throws {
            try await model.keepShape(model.contentsOfSelection(), as: name)
        }

        func context(_ panels: BoardPanels) throws -> BoardContext {
            BoardContext(
                model: model, controller: try #require(model.controller), assistant: AssistantSession(),
                panels: panels)
        }
    }

    private let redBox = Item.Content.shape(
        Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 100, height: 100), fill: .red))

    @MainActor @Suite(.serialized)
    struct MyShapeAppTests {
        @Test func aShapeWithAPictureIsThereOnAnotherBoardAndAtTheNextLaunch() async throws {
            let desk = try await Desk()
            let model = desk.model
            await model.insertFile(try Exporter.png(Board(title: "p", items: [Item(content: redBox)]), longestSide: 40))
            model.editor?.selectAll()
            try await desk.keep("Logo")
            await model.newBoard()
            let second = try #require(model.editor)
            let shape = try #require(model.myShapes.first)
            #expect(shape.name == "Logo" && model.images.isEmpty)
            try await model.insert(shape)
            #expect(second.board.items.count == 2 && second.selection.count == 2)
            let centre = try #require(model.visibleRect?.center)
            #expect(second.selectionFrame.map { $0.center.distance(to: centre) < 1e-6 } == true)
            #expect(second.board.assets.allSatisfy(model.images.contains) && model.controller?.tool == .select)
            let made = second.board
            await model.close()
            #expect(try await model.library.open(made.id) == made)

            let relaunched = try AppModel(root: desk.root.appending(path: "library"))
            await relaunched.refresh()
            #expect(relaunched.myShapes == [shape])
        }

        @Test func aThumbnailShowsTheShapeItself() async throws {
            let desk = try await Desk()
            try await desk.keep("Box")
            let shape = try #require(desk.model.myShapes.first)
            let picture = try #require(await desk.model.picture(of: shape))
            let middle = try #require(
                picture.cropping(to: CGRect(x: picture.width / 2, y: picture.height / 2, width: 1, height: 1)))
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = try #require(
                CGContext(
                    data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(middle, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            #expect(pixel[0] > 200 && pixel[1] < 90)

            for file in try FileManager.default.subpathsOfDirectory(atPath: desk.root.path)
            where file.hasSuffix("\(shape.file).json") {
                try Data("spoilt".utf8).write(to: desk.root.appending(path: file))
            }
            desk.model.shapePictures = [:]
            #expect(await desk.model.picture(of: shape) == nil)
            await #expect(throws: MyShapeError.unreadable("Box")) { try await desk.model.insert(shape) }
        }

        @Test func whatIsOnALockedBoardIsRefusedInWords() async throws {
            let desk = try await Desk()
            desk.model.authenticate = { _ in true }
            let panels = BoardPanels()
            let items = MyShapeItems(board: try desk.context(panels))
            try await desk.model.library.setLocked(try #require(desk.model.openID), true)
            func save() throws {
                guard case .command(let command) = items.entries.first else { throw CocoaError(.featureUnsupported) }
                #expect(command.title == "Save to My Shapes…")
                #expect(command.isEnabled)
                command.run()
            }
            try save()
            try await eventually("the reason is given") { desk.model.error != nil }
            #expect(desk.model.error == MyShapeError.locked.errorDescription && panels.namingShape == nil)
            try await desk.model.library.setLocked(try #require(desk.model.openID), false)
            desk.model.editor?.setText("Gate\nvalve", of: try #require(desk.model.editor?.selection.first))
            try save()
            try await eventually("a name is asked for") { panels.namingShape != nil }
            #expect(panels.namingShape?.suggestion == "Gate valve")
        }

        @Test func findAToolKnowsMyShapesByNameAndPutsThemOnTheBoard() async throws {
            let desk = try await Desk()
            for name in ["Gate Valve", "Pump", "Pump"] { try await desk.keep(name) }
            let board = try desk.context(BoardPanels())
            let all = FoundCommand.all(board)
            #expect(Set(all.map(\.id)).count == all.count, "the pumps can be told apart")
            let found = try #require(FoundCommand.matching("gate valve", on: board).first)
            #expect(found.title == "My Shapes: Gate Valve")
            found.command.run()
            try await eventually("it is on the board") { desk.model.editor?.board.items.count == 2 }
            desk.model.controller?.isReading = true
            try await desk.model.insert(try #require(desk.model.myShapes.first))
            #expect(desk.model.editor?.board.items.count == 2, "Reading View changes nothing")
        }

        @Test func shapesGoToSomebodyElseAsAFileThatOpens() async throws {
            let (giver, taker) = (try await Desk(), try await Desk())
            try await giver.keep("Gate/Valve")
            let single = try await giver.model.exportShapes(giver.model.myShapes)
            #expect(single.url.lastPathComponent == "Gate-Valve.acylshapes")
            try await giver.keep("Pump")
            let file = try await giver.model.exportShapes(giver.model.myShapes)
            #expect(file.url.lastPathComponent == "My Shapes.acylshapes")
            let items = taker.model.editor?.board.items
            await taker.model.receive(file.url).value
            #expect(taker.model.myShapes.map(\.name) == ["Gate/Valve", "Pump"] && taker.model.error == nil)
            #expect(taker.model.work.notice?.message == "2 shapes were added to My Shapes.")
            #expect(taker.model.editor?.board.items == items, "they go on no board until they are wanted")
            await taker.model.receive(single.url).value
            #expect(
                taker.model.work.notice?.message == "0 shapes were added to My Shapes. 1 was there already.")
            try Data("nonsense".utf8).write(to: file.url)
            await taker.model.receive(file.url).value
            #expect(taker.model.error == MyShapeError.nothingToRead.errorDescription)
        }

        @Test func aChangeToMyShapesReachesTheOtherDevice() async throws {
            let (ipad, mac) = (try await Desk(), try await Desk())
            let folder = ipad.root.appending(path: "Shared")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            await ipad.model.syncing.choose(folder)
            try await ipad.keep("Valve")
            #expect(ipad.model.syncing.isScheduled)
            await ipad.model.syncing.syncNow()
            await mac.model.syncing.choose(folder)
            #expect(mac.model.myShapes == ipad.model.myShapes && mac.model.myShapes.count == 1)
            let shape = try #require(mac.model.myShapes.first)
            try await mac.model.renameShape(shape, to: "Gate Valve")
            await mac.model.syncing.syncNow()
            await ipad.model.syncing.syncNow()
            #expect(ipad.model.myShapes.map(\.name) == ["Gate Valve"])
            try await ipad.model.deleteShape(shape)
            await ipad.model.syncing.syncNow()
            await mac.model.syncing.syncNow()
            #expect(mac.model.myShapes.isEmpty)
        }

        @Test func aBackupGivesBackShapesAndSaysSo() async throws {
            let desk = try await Desk()
            let (model, archive) = (desk.model, desk.model.archive)
            let folder = desk.root.appending(path: "Backups")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try await desk.keep("Valve")
            archive.choose(folder)
            await archive.backUp()
            try await model.deleteShape(try #require(model.myShapes.first))
            await archive.browse()
            let backup = try #require(archive.found?.backups.first)
            await archive.restore(backup, boards: [], withShapes: true)
            #expect(model.myShapes.map(\.name) == ["Valve"])
            #expect(archive.work.notice?.title == "Shapes Restored")
            #expect(archive.work.notice?.message == "1 shape was added to My Shapes.")
        }
    }

    /// A board in a window on the Mac, with its sheets.
    @MainActor @Suite(.serialized)
    struct MyShapeWindowTests {
        @Test func aShapeIsNamedAndThenPickedFromTheSheet() async throws {
            let panels = BoardPanels()
            let screen = try await Screen { BoardView(model: $0, controller: $1, panels: panels) }
            let model = screen.model
            screen.editor.insert(redBox)
            panels.namingShape = NewShape(contents: try await model.contentsOfSelection())
            try await screen.sheetControl("Save").press()
            try await eventually("it is kept") { model.myShapes.map(\.name) == ["My Shape"] }
            try await eventually("the question is gone") { screen.sheet == nil }

            panels.sheet = .shapes
            let tile = try await screen.sheetControl("myShape")
            #expect(tile.names.contains("My Shape"))
            _ = try await screen.sheetControl("myShapeOptions")
            tile.press()
            try await eventually("a copy is on the board") { screen.editor.board.items.count == 2 }
            try await eventually("the sheet is gone") { screen.sheet == nil }
            #expect(screen.editor.selection.count == 1 && model.error == nil)
            await screen.close()
        }

        @Test func searchingShowsOnlyWhatMatchesAndTroubleIsSaidInTheSheet() async throws {
            var isDone = false
            let screen = try await Screen { model, _ in
                VStack {
                    MyShapesSection(model: model, query: "pump") { isDone = true }
                }
            }
            screen.editor.insert(redBox)
            let contents = try await screen.model.contentsOfSelection()
            for name in ["Pump", "Valve"] { try await screen.model.keepShape(contents, as: name) }
            let tile = try await screen.control("Pump")
            #expect(!screen.shows("Valve"))
            // Deleted by another device a moment ago.
            for shape in screen.model.myShapes { try await screen.model.library.shapes.delete(shape.id) }
            tile.press()
            _ = try await screen.control("shapeMessage")
            #expect(!isDone && screen.model.error == nil && screen.editor.board.items.count == 1)
            await screen.close()
        }
    }
#endif
