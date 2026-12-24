import SwiftUI

/// What a web page comes to, before it is saved.
struct WebPageSheet: View {
    @Bindable var session: WebPageSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    size
                } footer: {
                    Text(
                        """
                        One file that opens in a browser on any computer, phone or tablet, without this app and \
                        without a network. People can look around and follow links, but change nothing.
                        """)
                }
                if session.hasClips { clips }
                if !session.warnings.isEmpty { warnings }
            }
            .formStyle(.grouped)
            .navigationTitle("Web Page")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save…") { end(.save) }
                        .disabled(session.file == nil)
                        .accessibilityIdentifier("saveWebPage")
                }
            }
        }
        .frame(minWidth: 420, minHeight: 320)
    }

    @ViewBuilder private var size: some View {
        if let problem = session.problem {
            Label(problem, systemImage: "exclamationmark.triangle").accessibilityIdentifier("webPageProblem")
        } else if session.file == nil {
            ProgressView(value: session.work.fraction) { Text("Making the Page…") }
        } else {
            LabeledContent("Size", value: Self.text(session.size)).accessibilityIdentifier("webPageSize")
        }
    }

    private var clips: some View {
        Section {
            Toggle("Include Sound and Video (\(Self.text(session.clipSize)))", isOn: $session.includesClips)
                .accessibilityIdentifier("webPageClips")
        } footer: {
            Text("Without them, only their cards show. Attached files are never included.")
        }
    }

    private var warnings: some View {
        Section {
            ForEach(session.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle") }
            if session.isLarge {
                Button("Export PDF Instead…") { end(.pdf) }.accessibilityIdentifier("webPageAsPDF")
            }
        }
    }

    private static func text(_ bytes: Int) -> String { bytes.formatted(.byteCount(style: .file)) }

    private func end(_ ending: WebPageSession.Ending) {
        session.ending = ending
        dismiss()
    }
}
