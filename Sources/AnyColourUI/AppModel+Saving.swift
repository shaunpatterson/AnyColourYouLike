import AnyColourCore
import Foundation

/// When to save. Each save writes the list of everything on the board, and people write several strokes a second: one
/// for each of those would keep the device busy and warm for nothing.
struct SavePace: Sendable {
    /// Nothing new for this long, and it is time.
    var quiet = Duration.seconds(0.8)
    /// Nothing waits longer than this, however busy they are. It is all that a crash can cost.
    var longest = Duration.seconds(3)
}

extension AppModel {
    /// Saves after every change, the first at once. What comes in a rush after it is gathered.
    func watch(_ editor: Editor) {
        withObservationTracking {
            _ = editor.revision
        } onChange: { [weak self, id = ObjectIdentifier(editor)] in
            Task { @MainActor in
                guard let self, let editor = self.editor, ObjectIdentifier(editor) == id else { return }
                self.readable.changed()
                self.startSaving()
                self.watch(editor)
            }
        }
    }

    private func startSaving() {
        guard saving == nil else { return }
        saving = Task {
            while let editor, editor.revision != savedRevision {
                await rest(for: editor)
                // It may have been closed meanwhile, which saves it first.
                guard self.editor === editor, editor.revision != savedRevision else { break }
                let revision = editor.revision
                do {
                    try await library.save(editor.board)
                } catch {
                    self.error = "Could not save: \(Self.words(for: error))"
                    break
                }
                (savedRevision, lastSave) = (revision, .now)
                syncing.schedule()
            }
            saving = nil
            await refresh()
        }
    }

    /// Waits for a pause in the changes, unless somebody is waiting for the save or it has been long enough.
    private func rest(for editor: Editor) async {
        guard let lastSave, !isSavingNow else { return }
        while !isSavingNow, self.editor === editor {
            let left = pace.longest - (.now - lastSave)
            guard left > .zero else { return }
            let revision = editor.revision
            let nap = Task { _ = try? await Task.sleep(for: min(pace.quiet, left)) }
            resting = nap
            await nap.value
            if editor.revision == revision { return }
        }
    }

    /// Returns once everything changed so far is on disk.
    public func flush() async {
        rememberPlace()
        isSavingNow = true
        defer { isSavingNow = false }
        resting?.cancel()
        startSaving()
        await saving?.value
    }
}
