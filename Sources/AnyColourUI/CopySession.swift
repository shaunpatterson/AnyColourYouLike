import AnyColourCore
import Foundation
import Observation

/// Where the boards are: on this device, in backups, and in the folder they are synced with.
@MainActor
@Observable
final class CopySession {
    /// What to open once the page has gone, as one sheet cannot open over another.
    enum Next { case backup, sync }

    #if os(macOS)
        static let device = "Mac"
    #else
        static let device = "iPad"
    #endif

    var isShown = false
    /// Whether the page opens at the readable copies.
    @ObservationIgnored var showsReadable = false
    @ObservationIgnored var next: Next?
    /// The boards on this device but for those in Recently Deleted.
    private var boards: [BoardInfo] = []
    /// Whether it is time to suggest keeping a copy elsewhere.
    private var isDue = false
    @ObservationIgnored private var nudge: CopyNudge
    @ObservationIgnored private let file: URL

    /// Replaced in tests.
    @ObservationIgnored var clock = WallClock()
    /// The app whose library this is.
    @ObservationIgnored weak var model: AppModel?

    init(file: URL) {
        self.file = file
        nudge = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(CopyNudge.self, from: $0) } ?? .init()
    }

    var time: CopyClock { CopyClock(now: clock.now(), calendar: clock.calendar(), locale: clock.locale()) }

    var facts: CopyFacts {
        var known = CopyFacts(device: Self.device)
        known.boards = Set(boards.map(\.id))
        known.locked = Set(boards.lazy.filter { $0.locked == true }.map(\.id))
        known.lastSaved = boards.map(\.modified).max()
        guard let model else { return known }
        known.backup = model.archive.settings.folder?.copy(waiting: 0)
        known.isDaily = model.archive.settings.isDaily
        if model.readable.settings.isOn { known.readable = model.readable.settings.folder?.copy(waiting: 0) }
        known.sync = model.syncing.choice?.copy(waiting: model.syncing.waiting)
        return known
    }

    var isSuggesting: Bool { isDue && !hasFolder }

    private var hasFolder: Bool { model.map { $0.archive.settings.folder != nil || $0.syncing.choice != nil } ?? false }

    /// The library may have changed.
    func follow() async {
        guard let model else { return }
        let current = await model.library.boards()
        if current != boards { boards = current }
        remember { $0.follow(boards: current.count, hasFolder: hasFolder, at: clock.now()) }
    }

    /// Opens the page where readable copies are set up.
    func showReadable() { (showsReadable, isShown) = (true, true) }

    func notNow() { remember { $0.refuse(at: clock.now()) } }

    private func remember(_ change: (inout CopyNudge) -> Void) {
        let old = nudge
        change(&nudge)
        let due = nudge.isDue(boards: boards.count, at: clock.now())
        if due != isDue { isDue = due }
        guard nudge != old else { return }
        // If it cannot be written, the worst that happens is being asked once more.
        try? JSONEncoder().encode(nudge).write(to: file, options: .atomic)
    }

    /// The page has gone.
    func pageClosed() {
        switch next {
        case .backup: model?.archive.panel = .backup
        case .sync: model?.syncing.isShowingSettings = true
        case nil: break
        }
        (next, showsReadable) = (nil, false)
    }
}
