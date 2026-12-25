import Foundation

/// The one line that says where the boards are.
public struct CopyLine: Equatable, Sendable {
    /// The worst comes last.
    public enum Tone: Int, Sendable { case fine, waiting, onlyHere, trouble }

    public var tone: Tone
    public var words: String
    /// What the line alone would leave unsaid, such as boards that are in no copy.
    public var detail: String?
}

/// What is known about the copies of a library. It never says that boards are safe, only where copies are and how old.
public struct CopyFacts: Equatable, Sendable {
    /// A folder with copies in it.
    public struct Copy: Equatable, Sendable {
        public var folder: String
        public var place: FolderPlace
        /// When there was last a whole one.
        public var last: Date?
        public var trouble: CopyTrouble?
        /// Which boards were in it. `nil` if that was not written down, as by earlier versions of the app.
        public var boards: Set<UUID>?
        /// Files from other devices that have yet to arrive.
        public var waiting: Int

        public init(
            folder: String, place: FolderPlace, last: Date?, trouble: CopyTrouble?, boards: Set<UUID>?, waiting: Int
        ) {
            (self.folder, self.place, self.last) = (folder, place, last)
            (self.trouble, self.boards, self.waiting) = (trouble, boards, waiting)
        }
    }

    private enum Kind { case backup, sync }

    /// After this many days without the backup of the day, people would want to know.
    private static let patience = 2

    /// "iPad" or "Mac".
    public var device: String
    /// The boards on this device but for those in Recently Deleted, and which of them are locked.
    public var boards: Set<UUID> = []
    public var locked: Set<UUID> = []
    public var lastSaved: Date?
    public var backup: Copy?
    /// Whether a backup is made every day by itself.
    public var isDaily = false
    public var sync: Copy?
    /// Files that other apps can open, which cannot be turned back into boards.
    public var readable: Copy?

    public init(device: String) { self.device = device }

    /// Trouble always shows. Among copies that are fine, the one that would lose the least if the device broke does.
    public func line(at clock: CopyClock) -> CopyLine {
        let states = [
            backup.flatMap { state(of: $0, .backup, at: clock) }, sync.flatMap { state(of: $0, .sync, at: clock) },
        ]
        let worst = states.compactMap(\.self).max { a, b in
            if a.tone != b.tone { return a.tone.rawValue < b.tone.rawValue }
            if a.tone == .trouble { return a.last > b.last }
            return a.isElsewhere == b.isElsewhere ? a.last < b.last : b.isElsewhere
        }
        guard let worst else {
            return CopyLine(tone: .onlyHere, words: "Only on this \(device)", detail: late)
        }
        let details = [detail, late].compactMap(\.self)
        return CopyLine(
            tone: worst.tone, words: worst.words, detail: details.isEmpty ? nil : details.joined(separator: "\n"))
    }

    private var late: String? {
        readable?.trouble.map { "Readable copies are not up to date: \($0.cause)" }
    }

    private struct State {
        var tone: CopyLine.Tone
        var words: String
        var last: Date
        var isElsewhere: Bool
    }

    /// `nil` if there is no copy yet, and nothing has gone wrong either.
    private func state(of copy: Copy, _ kind: Kind, at clock: CopyClock) -> State? {
        // A date in the future says nothing about how old the copy is.
        let known = copy.last.flatMap { clock.ago($0) == nil ? nil : $0 }
        func state(_ tone: CopyLine.Tone, _ words: String) -> State {
            State(tone: tone, words: words, last: known ?? .distantPast, isElsewhere: copy.place != .device)
        }
        if let cause = copy.trouble?.cause ?? (kind == .backup ? overdue(at: clock) : nil) {
            let since = copy.last.map { clock.since($0).map { " \($0)" } ?? "" } ?? " yet"
            return state(.trouble, "\(kind == .backup ? "No backup" : "Not in sync")\(since): \(cause)")
        }
        guard let last = copy.last else { return nil }
        if copy.waiting > 0 {
            return state(.waiting, "Waiting for \(CopyClock.count(copy.waiting, "file")) from \(copy.folder)")
        }
        switch kind {
        case .backup: return state(.fine, "Backed up \(clock.day(last) ?? "to \(copy.folder)")")
        case .sync: return state(.fine, "In sync with \(copy.folder)\(clock.ago(last).map { ", \($0)" } ?? "")")
        }
    }

    /// The daily backup is made when a board is closed. One that stays open for a week goes without.
    private func overdue(at clock: CopyClock) -> String? {
        guard isDaily, let last = backup?.last, let lastSaved, lastSaved > last,
            clock.days(since: last) >= Self.patience
        else { return nil }
        return "it is made when you close a board"
    }

    // MARK: Boards that are only here

    private func contents(of copy: Copy?) -> Set<UUID> {
        guard let copy, copy.last != nil else { return [] }
        return copy.boards?.intersection(boards) ?? boards.subtracting(locked)
    }

    private var detail: String? {
        let copies = [backup, sync].compactMap(\.self).filter { $0.last != nil }
        if copies.isEmpty { return nil }
        if let count = count(contents(of: backup).union(contents(of: sync)), "only on this \(device)") { return count }
        return copies.allSatisfy { $0.place == .device } ? "The copy is on this \(device) as well" : nil
    }

    /// Such as "41 of 43; 2 locked boards are left out". `nil` if every board is in the copy, or there is none.
    public func leftOut(of copy: Copy) -> String? {
        copy.last == nil ? nil : count(contents(of: copy), "left out")
    }

    private func count(_ copied: Set<UUID>, _ fate: String) -> String? {
        let rest = boards.subtracting(copied)
        if rest.isEmpty { return nil }
        let kind = rest.isSubset(of: locked) ? "locked board" : "board"
        let left = "\(CopyClock.count(rest.count, kind)) \(rest.count == 1 ? "is" : "are") \(fate)"
        return "\(copied.count) of \(boards.count); \(left)"
    }
}
