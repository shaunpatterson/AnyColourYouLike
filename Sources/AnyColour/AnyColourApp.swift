import AnyColourUI
import SwiftUI

#if canImport(AppKit)
    import AppKit
#endif

@main
struct AnyColourApp: App {
    @State private var model: AppModel

    init() {
        do {
            _model = State(initialValue: try AppModel(root: AppModel.defaultRoot()))
        } catch {
            fatalError("The board library cannot be opened: \(error)")
        }
        #if canImport(AppKit)
            // Launched from `swift run` there is no bundle, so ask to be a normal app.
            NSApplication.shared.setActivationPolicy(.regular)
        #endif
    }

    var body: some Scene {
        WindowGroup("Any Colour You Like") { RootView(model: model) }
    }
}
