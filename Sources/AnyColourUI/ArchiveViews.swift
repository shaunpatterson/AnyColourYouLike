import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Everything that is done with the whole library, for its menu and the menu bar.
struct ArchiveItems: MenuContent {
    let archive: ArchiveSession

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Export All…") { archive.isChoosingExportFolder = true }
                .disabled(archive.work.isRunning)
                .accessibilityIdentifier("exportAll")
            MenuCommand("Back Up Library…") { archive.panel = .backup }.accessibilityIdentifier("backUp")
            MenuCommand("Restore from Backup…") { archive.panel = .restore }
                .accessibilityIdentifier("restoreBackup")
            MenuCommand("Readable Copies…") { archive.model?.copies.showReadable() }
                .accessibilityIdentifier("readableCopies")
            MenuCommand("Where Your Boards Are…") { archive.model?.copies.isShown = true }
                .accessibilityIdentifier("whereBoards")
        }
    }
}

/// The sheets and pickers. On the window, because the library may be hidden behind a board.
struct ArchivePresentation: ViewModifier {
    @Bindable var archive: ArchiveSession

    func body(content: Content) -> some View {
        content
            .sheet(item: $archive.panel, onDismiss: archive.panelClosed) { panel in
                switch panel {
                case .backup: BackupView(archive: archive)
                case .restore: RestoreView(archive: archive)
                }
            }
            .background {
                // Of its own, as a view can only have one.
                Color.clear.fileImporter(
                    isPresented: $archive.isChoosingExportFolder, allowedContentTypes: [.folder]
                ) { result in
                    if case .success(let url) = result { Task { await archive.exportAll(to: url) } }
                }
                .fileDialogConfirmationLabel("Export Here")
            }
            .background {
                Color.clear.fileImporter(
                    isPresented: $archive.isChoosingCopyFolder, allowedContentTypes: [.folder]
                ) { result in
                    if case .success(let url) = result { Task { await archive.keepCopies(in: url) } }
                }
                .fileDialogConfirmationLabel("Keep Copies Here")
            }
    }
}

/// Where backups go, how often, and how the last one went.
private struct BackupView: View {
    let archive: ArchiveSession
    @State private var isChoosing = false
    @Environment(\.dismiss) private var dismiss

    private var settings: BackupSettings { archive.settings }

    var body: some View {
        NavigationStack {
            Form {
                folder
                if settings.folder != nil {
                    now
                    schedule
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Back Up Library")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("backupDone")
                }
            }
        }
        .sheetSize(width: 420, height: 480)
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { archive.choose(url) }
        }
    }

    private var folder: some View {
        Section {
            if let name = settings.folder?.name { LabeledContent("Folder", value: name) }
            Button(settings.folder == nil ? "Choose Folder…" : "Change Folder…") { isChoosing = true }
                .disabled(archive.work.isRunning)
                .accessibilityIdentifier("chooseBackupFolder")
            if let problem = archive.problem, settings.folder == nil { Warning(text: problem) }
        } footer: {
            Text(
                """
                A backup is a copy of every board and its version history, and of My Shapes. What you delete later \
                stays in it. Anyone who can open the folder can read the boards in it, so pick one that is yours, on \
                a disk, a server or a service such as iCloud Drive.
                """)
        }
    }

    private var now: some View {
        Section {
            if archive.work.isRunning, let title = archive.work.title {
                LongTaskProgress(task: archive.work, title: title)
            } else {
                Button("Back Up Now") { Task { await archive.backUp() } }.accessibilityIdentifier("backUpNow")
            }
            LabeledContent("Last Backup") {
                if let last = settings.folder?.lastUse {
                    Text(last > .now ? CopyClock.unknown : last.formatted(date: .abbreviated, time: .shortened))
                } else {
                    Text("Never")
                }
            }
            if let problem = archive.problem { Warning(text: problem) }
            ForEach(archive.remarks, id: \.self) { Warning(text: $0) }
        }
    }

    private var schedule: some View {
        Section {
            Toggle("Back Up Every Day", isOn: binding(\.isDaily)).accessibilityIdentifier("dailyBackup")
            Stepper(
                settings.keep == 1 ? "Keep 1 Backup" : "Keep \(settings.keep) Backups", value: binding(\.keep),
                in: BackupSettings.counts
            )
            .accessibilityLabel("Backups to Keep")
            .accessibilityValue("\(settings.keep)")
            Toggle(
                "Include Unencrypted Locked Boards",
                isOn: Binding(
                    get: { settings.includesLocked }, set: { isOn in Task { await archive.includeLocked(isOn) } }))
        } footer: {
            Text(
                """
                The daily backup is made when you close a board. Older ones made by this library are deleted, but \
                never the last that has every board in it, nor one you have given another name.

                Encrypted boards stay encrypted in a backup, and open with their password. Boards that are locked \
                without being encrypted are left out unless you include them, as anyone could read them there. \
                Recently Deleted is not backed up.
                """)
        }
    }

    private func binding<T>(_ setting: WritableKeyPath<BackupSettings, T>) -> Binding<T> {
        Binding(
            get: { settings[keyPath: setting] }, set: { value in archive.change { $0[keyPath: setting] = value } })
    }
}

