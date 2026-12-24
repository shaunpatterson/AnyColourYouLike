import Foundation

extension SequenceReader {
    // MARK: People

    /// `A as Alice`, perhaps with settings such as `@{ "type": "database" }`, which are passed over.
    mutating func declare(_ text: Substring, isActor: Bool) {
        var words = text
        if let at = words.range(of: "@{"), let end = words[at.upperBound...].firstIndex(of: "}") {
            words = Substring(words[..<at.lowerBound] + words[words.index(after: end)...])
        }
        if words.hasSuffix(" as") { words = words.dropLast(3) }
        let split = words.range(of: " as ")
        guard let id = mention(split.map { words[..<$0.lowerBound] } ?? words) else {
            say("Give the participant a name, as in “participant Server”.")
            return
        }
        guard let place = diagram.participants.firstIndex(where: { $0.id == id }) else { return }
        diagram.participants[place].isActor = isActor
        if let split {
            let name = SequenceWords.plain(words[split.upperBound...])
            if !name.isEmpty { diagram.participants[place].name = name }
        }
    }

    /// Adds whoever has not been named before. `nil` when nobody is named, or there are too many.
    mutating func mention(_ text: Substring) -> String? {
        let id = Diagram.identifier(text)
        guard !id.isEmpty else { return nil }
        if known.contains(id) { return id }
        guard known.count < Diagram.participantLimit else {
            say("There is no room for “\(id)”: a diagram has at most \(Diagram.participantLimit) participants.")
            return nil
        }
        known.insert(id)
        diagram.participants.append(.init(id: id, name: SequenceWords.plain(text.trimmed.prefix(200))))
        return id
    }

    mutating func begin(_ id: String) { busy[id, default: 0] += 1 }

    mutating func end(_ id: String) {
        guard let count = busy[id], count > 0 else {
            mention(leftOut: "\(diagram.name(of: id)) has no bar here that could end.")
            return
        }
        busy[id] = count - 1
    }

    // MARK: Notes and messages

    /// `right of A: words` or `over A,B: words`
    mutating func readNote(_ text: Substring) {
        let (head, words) = Self.halves(text)
        let parts = head.split(separator: " ", maxSplits: 2).map(\.trimmed)
        let side: Diagram.Note.Side? =
            switch (parts.first?.lowercased(), parts.dropFirst().first?.lowercased()) {
            case ("over", _): .over
            case ("left", "of"): .left
            case ("right", "of"): .right
            default: nil
            }
        guard let side else {
            say("Say where the note goes, as in “Note over Server: Checks the password” or “Note right of Server: …”.")
            return
        }
        let names = head.dropFirst(side == .over ? 4 : 0).trimmed
        let who = side == .over ? names : parts.dropFirst(2).first ?? ""
        let people = who.split(separator: ",").prefix(side == .over ? 2 : 1).compactMap { mention($0) }
        guard !people.isEmpty else {
            say("Say whom the note is about, as in “Note over Server: Checks the password”.")
            return
        }
        add(.note(.init(side, of: people, words: SequenceWords.plain(words))))
    }

    /// `A->>+B: words`
    mutating func readMessage(_ text: Substring) {
        let (head, words) = Self.halves(text)
        guard let found = SequenceArrow.find(in: head) else {
            say("“\(text.prefix(40))” makes no sense here. A step looks like “Browser->>Server: Log in”.")
            return
        }
        let sign = found.to.first
        let receiver = sign == "+" || sign == "-" ? found.to.dropFirst() : found.to
        guard let from = mention(found.from) else {
            say("Say who the message comes from, before the arrow.")
            return
        }
        guard let to = mention(receiver) else {
            say("Say who the message goes to, after the arrow.")
            return
        }
        var message = Diagram.Message(from: from, to: to, words: SequenceWords.plain(words))
        (message.isDashed, message.tip) = (found.arrow.isDashed, found.arrow.tip)
        message.isTwoWay = found.arrow.isTwoWay
        if sign == "+" {
            message.bar = .begins
            begin(to)
        } else if sign == "-" {
            message.bar = .ends
            end(from)
        }
        add(.message(message))
    }

    private static func halves(_ text: Substring) -> (Substring, Substring) {
        guard let colon = text.firstIndex(of: ":") else { return (text, "") }
        return (text[..<colon].trimmed, text[text.index(after: colon)...].trimmed)
    }
}
