import AnyColourCore
import SwiftUI

#if canImport(UIKit)
    import GameController
#endif

/// Opens the list of keyboard shortcuts.
struct KeysItem: MenuContent {
    let board: BoardContext?

    var entries: [MenuEntry] {
        MenuCommand("Keyboard Shortcuts…", systemImage: "keyboard") {
            guard let board else { return }
            board.panels.keys = KeysSession(board: board)
            board.panels.sheet = .keys
        }
        .disabled(board == nil)
        .accessibilityIdentifier("keyboardShortcuts")
    }
}

/// Every command with its key, which can be changed here.
struct KeysView: View {
    @Bindable var session: KeysSession
    @State private var confirmingAll = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Search", text: $session.query)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("keysSearch")
                    .padding()
                list
            }
            .background { if session.isListening { KeyCapture(session: session).accessibilityHidden(true) } }
            .navigationTitle("Keyboard Shortcuts")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .modifier(KeyboardNotice())
            #endif
            .toolbar {
                ToolbarItem(placement: .destructiveAction) {
                    Button("Restore All Defaults") { confirmingAll = true }
                        .disabled(!session.hasChoices)
                        .accessibilityIdentifier("keysRestoreAll")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        // Until then Escape only stops listening.
                        .keyboardShortcut(session.isListening ? nil : .cancelAction)
                        .accessibilityIdentifier("keysDone")
                }
            }
        }
        .sheetSize(width: 480, height: 560)
        .onDisappear { session.stop() }
        .alert("Restore all default shortcuts?", isPresented: $confirmingAll) {
            Button("Restore", role: .destructive) { session.restoreAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The shortcuts you have chosen will be lost.")
        }
    }

    private var list: some View {
        let groups = session.groups
        return List {
            ForEach(groups) { group in
                Section(group.place) {
                    ForEach(group.rows) { KeyRow(session: session, row: $0) }
                }
            }
        }
        .overlay { if groups.isEmpty { ContentUnavailableView.search(text: session.query) } }
    }
}

private struct KeyRow: View {
    let session: KeysSession
    let row: KeysSession.Row

    private var isChosen: Bool { session.chosen?.id == row.id }
    private var isFixed: Bool { row.key.rule == .fixed }

    var body: some View {
        let key = session.key(of: row)
        VStack(alignment: .leading, spacing: 4) {
            Button {
                session.choose(row)
            } label: {
                HStack {
                    VStack(alignment: .leading) {
                        Text(row.id)
                        if isFixed { Text("Cannot be changed").font(.caption) }
                    }
                    Spacer()
                    Text(isChosen && session.isListening ? "Press Keys" : key?.symbols ?? "None")
                        .fontWeight(session.isChanged(row) ? .semibold : .regular)
                        .foregroundStyle(key == nil ? Color.secondary : Color.primary)
                }
                .frame(maxWidth: .infinity, minHeight: HitTarget.side)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isFixed)
            .accessibilityLabel(row.id)
            .accessibilityValue(key?.words ?? "No shortcut")
            .accessibilityHint(isFixed ? "Cannot be changed" : "Chooses new keys")
            .accessibilityAddTraits(isChosen ? .isSelected : [])
            .accessibilityIdentifier("key-\(row.id)")
            if isChosen { choice(key) }
        }
        .listRowBackground(isChosen ? Rectangle().fill(.tint.opacity(0.15)) : nil)
    }

    @ViewBuilder
    private func choice(_ key: Keystroke?) -> some View {
        if let refusal = session.refusal {
            Label(refusal.text(\.symbols), systemImage: "exclamationmark.triangle")
                .accessibilityLabel(refusal.text(\.words))
                .accessibilityIdentifier("keyRefusal")
        }
        Text(
            session.isListening
                ? "Press the new keys, or Escape to stop." : "Choose the command again to press other keys."
        )
        .font(.callout)
        .foregroundStyle(.secondary)
        HStack(spacing: HitTarget.spacing) {
            Button("Remove") { session.remove() }
                .disabled(key == nil)
                .accessibilityLabel("Remove Shortcut")
                .accessibilityIdentifier("keyRemove")
            Button("Use Default") { session.useDefault() }
                .disabled(!session.isChanged(row))
                .accessibilityValue(row.key.command.standard?.words ?? "No shortcut")
                .accessibilityIdentifier("keyDefault")
            if let standard = row.key.command.standard, session.isChanged(row) {
                Text(standard.symbols).foregroundStyle(.secondary).accessibilityHidden(true)
            }
        }
        // A list row would otherwise press both at once.
        .buttonStyle(.bordered)
        .padding(.bottom, 4)
    }
}

#if os(iOS)
    /// Says why pressing keys will not do anything.
    private struct KeyboardNotice: ViewModifier {
        @State private var isAttached = GCKeyboard.coalesced != nil

        func body(content: Content) -> some View {
            content
                .safeAreaInset(edge: .top, spacing: 0) {
                    if !isAttached {
                        Label("No keyboard is attached. Attach one to press new keys.", systemImage: "keyboard")
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(.bar)
                            .accessibilityIdentifier("noKeyboard")
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidConnect)) { _ in look() }
                .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidDisconnect)) { _ in look() }
        }

        private func look() { isAttached = GCKeyboard.coalesced != nil }
    }
#endif
