#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct ReadableTests {
        @Test func aChangedBoardIsCopiedWhenItIsClosedAndNoOther() async throws {
            let desk = try ReadableDesk()
            let plans = try await desk.board("Plans", saying: "buy paint")
            #expect(try desk.names.isEmpty, "not before it is asked for")
            await desk.readable.choose(desk.folder)
            #expect(try desk.names == ["Plans.pdf"])
            #expect(try desk.words("Plans.pdf").contains("buy paint"))

            try await desk.board("Diary")
            let (diary, before) = (try desk.data("Diary.pdf"), try #require(desk.readable.settings.folder?.lastUse))
            await desk.model.open(plans)
            await desk.close()
            #expect(desk.readable.settings.folder?.lastUse == before, "nothing had changed")
            await desk.change(plans, adding: "call Ann")
            #expect(try desk.words("Plans.pdf").contains("call Ann"))
            #expect(try desk.data("Diary.pdf") == diary)
            #expect(try desk.names == ["Diary.pdf", "Plans.pdf"])

            try desk.relaunch()
            await desk.change(plans, adding: "pay rent")
            #expect(try desk.words("Plans.pdf").contains("pay rent"), "it remembers the folder, and what is its own")
            #expect(try desk.names == ["Diary.pdf", "Plans.pdf"])
            #expect(desk.model.copies.facts.readable?.boards?.count == 2)
        }

        @Test(arguments: CopyFormat.allCases) func anAnswerUnderACoverIsNotInTheCopy(_ format: CopyFormat) async throws
        {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            await desk.readable.use(format)
            await desk.model.newBoard()
            let editor = try #require(desk.model.editor)
            editor.rename("Quiz")
            desk.write("Capital of France?")
            editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 300, width: 100, height: 60), text: "Paris")))
            editor.coverSelection()
            await desk.close()
            let name = try #require(try desk.names.first)
            #expect(try desk.names.count == 1 && name.hasPrefix("Quiz."))
            let words = try desk.words(name)
            #expect(words.contains("Capital of France?") && !words.contains("Paris"))
        }

        @Test func anotherFormatTakesThePlaceOfTheLast() async throws {
            let desk = try ReadableDesk()
            try await desk.board("Plans")
            await desk.readable.choose(desk.folder)
            await desk.readable.use(.markdown)
            #expect(try desk.names == ["Plans.md"])
            await desk.readable.use(.webPage)
            #expect(try desk.names == ["Plans.html"] && desk.words("Plans.html").contains("hello"))
        }

        @Test func handwritingAndRecordingsAreInTheCopiesToo() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            await desk.readable.use(.markdown)
            desk.model.inkText.recognize = { _ in "wrote this" }
            await desk.model.newBoard()
            let line = Stroke(
                inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
                points: (0..<9).map { place in
                    StrokePoint(
                        x: Double(place) * 9, y: 500, timeOffset: Double(place) / 100, width: 4, height: 4, opacity: 1,
                        force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
                })
            desk.model.editor?.insert(.ink([line]))
            await desk.model.attachFile(Data("la la".utf8), named: "song.m4a")
            await desk.close()
            #expect(try desk.words("Untitled.md").contains("wrote this"))
            await desk.readable.use(.webPage)
            #expect(try desk.words("Untitled.html").contains(Data("la la".utf8).base64EncodedString()))
        }

        @Test func aFileGoesByTheNameOfItsBoardUntilThatIsGoneForGood() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let first = try await desk.board("Plans", saying: "one")
            try await desk.board("Plans", saying: "two")
            #expect(try desk.names == ["Plans 2.pdf", "Plans.pdf"])
            #expect(try desk.words("Plans.pdf").contains("one") && desk.words("Plans 2.pdf").contains("two"))

            await desk.model.rename(first, to: "Travel/2027")
            await desk.settle()
            #expect(try desk.names == ["Plans 2.pdf", "Travel-2027.pdf"])
            #expect(try desk.words("Travel-2027.pdf").contains("one"))

            await desk.model.delete(first)
            await desk.settle()
            #expect(try desk.names == ["Plans 2.pdf", "Travel-2027.pdf"], "it can still be brought back")
            await desk.model.deletePermanently(first)
            await desk.settle()
            #expect(try desk.names == ["Plans 2.pdf"])
        }

        @Test func aFileChangedBySomebodyElseIsLeftAlone() async throws {
            let desk = try ReadableDesk()
            let theirs = Data("my own notes".utf8)
            try theirs.write(to: desk.url("Diary.pdf"))
            await desk.readable.choose(desk.folder)
            let diary = try await desk.board("Diary")
            let plans = try await desk.board("Plans")
            #expect(try desk.names == ["Diary 2.pdf", "Diary.pdf", "Plans.pdf"])

            let edited = try desk.data("Plans.pdf") + Data("% a remark".utf8)
            try edited.write(to: desk.url("Plans.pdf"))
            await desk.change(plans, adding: "call Ann")
            #expect(try desk.data("Plans.pdf") == edited)
            #expect(try desk.words("Plans 2.pdf").contains("call Ann"))
            for id in [diary, plans] { await desk.model.deletePermanently(id) }
            await desk.settle()
            #expect(try desk.names == ["Diary.pdf", "Plans.pdf"])
            #expect(try desk.data("Plans.pdf") == edited && desk.data("Diary.pdf") == theirs)
        }

        enum Lock: CaseIterable { case locked, encrypted, whileOff }

        @Test(arguments: Lock.allCases) func aLockedBoardHasNoCopy(_ lock: Lock) async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let id = try await desk.board("Payroll", saying: "salary")
            try await desk.board("Plans")
            #expect(try desk.names == ["Payroll.pdf", "Plans.pdf"])
            if lock == .whileOff { await desk.readable.turn(on: false) }
            if lock == .locked {
                try await desk.model.library.setLocked(id, true)
                await desk.readable.copyNow()
            } else {
                try await desk.model.encryptForTest(id)
                await desk.settle()
            }
            #expect(try desk.names == ["Plans.pdf"])
            #expect(desk.readable.settings.isOn == (lock != .whileOff))
            await desk.model.open(id)
            desk.write("bonus")
            await desk.leave()
            await desk.close()
            #expect(try desk.names == ["Plans.pdf"])
        }

        @Test func anEmptiedBoardHasNoCopyAndADamagedOneKeepsItsLast() async throws {
            let desk = try ReadableDesk()
            await desk.readable.choose(desk.folder)
            let (plans, diary) = (try await desk.board("Plans"), try await desk.board("Diary"))
            await desk.model.open(plans)
            desk.model.editor?.selectAll()
            desk.model.editor?.delete()
            await desk.close()
            #expect(try desk.names == ["Diary.pdf"])

            let old = try desk.data("Diary.pdf")
            await desk.model.rename(diary, to: "Journal")
            try Data("spoilt".utf8)
                .write(to: desk.model.library.packageURL(for: diary).appending(path: "manifest.json"))
            await desk.readable.use(.markdown)
            await desk.change(plans, adding: "again")
            #expect(desk.readable.remarks == ["“Journal” was not copied. The board is damaged."])
            #expect(try desk.names.contains("Plans.md") && desk.model.error == nil)
            #expect(try desk.names.contains { $0.hasSuffix(".pdf") } && !old.isEmpty)
        }
    }
#endif
