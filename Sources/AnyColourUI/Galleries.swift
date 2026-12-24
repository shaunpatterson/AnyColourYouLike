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
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .sheetSize(width: 360, height: 480)
    }
}

/// The searchable shape library.
struct ShapeLibrarySheet: View {
    let model: AppModel
    let editor: Editor
    @State private var query = ""
    @State private var describer = ShapeDescriber(model: OnDeviceShapeModel())
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let found = query.isEmpty ? ShapeLibrary.entries : ShapeLibrary.search(query)
        NavigationStack {
            ScrollView {
                MyShapesSection(model: model, query: query) { dismiss() }
                    .padding([.horizontal, .top])
                ShapeDescriptionView(model: model, describer: describer) { dismiss() }
                    .padding([.horizontal, .top])
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12, pinnedViews: .sectionHeaders) {
                    ForEach(ShapeLibrary.categories, id: \.self) { category in
                        let entries = found.filter { $0.category == category }
                        if !entries.isEmpty {
                            Section {
                                ForEach(entries) { entry in
                                    ShapeButton(entry) {
                                        model.insert(entry)
                                        dismiss()
                                    }
                                }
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
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .sheetSize(width: 420, height: 520)
    }
}

extension View {
    /// A Mac sheet is as big as its content asks; on iPad the window decides, and may be narrower than this.
    func sheetSize(width: Double, height: Double) -> some View {
        #if os(macOS)
            frame(minWidth: width, minHeight: height)
        #else
            self
        #endif
    }
}
