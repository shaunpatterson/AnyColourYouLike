#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import CoreGraphics
    import Foundation
    import ImageIO
    import Testing
    import UniformTypeIdentifiers

    @testable import AnyColourUI

    private let svg =
        "<svg xmlns='http://www.w3.org/2000/svg' width='40' height='20'><rect width='40' height='20'/></svg>"

    private func picture(_ width: Int, _ height: Int, as type: UTType = .png) throws -> Data {
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// A PDF is something ImageIO opens too.
    private func page(_ side: Double = 50) throws -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: side, height: side)
        let context = try #require(
            CGDataConsumer(data: data).flatMap { CGContext(consumer: $0, mediaBox: &box, nil) })
        context.beginPDFPage(nil)
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    /// Every file is shown once, in a row, after a rectangle.
    private func drawing(_ files: [Data]) -> Data {
        var elements = [#"{"id":"r","type":"rectangle","x":0,"y":0,"width":50,"height":50}"#]
        var entries: [String] = []
        for (index, file) in files.enumerated() {
            let place = #""x":\#(index * 100),"y":100,"width":80,"height":40"#
            elements.append(#"{"id":"i\#(index)","type":"image",\#(place),"fileId":"\#(index)"}"#)
            entries.append(#""\#(index)":{"dataURL":"data:image/png;base64,\#(file.base64EncodedString())"}"#)
        }
        return Data(
            #"{"elements":[\#(elements.joined(separator: ","))],"files":{\#(entries.joined(separator: ","))}}"#.utf8)
    }

    @MainActor
    @Suite
    struct ImportedPictureTests {
        @Test
        func readsPicturesAndRefusesTheRest() throws {
            let png = try picture(30, 20)
            let jpeg = try picture(30, 20, as: .jpeg)
            #expect(ImportedPicture(png)?.data == png, "the bytes are kept as they were")
            #expect(ImportedPicture(jpeg)?.image.width == 30)
            #expect(ImportedPicture(Data("not a picture".utf8)) == nil)
            #expect(ImportedPicture(png.prefix(png.count / 2)) == nil, "half a file")
            #expect(ImportedPicture(try page()) == nil)
            #expect(ImportedPicture(Data("<svg oops".utf8)) == nil)
        }

        @Test
        func refusesMorePixelsThanMemoryShouldHold() throws {
            // Blank, so the file itself is small.
            let bomb = try picture(20_000, 5_001)
            #expect(bomb.count < 1 << 20)
            #expect(ImportedPicture(bomb) == nil)
        }

        @Test(arguments: [(50.0, 100), (100_000, 8_192), (1e30, 8_192)])
        func pagesOfAnySizeAreDrawnWithinLimits(side: Double, pixels: Int) throws {
            let pages = try #require(PDFPages.render(try page(side)))
            #expect(pages.compactMap(Exporter.decode).map(\.width) == [pixels])
        }

        @Test
        func drawsSVGAtAUsefulSize() throws {
            let read = try #require(ImportedPicture(Data(svg.utf8)))
            #expect(read.image.width == 1_024 && read.image.height == 512)
            #expect(ImportedPicture(read.data) != nil, "what is stored is an ordinary picture")
            let endless = svg.replacingOccurrences(of: "'40'", with: "'1e9'")
            #expect((ImportedPicture(Data(endless.utf8))?.image.width ?? 0) <= 4_096)
        }

        @Test
        func placesGoodPicturesAndCountsTheOthers() async throws {
            let model = try AppModel(root: temporaryRoot())
            await model.newBoard()
            let editor = try #require(model.editor)
            let png = try picture(30, 20)
            await model.importDrawing(
                drawing([png, Data("junk".utf8), Data("junk".utf8)]), fileExtension: "excalidraw")

            #expect(model.error == "2 images could not be imported.")
            let assets = editor.board.assets
            let asset = try #require(assets.first)
            #expect(assets.count == 1 && editor.board.items.count == 2)
            #expect(try await model.library.store(for: editor.board.id).asset(asset) == png)
            #expect(model.images[asset]?.width == 30, "it is drawn at once")
            editor.undo()
            #expect(editor.board.items.isEmpty, "the import is one step")
            await model.close()
        }

        @Test
        func aDrawingOfOnlyBadPicturesSaysSo() async throws {
            let model = try AppModel(root: temporaryRoot())
            await model.newBoard()
            let lone = #"{"elements":[{"id":"i","type":"image","x":0,"y":0,"width":9,"height":9,"fileId":"f"}]}"#
            await model.importDrawing(Data(lone.utf8), fileExtension: "excalidraw")
            #expect(model.error == "1 image could not be imported.")
            #expect(model.editor?.board.items.isEmpty == true)
            await model.close()
        }
    }
#endif
