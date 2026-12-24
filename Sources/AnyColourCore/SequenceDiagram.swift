import Foundation

/// Who says what to whom, and in which order: what a sequence diagram shows, without how it looks.
///
/// It can be written as [Mermaid](https://mermaid.js.org/syntax/sequenceDiagram.html), and steps are a flat list as
/// they are there: a block has a step that opens it and one that closes it. That is also what a person sees and moves.
public struct SequenceDiagram: Equatable, Sendable {
    public struct Participant: Equatable, Sendable, Identifiable {
        /// What the text calls it, which stays the same when it gets another name.
        public let id: String
        public var name: String
        /// Whether it is a person, who gets a figure.
        public var isActor: Bool

        public init(id: String, name: String, isActor: Bool = false) {
            (self.id, self.name, self.isActor) = (id, name, isActor)
        }

        /// Never empty.
        public var title: String { name.allSatisfy(\.isWhitespace) ? id : name }
    }

    public struct Message: Equatable, Sendable {
        /// What a message ends in.
        public enum Tip: Sendable, CaseIterable { case filled, open, cross, bare }

        /// What a message does to the bars that show who is busy.
        public enum Bar: Sendable, CaseIterable {
            case unchanged
            /// One begins at whom it goes to.
            case begins
            /// The one at whom it comes from ends.
            case ends
        }

        public var from: String
        public var to: String
        public var words: String
        /// As a reply is drawn.
        public var isDashed = false
        public var tip = Tip.filled
        public var isTwoWay = false
        public var bar = Bar.unchanged

        public init(from: String, to: String, words: String = "", isDashed: Bool = false) {
            (self.from, self.to, self.words, self.isDashed) = (from, to, words, isDashed)
        }
    }

    public struct Note: Equatable, Sendable {
        public enum Side: Sendable, CaseIterable { case over, left, right }

        public var side: Side
        /// One, or for a note over several the first and the last of them.
        public var of: [String]
        public var words: String

        public init(_ side: Side = .over, of: [String], words: String = "") {
            (self.side, self.of, self.words) = (side, of, words)
        }
    }

    public enum Block: String, Sendable, CaseIterable {
        case loop, alt, opt, par, critical, `break`, rect

        /// What begins another part of it; `nil` when it has only one.
        var branch: String? {
            switch self {
            case .alt: "else"
            case .par: "and"
            case .critical: "option"
            case .loop, .opt, .break, .rect: nil
            }
        }
    }

    public struct Step: Equatable, Sendable, Identifiable {
        public enum Kind: Equatable, Sendable {
            case message(Message)
            case note(Note)
            /// Bars that begin or end between messages.
            case activate(String), deactivate(String)
            case open(Block, words: String)
            /// The next part of the block around it.
            case branch(words: String)
            case close
            /// A line of the text that shows nothing, such as a comment, but is not to be lost.
            case aside(String)
        }

        /// Tells steps apart while they are changed, and is not kept.
        public var id: UUID
        public var kind: Kind

        public init(_ kind: Kind, id: UUID = UUID()) { (self.id, self.kind) = (id, kind) }

        /// Two diagrams that say the same are the same.
        public static func == (a: Self, b: Self) -> Bool { a.kind == b.kind }
    }

    public struct Numbering: Equatable, Sendable {
        public var start = 1
        public var step = 1

        public init(start: Int = 1, step: Int = 1) { (self.start, self.step) = (start, step) }
    }

    public var title: String
    /// Set when messages are numbered.
    public var numbering: Numbering?
    public var participants: [Participant]
    public var steps: [Step]

    /// More than this is not a diagram anyone reads.
    public static let participantLimit = 60
    public static let stepLimit = 1_000
    static let lengthLimit = 200_000

    public init(
        title: String = "", numbering: Numbering? = nil, participants: [Participant] = [], steps: [Step] = []
    ) {
        (self.title, self.numbering, self.participants, self.steps) = (title, numbering, participants, steps)
    }

    public func participant(_ id: String) -> Participant? { participants.first { $0.id == id } }

    /// Its name, or for one there is no more what the text calls it.
    public func name(of id: String) -> String { participant(id)?.title ?? id }

    /// Whether there is nothing to draw.
    public var isEmpty: Bool { participants.isEmpty }
}

extension SequenceDiagram.Step.Kind {
    /// Everyone it mentions.
    var people: [String] {
        switch self {
        case .message(let message): [message.from, message.to]
        case .note(let note): note.of
        case .activate(let id), .deactivate(let id): [id]
        case .open, .branch, .close, .aside: []
        }
    }
}

public extension SequenceDiagram {
    /// Shows what there is: somebody asks, somebody looks something up, and there are two ways it can end.
    static let example: Self = {
        let text = """
            sequenceDiagram
                title: Signing In
                actor User
                participant App
                participant Server
                User->>App: Name and password
                App->>+Server: Is this right?
                Server->>Server: Look it up
                alt it is right
                    Server-->>App: Yes, and a key
                    App-->>User: Welcome back
                else it is wrong
                    Server-->>-App: No
                    App-->>User: Try again
                end
                Note over App,Server: The password is never stored
            """
        return Self(text) ?? Self()
    }()
}
