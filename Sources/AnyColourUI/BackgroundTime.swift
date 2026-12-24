import Foundation

#if canImport(UIKit)
    import UIKit
#endif

/// Work that must not be cut off when the app goes to the background.
@MainActor
enum BackgroundTime {
    static func finish(_ work: @escaping @MainActor () async -> Void) {
        #if canImport(UIKit)
            let app = UIApplication.shared
            var name = UIBackgroundTaskIdentifier.invalid
            func end() {
                app.endBackgroundTask(name)
                name = .invalid
            }
            // Not ending it in time would end the app.
            name = app.beginBackgroundTask(withName: "Saving") { end() }
            Task {
                await work()
                end()
            }
        #else
            Task { await work() }
        #endif
    }
}
