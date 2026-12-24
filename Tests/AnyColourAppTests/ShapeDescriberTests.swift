#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import FoundationModels
    import Testing

    @testable import AnyColourUI

    private struct FakeShapeModel: ShapeOutlineModel {
        static let triangle: [PathElement] = [.move(x: 0.5, y: 0), .line(x: 1, y: 1), .line(x: 0, y: 1), .close]

        var unavailableReason: String?
        var failure: AssistantError?
        var answer = Self.triangle
        /// Runs while the model is "drawing".
        var meanwhile: @MainActor @Sendable (String) async -> Void = { _ in }

        func outline(of description: String) async throws -> [PathElement] {
            await meanwhile(description)
            if let failure { throw failure }
            return answer
        }
    }

    @MainActor
    struct ShapeDescriberTests {
        @Test func theLibraryIsTriedBeforeTheModel() async {
            let describer = ShapeDescriber(model: FakeShapeModel())
            #expect(describer.find("a big heart") == nil, "nothing is drawn when the library has it")
            #expect(describer.matches.first?.name == "Heart" && describer.drawing == nil && !describer.isDrawing)

            // It can still be drawn afresh.
            await describer.draw()?.value
            #expect(describer.drawing == DrawnShape(FakeShapeModel.triangle) && !describer.matches.isEmpty)
        }

        @Test func whatTheLibraryLacksIsDrawn() async {
            let describer = ShapeDescriber(model: FakeShapeModel())
            let task = describer.find("teapot")
            #expect(describer.isDrawing && describer.matches.isEmpty)
            await task?.value
            #expect(!describer.isDrawing && describer.drawing != nil && describer.message == nil)
        }

        @Test func withoutAppleIntelligenceTheLibraryStillAnswers() {
            let describer = ShapeDescriber(model: FakeShapeModel(unavailableReason: "Off."))
            describer.find("heart")
            #expect(describer.matches.first?.name == "Heart")
            #expect(describer.find("teapot") == nil && describer.draw() == nil)
            #expect(describer.matches.isEmpty && !describer.isDrawing && describer.asked == "teapot")
        }

        @Test func failuresAndUnusableOutlinesAreExplained() async {
            let failing = ShapeDescriber(model: FakeShapeModel(failure: .failed("The model declined.")))
            await failing.find("teapot")?.value
            #expect(failing.message == "The model declined." && failing.drawing == nil && !failing.isDrawing)

            for junk in [[], [.move(x: 0, y: 0), .line(x: 9, y: .nan)]] as [[PathElement]] {
                let garbled = ShapeDescriber(model: FakeShapeModel(answer: junk))
                await garbled.find("teapot")?.value
                #expect(garbled.message == AssistantError.nothingUseful.localizedDescription)
                #expect(garbled.drawing == nil)
            }
        }

        @Test func aLateAnswerDoesNotReplaceANewerRequest() async {
            let (gate, open) = AsyncStream.makeStream(of: Void.self)
            let describer = ShapeDescriber(
                model: FakeShapeModel { asked in
                    guard asked == "teapot" else { return }
                    for await _ in gate {}
                })
            let slow = describer.find("teapot")
            describer.find("heart")
            open.finish()
            await slow?.value
            #expect(describer.asked == "heart" && describer.drawing == nil && !describer.isDrawing)

            let stopped = describer.find("teapot")
            describer.cancel()
            await stopped?.value
            #expect(describer.drawing == nil && describer.message == nil && !describer.isDrawing)
        }

        @Test func nothingIsAskedForByBlankWords() {
            let describer = ShapeDescriber(model: FakeShapeModel())
            #expect(describer.find("  \n") == nil && describer.asked.isEmpty && describer.draw() == nil)
        }

        @Test func aDrawnShapeIsAnOrdinaryEditableShape() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let editor = try #require(model.editor)
            model.insert(try #require(DrawnShape(FakeShapeModel.triangle)))
            editor.setText("hi", of: try #require(editor.selection.first))
            guard case .shape(let shape) = editor.board.items[0].content else {
                Issue.record("expected a shape")
                return
            }
            #expect(shape.kind == .custom && shape.path == FakeShapeModel.triangle && shape.text == "hi")
            let expected = editor.board
            await model.close()
            await model.open(expected.id)
            #expect(model.editor?.board == expected)
            await model.close()
        }

        @Test func partsThatModelsNameMakeOneOutline() throws {
            func block(
                _ form: GeneratedBlock.Form, _ width: GeneratedBlock.Size, _ height: GeneratedBlock.Size,
                _ down: GeneratedBlock.Down
            ) -> GeneratedBlock {
                GeneratedBlock(part: "", form: form, width: width, height: height, across: .centre, down: down)
            }
            let mushroom = GeneratedSilhouette(blocks: [
                block(.dome, .full, .medium, .top), block(.box, .small, .large, .bottom),
                block(.oval, .tiny, .tiny, .bottom),
            ])
            let drawn = try #require(DrawnShape(OnDeviceShapeModel.outline(of: mushroom)))
            #expect(drawn.path.count { if case .move = $0 { true } else { false } } == 1)
            #expect(abs(drawn.aspect - 1) < 0.01)
            let cone = GeneratedSilhouette(blocks: [block(.cone, .full, .full, .top)])
            let tip = OnDeviceShapeModel.outline(of: cone).contains { $0.coordinates == [0.5, 1] }
            #expect(tip, "a cone points down")
        }
    }
#endif
