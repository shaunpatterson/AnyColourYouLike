import AnyColourUI
import AppIntents
import SwiftUI

#if canImport(AppKit)
    import AppKit
#else
    import UIKit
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

#if canImport(UIKit)
    /// SwiftUI has no scene for a second screen that nobody can touch.
    final class AppDelegate: NSObject, UIApplicationDelegate {
        func application(
            _: UIApplication, configurationForConnecting session: UISceneSession, options _: UIScene.ConnectionOptions
        ) -> UISceneConfiguration {
            let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
            if session.role == .windowExternalDisplayNonInteractive {
                configuration.delegateClass = AudienceSceneDelegate.self
            }
            return configuration
        }
    }
#else
    /// Quitting waits for what was changed last to be saved.
    @MainActor
    final class AppDelegate: NSObject, NSApplicationDelegate {
        static weak var model: AppModel?

        func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
            guard let model = Self.model else { return .terminateNow }
            Task {
                await model.close()
                sender.reply(toApplicationShouldTerminate: true)
            }
            return .terminateLater
        }
    }
#endif

@main
struct AnyColourApp: App {
    #if canImport(UIKit)
        @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    #else
        @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    #endif
    @State private var model: AppModel

    init() {
        do {
            let shared = try AppModel(root: AppModel.defaultRoot())
            _model = State(initialValue: shared)
            shared.noteLaunch(in: .standard)
            #if canImport(UIKit)
                AudienceSceneDelegate.model = shared
            #else
                AppDelegate.model = shared
            #endif
            // Shortcuts work on the same library and open board as the windows.
            AppDependencyManager.shared.add(dependency: shared)
        } catch {
            fatalError("The board library cannot be opened: \(error)")
        }
        #if canImport(AppKit)
            // Launched from `swift run` there is no bundle, so ask to be a normal app.
            NSApplication.shared.setActivationPolicy(.regular)
            AppIcon.showInDock()
        #endif
    }

    var body: some Scene {
        WindowGroup("Any Colour You Like") {
            RootView(model: model)
                .onOpenURL { model.opened($0) }
                // A link is handled by a window that is already open.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        }
        .commands { BoardCommands(model: model) }
        #if os(macOS)
            .commands { AboutCommands() }
        #endif
        #if os(macOS)
            Window("About Any Colour You Like", id: AboutView.window) { AboutView().frame(width: 360, height: 440) }
                .windowResizability(.contentSize)
        #endif
    }
}

#if os(macOS)
    /// Replaces the standard About panel, which has no room for links.
    struct AboutCommands: Commands {
        @Environment(\.openWindow) private var openWindow

        var body: some Commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Any Colour You Like") { openWindow(id: AboutView.window) }
            }
        }
    }
#endif
