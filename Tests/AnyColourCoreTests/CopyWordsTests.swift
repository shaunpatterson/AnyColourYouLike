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
private let mine = (0..<43).map { _ in UUID() }

@Suite struct CopyClockTests {
    @Test func agesAreSaidAsPeopleSayThem() {
        struct Age {
            var seconds: TimeInterval
            var ago: String?
            var day: String?

            init(_ seconds: TimeInterval, _ ago: String?, _ day: String?) {
                (self.seconds, self.ago, self.day) = (seconds, ago, day)
            }
        }
        let ages: [Age] = [
            Age(0, "just now", "today at 15:30"),
            Age(59, "just now", "today at 15:29"),
            Age(minute, "1 minute ago", "today at 15:29"),
            Age(59 * minute, "59 minutes ago", "today at 14:31"),
            Age(hour, "1 hour ago", "today at 14:30"),
            Age(5.5 * hour, "5 hours ago", "today at 10:00"),
            Age(16 * hour, "yesterday at 23:30", "yesterday at 23:30"),
            Age(9 * day, "9 days ago", "9 days ago"),
            Age(40 * day, "on 14 November 2026", "on 14 November 2026"),
            // Two clocks that differ a little, and one that was wrong.
            Age(-30, "just now", "today at 15:30"),
            Age(-2 * minute, nil, nil),
            Age(-400 * day, nil, nil),
            Age(1e300, nil, nil),
        ]
        for age in ages {
            let date = Date(timeIntervalSinceReferenceDate: now.timeIntervalSinceReferenceDate - age.seconds)
            #expect(clock(now).ago(date) == age.ago, "\(age.seconds)")
            #expect(clock(now).day(date) == age.day, "\(age.seconds)")
        }
    }

    @Test func aFailureIsDatedFromTheLastCopy() {
        #expect(clock(now).since(now - 9 * day) == "for 9 days")
        #expect(clock(now).since(now - 40 * day) == "for 40 days")
        #expect(clock(now).since(now - day) == "since yesterday at 15:30")
        #expect(clock(now).since(now - hour) == "since today at 14:30")
        #expect(clock(now).since(now + day) == nil)
        #expect(clock(now).days(since: now + day) == 0)
    }
}

@Suite struct CopyTroubleTests {
    @Test func whatIsWrongDependsOnWhereTheFolderIs() {
        let offline = NSError(domain: "NSFileProviderErrorDomain", code: -1_004)
        let cases: [(error: (any Error, FolderPlace), trouble: CopyTrouble)] = [
            ((WriteError.unavailable, .drive), .unplugged),
            ((WriteError.unavailable, .server), .offline),
            ((WriteError.unavailable, .device), .missing),
            ((SyncError.folderUnavailable, .drive), .unplugged),
            ((SyncError.folderUnavailable, .service), .missing),
            ((CocoaError(.fileWriteNoPermission), .service), .notAllowed),
            ((CocoaError(.fileWriteOutOfSpace), .drive), .full),
            ((CocoaError(.userCancelled), .service), .offline),
            ((URLError(.notConnectedToInternet), .service), .offline),
            ((offline, .service), .offline),
            ((NSError(domain: "x", code: 1, userInfo: [NSUnderlyingErrorKey: offline]), .unknown), .offline),
            ((POSIXError(.EHOSTUNREACH), .server), .offline),
            ((WriteError.unreliable, .drive), .unreliable),
            ((SyncError.busy, .device), .other("A sync is already running.")),
        ]
        for ((error, place), trouble) in cases { #expect(CopyTrouble(error, in: place) == trouble) }
        #expect(WriteError.offline.errorDescription?.contains("network") == true)
    }

    @Test func aFolderIsWhereItsPathAndItsDiskSay() {
        func place(_ path: String, isSynced: Bool, isLocal: Bool?, isInternal: Bool?) -> FolderPlace {
            FolderPlace(path: path, isSynced: isSynced, isLocal: isLocal, isInternal: isInternal)
        }
        // On this device's own disk, as far as the system says.
        func inside(_ path: String) -> FolderPlace { place(path, isSynced: false, isLocal: true, isInternal: true) }
        let ipad = "/private/var/mobile"
        #expect(inside("\(ipad)/Library/Mobile Documents/com~apple~CloudDocs/Boards") == .service)
        #expect(inside("/Users/a/Library/CloudStorage/Dropbox/Boards") == .service)
        #expect(inside("\(ipad)/Library/LiveFiles/com.apple.filesystems.smbclientd/x/Boards") == .server)
        #expect(inside("\(ipad)/Library/LiveFiles/com.apple.filesystems.userfsd/x/Boards") == .drive)
        #expect(inside("\(ipad)/Containers/Shared/AppGroup/x/File Provider Storage/Boards") == .unknown)
        #expect(inside("/Users/a/Documents/Boards") == .device)
        #expect(place("/anywhere", isSynced: true, isLocal: true, isInternal: true) == .service)
        #expect(place("/Volumes/Office", isSynced: false, isLocal: false, isInternal: nil) == .server)
        #expect(place("/Volumes/Stick", isSynced: false, isLocal: true, isInternal: false) == .drive)
        #expect(place("/Users/a/Boards", isSynced: false, isLocal: nil, isInternal: nil) == .unknown)
        #expect(FolderPlace(of: URL(filePath: "/no/such/folder")) == .unknown)
    }
}

@Suite struct CopyWordsTests {
    private func words(_ boards: Int, _ alreadyHere: Int, _ isWhole: Bool, here: Int) -> String {
        var facts = CopyFacts(device: "iPad")
        facts.boards = Set(mine.prefix(here))
        return facts.words(for: SyncSurvey(boards: boards, alreadyHere: alreadyHere, isWhole: isWhole))
    }

