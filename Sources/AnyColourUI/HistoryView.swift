import AnyColourCore
import SwiftUI

/// Earlier states of the open board.
struct HistoryView: View {
    let model: AppModel
    @State private var versions: [BoardVersion] = []
    @State private var name = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Version name", text: $name)
                    Button("Save Version") {
                        Task {
                            await model.saveVersion(named: name)
                            name = ""
                            versions = await model.versions()
                        }
                    }
                }
                Section("Versions") {
                    if versions.isEmpty { Text("No earlier versions yet.").foregroundStyle(.secondary) }
                    ForEach(versions) { version in row(version) }
                }
            }
            .navigationTitle("History")
            .toolbar { Button("Done") { dismiss() } }
        }
        .frame(minWidth: 360, minHeight: 480)
        .task { versions = await model.versions() }
    }

    private func row(_ version: BoardVersion) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(version.label ?? version.date.formatted(date: .abbreviated, time: .shortened))
                Text("\(version.itemCount) items").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Restore") {
                Task {
                    await model.restore(version)
                    dismiss()
                }
            }
        }
    }
}
