import AnyColourCanvas
import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Asks about each PDF with several pages as it arrives.
struct PDFPageChoosing: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        let current = model.pdfs.waiting.first
        content.sheet(
            item: Binding(get: { current }, set: { if $0 == nil, let current { model.cancel(current) } })
        ) { pdf in
            PDFPagesView(file: pdf.file) {
                model.cancel(pdf)
            } add: { pages, arrangement in
                Task { await model.add(pages, arrangement, of: pdf) }
            }
        }
    }
}

/// Which pages of a PDF to add, and how to lay them out.
struct PDFPagesView: View {
    private enum Kind: String, CaseIterable { case all = "All Pages", some = "Some Pages", one = "One Page" }

    let file: PDFFile
    let cancel: () -> Void
    let add: ([Int], PageArrangement) -> Void
    @State private var kind = Kind.all
    @State private var range = ""
    @State private var page = 1
    @State private var arrangement = PageArrangement.column

    private static let previewSide = 480
    private static let previewHeight = 200.0
    private static let width = 380.0
    private static let height = 460.0

    private var choice: PageChoice {
        switch kind {
        case .all: .all
        case .some: .some(range)
        case .one: .one(page)
        }
    }

    private var pages: [Int]? { choice.pages(of: file.pageCount) }

    /// What pressing Add will do, or why it cannot be pressed.
    private var summary: String {
        if let pages { return pages.count == 1 ? "1 page will be added." : "\(pages.count) pages will be added." }
        if kind == .all { return "Only \(PageChoice.limit) pages can be added at a time. Choose some of them." }
        if range.isEmpty { return "Type page numbers from 1 to \(file.pageCount), such as 1-3, 7." }
        return "Use page numbers from 1 to \(file.pageCount), and at most \(PageChoice.limit) pages."
    }

    var body: some View {
        NavigationStack {
            Form {
                pageSection
                if kind != .one {
                    Picker("Arrange", selection: $arrangement) {
                        Text("In a Column").tag(PageArrangement.column)
                        Text("In a Grid").tag(PageArrangement.grid)
                    }
                    .accessibilityIdentifier("pdfArrange")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Add PDF Pages")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel, action: cancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { if let pages { add(pages, arrangement) } }
                        .disabled(pages == nil)
                        .accessibilityIdentifier("pdfAdd")
                }
            }
        }
        .frame(minWidth: Self.width, minHeight: Self.height)
    }

    private var pageSection: some View {
        Section {
            Picker("Pages", selection: $kind) {
                ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .accessibilityIdentifier("pdfPages")
            if kind == .some {
                TextField("Page Numbers", text: $range, prompt: Text("1-3, 7")).accessibilityIdentifier("pdfRange")
            }
            if kind == .one { onePage }
        } footer: {
            Text(summary).accessibilityIdentifier("pdfSummary")
        }
    }

    @ViewBuilder private var onePage: some View {
        Stepper("Page \(page) of \(file.pageCount)", value: $page, in: 1...file.pageCount)
            .accessibilityIdentifier("pdfPage")
        if let picture = file.bitmap(ofPage: page, longest: Self.previewSide) {
            Image(decorative: picture, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(height: Self.previewHeight)
                .frame(maxWidth: .infinity)
        }
    }
}

/// Exporting PDFs with what has been drawn on them, for the Export menu.
struct AnnotatedPDFItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Export Annotated PDF…") { board.export(.pdf, board.model.annotatedPDF(selectionOnly: false)) }
            MenuCommand("Export Selected Pages as Annotated PDF…") {
                board.export(.pdf, board.model.annotatedPDF(selectionOnly: true))
            }
            .disabled(board.editor.selection.isEmpty)
        }
        .disabled(!board.model.images.hasPDFs)
    }
}