    @Test func whatSyncingWillDoIsSaidFirst() {
        #expect(
            words(31, 0, true, here: 12)
                == "This folder has 31 boards. They will be added to your 12. Nothing here is removed.")
        #expect(
            words(1, 0, true, here: 0)
                == "This folder has 1 board. It will be added to this iPad. Nothing here is removed.")
        #expect(
            words(31, 10, true, here: 12) == "This folder has 31 boards, and 10 of them are here already. "
                + "The other 21 will be added to your 12. Nothing here is removed.")
        #expect(
            words(2, 1, true, here: 1) == "This folder has 2 boards, and 1 of them is here already. "
                + "The other will be added to your 1. Nothing here is removed.")
        #expect(
            words(12, 12, true, here: 12)
                == "This folder has 12 boards, and all are here already. Nothing here is removed.")
        #expect(
            words(1, 1, true, here: 1) == "This folder has 1 board, and it is here already. Nothing here is removed.")
        #expect(words(0, 0, false, here: 12).hasPrefix("This folder is in use by another device."))
        #expect(words(3, 0, false, here: 12).contains("There may be more"))
        #expect(!words(3, 0, true, here: 12).contains("There may be more"))
    }

    @Test func afterwardsTheBoardsAreCounted() {
        var facts = CopyFacts(device: "Mac")
        #expect(facts.afterStopping == nil)
        facts.boards = [UUID()]
        #expect(facts.afterStopping == "Your board is still on this Mac.")
        #expect(facts.afterSync(inFolder: 1) == "1 board here, 1 in the folder.")
        facts.boards = Set(mine)
        #expect(facts.afterStopping == "Your 43 boards are still on this Mac.")
        #expect(facts.afterSync(inFolder: 43) == "43 boards here, 43 in the folder.")
    }
}

@Suite struct CopyNudgeTests {
    private func due(_ nudge: CopyNudge, _ boards: Int, after days: Double) -> Bool {
        nudge.isDue(boards: boards, at: now + days * day)
    }

    @Test func itComesWithThreeBoardsOrAfterAWeek() {
        var nudge = CopyNudge()
        #expect(!nudge.isDue(boards: 9, at: now), "nobody has looked yet")
        nudge.follow(boards: 0, hasFolder: false, at: now)
        #expect(!due(nudge, 0, after: 90), "there is nothing to lose")
        nudge.follow(boards: 1, hasFolder: false, at: now)
        #expect(!due(nudge, 2, after: 0) && due(nudge, 3, after: 0))
        #expect(!due(nudge, 1, after: 6.9) && due(nudge, 1, after: 7))
        nudge.follow(boards: 3, hasFolder: true, at: now)
        #expect(!due(nudge, 3, after: 90))
        nudge.follow(boards: 1, hasFolder: false, at: now + 90 * day)
        #expect(!due(nudge, 1, after: 91), "the week starts when backups and sync are turned off")
    }

    @Test func notNowHidesItForThirtyDaysAndThenForGood() throws {
        var nudge = CopyNudge()
        nudge.follow(boards: 3, hasFolder: false, at: now)
        nudge.refuse(at: now)
        #expect(!due(nudge, 3, after: 29.9) && due(nudge, 3, after: 30))
        nudge = try JSONDecoder().decode(CopyNudge.self, from: JSONEncoder().encode(nudge))
        nudge.refuse(at: now + 30 * day)
        #expect(!due(nudge, 3, after: 31) && !due(nudge, 99, after: 4_000))
    }

    @Test func aClockThatWasAheadDoesNotPutItOffForYears() {
        var nudge = CopyNudge()
        nudge.follow(boards: 3, hasFolder: false, at: now + 4_000 * day)
        nudge.refuse(at: now + 4_000 * day)
        nudge.follow(boards: 3, hasFolder: false, at: now)
        #expect(!due(nudge, 3, after: 29) && due(nudge, 3, after: 30))
    }

    @Test func aSpoiltMemoryIsReadAsFarAsItGoes() throws {
        let json = #"{"since": "soon", "refusals": 9223372036854775807, "lastRefusal": -1e300}"#
        var nudge = try JSONDecoder().decode(CopyNudge.self, from: Data(json.utf8))
        nudge.follow(boards: 3, hasFolder: false, at: now)
        nudge.refuse(at: now)
        #expect(!due(nudge, 3, after: 4_000))
    }
}
