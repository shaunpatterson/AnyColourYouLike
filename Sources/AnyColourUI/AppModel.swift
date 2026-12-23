import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Observation

/// What the library sidebar is showing.
public enum LibraryFilter: Hashable, Sendable {
    case all, favorites, recentlyDeleted
    case folder(UUID)
}

@preconcurrency
@MainActor
@Observable
public final class AppModel {
    public private(set) var boards: [BoardInfo] = []
    public private(set) var folders: [Folder] = []
    public private(set) var controller: CanvasController?
    /// Decoded pictures of the open board, by asset name.
    public private(set) var images: [String: CGImage] = [:]
    public var error: String?
    public var filter = LibraryFilter.all { didSet { Task { await refresh() } } }
    public var sort = BoardSort.modified { didSet { Task { await refresh() } } }
    public var query = "" { didSet { Task { await refresh() } } }
    /// Size of the canvas on screen, reported by the platform view.
    public var viewSize = CGSize(width: 800, height: 600)

    private let library: Library
    private var saving: Task<Void, Never>?
    private var savedRevision = 0
    /// Small renderings of boards, remembered until the board changes.
    private var thumbnails: [UUID: (modified: Date, image: CGImage?)] = [:]

    public var editor: Editor? { controller?.editor }

    public init(root: URL) throws {
        library = try Library(root: root)
    }

