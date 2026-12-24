import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

#if os(iOS)
    import UIKit
#endif

/// The sync settings sheet, and syncing as the app comes and goes. On the window, because the library may be
/// hidden behind a board.
struct SyncPresentation: ViewModifier {
    @Bindable var syncing: SyncSession
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $syncing.isShowingSettings) { SyncView(syncing: syncing) }
            .onChange(of: phase, initial: true) { _, next in
                switch next {
                case .active: Task { await syncing.syncNow() }
                case .background: Task { await finishInBackground() }
                default: break
                }
            }
    }

    /// Whoever puts the iPad down to go on at the Mac expects the last line to be there.
    private func finishInBackground() async {
        #if os(iOS)
            guard syncing.folderName != nil else { return }
            let time = BackgroundTime("Sync")
            await syncing.syncNow()
            time.end()
        #else
            await syncing.syncNow()
        #endif
    }
}

#if os(iOS)
    /// Asks iPadOS not to suspend the app yet.
    @MainActor
    final class BackgroundTime {
        private var id = UIBackgroundTaskIdentifier.invalid

        init(_ name: String) {
            id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in self?.end() }
        }

        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
#endif

/// The menu bar's Sync menu.
struct SyncItems: MenuContent {
    let syncing: SyncSession

    var entries: [MenuEntry] {
        if syncing.folderName != nil {
            syncing.status
            MenuCommand("Sync Now") { Task { await syncing.syncNow() } }.disabled(syncing.isSyncing)
            MenuCommand("Stop Syncing") { syncing.stop() }
        }
        MenuCommand("Sync Settings…") { syncing.isShowingSettings = true }
    }
}

extension SyncSession {
    /// One line on how things stand.
    var status: String {
        if folderName == nil { return "Off" }
        if isSyncing { return "Syncing…" }
        if problem != nil { return "Could Not Sync" }
        if waiting > 0 { return waiting == 1 ? "Waiting for 1 File" : "Waiting for \(waiting) Files" }
        guard let lastSync else { return "Not Synced Yet" }
        return "Last Synced \(lastSync.formatted(date: .abbreviated, time: .shortened))"
    }
}

/// Choosing the folder, and how syncing with it is going.
private struct SyncView: View {
    let syncing: SyncSession
    @State private var isChoosing = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if let name = syncing.folderName {
                    status(of: name)
                    actions
                } else {
                    introduction
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Sync")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("syncDone")
                }
            }
        }
        .frame(minWidth: 400, minHeight: 420)
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { Task { await syncing.choose(url) } }
        }
    }

    private var introduction: some View {
        Section {
            Button("Choose Folder…") { isChoosing = true }.accessibilityIdentifier("chooseSyncFolder")
            if let problem = syncing.problem { warning(problem) }
        } footer: {
            Text(
                """
                Choose a folder in iCloud Drive, Dropbox or on a server, and choose the same one on your other \
                devices. Your boards and My Shapes stay on this device too, so you can work without a connection. \
                Anyone who can open the folder can read what is in it.
                """)
        }
    }

    private func status(of name: String) -> some View {
        Section {
            LabeledContent("Folder", value: name)
            LabeledContent("Status") {
                HStack {
                    // The text beside it says the same.
                    if syncing.isSyncing { ProgressView().controlSize(.small).accessibilityHidden(true) }
                    Text(syncing.status)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("syncStatus")
            if let problem = syncing.problem { warning(problem) }
            ForEach(syncing.notes, id: \.self) { warning($0) }
        } footer: {
            Text(
                """
                Locked boards stay out of the folder, because the lock could not guard them there. Changes to them \
                sync once they are unlocked. If the same item was changed on two devices, the other version is \
                kept in the board's History.
                """)
        }
    }

    private var actions: some View {
        Section {
            Button("Sync Now") { Task { await syncing.syncNow() } }
                .disabled(syncing.isSyncing)
                .accessibilityIdentifier("syncNow")
            Button("Change Folder…") { isChoosing = true }
            Button("Stop Syncing", role: .destructive) { syncing.stop() }.accessibilityIdentifier("stopSyncing")
        } footer: {
            Text("If you stop, your boards stay on this device and in the folder.")
        }
    }

    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle").foregroundStyle(.secondary)
    }
}
