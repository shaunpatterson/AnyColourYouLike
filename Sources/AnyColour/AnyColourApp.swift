import AnyColourUI
import AppIntents
import SwiftUI

#if canImport(AppKit)
    import AppKit
#endif

/// Tells Shortcuts that this app's intents live in the package.
struct AnyColourAppIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [AnyColourIntentsPackage.self] }
}

/// The shortcuts offered without any setting up. Xcode only finds these in the app target itself.
struct AnyColourShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CreateBoardIntent(), phrases: ["Create a board in \(.applicationName)"],
            shortTitle: "New Board", systemImageName: "square.and.pencil")
        AppShortcut(
            intent: AddNoteIntent(), phrases: ["Add a note in \(.applicationName)"],
            shortTitle: "Add Note", systemImageName: "note.text.badge.plus")
        AppShortcut(
            intent: ExportBoardIntent(), phrases: ["Export a board from \(.applicationName)"],
            shortTitle: "Export PDF", systemImageName: "doc.richtext")
    }
}

@main
struct AnyColourApp: App {
    @State private var model: AppModel

    init() {
        do {
            let shared = try AppModel(root: AppModel.defaultRoot())
            _model = State(initialValue: shared)
            // Shortcuts work on the same library and open board as the windows.
            AppDependencyManager.shared.add(dependency: shared)
        } catch {
            fatalError("The board library cannot be opened: \(error)")
        }
        #if canImport(AppKit)
            // Launched from `swift run` there is no bundle, so ask to be a normal app.
            NSApplication.shared.setActivationPolicy(.regular)
        #endif
    }

    var body: some Scene {
        WindowGroup("Any Colour You Like") {
            RootView(model: model)
                .onOpenURL { url in Task { await model.handle(url) } }
                // A link is handled by a window that is already open.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        }
    }
}
