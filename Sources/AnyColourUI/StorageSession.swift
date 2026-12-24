import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Observation
import UniformTypeIdentifiers

/// What takes the space on this device, and making it less.
@MainActor
@Observable
public final class StorageSession {
    enum Page: Hashable {
        case board(UUID), smaller(UUID)
    }

    struct Row: Identifiable {
        let info: BoardInfo
        let bytes: Int
        var id: UUID { info.id }
    }

    /// Versions older than this many days are old.
    static let daysKept = 30
    /// Pixels along the longest side of the small pictures.
    nonisolated private static let pictureSide = 132

    var isShown = false
    var path: [Page] = []
    /// `nil` until everything has been measured.
    private(set) var found: LibraryStorage?
    /// Largest first.
    private(set) var rows: [Row] = []
    private(set) var deleted: [Row] = []
    /// What the boards that were looked into are made of.
    private(set) var boards: [UUID: BoardStorage] = [:]
    /// Counts the times everything was measured.
    private(set) var measurement = 0

    /// What can be made smaller on the board being looked at.
    var plan: SmallerPlan?
    /// How making a board smaller went.
    var result: String?
    var problem: String?

    /// Shared with backups and exports of the library, as those read what this changes.
    let work: LongTask
    let library: Library
    @ObservationIgnored weak var model: AppModel?
    /// Replaced in tests.
    @ObservationIgnored var now: () -> Date = { Date() }
    @ObservationIgnored var freeSpace: @Sendable () -> Int?

    init(library: Library, work: LongTask) {
        (self.library, self.work) = (library, work)
        freeSpace = { library.freeSpace }
    }

    // MARK: Looking

    /// Measures everything, by the sizes of the files alone.
    func refresh() async {
        await model?.flush()
        let measured = await library.storage()
        func row(_ info: BoardInfo) -> Row { Row(info: info, bytes: measured.boards[info.id] ?? 0) }
        rows = await library.boards(sortedBy: .title).map(row).sorted { $0.bytes > $1.bytes }
        deleted = await library.boards(deleted: true).map(row)
        (found, boards) = (measured, [:])
        measurement += 1
    }

    /// Looks into a board that is on screen in the list. A damaged one shows no more than its size.
    func look(into id: UUID) async {
        guard boards[id] == nil, let contents = try? await library.storage(of: id, kind: Self.part(ofFile:)),
            let info = await library.info(id), !isHidden(info)
        else { return }
        boards[id] = contents
    }

    /// Whether no more than its size may be shown: it is locked, and not open.
    func isHidden(_ info: BoardInfo) -> Bool { info.locked == true && model?.isOpen(info.id) != true }

    func info(_ id: UUID) -> BoardInfo? { rows.first { $0.id == id }?.info }

    /// Forgets what a board holds, as it is locked or gone.
    func forget(board id: UUID) {
        boards[id] = nil
        if plan?.board == id { plan = nil }
    }

    func emptyRecentlyDeleted() async {
        await model?.emptyRecentlyDeleted()
        await refresh()
    }

    /// The sheet has gone. What is being made smaller goes on.
    func closed() { (path, boards, plan, result, problem) = ([], [:], nil, nil, nil) }

    func showOnBoard(_ file: StoredFile, board: UUID) async {
        guard let item = file.items.last else { return }
        isShown = false
        await model?.show(item: item.id, on: board)
    }

    /// A small picture of a file, unless there is nothing to see or a cover hides it.
    func picture(of file: StoredFile, on board: UUID) async -> CGImage? {
        if file.isCovered { return nil }
        let store = await library.store(for: board)
        switch file.part {
        case .pictures:
            guard let data = try? await store.asset(file.asset) else { return nil }
            return await Self.thumbnail(of: data)
        case .pdfs:
            guard let data = try? await store.asset(file.asset) else { return nil }
            let pages = file.items.compactMap { item in
                if case .picture(let picture) = item.content { picture.page } else { nil }
            }
            return await PDFFile.bitmap(in: data, ofPage: pages.first ?? 1, longest: Self.pictureSide)
        case .video:
            guard let name = SmallerVideo.fileName(for: file.names), let folder = try? model?.scratch.makeFolder()
            else { return nil }
            defer { try? FileManager.default.removeItem(at: folder) }
            let url = folder.appending(path: name)
            try? await store.copyAsset(file.asset, to: url)
            return await MediaFiles.poster(at: url)
        case .sound, .files, .drawing, .versions: return nil
        }
    }

    @concurrent
    nonisolated private static func thumbnail(of data: Data) async -> CGImage? {
        Exporter.thumbnail(of: data, side: pictureSide)
    }

    // MARK: Words

    nonisolated static func words(_ bytes: Int) -> String { max(0, bytes).formatted(.byteCount(style: .file)) }

    /// What a file on a board is, going by its name.
    nonisolated static func part(ofFile name: String) -> StoragePart {
        switch MediaKind(fileName: name) {
        case .video: return .video
        case .audio: return .sound
        case nil: break
        }
        if MediaFiles.isVoiceNote(name) { return .sound }
        let type = UTType(filenameExtension: URL(filePath: name).pathExtension)
        return type?.conforms(to: .pdf) == true ? .pdfs : .files
    }
}

extension AppModel {
    /// Opens a board and brings an item on it to the middle of the view.
    func show(item id: UUID, on board: UUID) async {
        if !isOpen(board) { await open(board) }
        guard let controller, isOpen(board), let item = controller.editor.item(id) else { return }
        controller.editingItem = nil
        show(item.bounds.insetBy(-40))
        reveal(item)
        if !controller.editor.board.isVisible(item) {
            controller.editor.selection = []
            error = "This is on a hidden layer. Show the layer to see it."
        }
    }
}
