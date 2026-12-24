import AnyColourCore
import Foundation
import Observation

/// What the person chose for backups.
struct BackupSettings: Codable, Equatable {
    static let counts = 1...30

    var folder: ChosenFolder?
    var isDaily = false
    var keep = 5
    var includesLocked = false
    /// When a backup last came out without some boards that are damaged. It is not the last backup, but the day has
    /// had its one.
    var incomplete: Date?
    /// Marks this library's backups, so that it never deletes another's.
    var maker = UUID()

    var options: LibraryBackup.Options {
        LibraryBackup.Options(maker: maker, keep: Self.counts.clamp(keep), includesLocked: includesLocked)
    }
}

/// Backups of the whole library, and exports of it: when, where to, and how it went.
@MainActor
@Observable
public final class ArchiveSession {
    enum Panel: Identifiable {
        case backup, restore
        var id: Self { self }
    }

    var panel: Panel?
    var isChoosingExportFolder = false
    /// For a first backup folder, asked for from the library.
    var isChoosingCopyFolder = false
    let work = LongTask()
    private(set) var settings: BackupSettings
    /// Why the last backup failed.
    private(set) var problem: String?
    /// What the last backup left out.
    private(set) var remarks: [String] = []
    /// The folder being looked through for backups, and what is in it.
    private(set) var browsing: ChosenFolder?
    private(set) var found: LibraryBackup.Listing?
    /// Why looking for backups or restoring one failed. Shown in the sheet, over which no alert can open.
    private(set) var trouble: String?
    /// What to say once the sheet has gone.
    @ObservationIgnored private var pending: LongTask.Notice?
    /// The daily backup, while it is being made.
    @ObservationIgnored private(set) var daily: Task<Void, Never>?

    /// The app whose library this is.
    @ObservationIgnored weak var model: AppModel?
    /// Replaced in tests.
    @ObservationIgnored var now: () -> Date = { Date() }
    @ObservationIgnored let library: Library
    @ObservationIgnored private let file: URL

    init(library: Library, directory: URL) {
        self.library = library
        file = directory.appending(path: "settings.json")
        settings =
            (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(BackupSettings.self, from: $0) }
            ?? BackupSettings()
    }

    // MARK: Choices

    /// Changes the settings and remembers them.
    func change(_ body: (inout BackupSettings) -> Void) {
        var next = settings
        body(&next)
        do {
            var directory = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            // An iPad set up from this one's own backup is another library, and must not delete this one's copies.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            try JSONEncoder().encode(next).write(to: file, options: .atomic)
            settings = next
        } catch {
            problem = "The settings could not be saved: \(error.localizedDescription)"
        }
    }

    /// Uses a folder from the system's folder picker for backups.
    func choose(_ url: URL) {
        do {
            let folder = try settings.folder?.chosenAgain(at: url) ?? ChosenFolder(url)
            problem = nil
            change { $0.folder = folder }
        } catch {
            problem = "That folder cannot be used: \(error.localizedDescription)"
        }
    }

    /// Keeps a copy of the library in a folder from now on: one at once, and one a day.
    func keepCopies(in url: URL) async {
        choose(url)
        guard problem == nil else {
            if !isWatched { model?.error = problem }
            return
        }
        change { $0.isDaily = true }
        await backUp()
    }

    /// Anyone who can open the folder can read what is in it, so only the owner decides that.
    func includeLocked(_ isOn: Bool) async {
        if isOn, let model, await !model.authenticate("Include locked boards in backups") { return }
        change { $0.includesLocked = isOn }
    }

    // MARK: Backing up

    func backUp() async { await backUp(isDaily: false) }

    /// Makes the backup of the day once a board is closed.
    func boardClosed() {
        guard settings.isDaily, let folder = settings.folder, daily == nil, !work.isRunning,
            ![folder.lastUse, settings.incomplete].compactMap(\.self)
                .contains(where: { Calendar.current.isDate($0, inSameDayAs: now()) })
        else { return }
        daily = Task {
            await backUp(isDaily: true)
            daily = nil
        }
    }

    private func backUp(isDaily: Bool) async {
        guard let chosen = settings.folder else { return }
        #if os(iOS)
            let time = BackgroundTime("Backup")
            defer { time.end() }
        #endif
        let hadProblem = problem != nil
        do {
            await model?.flush()
            let backup = LibraryBackup(library)
            let options = settings.options
            let made = try await open(chosen) { url in
                try await self.work.run("Backing Up…", isQuiet: isDaily) { progress in
                    try await backup.make(in: url, options, progress: progress)
                }
            } moved: { folder in
                self.change { $0.folder = folder }
            }
            note(made)
            (problem, remarks) = (nil, Self.remarks(on: made))
            if !isDaily, !isWatched {
                let title = made.isComplete ? "Backup Finished" : "Backup Incomplete"
                work.notice = LongTask.Notice(
                    title: title, message: ([Self.count(made.boards.count) + "."] + remarks).joined(separator: "\n"))
            }
        } catch is CancellationError {
            // Nothing is left of it, and the last one is still there.
        } catch {
            problem = error.localizedDescription
            change { $0.folder?.trouble = CopyTrouble(error, in: chosen.place) }
            // Said once, not after every board, but never kept quiet: people count on backups.
            if !isWatched, !(isDaily && hadProblem) {
                model?.error = "The library could not be backed up. \(error.localizedDescription)"
            }
        }
    }

