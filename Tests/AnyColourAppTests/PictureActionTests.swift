#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import CoreGraphics
    import CoreText
    import Foundation
    import ImageIO
    import Testing
    import UniformTypeIdentifiers

    @testable import AnyColourUI

    private func png(width: Int, height: Int, draw: (CGContext) -> Void) throws -> Data {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        draw(context)
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func flat(_ width: Int = 80, _ height: Int = 40, gray: Double = 0.2) throws -> Data {
        try png(width: width, height: height) { context in
            context.setFillColor(gray: gray, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// Black words on white.
    private func words(_ text: String) throws -> Data {
        try png(width: 400, height: 120) { context in
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 120))
            let font = CTFontCreateWithName("Helvetica" as CFString, 64, nil)
            let attributed = NSAttributedString(
                string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            context.textPosition = CGPoint(x: 30, y: 36)
            CTLineDraw(CTLineCreateWithAttributedString(attributed), context)
        }
    }

    @MainActor
    private struct Fixture {
        let root = temporaryRoot()
        let model: AppModel

        init() async throws {
            model = try AppModel(root: root)
            await model.newBoard()
        }

        var editor: Editor { get throws { try #require(model.editor) } }

        var pictures: [(id: UUID, picture: Picture)] {
            get throws {
                try editor.board.items.compactMap { item in
                    if case .picture(let picture) = item.content { (item.id, picture) } else { nil }
                }
            }
        }

        func insert(_ data: Data) async throws -> (id: UUID, picture: Picture) {
            await model.insertFile(data)
            return try #require(try pictures.last)
        }

        /// Red level of the picture's top left pixel as the board draws it.
        func level(of picture: Picture) throws -> Int {
            let image = try #require(model.images[picture.asset])
            var bytes = [UInt8](repeating: 0, count: 4)
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            try bytes.withUnsafeMutableBytes { buffer in
                let context = try #require(
                    CGContext(
                        data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(image, in: CGRect(x: 0, y: 1 - image.height, width: image.width, height: image.height))
            }
            return Int(bytes[0])
        }

        func remove() { try? FileManager.default.removeItem(at: root) }
    }

    @MainActor
    struct PictureActionTests {
        @Test func anAdjustmentSwapsThePictureAndUndoBringsTheOriginalBack() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, original) = try await app.insert(try flat())
            #expect(abs(try app.level(of: original) - 51) <= 2)
            await app.model.apply(.invert, to: id)
            let inverted = try #require(try app.pictures.first?.picture)
            #expect(inverted.asset != original.asset && inverted.frame == original.frame)
            #expect(abs(try app.level(of: inverted) - 204) <= 3)

            try app.editor.undo()
            let restored = try #require(try app.pictures.first?.picture)
            #expect(restored == original)
            #expect(abs(try app.level(of: restored) - 51) <= 2)

            try app.editor.redo()
            #expect(try app.pictures.first?.picture == inverted)
        }

        @Test func theChangedPictureIsStillThereAfterReopening() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, _) = try await app.insert(try flat())
            await app.model.apply(.invert, to: id)
            let board = try app.editor.board.id
            await app.model.close()
            await app.model.open(board)
            let reopened = try #require(try app.pictures.first?.picture)
            #expect(abs(try app.level(of: reopened) - 204) <= 3)
        }

        @Test func rotatingTurnsTheFrameCropAndMirroringWithThePixels() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, _) = try await app.insert(try flat())
            try app.editor.crop(id, to: Rect(x: 0.1, y: 0.2, width: 0.5, height: 0.6))
            try app.editor.flip(.horizontal)
            let before = try #require(try app.pictures.first?.picture)
            await app.model.apply(.rotate, to: id)
            let after = try #require(try app.pictures.first?.picture)
            #expect(after.frame.width == before.frame.height && after.frame.height == before.frame.width)
            #expect(after.frame.center == before.frame.center)
            for (got, want) in zip(
                [after.crop.x, after.crop.y, after.crop.width, after.crop.height], [0.2, 0.1, 0.6, 0.5])
            {
                #expect(abs(got - want) < 1e-9)
            }
            #expect(after.flipVertical == true && after.flipHorizontal != true)
            let image = try #require(app.model.images[after.asset])
            #expect(image.width == 40 && image.height == 80)
            try app.editor.undo()
            #expect(try app.pictures.first?.picture == before, "one step")
        }

        @Test func lockedPicturesAreLeftAlone() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, original) = try await app.insert(try flat())
            try app.editor.setLocked(true)
            await app.model.apply(.invert, to: id)
            #expect(try app.pictures.first?.picture == original)
            #expect(app.model.error == nil)
        }

        @Test func failuresAreExplained() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, original) = try await app.insert(try flat(256, 256, gray: 0.5))
            await app.model.apply(.removeBackground, to: id)
            #expect(app.model.error == "No subject was found to separate from the background.")
            app.model.error = nil
            await app.model.copyText(fromPicture: id)
            #expect(app.model.error == "No text was found in that picture.")
            #expect(try app.editor.board.items.count == 1)

            // The stored bytes go missing, as with a damaged board.
            app.model.error = nil
            let stored = try #require(FileManager.default.subpaths(atPath: app.root.path))
                .filter { $0.hasSuffix("\(original.asset).bin") }
            try #require(stored.count == 1)
            try FileManager.default.removeItem(at: app.root.appending(path: stored[0]))
            await app.model.apply(.invert, to: id)
            #expect(app.model.error == "Could not adjust that picture.")
            #expect(try app.pictures.first?.picture == original)
        }

        @Test func wordsInAPictureBecomeATextBoxBesideIt() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, picture) = try await app.insert(try words("HELLO"))
            await app.model.copyText(fromPicture: id)
            let item = try #require(try app.editor.board.items.last)
            guard case .text(let box) = item.content else {
                Issue.record("no text box: \(app.model.error ?? "")")
                return
            }
            #expect(box.text.uppercased() == "HELLO")
            #expect(box.frame.minX > picture.frame.maxX && box.frame.minY == picture.frame.minY)
            #expect(try app.editor.selection == [item.id])
            try app.editor.undo()
            #expect(try app.editor.board.items.count == 1)
        }

        @Test func onlyTheVisiblePartOfACroppedPictureIsRead() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            let (id, _) = try await app.insert(try words("HOT TEA"))
            try app.editor.crop(id, to: Rect(x: 0, y: 0, width: 0.45, height: 1))
            await app.model.copyText(fromPicture: id)
            #expect(try app.editor.board.items.last?.text.uppercased() == "HOT")
        }

        @Test func scannedPagesLandInARowAsOneUndoStep() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            await app.model.insertPictures([try flat(1_000, 2_000), try flat(200, 100)])
            let pictures = try app.pictures
            try #require(pictures.count == 2)
            let (first, second) = (pictures[0].picture.frame, pictures[1].picture.frame)
            #expect(first.width == 480 && first.height == 960)
            #expect(second.width == 200 && second.height == 100)
            #expect(second.minX == first.maxX + 24)
            let centre = try #require(app.model.visibleRect?.center)
            #expect(abs((first.minX + second.maxX) / 2 - centre.x) < 1e-9)
            #expect(try app.editor.selection == Set(pictures.map(\.id)))
            #expect(pictures.allSatisfy { app.model.images[$0.picture.asset] != nil })
            try app.editor.undo()
            #expect(try app.editor.board.items.isEmpty)
        }

        @Test func unreadableCapturesAddNothing() async throws {
            let app = try await Fixture()
            defer { app.remove() }
            await app.model.insertPictures([])
            #expect(app.model.error == nil)
            await app.model.insertPictures([Data("junk".utf8)])
            #expect(app.model.error == "That picture could not be read.")
            #expect(try app.editor.board.items.isEmpty)
        }
    }
#endif
