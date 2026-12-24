import AnyColourCore
import SwiftUI

/// The password sheet, and on iPad a cover that keeps a locked board out of the app switcher, which saves a
/// picture of the app to disk. On the window, because the library may be all there is to see.
struct VaultPresentation: ViewModifier {
    let model: AppModel
    @Environment(\.scenePhase) private var phase

    private var request: Binding<VaultRequest?> {
        Binding(get: { model.vault.request }, set: { if $0 == nil { model.vault.cancel() } })
    }

    func body(content: Content) -> some View {
        content
            #if os(iOS)
                .overlay {
                    if phase != .active, model.openInfo?.locked == true {
                        Image(systemName: "lock.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.background)
                        .ignoresSafeArea()
                        .accessibilityLabel("Locked")
                    }
                }
            #endif
            .sheet(item: request) { VaultSheet(vault: model.vault, request: $0) }
    }
}

/// Choosing a password, or entering one.
struct VaultSheet: View {
    let vault: VaultSession
    let request: VaultRequest
    @State private var password = ""
    @State private var again = ""
    @FocusState private var isTyping: Bool

    /// What is wrong with a new password so far, once enough has been typed to tell.
    private var advice: String? {
        guard request.isNew, !password.isEmpty else { return nil }
        if password.count < Library.shortestPassword {
            return "Use at least \(Library.shortestPassword) characters."
        }
        return again.isEmpty || again == password ? nil : "The passwords don’t match."
    }

    private var isReady: Bool {
        guard !vault.isWorking else { return false }
        return request.isNew
            ? password.count >= Library.shortestPassword && again == password : !password.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    fields
                } header: {
                    Text(introduction)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .textCase(nil)
                } footer: {
                    if request.isNew { footnotes }
                }
            }
            .formStyle(.grouped)
            .disabled(vault.isWorking)
            .navigationTitle(title)
            .toolbar { buttons }
        }
        .frame(minWidth: 420, minHeight: request.isNew ? 460 : 240)
        .interactiveDismissDisabled(vault.isWorking)
        .onAppear { isTyping = true }
    }

    @ToolbarContentBuilder private var buttons: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(request.purpose == .offer ? "Not Now" : "Cancel") { vault.cancel() }
                .disabled(vault.isWorking)
                .accessibilityIdentifier("vaultCancel")
        }
        ToolbarItem(placement: .confirmationAction) {
            if vault.isWorking {
                ProgressView().controlSize(.small).accessibilityLabel("Working")
            } else {
                Button(action, action: submit)
                    .disabled(!isReady)
                    .accessibilityIdentifier("vaultSubmit")
            }
        }
    }

    @ViewBuilder private var fields: some View {
        field("Password", $password, "vaultPassword").focused($isTyping)
        if request.isNew { field("Verify Password", $again, "vaultVerify") }
        if let words = vault.problem ?? advice {
            Label(words, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("vaultProblem")
        }
    }

    private func field(_ name: String, _ text: Binding<String>, _ identifier: String) -> some View {
        SecureField(name, text: text)
            .textContentType(request.isNew ? .newPassword : .password)
            .onSubmit(submit)
            .accessibilityIdentifier(identifier)
    }

    private func submit() {
        guard isReady else { return }
        Task { await vault.submit(password) }
    }

    private var title: String {
        switch request.purpose {
        case .open: "Locked Board"
        case .encrypt: "Lock Board"
        case .change: "Change Password"
        case .offer: "Encrypt This Board?"
        }
    }

    private var action: String {
        switch request.purpose {
        case .open: "Open"
        case .encrypt: "Lock"
        case .change: "Change"
        case .offer: "Encrypt"
        }
    }

    private var introduction: String {
        switch request.purpose {
        case .open: "Enter the password for “\(request.title)”."
        case .encrypt: "Choose a password for “\(request.title)”."
        case .change: "Choose a new password for “\(request.title)”. Copies you sent earlier keep the old one."
        case .offer:
            """
            “\(request.title)” asks who you are before it opens, but its files on this device can still be read. \
            Choose a password to encrypt them.
            """
        }
    }

    private var footnotes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(
                """
                The board opens with Face ID, Touch ID or your passcode where this device can keep its key, and \
                with the password otherwise.
                """)
            Text(
                """
                If you forget the password and lose this device or erase the app, the board cannot be recovered \
                by anyone.
                """
            )
            .fontWeight(.semibold)
            if request.purpose != .change {
                Text(
                    """
                    Everything on the board, its history and its tags are encrypted. Its name still shows in the \
                    library. Backups made before now, and copies on your other devices, stay as they are.
                    """)
            }
        }
    }
}

/// The commands for a board's lock, in the library, the More menu and the menu bar.
struct LockItems: View {
    let model: AppModel
    let info: BoardInfo

    var body: some View {
        if info.encrypted == true {
            Button("Change Password…") { Task { await model.changePassword(info.id) } }
                .accessibilityIdentifier("changePassword")
        } else {
            Button(info.locked == true ? "Encrypt Board…" : "Lock Board…") { Task { await model.lock(info.id) } }
                .accessibilityIdentifier("lockBoard")
        }
        if info.locked == true {
            Button("Remove Lock") { Task { await model.removeLock(info.id) } }
                .accessibilityIdentifier("removeLock")
        }
    }
}

/// Shows that a board is locked, and whether its files are encrypted too.
struct LockBadge: View {
    let info: BoardInfo

    var body: some View {
        if info.locked == true {
            Image(systemName: info.encrypted == true ? "lock.fill" : "lock.trianglebadge.exclamationmark")
                .foregroundStyle(.secondary)
                .accessibilityLabel(info.encrypted == true ? "Locked" : "Locked, not encrypted")
        }
    }
}
