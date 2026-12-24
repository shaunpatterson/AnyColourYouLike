import Foundation
import Testing

@testable import AnyColourCore

private func clock(_ now: Date) -> CopyClock {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CopyClock(now: now, calendar: calendar, locale: Locale(identifier: "en_GB"))
}

/// 24 December 2026, 15:30.
private let now = Date(timeIntervalSince1970: 1_798_126_200)
private let (minute, hour, day) = (60.0, 3_600.0, 86_400.0)
private let backedUp = now - 80 * minute
private let mine = (0..<43).map { _ in UUID() }

/// The one line, for every way that things can stand.
@Suite struct CopyLineTests {
    private enum Backup: CaseIterable { case off, chosen, good, neverWorked, failing, late, undated }
    private enum Sync: CaseIterable { case off, good, waiting, neverWorked, failing, undated }

    private func copy(
        _ folder: String, _ last: Date?, _ trouble: CopyTrouble?, waiting: Int = 0, without left: Int
    ) -> CopyFacts.Copy {
        CopyFacts.Copy(
            folder: folder, place: .service, last: last, trouble: trouble,
            boards: last == nil ? nil : Set(mine.dropFirst(left)), waiting: waiting)
    }

    private func facts(_ backup: Backup, _ sync: Sync, locked: Int) -> CopyFacts {
        var facts = CopyFacts(device: "iPad")
        (facts.boards, facts.locked, facts.lastSaved) = (Set(mine), Set(mine.prefix(locked)), now - minute)
        facts.isDaily = backup == .late
        (facts.backup, facts.sync) = (self.backup(backup, locked), self.sync(sync, locked))
        return facts
    }

    private func backup(_ backup: Backup, _ locked: Int) -> CopyFacts.Copy? {
        switch backup {
        case .off: nil
        case .chosen: copy("Copies", nil, nil, without: locked)
        case .good: copy("Copies", backedUp, nil, without: locked)
        case .neverWorked: copy("Copies", nil, .full, without: locked)
        case .failing: copy("Copies", now - 9 * day, .missing, without: locked)
        case .late: copy("Copies", now - 5 * day, nil, without: locked)
        case .undated: copy("Copies", now + 5 * day, nil, without: locked)
        }
    }

    private func sync(_ sync: Sync, _ locked: Int) -> CopyFacts.Copy? {
        switch sync {
        case .off: nil
        case .good: copy("Boards", now - 2 * minute, nil, without: locked)
        case .waiting: copy("Boards", now - 2 * minute, nil, waiting: 3, without: locked)
        case .neverWorked: copy("Boards", nil, .notAllowed, without: locked)
        case .failing: copy("Boards", now - 2 * day, .unplugged, without: locked)
        case .undated: copy("Boards", now + day, nil, without: locked)
        }
    }

    /// Across: sync off, good, waiting, never worked, failing, and with a date in the future.
    private static let expected: [Backup: String] = [
        .off: "H S W N X s",
        .chosen: "H S W N X s",
        .good: "B S W N X B",
        // Never is worse than some time ago, and of two that never worked either will do.
        .neverWorked: "F F F ? F F",
        .failing: "M M M N M M",
        .late: "L L L N L L",
        .undated: "b S W N X ?",
    ]
    private static let words = [
        "H": "Only on this iPad",
        "B": "Backed up today at 14:10",
        "b": "Backed up to Copies",
        "F": "No backup yet: there is no space left",
        "M": "No backup for 9 days: the folder cannot be opened",
        "L": "No backup for 5 days: it is made when you close a board",
        "S": "In sync with Boards, 2 minutes ago",
        "s": "In sync with Boards",
        "W": "Waiting for 3 files from Boards",
        "N": "Not in sync yet: the folder may no longer be used",
        "X": "Not in sync for 2 days: the drive is not connected",
    ]
    private static let tones: [String: CopyLine.Tone] = [
        "H": .onlyHere, "B": .fine, "b": .fine, "S": .fine, "s": .fine, "W": .waiting,
    ]

