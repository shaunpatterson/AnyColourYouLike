#if canImport(AppKit)
    import AnyColourCore

    @testable import AnyColourUI
    import CoreGraphics
    import Foundation
    import Testing

    @MainActor
    private func openBoard() async throws -> (AppModel, URL) {
        let root = temporaryRoot()
        let model = try AppModel(root: root)
        await model.newBoard()
        return (model, root)
    }

    @MainActor
    struct BoardActionTests {
        @Test func attachedFilesAndBoardLinksOpenAgain() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            let first = try #require(model.editor?.board.id)
            await model.attachFile(Data("budget,1".utf8), named: "../../budget.csv")
            guard case .file(let card) = model.editor?.board.items.first?.content else {
                Issue.record("no file card")
                return
            }
            let preview = try #require(await model.previewURL(for: card))
            #expect(preview.lastPathComponent == "budget.csv")
            #expect(try Data(contentsOf: preview) == Data("budget,1".utf8))

            await model.newBoard()
            await model.refresh()
            let target = try #require(model.boards.first { $0.id == first })
            model.insertBoardLink(target)
            guard case .board(let link) = model.editor?.board.items.first?.content else {
                Issue.record("no board card")
                return
            }
            await model.follow(link)
            #expect(model.editor?.board.id == first && model.error == nil)
            await model.delete(first)
            await model.follow(link)
            #expect(model.error == "That board has been deleted.")
        }

        @Test func aDefaultStyleIsRememberedAcrossBoards() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 50, height: 50), color: .purple)))
            model.rememberStyle()
            await model.newBoard()
            #expect(model.controller?.styles.sticky?.color == .purple)
        }

        @Test func presentingStepsThroughScenesAndStops() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            model.present(0)
            #expect(model.presenting == nil && model.error != nil)
            model.editor?.addScene(named: "One", rect: Rect(x: 0, y: 0, width: 400, height: 300))
            model.editor?.addScene(named: "Two", rect: Rect(x: 2_000, y: 0, width: 400, height: 300))
            model.present(0)
            let first = model.controller?.viewport.origin
            model.present(9)
            #expect(model.presenting == 1 && model.controller?.viewport.origin != first)
            #expect(model.controller?.tool == .laser)
            model.endPresentation()
            #expect(model.presenting == nil && model.controller?.tool == .select)
        }

        @Test func theTimerAndFindWork() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            model.startTimer(minutes: 5, from: Date(timeIntervalSince1970: 100))
            #expect(model.timerEnd == Date(timeIntervalSince1970: 400))
            model.stopTimer()
            #expect(model.timerEnd == nil)
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 5_000, y: 5_000, width: 50, height: 50), text: "far")))
            let found = try #require(model.editor?.find("far").first)
            model.reveal(found)
            #expect(model.visibleRect?.contains(found.bounds.center) == true)
            #expect(model.editor?.selection == [found.id])
        }

        @Test func stickersTemplatesAndLibraryShapesLandInView() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            model.insertSticker("🎯")
            model.insert(ShapeLibrary.entries[10])
            let template = try #require(Templates.all.first)
            model.insert(template)
            let items = try #require(model.editor?.board.items)
            #expect(items.count == 2 + template.items(at: .zero).count)
            let selected = try #require(model.editor?.selectionFrame)
            #expect(model.visibleRect?.contains(selected.center) == true)
        }

        @Test func versionsCanBeSavedAndRestored() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            model.insertTable()
            await model.saveVersion(named: "with table")
            model.editor?.selectAll()
            model.editor?.delete()
            let version = try #require(await model.versions().first { $0.label == "with table" })
            await model.restore(version)
            #expect(model.editor?.board.items.count == 1)
        }

        @Test func aSentCopyImportsAsANewBoardWithoutItsHistory() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            let original = try #require(model.editor?.board.id)
            model.insertTable()
            await model.saveVersion(named: "v")
            let copy = try #require(await model.copyForSharing())
            #expect(!FileManager.default.fileExists(atPath: copy.appending(path: "versions").path))
            await model.importBoard(from: copy)
            #expect(model.editor?.board.id != original && model.editor?.board.items.count == 1)
            #expect(model.error == nil)
        }

        @Test func drawingsRoundTripThroughOtherFormats() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "hello")))
            let canvas = try await exported(model, .jsonCanvas, selectionOnly: false)
            let svg = try await exported(model, .svg, selectionOnly: false)
            #expect(String(data: svg, encoding: .utf8)?.contains("hello") == true)
            await model.importDrawing(canvas, fileExtension: "canvas")
            #expect(model.editor?.board.items.map(\.text) == ["hello", "hello"])
            await model.importDrawing(Data("{".utf8), fileExtension: "excalidraw")
            #expect(model.error == "That file could not be read.")
        }

        @Test func handwritingBecomesTextAndSumsAreSolved() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            let editor = try #require(model.editor)
            editor.insert(.text(TextBox(frame: Rect(x: 0, y: 0, width: 200, height: 40), text: "6 × 7 =")))
            await model.solveSelection()
            #expect(editor.board.items.last?.text == "42")
            editor.insert(.text(TextBox(frame: Rect(x: 0, y: 100, width: 200, height: 40), text: "not a sum")))
            await model.solveSelection()
            #expect(model.error?.hasPrefix("Select a sum") == true)

            // A block capital L and T, written as ink.
            let lines: [[(Double, Double)]] = [
                [(0, 0), (0, 80)], [(0, 80), (45, 80)], [(70, 0), (130, 0)], [(100, 0), (100, 80)],
            ]
            for line in lines {
                editor.addStroke(stroke(line))
            }
            editor.selection = Set(
                editor.board.items.filter { if case .ink = $0.content { true } else { false } }.map(\.id))
            await model.convertHandwriting()
            #expect(editor.selectedItems.first?.text.uppercased().contains("LT") == true)
            #expect(!editor.board.items.contains { if case .ink = $0.content { true } else { false } })
        }

        @Test func unreadableInkAndEmptyImportsSayWhy() async throws {
            let (model, root) = try await openBoard()
            defer { try? FileManager.default.removeItem(at: root) }
            let editor = try #require(model.editor)
            await model.importDrawing(Data(#"{"nodes":[],"edges":[]}"#.utf8), fileExtension: "canvas")
            #expect(model.error == "There is nothing to import in that file.")
            editor.addStroke(stroke([(0, 0), (1, 1)]))
            editor.selectAll()
            await model.convertHandwriting()
            #expect(model.error == "No words were recognised.")
            await model.solveSelection()
            #expect(model.error?.hasPrefix("Select a sum") == true && editor.board.items.count == 1)
        }

        private func stroke(_ ends: [(Double, Double)]) -> Stroke {
            let (a, b) = (ends[0], ends[1])
            return Stroke(
                inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
                points: (0...12).map { i in
                    let t = Double(i) / 12
                    return StrokePoint(
                        x: a.0 + (b.0 - a.0) * t, y: a.1 + (b.1 - a.1) * t, timeOffset: t, width: 7, height: 7,
                        opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2, secondaryScale: 1, threshold: 0)
                })
        }
    }
#endif
