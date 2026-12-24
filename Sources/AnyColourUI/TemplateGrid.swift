import AnyColourCore
import SwiftUI

/// Templates to choose from: a picture, a name and a few words each. Very large text leaves no room for
/// pictures.
struct TemplateGrid: View {
    let starting: BoardStart
    let templates: [BoardTemplate]
    let choose: (BoardTemplate) -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    private static let tileWidth = 150.0

    var body: some View {
        if textSize.isAccessibilitySize {
            LazyVStack(alignment: .leading, spacing: 16) { tiles }
        } else {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Self.tileWidth), spacing: 16, alignment: .top)], spacing: 16
            ) {
                tiles
            }
        }
    }

    private var tiles: some View {
        ForEach(templates) { template in
            Button {
                choose(template)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if !textSize.isAccessibilitySize { TemplatePicture(starting: starting, template: template) }
                    TemplateWords(name: template.name, summary: template.summary, font: .headline)
                }
                .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("start-\(template.id)")
        }
    }
}

struct TemplateWords: View {
    let name: String
    let summary: String
    let font: Font

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(font)
            Text(summary).font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.leading)
    }
}

/// Drawn from the template itself, so that it shows what the person will get.
struct TemplatePicture: View {
    let starting: BoardStart
    /// `nil` is a blank board.
    let template: BoardTemplate?
    @State private var picture: CGImage?
    @Environment(\.colorScheme) private var scheme

    private static let corner = 8.0

    var body: some View {
        let edge = RoundedRectangle(cornerRadius: Self.corner)
        edge.fill(.quaternary)
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay { if let picture { Image(decorative: picture, scale: 1).resizable() } }
            .clipShape(edge)
            .overlay { edge.stroke(.quaternary) }
            // The words say the same.
            .accessibilityHidden(true)
            .task(id: scheme) { picture = await starting.picture(of: template, inDarkMode: scheme == .dark) }
    }
}
