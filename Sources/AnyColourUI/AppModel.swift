import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Observation

/// What the library sidebar is showing.
public enum LibraryFilter: Hashable, Sendable {
    case all, favorites, toDo, recentlyDeleted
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
    public internal(set) var images: Artwork = [:]
    public var error: String?
    public var filter = LibraryFilter.all {
        didSet {
            if filter == .toDo, oldValue != .toDo { toDos.begin() }
            Task { await refresh() }
        }
    }
    public var sort = BoardSort.modified { didSet { Task { await refresh() } } }
    public var query = "" { didSet { Task { await refresh() } } }
    /// Size of the canvas on screen, reported by the platform view.
    public var viewSize = CGSize(width: 800, height: 600)

    /// The scene being presented, as an index into the board's scenes.
    public internal(set) var presenting: Int?
    /// The second screen.
    let audience = AudienceScreen()
    /// What to do about covers in a file, asked when there are any.
    let coverQuestion = CoverQuestion()
    /// When the facilitation timer runs out.
    public internal(set) var timerEnd: Date?
    /// The live session with other devices, if there is one.
    public internal(set) var collaboration: CollaborationSession?
    /// The address last joined by, for when the connection drops. Forgotten when the app quits.
    var joinAddress = ""
    /// The microphone. Replaced in tests.
    var recorder: any VoiceRecorder = Microphone()
    /// The voice note being recorded, if one is.
    var recording: VoiceRecording?
    /// Pens kept for every board.
    var favoritePens: FavoritePens
    /// Text styles kept for every board.
    var textStyles: TextStyleBook
    /// Where each board was left.
    @ObservationIgnored var places: BoardPlaces
    /// The person's own shapes, by name.
    var myShapes: [MyShape] = []
    /// The voice note or video playing on the board, if one is.
    var playback: MediaPlayback?
    /// The web page showing on the board, if one is.
    let web = WebStage()
    /// PDFs waiting for their pages to be chosen, and what PDFs say.
    let pdfs = PDFDesk()
    /// Keeps the library the same on the person's other devices.
    public let syncing: SyncSession
    /// Exports of the open board.
    let work = LongTask()
    /// Backups, and exports of the whole library.
    let archive: ArchiveSession
    /// Files of the boards that other apps can open.
    package let readable: ReadableSession
    /// Where the boards are, and how old the copies.
    let copies: CopySession
    /// What takes the space, and making it less.
    let storage: StorageSession
    /// What is still to be done on all the boards.
    let toDos: ToDoSession
    /// Choosing what a new board starts with.
    let starting = BoardStart()
    /// Passwords and keys of encrypted boards.
    let vault: VaultSession
    /// How often the app has left the screen.
    var departures = 0
    /// The library's entry for the open board, whatever the library is showing.
    private(set) var openInfo: BoardInfo?
    let scratch: Scratch
    /// Boards being opened or on screen, which sync leaves alone or changes through the editor.
    private var held: [UUID] = []
    /// Whether there may be words on the clipboard.
    var clipboardHoldsWords = false
    /// Files opened from other apps, on their way in.
    var arrivals = ArrivalQueue()
    let library: Library
    let root: URL
    let inkText = InkText()
    /// What has been learnt of the owner's handwriting.
    let writing: WritingCoach
    @ObservationIgnored var saving: Task<Void, Never>?
    @ObservationIgnored var savedRevision = 0
    /// How saves are spaced out. Shorter in tests.
    @ObservationIgnored var pace = SavePace()
    /// `nil` until the open board has been saved once.
    @ObservationIgnored var lastSave: ContinuousClock.Instant?
    /// The wait for a pause, which ends early when somebody needs the save.
    @ObservationIgnored var resting: Task<Void, Never>?
    @ObservationIgnored var isSavingNow = false
    /// Small renderings of boards, remembered until the board changes.
    var thumbnails: [UUID: (modified: Date, image: CGImage?)] = [:]
    /// Small renderings of the person's own shapes, by the file they are in.
    @ObservationIgnored var shapePictures: [String: CGImage] = [:]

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
        places = Self.places(in: root)
        syncing = SyncSession(library: library, directory: root.appending(path: "Sync"))
        writing = WritingCoach(url: root.appending(path: "Handwriting.json"))
        inkText.recognize = { [writing] in try await writing.text($0) }
        writing.onLearning = { [inkText] in inkText.forget() }
        archive = ArchiveSession(library: library, directory: root.appending(path: "Backup"))
        readable = ReadableSession(library: library, directory: root.appending(path: "Readable"))
        copies = CopySession(file: root.appending(path: "copies.json"))
        storage = StorageSession(library: library, work: archive.work)
        toDos = ToDoSession(
            library: library,
            reminders: ReminderSession(settings: root.appending(path: "reminders.json"), center: SystemReminders()))
        syncing.model = self
        archive.model = self
        readable.model = self
        copies.model = self
        storage.model = self
        toDos.model = self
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
        await checkHeldPicture()
        await showShapes()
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
            case .all, .toDo, .recentlyDeleted: break
            }
        }
        boards = list
        await copies.follow()
        toDos.follow()
    }

    func attempt(_ action: () async throws -> Void) async {
        do { try await action() } catch { self.error = Self.words(for: error) }
        libraryChanged()
        await refresh()
    }

    /// Others are told of what has changed here.
    func libraryChanged() {
        syncing.schedule()
        readable.schedule()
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
            (savedRevision, lastSave) = (0, nil)
            let opened = CanvasController(editor: Editor(board: board))
            enter(board, in: opened)
            opened.checkBoxFinder = BoardRenderer.checkBox(in:at:reach:)
            opened.strokeCutter = Stroke.cutter
            opened.onTouch = { [readable] in readable.touched() }
            (opened.styles, opened.pens) = (savedStyles(), savedPens())
            (controller, openID, openInfo) = (opened, board.id, info)
            watch(opened.editor)
            rememberPens(of: opened)
            // Another board has other pages.
            if audience.mode == .wholePage { showAudience(.wholePage) }
        }
        // Not opened after all, so sync may have it back.
        if controller == nil { await close() }
    }

    public func close() async {
        stopPlayback()
        closeWebPage()
        pdfs.waiting = []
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
        guard !released.isEmpty else { return }
        archive.boardClosed()
        readable.schedule()
    }
}
