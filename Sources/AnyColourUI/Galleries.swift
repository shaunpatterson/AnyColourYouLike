import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Ready-made boards to drop into the current one.
struct TemplateGallery: View {
    let model: AppModel
    let editor: Editor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(Set(Templates.all.map(\.category))).sorted(), id: \.self) { category in
                    Section(category) {
                        ForEach(Templates.all.filter { $0.category == category }) { template in
                            Button(template.name) {
                                model.insert(template)
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Templates")
            .toolbar { Button("Cancel") { dismiss() } }
        }
        .frame(minWidth: 360, minHeight: 480)
    }
}

/// The searchable shape library.
struct ShapeLibrarySheet: View {
    let model: AppModel
    let editor: Editor
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let found = query.isEmpty ? ShapeLibrary.entries : ShapeLibrary.search(query)
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12, pinnedViews: .sectionHeaders) {
                    ForEach(ShapeLibrary.categories, id: \.self) { category in
                        let entries = found.filter { $0.category == category }
                        if !entries.isEmpty {
                            Section {
                                ForEach(entries) { entry in cell(entry) }
                            } header: {
                                Text(category).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.background)
                            }
                        }
                    }
                }
                .padding()
            }
            .searchable(text: $query, prompt: "Search shapes")
            .navigationTitle("Shapes")
            .toolbar { Button("Cancel") { dismiss() } }
        }
        .frame(minWidth: 420, minHeight: 520)
    }

    private func cell(_ entry: ShapeLibrary.Entry) -> some View {
        Button {
            model.insert(entry)
            dismiss()
        } label: {
            Path(ShapeLibrary.shape(entry, frame: Rect(x: 0, y: 0, width: 44, height: 44)).cgPath)
                .fill(.tint)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .help(entry.name)
        .accessibilityLabel(entry.name)
    }
}
