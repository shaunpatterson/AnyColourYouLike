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

    private var choice: ChosenFolder?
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

    /// Starts syncing with a folder from the system's folder picker.
    func choose(_ folder: URL) async {
        do {
            try remember(ChosenFolder(folder, lastUse: nil))
            retries = 0
            await syncNow()
        } catch {
            problem = "That folder cannot be used: \(error.localizedDescription)"
        }
    }

    /// The boards stay here, and the folder stays as it is for the other devices.
    func stop() {
        scheduled?.cancel()
        (scheduled, choice, problem, notes, waiting, needsAnother) = (nil, nil, nil, [], 0, false)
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

    /// Does `work` while no sync is running. One asked for meanwhile waits.
    func paused(_ work: @escaping @MainActor () async throws -> Void) async -> Result<Void, any Error> {
        while let running { await running.value }
        let pause = Task { @MainActor in
            defer { running = nil }
            try await work()
        }
        running = Task { _ = await pause.result }
        let result = await pause.result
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
            if isStale { current = try ChosenFolder(folder, lastUse: nil) }
            current.lastUse = report.date
            try remember(current)
            (problem, notes, waiting) = (nil, report.problems, report.waiting)
            exposed = report.exposed
            lookAgain()
        } catch {
            let cause = error as? WriteError == .unavailable ? SyncError.folderUnavailable : error
            if choice != nil { problem = cause.localizedDescription }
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
