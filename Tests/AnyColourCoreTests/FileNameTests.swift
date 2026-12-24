import Foundation
import Testing

@testable import AnyColourCore

struct FileNameTests {
    @Test func titlesBecomeNamesEveryDiskTakes() {
        let names = [
            "Plan": "Plan", "a/b:c\\d": "a-b-c-d", "what? *now*": "what- -now-", "": "Board", " . ": "Board",
            "..": "Board", "/": "Board", ".hidden": "hidden", "end. ": "end", "two\nlines": "two-lines",
            "CON": "CON-", "日本語 👍🏽": "日本語 👍🏽",
        ]
        for (title, name) in names { #expect(FileName.safe(title, or: "Board") == name, "\(title)") }
        let long = FileName.safe(String(repeating: "👨‍👩‍👧‍👦", count: 99), or: "Board")
        #expect(long.utf8.count <= 200 && long.allSatisfy { $0 == "👨‍👩‍👧‍👦" }, "cut between letters, not inside one")
    }

    @Test func namesOneDiskTakesForTheSameAreNumbered() {
        var names = FileNames()
        #expect(names.claim("Plan") == "Plan")
        #expect(names.claim("plan") == "plan 2")
        #expect(names.claim("PLAN") == "PLAN 3")
        #expect(names.claim("Caf\u{E9}") == "Caf\u{E9}")
        #expect(names.claim("Cafe\u{301}") == "Cafe\u{301} 2", "the same accent, written in another way")
    }

    @Test func theCauseOfAWriteErrorIsFoundHoweverDeepItIs() {
        let full = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
        let wrapped = NSError(
            domain: NSCocoaErrorDomain, code: CocoaError.fileWriteUnknown.rawValue,
            userInfo: [NSUnderlyingErrorKey: full])
        #expect(WriteError(wrapped) == .full && WriteError(CocoaError(.fileWriteOutOfSpace)) == .full)
        #expect(WriteError(WriteError.unreliable) == .unreliable)
        #expect(WriteError(CocoaError(.fileWriteVolumeReadOnly)) == .notAllowed)
    }

    /// As when a disk fills up or is pulled out while a file is being written.
    @Test func aWriteThatFailsPartWayIsReportedAtTheEnd() throws {
        var ends: [Int32] = [0, 0]
        try #require(pipe(&ends) == 0)
        _ = fcntl(ends[1], F_SETNOSIGPIPE, 1)
        let sink = try FileSink(URL(filePath: "/dev/fd/\(ends[1])"))
        close(ends[0])
        let bytes = [UInt8](repeating: 1, count: 1 << 20)
        #expect(!bytes.withUnsafeBytes { sink.write($0) })
        #expect(throws: WriteError.self) { try sink.write("more") }
        #expect(throws: WriteError.self) { try sink.finish() }
        close(ends[1])
    }
}

struct ExportPlanTests {
    @Test func boardsAreLaidOutLikeTheLibrary() {
        let work = Folder(id: UUID(), name: "Work: 2027", parent: nil)
        let deep = Folder(id: UUID(), name: "Deep", parent: work.id)
        var loop = Folder(id: UUID(), name: "Loop", parent: nil)
        loop.parent = loop.id
        // Its name is that of a file a board will have.
        let trap = Folder(id: UUID(), name: "Plan.pdf", parent: nil)
        func board(_ title: String, _ folder: Folder?, locked: Bool? = nil) -> BoardInfo {
            BoardInfo(
                id: UUID(), title: title, folder: folder?.id, favorite: false, modified: .distantPast, locked: locked)
        }
        let plan = ExportPlan(
            boards: [
                board("Plan", nil), board("plan", nil), board("Plan", deep), board("In a loop", loop),
                board("Diary", nil, locked: true), board("", trap),
            ], folders: [deep, work, loop, trap], endings: [".pdf", ".anycolour"])
        #expect(
            plan.entries.map { "\($0.folder)|\($0.name)" } == [
                "|Plan 2", "|plan 3", "Work- 2027/Deep|Plan", "Loop|In a loop", "Plan.pdf|Untitled",
            ])
        #expect(plan.leftOut == [LeftOutBoard(title: "Diary", reason: .locked)])
    }

    @Test func foldersNestedTooDeepForAPathEndInTheLastThatFits() {
        var folders: [Folder] = []
        for _ in 0..<40 {
            folders.append(
                Folder(id: UUID(), name: String(repeating: "x", count: 100), parent: folders.last?.id))
        }
        let board = BoardInfo(
            id: UUID(), title: "Deep", folder: folders.last?.id, favorite: false, modified: .distantPast)
        let plan = ExportPlan(boards: [board], folders: folders, endings: [".pdf"])
        #expect((300...500).contains(plan.entries[0].folder.utf8.count))
    }
}
