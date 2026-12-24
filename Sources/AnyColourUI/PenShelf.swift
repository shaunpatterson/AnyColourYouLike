import AnyColourCore
import SwiftUI

@MainActor
extension FavoritePen {
    /// Such as "Red Marker, 20 pt": what VoiceOver says, and the menus show.
    var title: String {
        let color = ColorSwatches.name(of: .one(pen.color))
        let kind = PenKind(rawValue: inkType)?.title ?? "Pen"
        let width = pen.width.formatted(.number.precision(.fractionLength(0...1)))
        return "\(color) \(kind), \(width) pt"
    }
}

/// Favourite pens beside the canvas while drawing: one touch takes a pen in hand just as it was kept.
struct PenShelf: View {
    let model: AppModel
    let controller: CanvasController
    /// The edge of the canvas it stands at.
    var side = HorizontalAlignment.leading
    @AppStorage("penShelfFolded") private var folded = false

    var body: some View {
        if controller.tool == .pen, model.presenting == nil {
            let current = model.favoritePens.matching(controller.pens)
            VStack(spacing: HitTarget.spacing) {
                if !folded {
                    ForEach(model.favoritePens.all) { favorite in button(favorite, chosen: favorite == current) }
                    if model.favoritePens.all.count < FavoritePens.limit {
                        Button("Add Pen to Favorites", systemImage: "plus") {
                            model.changeFavoritePens { $0.add(controller.pens) }
                        }
                        .disabled(current != nil)
                        .accessibilityIdentifier("addFavoritePen")
                    }
                }
                Button(
                    folded ? "Show Favorite Pens" : "Hide Favorite Pens",
                    systemImage: folded
                        ? "pencil.and.scribble" : side == .leading ? "chevron.compact.left" : "chevron.compact.right"
                ) { folded.toggle() }
                .accessibilityIdentifier("foldPens")
            }
            .buttonStyle(IconButtonStyle())
            .padding(4)
            .background(.regularMaterial, in: Capsule())
            .padding(side == .leading ? .leading : .trailing, 8)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Favorite Pens")
        }
    }

    private func button(_ favorite: FavoritePen, chosen: Bool) -> some View {
        Button {
            controller.pickUp(favorite)
        } label: {
            PenSwatch(favorite: favorite)
        }
        .buttonStyle(IconButtonStyle(selected: chosen))
        .help(favorite.title)
        .accessibilityLabel(favorite.title)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("favoritePen")
        .contextMenu {
            Button("Replace with Current Pen") {
                model.changeFavoritePens { $0.replace(favorite.id, with: controller.pens) }
            }
            .disabled(model.favoritePens.matching(controller.pens) != nil)
            Button("Move Up") { model.changeFavoritePens { $0.move(favorite.id, by: -1) } }
                .disabled(favorite.id == model.favoritePens.all.first?.id)
            Button("Move Down") { model.changeFavoritePens { $0.move(favorite.id, by: 1) } }
                .disabled(favorite.id == model.favoritePens.all.last?.id)
            Button("Remove", role: .destructive) { model.changeFavoritePens { $0.remove(favorite.id) } }
        }
    }
}

/// A short stroke in the pen's colour, as thick as fits.
private struct PenSwatch: View {
    let favorite: FavoritePen

    private static let widths = 2.0...14.0

    var body: some View {
        let width = min(max(favorite.pen.width, Self.widths.lowerBound), Self.widths.upperBound)
        Path { path in
            path.move(to: CGPoint(x: 8, y: 20))
            path.addCurve(
                to: CGPoint(x: 20, y: 8), control1: CGPoint(x: 9, y: 9), control2: CGPoint(x: 19, y: 19))
        }
        .stroke(favorite.pen.color.color, style: StrokeStyle(lineWidth: width, lineCap: .round))
        .opacity(favorite.pen.opacity)
        // So that a white or pale pen can be seen on the strip.
        .shadow(color: .secondary, radius: 0.5)
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}
