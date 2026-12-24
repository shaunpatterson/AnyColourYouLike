import AnyColourCore
import SwiftUI

/// Asks what a new board should start with. Return makes a blank one.
struct NewBoardSheet: View {
    let model: AppModel
    @AppStorage(BoardStart.alwaysBlankKey) private var startsBlank = false
    @State private var showsAll = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    /// VoiceOver goes on where the button was that is gone.
    @AccessibilityFocusState private var isMoreHeard: Bool

    private static let corner = 12.0
    private static let blankWidth = 170.0
    private static let more = "more"

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView { choices.padding(20) }
                    .onChange(of: showsAll) {
                        // They are below what is in sight.
                        withAnimation { scroll.scrollTo(Self.more, anchor: .top) }
                        isMoreHeard = true
                    }
            }
            .navigationTitle("New Board")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("cancelNewBoard")
                }
            }
        }
        #if os(iOS)
            .presentationSizing(.page)
        #else
            .frame(width: 740, height: 700)
        #endif
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 20) {
            blank
            TemplateGrid(starting: model.starting, templates: Templates.starters, choose: start)
            if showsAll {
                Text("More Templates")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isMoreHeard)
                    .id(Self.more)
                TemplateGrid(starting: model.starting, templates: Templates.others, choose: start)
            } else {
                Button("All Templates") { showsAll = true }
                    .hitTarget()
                    .accessibilityIdentifier("allTemplates")
            }
            Divider()
            Toggle(isOn: $startsBlank) {
                Text("Always Start Blank")
                Text("New Board then skips this. New Board from Template still opens it.")
            }
            .accessibilityIdentifier("alwaysStartBlank")
        }
    }

    private var blank: some View {
        let edge = RoundedRectangle(cornerRadius: Self.corner)
        return Button {
            start(nil)
        } label: {
            HStack(spacing: 16) {
                if !textSize.isAccessibilitySize {
                    TemplatePicture(starting: model.starting, template: nil).frame(width: Self.blankWidth)
                }
                TemplateWords(name: "Blank", summary: "An empty board to draw and write on", font: .title2.bold())
                Spacer(minLength: 0)
            }
            .padding(12)
            .contentShape(.rect)
            // The outline says that this is what Return chooses.
            .background { edge.fill(.tint.opacity(0.12)).strokeBorder(.tint, lineWidth: 2) }
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("start-blank")
    }

    private func start(_ template: BoardTemplate?) { Task { await model.start(with: template, on: Date()) } }
}

/// Opens the sheet over whatever the window shows.
struct NewBoardPresentation: ViewModifier {
    let model: AppModel
    @Bindable var starting: BoardStart

    init(model: AppModel) { (self.model, _starting) = (model, Bindable(model.starting)) }

    func body(content: Content) -> some View {
        content.sheet(isPresented: $starting.isChoosing) { NewBoardSheet(model: model) }
    }
}
