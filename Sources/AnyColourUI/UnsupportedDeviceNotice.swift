import AnyColourCore
import SwiftUI

/// Says once that an older iPad is not supported. The app still opens, so that nobody is locked out of
/// their boards.
struct UnsupportedDeviceNotice: ViewModifier {
    @AppStorage("toldUnsupported") private var told = false

    func body(content: Content) -> some View {
        content.alert(
            "This iPad Is Not Supported",
            isPresented: Binding(
                get: { !told && !SupportedDevice.isSupported(SupportedDevice.model) }, set: { _ in told = true })
        ) {
            Button("Continue") { told = true }
        } message: {
            Text(
                "Any Colour You Like is made for iPad (A16), iPad mini (A17 Pro) and iPads with an M-series chip. "
                    + "On this one, large boards may be slow or close unexpectedly.")
        }
    }
}
