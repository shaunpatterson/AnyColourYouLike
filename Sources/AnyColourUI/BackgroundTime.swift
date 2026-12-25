#if os(iOS)
    import UIKit

    /// Asks iPadOS not to suspend the app yet.
    @MainActor
    final class BackgroundTime {
        private var id = UIBackgroundTaskIdentifier.invalid

        convenience init(_ name: String) {
            self.init(name) {
                // Whatever is going on may be carried on with later.
            }
        }

        /// `onExpiry` is called when the time is up before `end` is.
        init(_ name: String, onExpiry: @escaping @MainActor @Sendable () -> Void) {
            id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
                onExpiry()
                self?.end()
            }
        }

        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
#endif
