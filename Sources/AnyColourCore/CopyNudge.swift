import Foundation

/// When to suggest keeping a copy of the boards somewhere else. Twice at most.
public struct CopyNudge: Codable, Equatable, Sendable {
    private static let day: TimeInterval = 24 * 60 * 60
    /// Enough boards to miss, or time enough to have forgotten that they are nowhere else.
    private static let (enoughBoards, longEnough) = (3, 7 * day)
    private static let rest = 30 * day
    private static let patience = 2

    /// Since when there have been boards and no other copy of them.
    private(set) var since: Date?
    private(set) var refusals = 0
    private(set) var lastRefusal: Date?

    public init() {
        // Nothing has been asked yet.
    }

    private enum CodingKeys: String, CodingKey { case since, refusals, lastRefusal }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        since = try? values.decodeIfPresent(Date.self, forKey: .since)
        refusals = max(0, (try? values.decodeIfPresent(Int.self, forKey: .refusals)) ?? 0)
        lastRefusal = try? values.decodeIfPresent(Date.self, forKey: .lastRefusal)
    }

    /// Takes note of how things are. `hasFolder` is whether backups or sync have one.
    public mutating func follow(boards: Int, hasFolder: Bool, at now: Date) {
        // A clock that was ahead must not put this off for years.
        lastRefusal = lastRefusal.map { min($0, now) }
        since = boards == 0 || hasFolder ? nil : min(since ?? now, now)
    }

    public func isDue(boards: Int, at now: Date) -> Bool {
        guard let since, refusals < Self.patience else { return false }
        if let lastRefusal, now.timeIntervalSince(lastRefusal) < Self.rest { return false }
        return boards >= Self.enoughBoards || now.timeIntervalSince(since) >= Self.longEnough
    }

    public mutating func refuse(at now: Date) {
        lastRefusal = now
        // A counter that somebody else wrote may be as high as they go.
        refusals = min(refusals, Self.patience) + 1
    }
}
