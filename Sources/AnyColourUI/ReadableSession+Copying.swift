import AnyColourCore
import Foundation

/// Making the copies that are due.
extension ReadableSession {
    func run() async {
        guard let model, let chosen = settings.folder else { return }
        let open = isHurried ? nil : model.openID
        do {
            try await shelf.follow(onlyLocked: !settings.isOn)
            let isDue = settings.isOn ? await !shelf.due(as: settings.format, except: open).isEmpty : false
            let hasLeftovers = await shelf.leftovers > 0
            guard isAsked || isDue || hasLeftovers else { return }
            remarks = []
            try await work.run("Copying Boards…", isQuiet: true) { progress in
                try await self.copy(to: chosen, except: open, progress)
            }
            quiet = .zero
            change { $0.folder?.lastUse = .now }
            await note(nil)
        } catch is CancellationError {
            // Every file there is whole, and the rest is done another time.
            await note(settings.folder?.trouble)
        } catch {
            await note(CopyTrouble(error, in: chosen.place))
        }
    }

    /// Remembers how it went. No alert says so: the page about copies does, and the line that leads to it.
    private func note(_ trouble: CopyTrouble?) async {
        let (copied, left) = (await shelf.copied, await shelf.leftovers)
        leftovers = left
        change {
            $0.folder?.trouble = trouble
            $0.folder?.boards = copied
        }
    }

    private func copy(to chosen: ChosenFolder, except open: UUID?, _ progress: @escaping ProgressReport) async throws {
        try await chosen.use {
            try await copy(to: $0, except: open, progress)
        } moved: { folder in
            change { $0.folder = folder }
        }
    }

    private func copy(to folder: URL, except open: UUID?, _ progress: @escaping ProgressReport) async throws {
        try await shelf.begin(in: folder)
        guard settings.isOn else { return }
        let due = await shelf.due(as: settings.format, except: open)
        for (index, info) in due.enumerated() {
            try Task.checkCancellation()
            try await copy(info, to: folder) { progress((Double(index) + $0) / Double(due.count)) }
        }
    }

    /// A board that cannot be copied does not keep the others from it. A folder that cannot be written to does.
    private func copy(_ info: BoardInfo, to folder: URL, _ progress: @escaping ProgressReport) async throws {
        guard let model else { return }
        // Not where other exports go: those of a locked board are deleted when it closes.
        let made = directory.appending(path: "making")
        defer { try? FileManager.default.removeItem(at: made) }
        let format = settings.format
        let hasContent: Bool
        do { hasContent = try await model.writeReadable(info.id, as: format, to: made, progress: progress) } catch {
            try Task.checkCancellation()
            await remark(on: info, error)
            return
        }
        do {
            if hasContent {
                try await shelf.put(made, for: info, as: format, in: folder)
            } else {
                try await shelf.putNothing(for: info, as: format, in: folder)
            }
        } catch let delay as ReadableShelf.Delay { await remark(on: info, delay) }
    }

    private func remark(on info: BoardInfo, _ error: any Error) async {
        // One that was locked or deleted in the meantime is not missed.
        guard let now = await model?.library.info(info.id), now.locked != true, now.deleted == nil else { return }
        remarks.append("“\(info.title)” was not copied. \(AppModel.words(for: error))")
    }
}
