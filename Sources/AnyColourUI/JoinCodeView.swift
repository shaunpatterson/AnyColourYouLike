import AnyColourCore
import SwiftUI

/// The host's code, for others to type.
struct JoinCodeView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var showsAddress = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let session = model.collaboration, let code = session.passcode {
                        sharing(session, code: code)
                    } else {
                        Text("Sharing has stopped.")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .navigationTitle("Share Live")
            .toolbar { Button("Done") { dismiss() } }
        }
        .sheetSize(width: 380, height: showsAddress ? 520 : 320)
    }

    @ViewBuilder
    private func sharing(_ session: CollaborationSession, code: String) -> some View {
        Text("On the other device choose Share Live, then Join a Nearby Board, and enter")
            .multilineTextAlignment(.center)
        Text(code)
            .font(.system(size: 44, weight: .bold, design: .monospaced))
            .textSelection(.enabled)
            .accessibilityIdentifier("joinCode")
        Text(CollaborationItems.status(of: session))
            .foregroundStyle(.secondary)
        Button("Stop Sharing", role: .destructive) {
            model.stopCollaboration()
            dismiss()
        }
        DisclosureGroup("Cannot See This Board?", isExpanded: $showsAddress) {
            HostAddressesView(port: session.port)
                .padding(.top, 8)
        }
    }
}

/// Where the shared board is, for networks on which devices do not find each other by themselves.
private struct HostAddressesView: View {
    let port: UInt16?
    @State private var addresses = LocalAddresses()
    @State private var copied: LocalAddress.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(
                """
                Some networks hide devices from each other. On the other device choose Join a Nearby Board, then \
                Enter an Address, and type this. The join code is the same.
                """)
            if let port {
                ForEach(addresses.all) { row($0, HostAddress(host: $0.host, port: port).description) }
                if addresses.all.isEmpty {
                    Text("This device is not on a local or private network, so it has no address to give.")
                        .accessibilityIdentifier("noHostAddress")
                }
                if addresses.all.count > 1 { Text("If the first does not work, try the next.") }
            } else {
                Text("Looking for the address…").foregroundStyle(.secondary)
            }
            Text(
                """
                Both devices must be on the same network, or on the same private one, such as Tailscale. Some guest \
                networks let no device reach another, and then the address does not help either: use a private \
                network or a personal hotspot.
                """
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { addresses.start() }
        .onDisappear { addresses.stop() }
    }

    private func row(_ address: LocalAddress, _ words: String) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(address.network).font(.caption).foregroundStyle(.secondary)
                Text(words)
                    .font(.system(.title3, design: .monospaced))
                    .textSelection(.enabled)
                    .speechSpellsOutCharacters()
                    .accessibilityIdentifier("hostAddress")
            }
            Spacer()
            Button {
                GeneralPasteboard().write(text: words)
                copied = address.id
            } label: {
                Label(
                    copied == address.id ? "Copied" : "Copy \(address.network) Address",
                    systemImage: copied == address.id ? "checkmark" : "doc.on.doc"
                )
                .labelStyle(.iconOnly)
                .hitTarget()
            }
            .buttonStyle(.borderless)
        }
    }
}
