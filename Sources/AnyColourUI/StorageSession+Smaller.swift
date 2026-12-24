import AnyColourCore
import Foundation

/// Making a board smaller.
extension StorageSession {
    struct Refused: LocalizedError {
        let errorDescription: String?
    }

    private static let sharing = "This board is being shared live. Stop sharing it first."

    /// Works out what could be saved on a board, which can take a while: pictures are made smaller to see how small.
    func prepare(_ id: UUID) async {
        (plan, result, problem) = (nil, nil, nil)
        guard let model else { return }
        if model.isSharing(id) {
            problem = Self.sharing
            return
        }
        await model.flush()
        let cutoff = now().addingTimeInterval(-Double(Self.daysKept) * 24 * 60 * 60)
        do {
            let maker = await maker(for: id)
            plan = try await work.run("Working Out What Can Be Saved…", isQuiet: true) { [library] progress in
                let survey = try await library.survey(of: id, kind: Self.part(ofFile:))
                let sizes = try await maker.newSizes(of: survey.storage.files, progress: progress)
                return SmallerPlan(board: id, survey: survey, newSizes: sizes, cutoff: cutoff)
            }
        } catch is CancellationError {
            if path.last == .smaller(id) { path.removeLast() }
        } catch {
            problem = AppModel.words(for: error)
        }
    }

    /// Does what was chosen, and says how it went.
    func makeSmaller() async {
        guard let plan, plan.saving > 0 else { return }
        #if os(iOS)
            let time = BackgroundTime("Making a Board Smaller")
            defer { time.end() }
        #endif
        problem = nil
        do {
            let outcome = try await work.run("Making the Board Smaller…", isQuiet: false) { progress in
                try await self.carryOut(plan, progress)
            }
            tell(Self.words(for: outcome))
        } catch {
            tell(AppModel.words(for: error))
        }
        self.plan = nil
        await model?.refresh()
        if isShown { await refresh() }
    }

    /// The board is closed first if it is open, and opened again afterwards. Undo could otherwise bring back pictures
    /// whose files are gone, and a save that was already on its way would name them.
    private func carryOut(_ plan: SmallerPlan, _ progress: @escaping ProgressReport) async throws -> SmallerOutcome {
        guard let model else { throw CancellationError() }
        let id = plan.board
        // Keeps the key of an encrypted board while it is closed.
        await library.hold(id)
        let (wasOpen, departure) = (model.isOpen(id), model.departures)
        let result: Result<SmallerOutcome, any Error>
        do {
            if wasOpen { try await model.closeOnceSaved(id) }
            result = .success(try await change(plan, progress))
        } catch { result = .failure(error) }
        model.thumbnails[id] = nil
        // Not over another that was opened meanwhile, nor a locked one after the app was left.
        if wasOpen, model.openID == nil, departure == model.departures { await model.openUnlocked(id) }
        await library.release(id)
        return try result.get()
    }

    private func change(_ plan: SmallerPlan, _ progress: @escaping ProgressReport) async throws -> SmallerOutcome {
        let maker = await maker(for: plan.board)
        let (files, sizes) = (plan.files, plan.newSizes)
        let total = Double(files.reduce(0) { $0 + $1.bytes })
        var starts: [String: Double] = [:]
        var sum = 0.0
        for file in files {
            starts[file.asset] = sum / total
            sum += Double(file.bytes)
        }
        var outcome: SmallerOutcome?
        // Sync may be bringing in files for this board that nothing on it uses yet.
        try await model?.syncing.paused { [library, starts] in
            outcome = try await library.makeSmaller(plan.board, files, removingBefore: plan.removingBefore) { file in
                let (start, share) = (starts[file.asset] ?? 0, Double(file.bytes) / total)
                progress(start)
                return try await maker.make(file, expected: sizes[file.asset] ?? file.bytes) {
                    progress(start + $0 * share)
                }
            }
        }
        .get()
        guard let outcome else { throw CancellationError() }
        return outcome
    }

    private func maker(for id: UUID) async -> SmallerMaker {
        let scratch = model?.scratch ?? Scratch(for: library.packageURL(for: id))
        return SmallerMaker(store: await library.store(for: id), scratch: scratch, freeSpace: freeSpace)
    }

    /// Says it in the sheet, or over the window once that has gone.
    private func tell(_ words: String) {
        if isShown {
            result = words
        } else {
            work.notice = LongTask.Notice(title: "Make Smaller", message: words)
        }
    }

    private static func words(for outcome: SmallerOutcome) -> String {
        let freed = words(outcome.freed)
        switch outcome.stopped {
        case nil: return outcome.freed > 0 ? "\(freed) was freed." : "Nothing could be freed."
        case is CancellationError:
            return outcome.freed > 0 ? "Stopped. \(freed) was freed before that, and stays so." : "Nothing was changed."
        case let error?:
            let end = outcome.freed > 0 ? "\(freed) was freed before that." : "The board is as it was."
            return "\(AppModel.words(for: error)) \(end)"
        }
    }
}

extension AppModel {
    func isSharing(_ id: UUID) -> Bool { collaboration != nil && collaboration?.editor?.board.id == id }

    /// Closes the open board, but not while there is something on it that could not be saved.
    func closeOnceSaved(_ id: UUID) async throws {
        if isSharing(id) { throw StorageSession.Refused(errorDescription: "Stop sharing the board first.") }
        await flush()
        guard editor?.revision == savedRevision else {
            throw StorageSession.Refused(errorDescription: "The board could not be saved, so nothing was changed.")
        }
        await close()
    }
}
