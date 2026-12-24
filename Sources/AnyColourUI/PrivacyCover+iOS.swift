#if os(iOS)
    import AnyColourCore
    import SwiftUI
    import UIKit

    /// Hides a locked board while the app is not in use. The system saves a picture of the app to disk for the app
    /// switcher, so that must not show what is encrypted.
    ///
    /// The cover is a window of its own, above sheets, previews and players, which are above every view. It is put
    /// up by the notification itself: SwiftUI's scene phase may only be acted on after the picture is taken.
    struct PrivacyCover: UIViewRepresentable {
        let model: AppModel

        func makeUIView(context _: Context) -> Anchor { Anchor(model: model) }

        func updateUIView(_: Anchor, context _: Context) {
            // It looks at the model when the app is left.
        }

        /// Knows which of the app's windows this is.
        final class Anchor: UIView {
            private let model: AppModel
            private var cover: UIWindow?

            init(model: AppModel) {
                self.model = model
                super.init(frame: .zero)
                isUserInteractionEnabled = false
                let center = NotificationCenter.default
                center.addObserver(
                    self, selector: #selector(leave), name: UIScene.willDeactivateNotification, object: nil)
                center.addObserver(
                    self, selector: #selector(comeBack), name: UIScene.didActivateNotification, object: nil)
            }

            @available(*, unavailable)
            required init?(coder _: NSCoder) { nil }

            @objc
            private func leave(_ note: Notification) {
                guard let scene = window?.windowScene, note.object as? UIScene === scene, cover == nil,
                    model.openInfo?.locked == true
                else { return }
                let next = UIWindow(windowScene: scene)
                next.windowLevel = .alert + 1
                next.rootViewController = UIHostingController(rootView: CoverView())
                next.isHidden = false
                cover = next
            }

            @objc
            private func comeBack(_ note: Notification) {
                guard let scene = cover?.windowScene, note.object as? UIScene === scene else { return }
                cover?.isHidden = true
                cover = nil
            }
        }
    }

    private struct CoverView: View {
        var body: some View {
            Image(systemName: "lock.fill")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.background)
                .ignoresSafeArea()
                .accessibilityLabel("Locked")
        }
    }
#endif
