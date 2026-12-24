import AnyColourCore
import SwiftUI

/// What to print and on how much paper, with a preview, before the system's own panel.
struct PrintView: View {
    let model: AppModel
    let choose: (PrintSession) -> Void
    @State private var session: PrintSession
    @AppStorage("printPaper") private var usualPaper = PaperSize.usual(in: Locale.current.region).name
    @Environment(\.dismiss) private var dismiss

    /// `choose` is told what to print, just before this closes.
    init(model: AppModel, editor: Editor, choose: @escaping (PrintSession) -> Void) {
        (self.model, self.choose) = (model, choose)
        _session = State(initialValue: PrintSession(editor, paper: PaperSize.usual(in: Locale.current.region)))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PrintPreview(model: model, session: session)
                } footer: {
                    Text(session.summary)
                        .accessibilityIdentifier("printSummary")
                }
                choices
            }
            .formStyle(.grouped)
            .navigationTitle("Print")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Print…") {
                        choose(session)
                        dismiss()
                    }
                    .disabled(session.sheets?.isEmpty != false)
                    .accessibilityIdentifier("printNow")
                }
            }
        }
        .frame(minWidth: 420, minHeight: 560)
        .onAppear {
            if let paper = PaperSize.printable.first(where: { $0.name == usualPaper }) { session.paper = paper }
        }
        .onChange(of: session.paper) { usualPaper = session.paper.name }
    }

    @ViewBuilder private var choices: some View {
        Section {
            if session.canChoosePart {
                Picker("Print", selection: $session.part) {
                    Text("Everything").tag(PrintSession.Part.everything)
                    Text("Selection").tag(PrintSession.Part.selection)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("printPart")
            }
            Picker("Layout", selection: $session.way) { ForEach(session.ways, id: \.self) { Text($0.title) } }
                .accessibilityIdentifier("printLayout")
            Picker("Paper", selection: $session.paper) {
                ForEach(PaperSize.printable) { Text($0.name).tag($0) }
            }
            .accessibilityIdentifier("printPaper")
            if session.way == .poster { PercentField(session: session) }
        } footer: {
            if session.way == .poster {
                Text("Neighboring sheets share a strip of 1 cm. Cut along the marks and lay one over the other.")
            }
        }
    }
}

private struct PercentField: View {
    @Bindable var session: PrintSession

    var body: some View {
        LabeledContent("Scale") {
            HStack {
                TextField("Scale", value: $session.percent, format: .number.precision(.fractionLength(0...1)))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 80)
                    #if os(iOS)
                        .keyboardType(.decimalPad)
                    #endif
                    .accessibilityIdentifier("printScale")
                Text("%")
                Stepper("Scale", value: $session.percent, in: PrintSession.percents, step: 25).labelsHidden()
            }
        }
    }
}

/// The part of the board that is printed, with the edges of the sheets over it.
private struct PrintPreview: View {
    let model: AppModel
    let session: PrintSession
    @State private var picture: CGImage?

    private static let height = 220.0
    /// Edges closer than this would only be a grey area.
    private static let leastGap = 3.0

    private struct Source: Equatable {
        let part: PrintSession.Part
        let way: PrintSession.Way
        /// Only the frames and scenes change what is seen of the board.
        var isPoster: Bool { way == .poster || way == .sheet }

        static func == (a: Self, b: Self) -> Bool {
            a.part == b.part && (a.way == b.way || a.isPoster && b.isPoster)
        }
    }

    var body: some View {
        let sheets = session.sheets ?? []
        let areas = session.content.areas
        let whole = areas.dropFirst().reduce(areas.first ?? Rect(x: 0, y: 0, width: 1, height: 1)) { $0.union($1) }
        Canvas { context, size in
            let fit = min(size.width / whole.width, size.height / whole.height)
            guard fit.isFinite, fit > 0 else { return }
            context.translateBy(
                x: (size.width - whole.width * fit) / 2 - whole.x * fit,
                y: (size.height - whole.height * fit) / 2 - whole.y * fit)
            func place(_ area: Rect) -> CGRect {
                CGRect(x: area.x * fit, y: area.y * fit, width: area.width * fit, height: area.height * fit)
            }
            context.fill(Path(place(whole)), with: .color(.white))
            if let picture { context.draw(Image(decorative: picture, scale: 1), in: place(whole)) }
            for sheet in sheets where place(sheet.area).width > Self.leastGap {
                context.stroke(Path(place(sheet.area)), with: .color(.accentColor), lineWidth: 1.5)
            }
        }
        .frame(height: Self.height)
        .overlay { if picture == nil, !areas.isEmpty { ProgressView() } }
        .task(id: Source(part: session.part, way: session.way)) {
            guard !areas.isEmpty else { return }
            picture = nil
            picture = await model.printPreview(of: session.content.board, whole)
        }
        .accessibilityElement()
        .accessibilityLabel("Preview")
        .accessibilityValue(session.summary)
    }
}
