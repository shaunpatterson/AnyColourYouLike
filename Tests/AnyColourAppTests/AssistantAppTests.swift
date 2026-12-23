#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import FoundationModels
    import Testing

    @testable import AnyColourUI

    private struct StubModel: AssistantModel {
        var unavailableReason: String?
        var failure: AssistantError?
        var garbled = false
        /// Runs while the model is "thinking".
        var meanwhile: @MainActor @Sendable () async -> Void = {}

        private func answer<T>(_ value: T, else junk: T) async throws -> T {
            await meanwhile()
            if let failure { throw failure }
            return garbled ? junk : value
        }

        func brainstorm(_: String) async throws -> [String] {
            try await answer(["Bake sale", "Raffle", "Fun run"], else: ["", "??"])
        }

        func mindMap(_ topic: String) async throws -> AssistantOutline {
            try await answer(
                AssistantOutline(topic: topic, branches: [.init(title: "Money", points: ["Tickets", "Sponsors"])]),
                else: AssistantOutline(topic: "", branches: []))
        }

        func summarise(_: String) async throws -> [String] {
            try await answer(["Raise funds"], else: [])
        }

        func tasks(from _: String) async throws -> [AssistantTask] {
            try await answer([AssistantTask(task: "Book the hall")], else: [])
        }

        func rewrite(_ text: String, _: RewriteStyle) async throws -> String {
            try await answer(text.replacing("teh", with: "the"), else: "")
        }
    }

    @MainActor
    struct AssistantAppTests {
        private static let actions: [@MainActor (AppModel, StubModel) async -> Void] = [
            { await $0.brainstorm("Fundraising", with: $1) },
            { await $0.mindMap("Fundraising", with: $1) },
            { await $0.summariseBoard(with: $1) },
            { await $0.makeTaskTable(with: $1) },
            { await $0.rewriteSelection(.proofread, with: $1) },
        ]

        private func withBoard(_ body: @MainActor (AppModel, Editor) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let editor = try #require(model.editor)
            editor.insert(.sticky(Sticky(frame: Rect(x: 300, y: 200, width: 200, height: 200), text: "teh hall")))
            try await body(model, editor)
            await model.close()
        }

        @Test func everyActionIsOneUndoStepThatCoversNothing() async throws {
            for action in Self.actions {
                try await withBoard { model, editor in
                    let before = editor.board
                    model.controller?.tool = .pen
                    editor.selection = Set(before.items.map(\.id))
                    await action(model, StubModel())
                    #expect(model.error == nil)
                    #expect(editor.board != before)
                    let boxes = editor.board.items.filter { !$0.text.isEmpty }.map(\.bounds)
                    for (i, box) in boxes.enumerated() {
                        #expect(!boxes.dropFirst(i + 1).contains { box.insetBy(0.5).intersects($0) })
                    }
                    editor.undo()
                    #expect(editor.board == before)
                }
            }
        }

        @Test func failuresAndGarbageLeaveTheBoardAloneAndSayWhy() async throws {
            let models = [
                StubModel(unavailableReason: "Off."),
                StubModel(failure: .failed("The model declined.")),
                StubModel(garbled: true),
            ]
            let messages = ["Off.", "The model declined.", AssistantError.nothingUseful.localizedDescription]
            for (stub, message) in zip(models, messages) {
                try await withBoard { model, editor in
                    let before = editor.board
                    editor.selectAll()
                    for action in Self.actions {
                        await action(model, stub)
                        #expect(model.error == message)
                        model.error = nil
                    }
                    #expect(editor.board == before)
                }
            }
        }

        @Test func anAnswerArrivingAfterLeavingTheBoardIsDropped() async throws {
            for action in Self.actions {
                try await withBoard { model, editor in
                    let before = editor.board
                    editor.selectAll()
                    await action(model, StubModel { await model.newBoard() })
                    #expect(editor.board == before)
                    #expect(model.editor?.board.items.isEmpty == true && model.error == nil)
                }
            }
        }

        @Test func stoppingDropsTheAnswerWithoutAnError() async throws {
            try await withBoard { model, editor in
                let before = editor.board
                editor.selectAll()
                for action in Self.actions {
                    for stub in [StubModel(), StubModel(failure: .nothingUseful)] {
                        let task = Task { await action(model, stub) }
                        task.cancel()
                        await task.value
                    }
                }
                #expect(editor.board == before && model.error == nil)
            }
        }

        @Test func newThingsAreScrolledIntoViewWithoutZoomingIn() async throws {
            try await withBoard { model, editor in
                model.zoom(by: 4)
                let zoom = try #require(model.controller?.viewport.zoom)
                await model.brainstorm("Fundraising", with: StubModel())
                let visible = try #require(model.visibleRect)
                #expect(editor.selectedItems.allSatisfy { visible.contains($0.bounds.center) })
                #expect(try #require(model.controller?.viewport.zoom) < zoom)
                let settled = model.controller?.viewport
                await model.rewriteSelection(.shorter, with: StubModel())
                #expect(model.controller?.viewport == settled)
            }
        }

        @Test func rewriteClosesTheOpenTextFieldAndSaysWhenNothingChanged() async throws {
            try await withBoard { model, editor in
                editor.selectAll()
                model.controller?.editingItem = editor.board.items.first?.id
                #expect(await model.rewriteSelection(.proofread, with: StubModel()))
                #expect(model.controller?.editingItem == nil)
                #expect(editor.board.items.map(\.text) == ["the hall"])
                #expect(await model.rewriteSelection(.proofread, with: StubModel()) == false)
            }
        }

        @Test func actionsWithNoBoardDoNothing() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            for action in Self.actions { await action(model, StubModel()) }
            #expect(model.error == nil)
        }

        @Test func sessionRunsOneRequestAtATimeAndCanBeStopped() async {
            let session = AssistantSession(model: StubModel())
            let first = session.run("Thinking…") { _ in "No changes needed." }
            #expect(session.working == "Thinking…")
            #expect(session.run("Another") { _ in nil } == nil)
            await first?.value
            #expect(session.working == nil && session.notice == "No changes needed.")

            let stopped = session.run("Thinking…") { _ in "ignored" }
            session.cancel()
            #expect(session.working == nil)
            // Held open until the stopped request has finished.
            let (gate, open) = AsyncStream.makeStream(of: Void.self)
            let next = session.run("Next") { _ in
                for await _ in gate {}
                return nil
            }
            await stopped?.value
            #expect(session.working == "Next", "a stopped request does not end its successor")
            open.finish()
            await next?.value
            #expect(session.working == nil && session.notice == nil)
        }

        @Test func unavailabilityAndModelFailuresAreExplained() {
            #expect(OnDeviceAssistant.reason(for: .available) == nil)
            let reasons = [
                OnDeviceAssistant.reason(for: .unavailable(.deviceNotEligible)),
                OnDeviceAssistant.reason(for: .unavailable(.appleIntelligenceNotEnabled)),
                OnDeviceAssistant.reason(for: .unavailable(.modelNotReady)),
            ]
            #expect(Set(reasons.compactMap(\.self)).count == 3)

            let context = LanguageModelSession.GenerationError.Context(debugDescription: "d")
            #expect(OnDeviceAssistant.explain(.decodingFailure(context)) == .nothingUseful)
            let refusals = [
                OnDeviceAssistant.explain(.guardrailViolation(context)),
                OnDeviceAssistant.explain(.exceededContextWindowSize(context)),
                OnDeviceAssistant.explain(.unsupportedLanguageOrLocale(context)),
                OnDeviceAssistant.explain(.assetsUnavailable(context)),
                OnDeviceAssistant.explain(.rateLimited(context)),
            ]
            #expect(Set(refusals.map(\.localizedDescription)).count == 5)
        }
    }
#endif
