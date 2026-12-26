import AnyColourCore
import SwiftUI

/// Picks a board somebody nearby is sharing, or takes the address of one, and asks for its code.
struct JoinView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var browser = CollaborationBrowser()
    @State private var chosen: NearbyBoard.ID?
    @State private var code = ""
    @State private var address: String
    @State private var entersAddress: Bool
    @State private var trouble: HostAddress.Trouble?

    private var board: NearbyBoard? { browser.boards.first { $0.id == chosen } }
    private var hasTarget: Bool { entersAddress ? !address.isEmpty : board != nil }

    /// With the address that was last used, as the connection may have dropped.
    init(model: AppModel) {
        self.model = model
        _address = State(initialValue: model.joinAddress)
        _entersAddress = State(initialValue: !model.joinAddress.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Form {
                nearby
                byAddress
                Section("Code shown on the host") {
                    TextField("Code", text: $code)
                        .autocorrectionDisabled()
                        #if os(iOS)
                            .textInputAutocapitalization(.characters)
                        #endif
                        .accessibilityIdentifier("joinCodeField")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Join a Nearby Board")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Join", action: join)
                        .disabled(
                            !hasTarget
                                || CollaborationNetwork.normalized(code).count != CollaborationNetwork.codeLength
                        )
                        .accessibilityIdentifier("joinConfirm")
                }
            }
        }
        .sheetSize(width: 380, height: 460)
        .onAppear { browser.start() }
        .onDisappear { browser.stop() }
    }

    private var nearby: some View {
        Section("Nearby boards") {
            if let problem = browser.problem {
                Text(problem)
            } else if browser.boards.isEmpty {
                Text("Looking…").foregroundStyle(.secondary)
            }
            ForEach(browser.boards) { found in
                Button {
                    chosen = found.id
                    entersAddress = false
                } label: {
                    HStack {
                        Text(found.name)
                        Spacer()
                        // The selected trait below says the same to VoiceOver.
                        if chosen == found.id { Image(systemName: "checkmark").accessibilityHidden(true) }
                    }
                }
                .accessibilityAddTraits(chosen == found.id ? .isSelected : [])
            }
        }
    }

    private var byAddress: some View {
        Section {
            DisclosureGroup("Enter an Address", isExpanded: $entersAddress) {
                TextField("Address", text: $address, prompt: Text(verbatim: "192.168.1.20:52000"))
                    .autocorrectionDisabled()
                    #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.numbersAndPunctuation)
                    #endif
                    .accessibilityIdentifier("joinAddressField")
            }
        } footer: {
            if let trouble {
                Text(trouble.words)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("joinAddressTrouble")
            } else if entersAddress {
                Text("It is on the device that shares the board, under Show Join Code, Cannot See This Board?")
            }
        }
        .onChange(of: address) { trouble = nil }
        // One or the other, so that it is clear which will be joined.
        .onChange(of: entersAddress) { if entersAddress { chosen = nil } else { trouble = nil } }
    }

    private func join() {
        if entersAddress {
            do {
                try model.joinLive(at: address, code: code)
            } catch {
                trouble = error
                AccessibilityNotification.Announcement(error.words).post()
                return
            }
        } else if let board {
            model.joinLive(board.endpoint, code: code)
        } else {
            return
        }
        dismiss()
    }
}