    /// `ANYCOLOUR_LIBRARY` points tests at a throwaway directory.
    public static func defaultRoot() -> URL {
        if let path = ProcessInfo.processInfo.environment["ANYCOLOUR_LIBRARY"] {
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        return URL.applicationSupportDirectory.appending(path: "AnyColour", directoryHint: .isDirectory)
    }

    public func refresh() async {
        folders = await library.folders
        var list: [BoardInfo] =
            if query.isEmpty {
                await library.boards(deleted: filter == .recentlyDeleted, sortedBy: sort)
            } else {
                await library.search(query)
            }
        if query.isEmpty {
            switch filter {
            case .favorites: list = list.filter(\.favorite)
            case .folder(let id): list = list.filter { $0.folder == id }
            case .all, .recentlyDeleted: break
            }
        }
        boards = list
    }

    private func attempt(_ action: () async throws -> Void) async {
        do { try await action() } catch { self.error = String(describing: error) }
        await refresh()
    }

    // MARK: Open board

    public func open(_ id: UUID) async {
        await close()
        await attempt {
            let board = try await library.open(id)
            let store = await library.store(for: id)
            var loaded: [String: CGImage] = [:]
            for case .picture(let picture) in board.items.map(\.content) {
                loaded[picture.asset] = Exporter.decode(try await store.asset(picture.asset))
            }
            images = loaded
            savedRevision = 0
            let opened = CanvasController(editor: Editor(board: board))
            if let area = Exporter.contentRect(board) {
                opened.viewport.show(area, viewWidth: viewSize.width, viewHeight: viewSize.height)
                opened.viewport.zoom = min(1, opened.viewport.zoom)
            }
            controller = opened
            watch(opened.editor)
        }
    }

    public func close() async {
        await flush()
        controller = nil
        images = [:]
    }

    /// Saves after every change. Changes made while a save runs are picked up by the next pass.
    private func watch(_ editor: Editor) {
        withObservationTracking {
            _ = editor.revision
        } onChange: { [weak self, id = ObjectIdentifier(editor)] in
            Task { @MainActor in
                guard let self, let editor = self.editor, ObjectIdentifier(editor) == id else { return }
                self.startSaving()
                self.watch(editor)
            }
        }
    }

    private func startSaving() {
        guard saving == nil else { return }
        saving = Task {
            while let editor, editor.revision != savedRevision {
                let revision = editor.revision
                do {
                    try await library.save(editor.board)
                } catch {
                    self.error = "Could not save: \(error)"
                    break
                }
                savedRevision = revision
            }
            saving = nil
            await refresh()
        }
    }

    /// Returns once everything changed so far is on disk.
    public func flush() async {
        startSaving()
        await saving?.value
    }

    // MARK: Library

    public func newBoard() async {
        await attempt {
            var folder: UUID?
            if case .folder(let id) = filter { folder = id }
            let board = try await library.create(title: "Untitled", folder: folder)
            query = ""
            if filter == .recentlyDeleted || filter == .favorites { filter = .all }
            await open(board.id)
        }
    }

    public func duplicate(_ id: UUID) async {
        await flush()
        await attempt { try await library.duplicate(id) }
    }

    public func rename(_ id: UUID, to title: String) async {
        if editor?.board.id == id {
            editor?.rename(title)
            await flush()
        } else {
            await attempt { try await library.rename(id, to: title) }
        }
    }

    public func setFavorite(_ id: UUID, _ favorite: Bool) async {
        await attempt { try await library.setFavorite(id, favorite) }
    }

    public func move(_ id: UUID, to folder: UUID?) async { await attempt { try await library.move(id, to: folder) } }

    public func delete(_ id: UUID) async {
        if editor?.board.id == id { await close() }
        await attempt { try await library.delete(id) }
    }

    public func restore(_ id: UUID) async { await attempt { try await library.restore(id) } }

    public func deletePermanently(_ id: UUID) async { await attempt { try await library.deletePermanently(id) } }

    public func createFolder(named name: String) async {
        var parent: UUID?
        if case .folder(let id) = filter { parent = id }
        await attempt { try await library.createFolder(name: name, parent: parent) }
    }

    public func renameFolder(_ id: UUID, to name: String) async {
        await attempt { try await library.renameFolder(id, to: name) }
    }

    public func deleteFolder(_ id: UUID) async {
        if filter == .folder(id) { filter = .all }
        await attempt { try await library.deleteFolder(id) }
    }

    /// A picture of everything on the board, or `nil` when it is empty.
    public func thumbnail(for info: BoardInfo) async -> CGImage? {
        if let cached = thumbnails[info.id], cached.modified == info.modified { return cached.image }
        var image: CGImage?
        if let board = try? await library.open(info.id) {
            let store = await library.store(for: info.id)
            var pictures: [String: CGImage] = [:]
            for case .picture(let picture) in board.items.map(\.content) {
                pictures[picture.asset] = (try? await store.asset(picture.asset)).flatMap(Exporter.decode)
            }
            image = (try? Exporter.png(board, images: pictures, longestSide: 320)).flatMap(Exporter.decode)
        }
        thumbnails[info.id] = (info.modified, image)
        return image
    }

    // MARK: Insert and export

    /// The board rectangle now visible.
    public var visibleRect: Rect? {
        guard let viewport = controller?.viewport else { return nil }
        return Rect(
            viewport.origin, viewport.toBoard(Point(x: viewSize.width, y: viewSize.height)))
    }

    private func centred(width: Double, height: Double) -> Rect {
        let center = visibleRect?.center ?? .zero
        return Rect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }

    /// Places an image, or each page of a PDF, in the middle of the view.
    public func insertFile(_ data: Data) async {
        guard let editor else { return }
        let pages = PDFPages.render(data) ?? [data]
        var offset = 0.0
        await attempt {
            for page in pages {
                guard let image = Exporter.decode(page) else {
                    error = "That file is not an image or PDF."
                    return
                }
                let asset = try await library.store(for: editor.board.id).addAsset(page)
                images[asset] = image
                let width = min(480, Double(image.width))
                let height = width * Double(image.height) / Double(image.width)
                var frame = centred(width: width, height: height)
                frame.x += offset
                offset += width + 24
                editor.insert(.picture(Picture(frame: frame, asset: asset)))
            }
        }
        controller?.tool = .select
    }

    public func insertTable() {
        controller?.tool = .select
        editor?.insert(.table(Table(frame: centred(width: 360, height: 160), rows: 4, columns: 3)))
    }

    public func insertLink(_ address: String) {
        guard let url = URL(string: address.contains("://") ? address : "https://\(address)"),
            let host = url.host()
        else {
            error = "That is not a web address."
            return
        }
        controller?.tool = .select
        editor?.insert(.link(LinkCard(frame: centred(width: 280, height: 64), url: url.absoluteString, title: host)))
    }

    public func show(_ rect: Rect) {
        controller?.viewport.show(rect, viewWidth: viewSize.width, viewHeight: viewSize.height)
    }

    public func zoomToFit() {
        if let board = editor?.board, let area = Exporter.contentRect(board) { show(area) }
    }

    public func zoom(by factor: Double) {
        controller?.viewport.zoom(by: factor, at: Point(x: viewSize.width / 2, y: viewSize.height / 2))
    }

    public func exportPDF() -> Data? { export { try Exporter.pdf($0, images: images) } }

    public func exportPNG() -> Data? { export { try Exporter.png($0, images: images) } }

    private func export(_ render: (Board) throws -> Data) -> Data? {
        guard let board = editor?.board else { return nil }
        do { return try render(board) } catch {
            self.error = "Nothing to export."
            return nil
        }
    }
}
