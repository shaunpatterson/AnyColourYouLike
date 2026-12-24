import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Observation

/// A PDF whose pages are still to be chosen.
struct PDFImport: Identifiable {
    let id = UUID()
    let file: PDFFile
    let data: Data
    /// Where the first page goes.
    let centre: Point
}

/// PDFs on their way in, and the words in those already here.
@MainActor
@Observable
final class PDFDesk {
    /// The first is being asked about.
    var waiting: [PDFImport] = []
    /// Words by asset name and page: a file never changes, so neither do they. Empty for a page without any.
    @ObservationIgnored var words: [String: [Int: String]] = [:]
}

extension PDFFile.Problem {
    var message: String {
        switch self {
        case .damaged: "That PDF is damaged and cannot be opened."
        case .locked: "That PDF is protected with a password. Save a copy without one, then add the copy."
        case .tooLarge: "That PDF is too large. A board can hold PDFs of up to 100 MB."
        }
    }
}

extension AppModel {
    // MARK: Import

    /// A file chosen as an image or PDF. One too large to hold is not read at all.
    func mediaFile(at url: URL) -> Data? {
        if case .file(let data, _) = Incoming.file(at: url) { return data }
        error = "That file could not be read, or is larger than 100 MB."
        return nil
    }

    /// `nil`, and says why, when it cannot be shown. `keepingFile` when it goes on the board as a file card instead.
    func openPDF(_ data: Data, keepingFile: Bool) -> PDFFile? {
        do { return try PDFFile(data) } catch {
            self.error = error.message + (keepingFile ? " It has been added as a file instead." : "")
            return nil
        }
    }

    /// Places the only page of a PDF in the middle of the view, or asks which of several to add.
    func insert(_ file: PDFFile, _ data: Data) async {
        let pdf = PDFImport(file: file, data: data, centre: visibleRect?.center ?? .zero)
        if file.pageCount > 1 { pdfs.waiting.append(pdf) } else { await add([1], .column, of: pdf) }
    }

    /// The only page of a PDF, for placing with whatever came with it. Nothing yet when there are several to ask about.
    func singlePage(of file: PDFFile, _ data: Data, board: UUID, at point: Point) async throws -> [Item.Content] {
        let pdf = PDFImport(file: file, data: data, centre: point)
        guard file.pageCount == 1 else {
            pdfs.waiting.append(pdf)
            return []
        }
        return try await pictures([1], .column, of: pdf, board: board)
    }

    /// Adds the chosen pages as one undo step.
    func add(_ pages: [Int], _ arrangement: PageArrangement, of pdf: PDFImport) async {
        cancel(pdf)
        guard let editor else { return }
        await attempt {
            let made = try await pictures(pages, arrangement, of: pdf, board: editor.board.id)
            guard self.editor === editor else { return }
            guard !made.isEmpty else {
                error = PDFFile.Problem.damaged.message
                return
            }
            let items = made.map { Item(content: $0, meta: ItemMeta(layer: editor.activeLayer)) }
            editor.change { $0.items.append(contentsOf: items) }
            editor.selection = Set(items.map(\.id))
        }
        controller?.tool = .select
    }

    func cancel(_ pdf: PDFImport) { pdfs.waiting.removeAll { $0.id == pdf.id } }

    /// Keeps the PDF in the board, and makes a picture of each page that can be shown.
    private func pictures(
        _ pages: [Int], _ arrangement: PageArrangement, of pdf: PDFImport, board: UUID
    ) async throws -> [Item.Content] {
        let sound = pages.compactMap { page in pdf.file.size(ofPage: page).map { (page, $0) } }
        guard !sound.isEmpty else { return [] }
        let asset = try await library.store(for: board).addAsset(pdf.data)
        images.add(pdf.file, as: asset)
        let sizes = sound.map { Rect(x: 0, y: 0, width: $1.width, height: $1.height) }
        let width = min(480, 2 * (sizes.map(\.width).max() ?? 0))
        return zip(sound, arrangement.frames(for: sizes, width: width, around: pdf.centre)).map { page, frame in
            .picture(Picture(frame: frame, asset: asset, page: page.0))
        }
    }

    // MARK: Export

    /// The PDF pages on the board, or only the selected ones, with what is drawn on them.
    func annotatedPDF(selectionOnly: Bool) -> Data? {
        guard let editor else { return nil }
        do {
            return try Exporter.annotatedPDF(
                editor.board, images: images, chosen: selectionOnly ? editor.selection : nil)
        } catch {
            self.error = selectionOnly ? "Select a PDF page first." : "There are no PDF pages on this board."
            return nil
        }
    }

    // MARK: Words

    private struct PageOnBoard {
        let item: UUID
        let asset: String
        let page: Int
    }

    /// What the PDF pages in sight on a board say, by item. `id` is the board's name in the library.
    func words(onPagesOf board: Board, named id: UUID) async -> [UUID: String] {
        let shown = board.visibleItems.compactMap { item -> PageOnBoard? in
            guard case .picture(let picture) = item.content, let page = picture.page else { return nil }
            return PageOnBoard(item: item.id, asset: picture.asset, page: page)
        }
        let store = shown.isEmpty ? nil : await library.store(for: id)
        for (asset, uses) in Dictionary(grouping: shown, by: \.asset) {
            let unread = Set(uses.map(\.page)).subtracting(pdfs.words[asset].map { Array($0.keys) } ?? [])
            guard !unread.isEmpty, let data = try? await store?.asset(asset) else { continue }
            let found = await PDFFile.words(in: data, onPages: unread)
            if Task.isCancelled { break }
            for page in unread { pdfs.words[asset, default: [:]][page] = found[page] ?? "" }
        }
        return Dictionary(uniqueKeysWithValues: shown.map { ($0.item, pdfs.words[$0.asset]?[$0.page] ?? "") })
    }

    /// The letters in the part of a PDF page that shows, exactly as stored; `nil` for an image or a scan.
    func selectableText(of picture: Picture) -> String? {
        guard let page = picture.page, let text = images.pdf(picture.asset)?.text(onPage: page, in: picture.crop)
        else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    // MARK: Adjustments

    /// Longest side of the image that takes the place of a page whose colours are changed.
    private static let adjustedSide = 4_096

    func pageBitmap(of picture: Picture) -> CGImage? {
        images.pdf(picture.asset)?.bitmap(ofPage: picture.page ?? 1, longest: Self.adjustedSide)
    }

    /// A PDF page as an image file, for changing its pixels; `nil` for a picture that is an image already.
    func pageImage(of picture: Picture) throws -> Data? {
        guard images.pdf(picture.asset) != nil else { return nil }
        guard let png = pageBitmap(of: picture).flatMap(MediaFiles.png) else {
            throw ImageEffects.Failure.cannotRender
        }
        return png
    }

    /// A quarter turn clockwise that keeps the page as it is.
    func turnPage(_ id: UUID) {
        guard let editor else { return }
        editor.selection = [id]
        editor.rotate(by: .pi / 2)
    }
}
