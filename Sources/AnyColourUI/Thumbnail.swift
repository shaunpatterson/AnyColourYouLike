import AnyColourCore
import SwiftUI

struct Thumbnail: View {
    let model: AppModel
    let info: BoardInfo
    @State private var image: CGImage?

    /// The picture of a large board waits until the board is closed, so closing it counts as a change.
    /// So does locking it, which takes the picture away.
    private var version: [AnyHashable] { [info.modified, info.locked, model.isOpen(info.id)] }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4).fill(.white)
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit().padding(2)
            }
            LockBadge(info: info).accessibilityHidden(true)
        }
        .overlay { RoundedRectangle(cornerRadius: 4).stroke(.quaternary) }
        .task(id: version) { image = await model.thumbnail(for: info) }
    }
}

/// The boards of the current filter, shown when none is open.
struct BoardGrid: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 16)], spacing: 16) {
                ForEach(model.boards) { info in
                    Button {
                        Task { await model.open(info.id) }
                    } label: {
                        VStack(alignment: .leading) {
                            Thumbnail(model: model, info: info).aspectRatio(4 / 3, contentMode: .fit)
                            Text(info.title).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("card-\(info.title)")
                }
            }
            .padding()
        }
        .navigationTitle("Boards")
        .toolbar {
            Button("New Board", systemImage: "square.and.pencil") { Task { await model.askForNewBoard(in: .standard) } }
                .accessibilityIdentifier("gridNewBoard")
        }
    }
}
