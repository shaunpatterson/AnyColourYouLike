import AnyColourCore
import SwiftUI

#if os(iOS)
    /// In a narrow window the list of boards takes the place of the board, and of its bar.
    struct LibraryAudienceBar: ViewModifier {
        let model: AppModel
        @Environment(\.horizontalSizeClass) private var width

        func body(content: Content) -> some View {
            content.safeAreaInset(edge: .top, spacing: 0) { if width == .compact { AudienceBar(model: model) } }
        }
    }
#endif

/// Says what the people at the second screen see, and changes it. There whenever they see something of ours, even
/// with no board open or while presenting, so that nobody forgets a picture that stands still.
struct AudienceBar: View {
    let model: AppModel

    var body: some View {
        if model.canDirectAudience {
            VStack(spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    row { status }
                    row { EmptyView() }
                    row { EmptyView() }.labelStyle(.iconOnly)
                }
                .padding(.horizontal, HitTarget.spacing)
                .padding(.vertical, 2)
                Divider()
            }
            .background(.bar)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Second Screen")
            .accessibilityIdentifier("audienceBar")
        }
    }

    private func row(@ViewBuilder _ start: () -> some View) -> some View {
        HStack(spacing: HitTarget.spacing) {
            start()
            Spacer(minLength: 0)
            if let page = model.nextAudiencePage {
                Button("Show “\(Self.short(FrameTitle.text(of: page)))”", systemImage: "arrow.right") {
                    model.showAudience(.wholePage)
                }
                .buttonStyle(AudienceButtonStyle(selected: false))
                .accessibilityIdentifier("audienceNextPage")
            }
            ForEach(AudienceMode.allCases, id: \.self) { mode in
                Button(mode.title, systemImage: mode.icon) { model.showAudience(mode) }
                    .buttonStyle(AudienceButtonStyle(selected: mode == model.audience.mode))
                    .disabled(mode == .wholePage && model.controller == nil)
                    .accessibilityAddTraits(mode == model.audience.mode ? .isSelected : [])
                    .accessibilityIdentifier("audience-\(mode)")
            }
        }
    }

    private var status: some View {
        Label(words, systemImage: "display").lineLimit(1).foregroundStyle(.secondary)
            .accessibilityIdentifier("audienceStatus")
    }

    /// A long title must not push out the names of the buttons.
    private static func short(_ title: String) -> String { title.count > 24 ? "\(title.prefix(23))…" : title }

    private var words: String {
        if model.audience.isBlank { return "Second Screen: Blank" }
        return model.audiencePageName.map { "Second Screen: \(Self.short($0))" } ?? "Second Screen"
    }
}

/// Words with their icon, or the icon alone where there is no room.
private struct AudienceButtonStyle: ButtonStyle {
    private static let corner = 8.0

    let selected: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let edge = RoundedRectangle(cornerRadius: Self.corner)
        configuration.label
            .lineLimit(1)
            .padding(.horizontal, HitTarget.spacing)
            .hitTarget()
            // The outline says which one is on without relying on color.
            .background { if selected { edge.fill(.tint.opacity(0.2)).strokeBorder(.tint, lineWidth: 2) } }
            .opacity(isEnabled ? configuration.isPressed ? 0.6 : 1 : 0.35)
            .accessibilityShowsLargeContentViewer()
    }
}
