import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Testing

#if canImport(AppKit)
    import AppKit
#endif

@testable import AnyColourUI

@MainActor
struct PrintSessionTests {
    private func bar(_ x: Double, _ y: Double, _ width: Double = 60, _ height: Double = 60) -> Item.Content {
        .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: width, height: height), fill: .black))
    }

    @Test func pagesPrintOneToASheetInReadingOrderWithoutWhatIsBesideThem() {
        let editor = Editor(board: Board(title: "Plan"))
        let right = editor.addPage(.a4, sideways: false, ruling: nil, at: Point(x: 700, y: 0))
        let left = editor.addPage(.a4, sideways: false, ruling: .lined, at: Point(x: 0, y: 0))
        let loose = editor.insert(bar(2_000, 0))
        let inside = editor.insert(bar(100, 100))
        editor.addFrame(Rect(x: 60, y: 60, width: 200, height: 200))
        editor.selection = []
        let session = PrintSession(editor, paper: .a4)
        #expect(session.way == .frames && !session.canChoosePart)
        let content = session.content
        #expect(
            content.areas == [left, right].compactMap { editor.item($0)?.frame }, "a frame in a page is on its sheet")
        #expect(content.board.items.contains { $0.id == inside } && !content.board.items.contains { $0.id == loose })
        #expect(session.sheets?.map(\.scale).allSatisfy { abs($0 - 1) < 1e-9 } == true)
        #expect(session.summary == "2 sheets of A4.")
    }

    @Test func onlyTheSelectionIsPrintedWhenThatIsChosen() {
        let editor = Editor(board: Board(title: "Plan"))
        editor.insert(bar(0, 0))
        let far = editor.insert(bar(5_000, 5_000))
        editor.selection = [far]
        let session = PrintSession(editor, paper: .letter)
        #expect(session.part == .selection && session.content.board.items.map(\.id) == [far])
        #expect(session.content.areas.first?.contains(Point(x: 0, y: 0)) == false)
        session.part = .everything
        #expect(session.content.board.items.count == 2)
    }

    @Test func aPosterSaysHowItGoesTogetherAndIsNeverAWasteOfAForest() {
        let editor = Editor(board: Board(title: "Plan"))
        editor.insert(bar(0, 0, 1_000, 560))
        editor.selection = []
        let session = PrintSession(editor, paper: .letter)
        session.way = .poster
        #expect(
            session.summary.hasPrefix("2 sheets of Letter, 2 across and 1 down. Put together, "), "\(session.summary)")
        session.percent = 9_999
        #expect(session.sheets == nil && session.summary == "That would take more than 500 sheets.")
        session.percent = -5
        #expect(session.sheets?.count == 1)
        editor.selection = Set(editor.board.items.map(\.id))
        editor.delete()
        #expect(session.summary == "There is nothing to print." && session.sheets?.isEmpty == true)
    }

    @Test func newPagesStandBesideEachOtherWithTheSameLines() throws {
        let controller = CanvasController(editor: Editor(board: Board(title: "Plan")))
        let editor = controller.editor
        let view = Rect(x: 0, y: 0, width: 900, height: 700)
        let first = controller.addPage(.letter, sideways: true, ruling: .grid, in: view)
        let second = controller.addPage(.letter, sideways: false, ruling: .grid, in: view)
        let (a, b) = (try #require(editor.item(first)), try #require(editor.item(second)))
        #expect(!a.frame.intersects(b.frame) && Page(a)?.isSideways == true && Page(b)?.ruling == .grid)
        #expect(Page(a)?.paper == .letter && Page(b)?.paper == .letter)
        editor.turnPages()
        #expect(editor.item(second)?.frame.width == 792 && editor.item(second).flatMap(Page.init)?.paper == .letter)
        editor.undo()
        #expect(editor.item(second) == b)
        editor.setPage(.slide, sideways: true)
        editor.setRuling(nil)
        let page = try #require(editor.item(second).flatMap(Page.init))
        #expect(page.paper == .slide && page.ruling == nil)
    }

    @Test func theSheetsAreWrittenAndLookLikeThePreview() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.newBoard()
        let editor = try #require(model.editor)
        let empty = PrintSession(editor, paper: .a4)
        #expect(await model.printedFile(empty) == nil && model.error == "There is nothing to print.")
        model.error = nil

        editor.insert(bar(0, 0, 900, 400))
        editor.selection = []
        let session = PrintSession(editor, paper: .a4)
        session.way = .poster
        let file = try #require(await model.printedFile(session))
        #expect(CGPDFDocument(file as CFURL)?.numberOfPages == session.sheets?.count && model.error == nil)
        let (board, areas) = session.content
        let preview = try #require(await model.printPreview(of: board, areas[0]))
        #expect(preview.width == 1_200 && preview.height > 400)
        #expect(await model.printPreview(of: board, Rect(x: 0, y: 0, width: 0, height: 0)) == nil)

        // Prints all the same, and says what is missing.
        editor.insert(.picture(Picture(frame: Rect(x: 0, y: 500, width: 50, height: 50), asset: "gone")))
        #expect(await model.printedFile(session) != nil && model.error?.contains("missing") == true)
        // Nobody can read this, but nothing may be printed as if it were all there was.
        editor.insert(bar(4e9, 0))
        session.way = .sheet
        #expect(await model.printedFile(session) == nil && model.error?.contains("too far apart") == true)
    }

    @Test func aBoardWithCoversAsksBeforeItIsPrinted() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.newBoard()
        let editor = try #require(model.editor)
        editor.insert(bar(0, 0))
        editor.coverSelection()
        let session = PrintSession(editor, paper: .a4)
        let printing = Task { await model.printedFile(session) }
        try await eventually("the question") { model.coverQuestion.isAsking }
        model.coverQuestion.reply(nil)
        #expect(await printing.value == nil && model.error == nil)
    }

    #if canImport(AppKit)
        /// Through the Mac's own printing, onto paper that is a file.
        @Test func whatThePrinterGetsHasTheRightSize() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let editor = Editor(board: Board(title: "Plan"))
            editor.addPage(.letter, sideways: true, ruling: nil, at: .zero)
            editor.insert(bar(100, 100, 288, 72))
            let session = PrintSession(editor, paper: .letter)
            session.way = .frames
            let sheets = try #require(session.sheets)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let file = root.appending(path: "sheets.pdf")
            _ = try await BoardExport(session.content.board, images: [:]).print(sheets, to: file) { _ in }
            let operation = try #require(Printing.operation(for: file, named: "Plan", on: .letter))
            let paper = root.appending(path: "paper.pdf")
            (operation.showsPrintPanel, operation.showsProgressPanel) = (false, false)
            operation.printInfo.jobDisposition = .save
            operation.printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = paper
            #expect(operation.run())
            let page = try #require(CGPDFDocument(paper as CFURL)?.page(at: 1))
            let bitmap = try #require(
                CGContext(
                    data: nil, width: 792, height: 792, bitsPerComponent: 8, bytesPerRow: 792,
                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            bitmap.setFillColor(gray: 1, alpha: 1)
            bitmap.fill(CGRect(x: 0, y: 0, width: 792, height: 792))
            bitmap.drawPDFPage(page)
            let bytes = try #require(bitmap.data).assumingMemoryBound(to: UInt8.self)
            let dark = (0..<792 * 792).filter { bytes[$0] < 100 }
            let (columns, rows) = (Set(dark.map { $0 % 792 }), Set(dark.map { $0 / 792 }))
            // Four inches by one, whichever way up the printer takes the page.
            #expect([columns.count, rows.count].sorted() == [72, 288])
        }
    #endif
}