    @Test(arguments: [0, 1, 2])
    func theLineShowsTheWorstOfHowThingsStand(locked: Int) throws {
        for backup in Backup.allCases {
            let row = try #require(Self.expected[backup]).split(separator: " ").map(String.init)
            for (sync, key) in zip(Sync.allCases, row) {
                let facts = facts(backup, sync, locked: locked)
                let line = facts.line(at: clock(now))
                if key == "?" {
                    #expect(["F", "N", "b", "s"].compactMap { Self.words[$0] }.contains(line.words))
                } else {
                    #expect(line.words == Self.words[key], "\(backup) \(sync)")
                    #expect(line.tone == Self.tones[key] ?? .trouble, "\(backup) \(sync)")
                }
                let hasCopy = facts.backup?.last != nil || facts.sync?.last != nil
                let detail =
                    switch locked {
                    case 1: "42 of 43; 1 locked board is only on this iPad"
                    case 2: "41 of 43; 2 locked boards are only on this iPad"
                    default: String?.none
                    }
                #expect(line.detail == (hasCopy ? detail : nil), "\(backup) \(sync)")
            }
        }
    }

    @Test func aBoardIsOnlyHereIfItIsInNeitherCopy() {
        var facts = facts(.good, .good, locked: 2)
        facts.backup?.boards = Set(mine)
        #expect(facts.line(at: clock(now)).detail == nil, "the backup has the locked ones")
        #expect(facts.sync.flatMap(facts.leftOut) == "41 of 43; 2 locked boards are left out")
        #expect(facts.backup.flatMap(facts.leftOut) == nil)
        // Made since.
        facts.boards.insert(UUID())
        #expect(facts.line(at: clock(now)).detail == "43 of 44; 1 board is only on this iPad")
        // Deleted since.
        facts.boards = Set(mine.suffix(3))
        #expect(facts.line(at: clock(now)).detail == nil)
        // Written by a version of the app that did not say which boards were in it.
        facts = self.facts(.good, .off, locked: 2)
        facts.backup?.boards = nil
        #expect(facts.line(at: clock(now)).detail == "41 of 43; 2 locked boards are only on this iPad")
        facts.backup?.last = nil
        #expect(facts.backup.flatMap(facts.leftOut) == nil, "there is none yet")
    }

    @Test func aCopyOnTheSameDeviceIsNotTakenForOneElsewhere() {
        var facts = facts(.good, .off, locked: 0)
        facts.device = "Mac"
        facts.backup?.place = .device
        #expect(facts.line(at: clock(now)).detail == "The copy is on this Mac as well")
        // Older, but it would still be there without this Mac.
        facts.sync = copy("Boards", now - 3 * day, nil, without: 0)
        #expect(facts.line(at: clock(now)) == CopyLine(tone: .fine, words: "In sync with Boards, 3 days ago"))
    }

    @Test func aDailyBackupIsOnlyLateIfThereIsSomethingNewToBackUp() {
        var facts = facts(.late, .off, locked: 0)
        facts.lastSaved = now - 6 * day
        #expect(facts.line(at: clock(now)).words == "Backed up 5 days ago")
        facts = self.facts(.late, .off, locked: 0)
        facts.backup?.last = now - day
        #expect(facts.line(at: clock(now)).words == "Backed up yesterday at 15:30")
    }

    @Test func everyCauseHasWordsOfItsOwn() throws {
        let all: [CopyTrouble] = [
            .unplugged, .offline, .full, .notAllowed, .missing, .unreliable, .damaged(1), .damaged(2), .other("Oh."),
        ]
        #expect(Set(all.map(\.cause)).count == all.count)
        #expect(Set(all.map(\.advice)).count == all.count - 1)
        #expect(CopyTrouble.other("Oh.").advice == "Oh.")
        for trouble in all {
            #expect(try JSONDecoder().decode(CopyTrouble.self, from: JSONEncoder().encode(trouble)) == trouble)
            var facts = facts(.failing, .off, locked: 0)
            facts.backup?.trouble = trouble
            #expect(facts.line(at: clock(now)).words == "No backup for 9 days: \(trouble.cause)")
        }
    }
}
