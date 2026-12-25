import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Where the boards are, how old each copy is, and how long things are kept.
struct WhereBoardsView: View {
    let model: AppModel
    @State private var isChoosing = false
    @State private var isChoosingReadable = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            // Ages change while the page is open.
            TimelineView(.everyMinute) { _ in
                ScrollViewReader { page in
                    places.task { if model.copies.showsReadable { page.scrollTo(ReadablePlace.place, anchor: .top) } }
                }
            }
            .navigationTitle("Where Your Boards Are")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("whereDone")
                }
            }
        }
        .frame(minWidth: 420, minHeight: 560)
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { Task { await model.archive.keepCopies(in: url) } }
        }
        .fileDialogConfirmationLabel("Keep Copies Here")
        .background {
            // Of its own, as a view can only have one.
            Color.clear.fileImporter(isPresented: $isChoosingReadable, allowedContentTypes: [.folder]) { result in
                if case .success(let url) = result { Task { await model.readable.choose(url) } }
            }
            .fileDialogConfirmationLabel("Keep Copies Here")
        }
    }

    private var places: some View {
        let (facts, time) = (model.copies.facts, model.copies.time)
        return Form {
            here(facts, time)
            BackupPlace(archive: model.archive, facts: facts, time: time, isChoosing: $isChoosing) {
                leave(for: .backup)
            }
            ReadablePlace(readable: model.readable, facts: facts, time: time, isChoosing: $isChoosingReadable)
            SyncPlace(syncing: model.syncing, facts: facts, time: time) { leave(for: .sync) }
            kept
            Section { Text(Self.lastWords).accessibilityIdentifier("lastWords") }
        }
        .formStyle(.grouped)
    }

    private func leave(for next: CopySession.Next) {
        model.copies.next = next
        dismiss()
    }

    private func here(_ facts: CopyFacts, _ time: CopyClock) -> some View {
        Section("On This \(facts.device)") {
            LabeledContent("Boards", value: "\(facts.boards.count)").accessibilityIdentifier("boardsHere")
            if let saved = facts.lastSaved { LabeledContent("Last Saved", value: time.age(of: saved)) }
        }
    }

    private var kept: some View {
        Section("How Long Things Are Kept") {
            LabeledContent(
                "Version History", value: "\(Library.keptVersions) versions of each board, and any you named")
            LabeledContent("Recently Deleted", value: "\(Int(Library.retention / 86_400)) days")
        }
    }

    private static var lastWords: String {
        #if os(macOS)
            // A Mac does not delete what an app has saved along with the app.
            "Erasing this Mac deletes the boards on it. Deleting the app alone does not."
        #else
            "Deleting the app deletes the boards on this iPad."
        #endif
    }
}

extension CopyClock {
    static let unknown = "Before the clock was set back"

    /// For a line of its own.
    func age(of date: Date?) -> String {
        guard let date else { return "Never" }
        guard let words = ago(date) else { return Self.unknown }
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

/// The folder with backups in it.
private struct BackupPlace: View {
    let archive: ArchiveSession
    let facts: CopyFacts
    let time: CopyClock
    @Binding var isChoosing: Bool
    let openSettings: () -> Void

    var body: some View {
        Section {
            if let copy = facts.backup {
                CopyRows(facts: facts, copy: copy, title: "Last Backup", age: time.age(of: copy.last))
                if archive.work.isRunning, let title = archive.work.title {
                    LongTaskProgress(task: archive.work, title: title)
                } else {
                    Button("Back Up Now") { Task { await archive.backUp() } }
                        .accessibilityIdentifier("whereBackUpNow")
                }
                Button("Backup Settings…", action: openSettings).accessibilityIdentifier("whereBackupSettings")
            } else {
                if let problem = archive.problem { Warning(text: problem) }
                Button("Choose Folder…") { isChoosing = true }.accessibilityIdentifier("whereChooseFolder")
            }
        } header: {
            Text("Backup")
        } footer: {
            if let copy = facts.backup {
                CopyNote(place: copy.place)
            } else {
                Text("No backups are made. Choose a folder, and a copy of every board is put there each day.")
            }
        }
    }
}

/// The folder shared with other devices.
private struct SyncPlace: View {
    let syncing: SyncSession
    let facts: CopyFacts
    let time: CopyClock
    let openSettings: () -> Void

    var body: some View {
        Section {
            if let copy = facts.sync {
                CopyRows(facts: facts, copy: copy, title: "Last Sync", age: time.age(of: copy.last))
                if let inFolder = syncing.inFolder { Text(facts.afterSync(inFolder: inFolder)) }
                if copy.waiting > 0 { LabeledContent("Files Still to Arrive", value: "\(copy.waiting)") }
                Button("Sync Now") { Task { await syncing.syncNow() } }
                    .disabled(syncing.isSyncing)
                    .accessibilityIdentifier("whereSyncNow")
                Button("Sync Settings…", action: openSettings).accessibilityIdentifier("whereSyncSettings")
            } else {
                if syncing.hasStopped, let words = facts.afterStopping { Text(words) }
                Button("Set Up Sync…", action: openSettings).accessibilityIdentifier("whereSyncSettings")
            }
        } header: {
            Text("Sync")
        } footer: {
            if let copy = facts.sync {
                CopyNote(place: copy.place)
            } else {
                Text("Sync is off. It keeps your boards the same on your other devices, by way of a folder.")
            }
        }
    }
}

/// What backups and sync have in common.
struct CopyRows: View {
    let facts: CopyFacts
    let copy: CopyFacts.Copy
    let title: String
    let age: String

    var body: some View {
        LabeledContent("Folder", value: copy.folder)
        LabeledContent(title, value: age)
        if let trouble = copy.trouble {
            let cause = trouble.cause
            Warning(text: "\(cause.prefix(1).uppercased() + cause.dropFirst()). \(trouble.advice)")
        }
        if let words = facts.leftOut(of: copy) { Label(words, systemImage: "info.circle") }
    }
}

/// What a folder is good for depends on where it is.
private struct CopyNote: View {
    private static let device = CopySession.device

    let place: FolderPlace

    var body: some View {
        switch place {
        case .device:
            Text(
                "This folder is on this \(Self.device). If the \(Self.device) breaks, the copy goes with it."
            )
        case .service:
            Text(
                """
                The service that looks after this folder sends what is in it in its own time, once there is a \
                network. Whether it has done so cannot be seen from here.
                """)
        case .drive: Text("New copies can only be made while the drive is connected.")
        case .server: Text("New copies can only be made while the server can be reached.")
        case .unknown:
            Text(
                "If this folder is on this \(Self.device), the copy in it is lost along with the \(Self.device)."
            )
        }
    }
}