struct Warning: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
    }
}

/// The dates there are backups of.
private struct RestoreView: View {
    let archive: ArchiveSession
    @State private var isChoosing = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if let trouble = archive.trouble { Warning(text: trouble) }
                if let found = archive.found { backups(found) }
                Section {
                    Button(archive.found == nil ? "Choose Folder…" : "Choose Another Folder…") { isChoosing = true }
                        .accessibilityIdentifier("chooseRestoreFolder")
                } footer: {
                    Text(
                        """
                        Restored boards are added as copies, in a folder of their own. Your boards stay as they are. \
                        Shapes are added to My Shapes if they are not there any more.
                        """)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Restore from Backup")
            .navigationDestination(for: URL.self) { url in
                if let backup = archive.found?.backups.first(where: { $0.url == url }) {
                    BackupContents(archive: archive, backup: backup)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .sheetSize(width: 420, height: 480)
        .task { await archive.browse() }
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { Task { await archive.browse(url) } }
        }
    }

    private func backups(_ found: LibraryBackup.Listing) -> some View {
        Section {
            ForEach(found.backups) { backup in
                NavigationLink(value: backup.url) {
                    VStack(alignment: .leading) {
                        Text(backup.date.formatted(date: .long, time: .shortened))
                        Text(summary(backup)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if found.backups.isEmpty, found.waiting == 0 { Text("There are no backups in this folder.") }
        } footer: {
            if found.waiting > 0 { Text("Some backups are still being downloaded. Look again in a few minutes.") }
        }
    }

    private func summary(_ backup: Backup) -> String {
        var parts = [ArchiveSession.count(backup.boards.count)]
        if !backup.isFinished {
            parts.append("Incomplete: stopped part-way")
        } else if !backup.isComplete {
            parts.append("Incomplete: damaged boards left out")
        }
        let locked = backup.leftOut.count { $0.reason == .locked }
        if locked > 0 { parts.append(locked == 1 ? "without 1 locked board" : "without \(locked) locked boards") }
        return parts.joined(separator: " · ")
    }
}

/// The boards in one backup, to choose from.
private struct BackupContents: View {
    let archive: ArchiveSession
    let backup: Backup
    @State private var left: Set<UUID> = []
    @State private var withShapes = true

    private var chosen: Set<UUID> { Set(backup.boards.map(\.id)).subtracting(left) }
    private var takesShapes: Bool { withShapes && !backup.shapes.isEmpty }

    var body: some View {
        Form {
            if archive.work.isRunning, let title = archive.work.title {
                LongTaskProgress(task: archive.work, title: title)
            }
            if let trouble = archive.trouble { Warning(text: trouble) }
            Section {
                ForEach(backup.boards) { info in
                    Toggle(isOn: isChosen(info.id)) {
                        Text(info.title).lineLimit(2)
                        Text(info.modified.formatted(date: .abbreviated, time: .shortened))
                    }
                }
            } footer: {
                Text(ArchiveSession.remarks(on: backup).joined(separator: "\n"))
            }
            if !backup.shapes.isEmpty {
                Section {
                    Toggle(isOn: $withShapes) {
                        Text("My Shapes")
                        Text(backup.shapes.count == 1 ? "1 shape" : "\(backup.shapes.count) shapes")
                    }
                    .accessibilityIdentifier("restoreShapes")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(backup.date.formatted(date: .abbreviated, time: .shortened))
        .toolbar {
            ToolbarItem {
                Button(left.isEmpty ? "Deselect All" : "Select All") {
                    left = left.isEmpty ? Set(backup.boards.map(\.id)) : []
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Restore") {
                    Task { await archive.restore(backup, boards: chosen, withShapes: takesShapes) }
                }
                .disabled(chosen.isEmpty && !takesShapes || archive.work.isRunning)
                .accessibilityIdentifier("restoreChosen")
            }
        }
    }

    private func isChosen(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { !left.contains(id) },
            set: { isOn in if isOn { left.remove(id) } else { left.insert(id) } })
    }
}
