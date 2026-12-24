import AnyColourCore
import SwiftUI

/// Which tools the strip shows, which belongs to the person and not to a board.
enum ToolSettings {
    static let showsAllKey = "showsAllTools"

    /// Somebody new starts with the few tools everyone needs. Whoever has boards already keeps what they are used to.
    /// Decided once: a choice, or an earlier launch, stands.
    static func noteLaunch(hasBoards: Bool, in defaults: UserDefaults) {
        guard defaults.object(forKey: showsAllKey) == nil else { return }
        defaults.set(hasBoards, forKey: showsAllKey)
    }
}

public extension AppModel {
    /// Called once as the app starts, before anything is on screen.
    func noteLaunch(in defaults: UserDefaults) {
        ToolSettings.noteLaunch(hasBoards: library.hadBoards, in: defaults)
    }

    /// Makes a board with a few things to try, and opens it.
    internal func startHere() async {
        await attempt {
            let board = try await library.create(title: "Start Here")
            try await library.save(StarterBoard.fill(board))
            await open(board.id)
        }
    }
}

/// Ticks what has been tried on a starter board. A view of its own, because it looks at every step of a zoom.
struct StarterWatch: View {
    let controller: CanvasController
    @State private var zoom: Double?

    var body: some View {
        if controller.isStarting {
            let now = controller.viewport.zoom
            Color.clear
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
                .onAppear { zoom = now }
                .onChange(of: [Double(controller.editor.revision), now, controller.editor.canRedo ? 1 : 0]) {
                    controller.tickStarter(from: zoom ?? now)
                }
        }
    }
}

/// The switch between the few tools and all of them, in menus.
struct AllToolsItem: MenuContent {
    @AppStorage(ToolSettings.showsAllKey) private var showsAll = true

    var entries: [MenuEntry] {
        MenuCommand("Show All Tools") { showsAll.toggle() }
            .ticked(showsAll)
            .accessibilityIdentifier("showAllTools")
    }
}
