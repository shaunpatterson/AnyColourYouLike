import AnyColourCore
import Foundation
import Observation

/// When to sync, with which folder, and how it went.
@MainActor
@Observable
public final class SyncSession {
    /// Changes tend to come together, so they are sent together.
    private static let settling = Duration.seconds(5)
    /// How soon to look again for files that were still on their way. Doubles each time.
    private static let firstRetry = Duration.seconds(15)
    private static let doublings = 4

    /// A folder that already has boards in it, before anything is synced with it.
    struct Offer: Equatable {
        var folder: ChosenFolder
        var survey: SyncSurvey
    }

    private(set) var choice: ChosenFolder?
    /// Seeing what is in a folder, which may be on a slow server.
    private(set) var isLooking = false
    /// Waiting for the person to agree.
    private(set) var offer: Offer?
    /// Turned off since the app started.
    private(set) var hasStopped = false
    /// How many boards the folder has, from every device, once that is known.
    private(set) var inFolder: Int?
    private(set) var isSyncing = false
    /// Files still on their way from other devices.
    private(set) var waiting = 0
    /// Why the last sync failed.
    private(set) var problem: String?
    /// What the last sync left out.
    private(set) var notes: [String] = []
    /// Locked boards that other devices may still have in the folder, for anybody there to read.
    private(set) var exposed: Set<UUID> = []
    var isShowingSettings = false

    /// The app whose library this is.
    @ObservationIgnored weak var model: AppModel?
    @ObservationIgnored let engine: LibrarySync
    @ObservationIgnored private let settings: URL
    @ObservationIgnored private var scheduled: Task<Void, Never>?
    @ObservationIgnored private var running: Task<Void, Never>?
    @ObservationIgnored private var needsAnother = false
    @ObservationIgnored private var retries = 0

    /// The chosen folder's name; `nil` while sync is off.
    var folderName: String? { choice?.name }
    var lastSync: Date? { choice?.lastUse }
    var isScheduled: Bool { scheduled != nil }

    init(library: Library, directory: URL) {
        engine = LibrarySync(library: library, directory: directory)
        settings = directory.appending(path: "folder.json")
        choice = (try? Data(contentsOf: settings)).flatMap {
            try? JSONDecoder().decode(ChosenFolder.self, from: $0)
        }
    }

    /// Looks at a folder from the system's folder picker, and starts at once unless there are boards in it.
    func consider(_ url: URL) async {
        (offer, isLooking) = (nil, true)
        await attempt {
            let folder = try ChosenFolder(url)
            let survey = try await self.survey(folder)
            self.isLooking = false
            if survey == SyncSurvey() {
                try await self.start(with: folder)
            } else {
                self.offer = Offer(folder: folder, survey: survey)
            }
        }
        isLooking = false
    }

    func accept() async {
        guard let offer else { return }
        self.offer = nil
        await attempt { try await self.start(with: offer.folder) }
    }

    func decline() { offer = nil }

    /// Starts syncing with a folder, whatever is in it.
    func choose(_ url: URL) async { await attempt { try await self.start(with: ChosenFolder(url)) } }

    private func attempt(_ work: () async throws -> Void) async {
        do { try await work() } catch {
            problem = "That folder cannot be used: \(error.localizedDescription)"
        }
    }

    private func survey(_ folder: ChosenFolder) async throws -> SyncSurvey {
        try await paused { [engine] in
            let (url, _) = try await folder.resolve()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return try await engine.survey(url)
        }
        .get()
    }

    private func start(with folder: ChosenFolder) async throws {
        try await paused {
            try await self.engine.begin()
            try self.remember(folder)
            (self.problem, self.hasStopped, self.inFolder, self.retries) = (nil, false, nil, 0)
        }
        .get()
        await syncNow()
    }

    /// The boards stay here, and the folder stays as it is for the other devices.
    func stop() {
        scheduled?.cancel()
        hasStopped = choice != nil
        (scheduled, choice, problem, notes, waiting, needsAnother) = (nil, nil, nil, [], 0, false)
        (offer, inFolder) = (nil, nil)
        try? FileManager.default.removeItem(at: settings)
    }

    /// Syncs soon, together with whatever else changes until then.
    func schedule() { schedule(after: Self.settling) }

    /// Returns once everything changed so far has been synced, or has failed to.
    func syncNow() async {
        guard choice != nil else { return }
        if let running {
            needsAnother = true
            await running.value
            return
        }
        let work = Task {
            repeat {
                needsAnother = false
                await pass()
            } while needsAnother
            running = nil
        }
        running = work
        await work.value
    }

    /// Does `work` while no sync is running. One asked for meanwhile waits. Cancelling this cancels `work`.
    func paused<T: Sendable>(_ work: @escaping @MainActor () async throws -> T) async -> Result<T, any Error> {
        while let running { await running.value }
        let pause = Task { @MainActor in
            defer { running = nil }
            return try await work()
        }
        running = Task { _ = await pause.result }
        let result = await withTaskCancellationHandler {
            await pause.result
        } onCancel: {
            pause.cancel()
        }
        if needsAnother { await syncNow() }
        return result
    }

    private func schedule(after delay: Duration) {
        guard choice != nil, scheduled == nil else { return }
        scheduled = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            scheduled = nil
            await syncNow()
        }
    }

    private func pass() async {
        guard let model, let started = choice else { return }
        isSyncing = true
        defer { isSyncing = false }
        await model.flush()
        scheduled?.cancel()
        scheduled = nil
        do {
            let (folder, isStale) = try await started.resolve()
            let scoped = folder.startAccessingSecurityScopedResource()
            defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
            let report = try await engine.sync(with: folder, screen: model.syncScreen)
            // Turned off, or given another folder, in the meantime.
            guard var current = choice, current == started else { return }
            if isStale { current = try current.chosenAgain(at: folder) }
            (current.lastUse, current.boards, current.trouble) = (report.date, report.sent, nil)
            try remember(current)
            (problem, notes, waiting) = (nil, report.problems, report.waiting)
            (exposed, inFolder) = (report.exposed, report.inFolder)
            lookAgain()
        } catch {
            let cause = error as? WriteError == .unavailable ? SyncError.folderUnavailable : error
            if var current = choice, current == started {
                problem = cause.localizedDescription
                current.trouble = CopyTrouble(cause, in: current.place)
                // Not being able to write that down either changes nothing: the problem is shown.
                try? remember(current)
            }
        }
        await model.showSynced()
    }

    /// Nothing tells the app when another service has finished a download.
    private func lookAgain() {
        retries = waiting == 0 ? 0 : min(retries + 1, Self.doublings)
        if retries > 0 { schedule(after: Self.firstRetry * (1 << (retries - 1))) }
    }

    private func remember(_ next: ChosenFolder) throws {
        try FileManager.default.createDirectory(
            at: settings.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(next).write(to: settings, options: .atomic)
        choice = next
    }
}
