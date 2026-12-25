import AnyColourCore
import Foundation

/// What the person chose for readable copies.
struct ReadableSettings: Codable, Equatable {
    var folder: ChosenFolder?
    var isOn = false
    var format = CopyFormat.pdf
}

/// When to make copies.
struct ReadablePace: Sendable {
    /// Changes tend to come together.
    var settling = Duration.seconds(2)
    /// Nobody has touched the open board for this long, so they are not drawing.
    var quiet = Duration.seconds(5)
    /// The longest it comes to, as it doubles each time they turn out to go on after all.
    var longest = Duration.seconds(300)
}
