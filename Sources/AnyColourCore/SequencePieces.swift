import Foundation

/// One thing on the board that a sequence diagram is made of.
struct SequencePiece {
    /// Which part it is, such as "3.line" for the arrow of the fourth step or "Server.box".
    let key: String
    var content: Item.Content
    /// What it stands for, for somebody who cannot see it.
    var about: String?
    /// The key of what the start of a line holds on to.
    var anchor: String?

    static let frameKey = "frame"

    /// What a step or participant is known by on the board. A participant's name may look like a number.
    static func key(step: Int, _ part: String) -> String { "\(step).\(part)" }
    static func key(person: String, _ part: String) -> String { "@\(person).\(part)" }
}
