#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct ReadableTroubleTests {
        @Test func aMissingFolderIsSaidOnceQuietlyAndTheRestFollows() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let id = try await desk.board("Plans")
            let away = desk.base.appending(path: "gone")
            // Put away where the app cannot follow it.
            let old = try desk.data("Plans.pdf")
            try FileManager.default.copyItem(at: desk.folder, to: away)
            try FileManager.default.removeItem(at: desk.folder)
            await desk.change(id, adding: "call Ann")
            #expect(desk.model.error == nil && desk.readable.work.notice == nil)
            let line = desk.model.copies.facts.line(at: desk.model.copies.time)
            #expect(line.detail == "Readable copies are not up to date: the folder cannot be opened")
            #expect(try Data(contentsOf: away.appending(path: "Plans.pdf")) == old)

            try FileManager.default.moveItem(at: away, to: desk.folder)
            await desk.readable.choose(desk.folder)
            #expect(try desk.names == ["Plans.pdf"] && desk.words("Plans.pdf").contains("call Ann"))
            #expect(desk.model.copies.facts.readable?.trouble == nil)
        }

        /// Disks of other makes cannot promise as much about names as the Mac's own.
        @Test(arguments: ["HFS+", "ExFAT"]) func aFullDiskKeepsTheLastCopy(_ kind: String) async throws {
            let desk = try ReadableDesk()
            let disk = try SmallDisk(kind, in: desk.base)
            defer { disk.eject() }
            await desk.readable.choose(disk.url)
            let id = try await desk.board("Plans")
            let copy = disk.url.appending(path: "Plans.pdf")
            let old = try Data(contentsOf: copy)
            disk.fill()
            await desk.change(id, adding: "call Ann")
            #expect(desk.model.copies.facts.readable?.trouble == .full && desk.model.error == nil)
            #expect(try Data(contentsOf: copy) == old && disk.temporaryFiles.isEmpty)

            disk.empty()
            await desk.readable.copyNow()
            #expect(try Data(contentsOf: copy) != old)
            #expect(desk.model.copies.facts.readable?.trouble == nil)
            await desk.model.rename(id, to: "Travel")
            await desk.settle()
            #expect(!FileManager.default.fileExists(atPath: copy.path))
            #expect(FileManager.default.fileExists(atPath: disk.url.appending(path: "Travel.pdf").path))
        }

        @Test func stoppingHalfwayLeavesOnlyWholeFiles() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let id = try await desk.board("Plans")
            let old = try desk.data("Plans.pdf")
            await desk.model.open(id)
            desk.model.editor?.change { board in
                board.items += (0..<1_000).map { place in
                    let frame = Rect(x: Double(place % 60) * 100, y: Double(place / 60) * 100, width: 90, height: 90)
                    return Item(content: .sticky(Sticky(frame: frame, text: "note \(place)")))
                }
            }
            await desk.model.close()
            try await eventually("it is under way") { desk.readable.work.isRunning }
            desk.readable.work.cancel()
            await desk.settle()
            #expect(try desk.names == ["Plans.pdf"] && desk.data("Plans.pdf") == old)
            await desk.readable.copyNow()
            #expect(try desk.names == ["Plans.pdf"] && desk.words("Plans.pdf").contains("999"))
        }
    }

    @MainActor
    struct ReadableTimeTests {
        @Test func nothingIsCopiedWhileSomebodyDrawsAndAllOfItWhenTheyLeave() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let plans = try await desk.board("Plans")
            let diary = try await desk.board("Diary")
            let (oldPlans, oldDiary) = (try desk.data("Plans.pdf"), try desk.data("Diary.pdf"))
            // So long that only leaving can end it.
            desk.readable.pace = ReadablePace(settling: .zero, quiet: .seconds(600))
            await desk.model.open(diary)
            desk.write("call Ann")
            // Closes the diary, which is then to be copied.
            await desk.model.open(plans)
            let controller = try #require(desk.model.controller)
            controller.tool = .pen
            controller.pointerDown(at: Point(x: 300, y: 300), time: 0)
            for step in 1...20 {
                controller.pointerMoved(to: Point(x: 300 + Double(step) * 5, y: 300), time: Double(step) / 60)
                await Task.yield()
            }
            controller.pointerUp(at: Point(x: 400, y: 300), time: 1)
            await desk.model.flush()
            #expect(!desk.readable.work.isRunning && desk.readable.scheduled != nil)
            #expect(try desk.data("Plans.pdf") == oldPlans && desk.data("Diary.pdf") == oldDiary)

            await desk.leave()
            #expect(try desk.words("Diary.pdf").contains("call Ann"))
            #expect(try desk.data("Plans.pdf") != oldPlans, "the open board too")
            desk.readable.note(isAway: false)
            await desk.close()
        }

        @Test func whoeverStartsDrawingComesFirst() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let plans = try await desk.board("Plans")
            let old = try desk.data("Plans.pdf")
            let empty = try await desk.board("Other")
            await desk.model.open(plans)
            desk.model.editor?.change { board in
                board.items += (0..<1_000).map { place in
                    let frame = Rect(x: Double(place % 60) * 100, y: Double(place / 60) * 100, width: 90, height: 90)
                    return Item(content: .sticky(Sticky(frame: frame, text: "note \(place)")))
                }
            }
            await desk.model.open(empty)
            try await eventually("it is under way") { desk.readable.work.isRunning }
            desk.readable.pace.quiet = .seconds(600)
            desk.model.controller?.pointerDown(at: Point(x: 300, y: 300), time: 0)
            try await eventually("it has stopped") { !desk.readable.work.isRunning }
            desk.model.controller?.pointerUp(at: Point(x: 300, y: 300), time: 1)
            #expect(try desk.data("Plans.pdf") == old)
            await desk.close()
            #expect(try desk.words("Plans.pdf").contains("999"), "no time is lost once the board is closed")
        }
    }
#endif