    /// Only a backup with every board in it that can be is the last backup.
    private func note(_ made: Backup) {
        let damaged = made.leftOut.count { $0.reason == .damaged }
        change {
            if made.isComplete {
                $0.folder?.lastUse = made.date
                $0.folder?.boards = Set(made.boards.map(\.id))
            }
            $0.folder?.trouble = made.isComplete ? nil : .damaged(damaged)
            $0.incomplete = made.isComplete ? nil : made.date
        }
    }

    /// A sheet that shows how backups go is open. No alert could open over it.
    private var isWatched: Bool { panel == .backup || model?.copies.isShown == true }

    // MARK: Restoring

    /// Lists the backups in the folder used for them, until another is chosen.
    func browse() async {
        guard let folder = browsing ?? settings.folder else { return }
        do {
            (found, trouble) = (try await open(folder) { try await LibraryBackup.list(in: $0) }, nil)
        } catch {
            (found, trouble) = (nil, error.localizedDescription)
        }
    }

    func browse(_ url: URL) async {
        do { browsing = try ChosenFolder(url) } catch {
            trouble = "That folder cannot be used: \(error.localizedDescription)"
            return
        }
        await browse()
    }

    /// The sheet has gone.
    func panelClosed() {
        (browsing, found, trouble) = (nil, nil, nil)
        if let pending { work.notice = pending }
        pending = nil
    }

    /// Adds copies of some boards of a backup to the library, and the shapes in it that are not in My Shapes.
    func restore(_ backup: Backup, boards: Set<UUID>, withShapes: Bool) async {
        guard let folder = browsing ?? settings.folder else { return }
        let engine = LibraryBackup(library)
        do {
            let report = try await open(folder) { _ in
                try await self.work.run("Restoring…", isQuiet: false) { progress in
                    try await engine.restore(backup, boards: boards, withShapes: withShapes, progress: progress)
                }
            }
            var lines = report.damaged.map { "“\($0)” is damaged in this backup, so it was left out." }
            if withShapes { lines.insert(Self.words(forShapes: report.shapes), at: 0) }
            if let name = report.folder { lines.insert("They are in the folder “\(name)”.", at: 0) }
            let title = boards.isEmpty ? "Shapes Restored" : "\(Self.count(report.restored)) Restored"
            pending = LongTask.Notice(title: title, message: lines.joined(separator: "\n"))
            if panel == nil { panelClosed() } else { panel = nil }
        } catch is CancellationError {
            // The boards that were already added are whole, and stay.
        } catch {
            trouble = error.localizedDescription
        }
        model?.syncing.schedule()
        await model?.refresh()
    }

    // MARK: Helpers

    /// Uses a folder this once.
    func open<T>(_ folder: ChosenFolder, _ body: (URL) async throws -> T) async throws -> T {
        try await open(folder, body) { _ in
            // It is not remembered, so neither is where it went.
        }
    }

    /// Uses a folder while there is permission to. `moved` is given a fresh bookmark when the old one is out of date.
    private func open<T>(
        _ folder: ChosenFolder, _ body: (URL) async throws -> T, moved: (ChosenFolder) -> Void
    ) async throws -> T {
        let (url, isStale) = try await folder.resolve()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if isStale, let fresh = try? folder.chosenAgain(at: url) { moved(fresh) }
        return try await body(url)
    }

    static func count(_ boards: Int) -> String { boards == 1 ? "1 Board" : "\(boards) Boards" }

    private static func words(forShapes added: Int) -> String {
        switch added {
        case 0: "Nothing was missing from My Shapes."
        case 1: "1 shape was added to My Shapes."
        default: "\(added) shapes were added to My Shapes."
        }
    }

    static func remarks(on backup: Backup) -> [String] {
        lines(backup.leftOut)
            + backup.missingFiles.map { "“\($0)” is missing a picture or file, and was backed up without." }
    }

    static func lines(_ leftOut: [LeftOutBoard]) -> [String] {
        leftOut.map { board in
            switch board.reason {
            case .locked: "“\(board.title)” is locked, so it was left out."
            case .damaged: "“\(board.title)” is damaged, so it was left out."
            }
        }
    }
}

private extension ClosedRange<Int> {
    func clamp(_ value: Int) -> Int { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
