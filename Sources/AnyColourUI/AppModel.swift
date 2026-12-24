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
    public internal(set) var images: [String: CGImage] = [:]
    public var error: String?
    public var filter = LibraryFilter.all { didSet { Task { await refresh() } } }
    public var sort = BoardSort.modified { didSet { Task { await refresh() } } }
    public var query = "" { didSet { Task { await refresh() } } }
    /// Size of the canvas on screen, reported by the platform view.
    public var viewSize = CGSize(width: 800, height: 600)

    /// The scene being presented, as an index into the board's scenes.
    public internal(set) var presenting: Int?
    /// When the facilitation timer runs out.
    public internal(set) var timerEnd: Date?
    /// The live session with other devices, if there is one.
    public internal(set) var collaboration: CollaborationSession?
    /// The microphone. Replaced in tests.
    var recorder: any VoiceRecorder = Microphone()
    /// The voice note being recorded, if one is.
    var recording: VoiceRecording?
    /// Pens kept for every board.
    var favoritePens: FavoritePens
    /// Text styles kept for every board.
    var textStyles: TextStyleBook
    /// The voice note or video playing on the board, if one is.
    var playback: MediaPlayback?
    /// Keeps the library the same on the person's other devices.
    public let syncing: SyncSession
    /// Exports of the open board.
    let work = LongTask()
    /// Backups, and exports of the whole library.
    let archive: ArchiveSession
    /// Passwords and keys of encrypted boards.
    let vault: VaultSession
    /// How often the app has left the screen.
    var departures = 0
    /// The library's entry for the open board, whatever the library is showing.
    private(set) var openInfo: BoardInfo?
    let scratch: Scratch
    /// Boards being opened or on screen, which sync leaves alone or changes through the editor.
    private var held: [UUID] = []
    /// Files opened from other apps, on their way in.
    var arrivals = ArrivalQueue()
    let library: Library
    let root: URL
    let inkText = InkText()
    /// What has been learnt of the owner's handwriting.
    let writing: WritingCoach
    private var saving: Task<Void, Never>?
    private var savedRevision = 0
    /// Small renderings of boards, remembered until the board changes.
    var thumbnails: [UUID: (modified: Date, image: CGImage?)] = [:]

    public var editor: Editor? { controller?.editor }
    /// The open board. Unlike `editor.board.id`, it does not count as changed when something on the board is.
    private(set) var openID: UUID?

    /// Confirms the device owner before a locked board is shown. Replaced in tests.
    public var authenticate: (String) async -> Bool = OwnerCheck.device

    public convenience init(root: URL) throws { try self.init(root: root, keys: DeviceKeychain()) }

    init(root: URL, keys: any BoardKeyKeeper) throws {
        library = try Library(root: root)
        vault = VaultSession(keys: keys)
        self.root = root
        scratch = Scratch(for: root)
        textStyles = Self.textStyles(in: root)
        favoritePens = Self.favoritePens(in: root)
        syncing = SyncSession(library: library, directory: root.appending(path: "Sync"))
        writing = WritingCoach(url: root.appending(path: "Handwriting.json"))
        inkText.recognize = { [writing] in try await writing.text($0) }
        writing.onLearning = { [inkText] in inkText.forget() }
        archive = ArchiveSession(library: library, directory: root.appending(path: "Backup"))
        syncing.model = self
        archive.model = self
        library.purgedEncrypted.forEach(keys.remove)
        warnOfReadable(library.foundReadable)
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
        openInfo = if let id = editor?.board.id { await library.info(id) } else { nil }
        var list: [BoardInfo] =
            if query.isEmpty {
                await library.boards(deleted: filter == .recentlyDeleted, sortedBy: sort)
            } else {
                await searchBoards(query)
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

    func attempt(_ action: () async throws -> Void) async {
        do { try await action() } catch { self.error = Self.words(for: error) }
        syncing.schedule()
        await refresh()
    }

    // MARK: Open board

    public func open(_ id: UUID) async {
        // Held, so that the key is forgotten if it does not get as far as being shown.
        await library.hold(id)
        let departure = departures
        // Going back to an earlier version opens the board on screen again.
        var isAllowed = editor?.board.id == id
        if !isAllowed { isAllowed = await mayOpen(id, reason: "Open this board") }
        if isAllowed { await openUnlocked(id) }
        // Left while it was being opened.
        if departure != departures { await closeIfLocked() } else { await offerEncryption(of: id) }
        await library.release(id)
    }

    /// Opens a board whose owner has just confirmed.
    func openUnlocked(_ id: UUID) async {
        // First, because closing the same board would forget its key.
        await library.hold(id)
        await close()
        held.append(id)
        await attempt {
            let board = try await library.open(id)
            let store = await library.store(for: id)
            let info = await library.info(id)
            images = await pictures(for: board, in: store)
            savedRevision = 0
            let opened = CanvasController(editor: Editor(board: board))
            if let area = Exporter.contentRect(board) {
                opened.viewport.show(area, viewWidth: viewSize.width, viewHeight: viewSize.height)
                opened.viewport.zoom = min(1, opened.viewport.zoom)
            }
            opened.checkBoxFinder = BoardRenderer.checkBox(in:at:reach:)
            (opened.styles, opened.pens) = (savedStyles(), savedPens())
            (controller, openID, openInfo) = (opened, board.id, info)
            watch(opened.editor)
            rememberPens(of: opened)
        }
        // Not opened after all, so sync may have it back.
        if controller == nil { await close() }
    }

    public func close() async {
        stopPlayback()
        await finishRecording()
        controller?.finishNeatening()
        if let shared = collaboration?.editor, shared === editor { stopCollaboration() }
        await flush()
        (controller, openID) = (nil, nil)
        images = [:]
        presenting = nil
        scratch.removeCopies()
        let released = held
        held = []
        for id in released {
            if await library.info(id)?.locked == true {
                forgetContents(of: id)
                // Nor may a readable file of it be made or stay behind.
                work.cancel()
                scratch.removeExports()
            }
            await library.release(id)
        }
        if !released.isEmpty { archive.boardClosed() }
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
                    self.error = "Could not save: \(Self.words(for: error))"
                    break
                }
                savedRevision = revision
                syncing.schedule()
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
        await withOwner(of: id, reason: "Duplicate this board") {
            let copy = try await library.duplicate(id)
            vault.keep(await library.key(of: copy.id), for: copy.id)
            await library.release(copy.id)
        }
    }

    public func rename(_ id: UUID, to title: String) async {
        if editor?.board.id == id {
            editor?.rename(title)
            await flush()
        } else {
            await withOwner(of: id, reason: "Rename this board") { try await library.rename(id, to: title) }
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

    public func deletePermanently(_ id: UUID) async {
        let isEncrypted = await library.info(id)?.encrypted == true
        await attempt { try await library.deletePermanently(id) }
        if isEncrypted { vault.keys.remove(id) }
    }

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
}
