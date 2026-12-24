import Foundation

/// The iPads this app is meant for: A16 performance or better. iPadOS 26 also installs on older ones,
/// and the App Store has no known way to leave those out.
public enum SupportedDevice {
    /// Model identifiers of A14 and A15 iPads, as listed in Xcode 26, that are numbered among the M1 ones.
    private static let tooSlow: Set<String> = [
        "iPad13,1", "iPad13,2",  // Air (4th generation)
        "iPad13,18", "iPad13,19",  // iPad (10th generation)
        "iPad14,1", "iPad14,2",  // mini (6th generation)
    ]
    /// Every iPad numbered below this is older still.
    private static let firstWithM1 = 13

    /// Whether a model identifier such as "iPad15,7" is fast enough. Anything unknown counts as new.
    public static func isSupported(_ model: String) -> Bool {
        guard model.hasPrefix("iPad"), let major = model.dropFirst("iPad".count).split(separator: ",").first,
            let generation = Int(major)
        else { return true }
        return generation >= firstWithM1 && !tooSlow.contains(model)
    }

    /// This device's model identifier. In a simulator, the one it imitates.
    public static var model: String {
        if let imitated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return imitated }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { bytes in
            String(bytes: bytes.prefix { $0 != 0 }, encoding: .utf8) ?? ""
        }
    }
}
