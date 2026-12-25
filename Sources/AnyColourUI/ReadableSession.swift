import AnyColourCore
import Foundation
import Observation

/// Keeps a file of every board that other apps can open, in a folder the person chose.
@MainActor
@Observable
package final class ReadableSession {
    private(set) var settings: ReadableSettings
    /// Why the folder could not be used.
    private(set) var problem: String?
    /// Boards that could not be copied the last time, and why.
    var remarks: [String] = []
    /// How many old copies are still to be deleted.
    var leftovers = 0
    let work = LongTask()

    /// The app whose library this is.
    @ObservationIgnored weak var model: AppModel?
    /// Shorter in tests.
    @ObservationIgnored var pace = ReadablePace()
    /// Whether the app has left the screen.
    @ObservationIgnored private(set) var isAway = false
    @ObservationIgnored private(set) var scheduled: Task<Void, Never>?
    @ObservationIgnored let shelf: ReadableShelf
    @ObservationIgnored let directory: URL
    @ObservationIgnored private var needsAnother = false
    /// The person asked for it and is waiting.
    @ObservationIgnored private(set) var isAsked = false
    @ObservationIgnored private var lastUse = ContinuousClock.now
    /// How long to wait after the last touch, once they turned out to go on.
    @ObservationIgnored var quiet = Duration.zero
    /// The wait for more changes, and the one until nobody draws. Both end early when there is no need for them.
    @ObservationIgnored private var resting: Task<Void, Never>?
    @ObservationIgnored private var waiting: Task<Void, Never>?

    private var file: URL { directory.appending(path: "settings.json") }

    init(library: Library, directory: URL) {
        self.directory = directory
        shelf = ReadableShelf(library: library, file: directory.appending(path: "record.json"))
        settings = ReadableSettings()
        settings =
            (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(ReadableSettings.self, from: $0) }
            ?? settings
    }

    // MARK: Choices

    func change(_ body: (inout ReadableSettings) -> Void) {
        var next = settings
        body(&next)
        do {
            try DeviceFile.write(next, to: file)
            settings = next
        } catch {
            problem = "The settings could not be saved: \(error.localizedDescription)"
        }
    }

    /// Keeps copies in a folder from the system's folder picker from now on. Files in the last folder stay there.
    package func choose(_ url: URL) async {
        await stop()
        do {
            let folder = try settings.folder?.chosenAgain(at: url) ?? ChosenFolder(url)
            if settings.folder?.isSame(as: folder) != true { try await shelf.forget() }
            problem = nil
            change { ($0.folder, $0.isOn) = (folder, true) }
        } catch {
            problem = "That folder cannot be used: \(error.localizedDescription)"
            return
        }
        await copyNow()
    }

    func turn(on isOn: Bool) async {
        await stop()
        change { $0.isOn = isOn }
        if isOn { await copyNow() }
    }

    /// Copies all boards again, in place of what there is.
    package func use(_ format: CopyFormat) async {
        guard format != settings.format else { return }
        await stop()
        change { $0.format = format }
        await copyNow()
    }

    private func stop() async {
        needsAnother = false
        work.cancel()
        scheduled?.cancel()
        resting?.cancel()
        waiting?.cancel()
        await scheduled?.value
    }

    // MARK: When

    /// Something may have changed, so copies are made at the next good moment.
    func schedule() {
        guard settings.folder != nil else { return }
        needsAnother = true
        // Whoever was waited for has closed the board.
        if model?.openID == nil { waiting?.cancel() }
        guard scheduled == nil else { return }
        scheduled = Task {
            while needsAnother, !Task.isCancelled {
                if !isHurried {
                    resting = nap(for: pace.settling)
                    await resting?.value
                    resting = nil
                }
                while !Task.isCancelled, let left = timeToWait {
                    waiting = nap(for: left)
                    await waiting?.value
                    waiting = nil
                }
                guard !Task.isCancelled else { break }
                needsAnother = false
                await run()
            }
            scheduled = nil
        }
    }

    /// Makes the copies that are needed, and returns once that is done.
    func copyNow() async {
        isAsked = true
        await model?.flush()
        await hurry()
        isAsked = false
    }

    /// The app has left the screen, so the open board is copied too, once it is saved.
    func leave() async {
        guard isAway else { return }
        #if os(iOS)
            let time = BackgroundTime("Readable Copies") { [work] in work.cancel() }
            defer { time.end() }
        #endif
        await hurry()
    }

    func note(isAway: Bool) {
        guard isAway != self.isAway else { return }
        self.isAway = isAway
        // What was drawn out of sight may lack its ink. Whatever is not done yet is done here.
        if !isAway {
            again()
            schedule()
        }
    }

    /// Somebody has a finger, a pointer or the Pencil on the board.
    func touched() {
        note(isAway: false)
        changed()
    }

    /// The open board has changed. Copies wait until they are done with it.
    func changed() {
        lastUse = .now
        if !isAway, !isAsked, work.isRunning {
            again()
            quiet = min(max(quiet, pace.quiet) * 2, pace.longest)
        }
    }

    private func again() {
        guard work.isRunning else { return }
        needsAnother = true
        work.cancel()
    }

    /// Waits for the copies that are on their way.
    package func settle() async { await scheduled?.value }

    private func hurry() async {
        schedule()
        resting?.cancel()
        waiting?.cancel()
        await scheduled?.value
    }

    var isHurried: Bool { isAway || isAsked }

    /// `nil` when nobody would be disturbed.
    private var timeToWait: Duration? {
        guard !isHurried, let model, model.openID != nil else { return nil }
        if model.controller?.isDragging == true || model.controller?.pencilIsInking == true { return pace.quiet }
        let left = max(quiet, pace.quiet) - (.now - lastUse)
        return left > .zero ? left : nil
    }

    private func nap(for time: Duration) -> Task<Void, Never> { Task { _ = try? await Task.sleep(for: time) } }
}
