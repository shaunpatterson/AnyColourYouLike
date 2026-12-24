#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    struct HandPlacementTests {
        private static let canvas = CGSize(width: 800, height: 600)

        private func bar(over box: CGRect, hand: WritingHand?) throws -> CGRect {
            let size = CGSize(width: 300, height: 48)
            let placement = SelectionBarPlacement(bar: size, canvas: Self.canvas, hand: hand)
            let middle = try #require(placement.centre(for: box, rotationHandle: nil))
            return CGRect(x: middle.x - 150, y: middle.y - 24, width: 300, height: 48)
        }

        @Test func theSelectionBarReachesAwayFromTheHand() throws {
            let small = CGRect(x: 350, y: 300, width: 100, height: 100)
            #expect(try bar(over: small, hand: .right).maxX == small.maxX)
            #expect(try bar(over: small, hand: .left).minX == small.minX)
            #expect(try bar(over: small, hand: nil).midX == small.midX)
            let wide = CGRect(x: 50, y: 300, width: 700, height: 100)
            #expect(try bar(over: wide, hand: .right).minX == wide.minX)
            #expect(try bar(over: wide, hand: .left).maxX == wide.maxX)
        }

        @Test(arguments: WritingHand.allCases)
        func theWholeBarStaysOnScreen(hand: WritingHand) throws {
            for x in [-90.0, 0, 760, 790] {
                let placed = try bar(over: CGRect(x: x, y: 300, width: 100, height: 100), hand: hand)
                #expect(placed.minX >= 0 && placed.maxX <= Self.canvas.width)
            }
        }
    }

    @MainActor @Suite(.serialized)
    struct HandLayoutWindowTests {
        private let defaults: UserDefaults
        private let suite = "hand-\(UUID().uuidString)"

        init() throws { defaults = try #require(UserDefaults(suiteName: suite)) }

        private func forget() { defaults.removePersistentDomain(forName: suite) }

        /// How far across the screen each control is with this writing hand.
        private func places(_ hand: WritingHand) async throws -> [Double] {
            defaults.set(hand.rawValue, forKey: DrawingSettings.writingHandKey)
            let screen = try await Screen { model, controller in
                Color.clear.frame(width: 1_000, height: 700)
                    .modifier(EdgeControls(model: model, controller: controller)).defaultAppStorage(defaults)
            }
            screen.model.viewSize = CGSize(width: 1_000, height: 700)
            screen.model.controller?.tool = .pen
            screen.model.startTimer(minutes: 5)
            // Something out of sight, for the map to be worth showing.
            screen.editor.insert(.sticky(Sticky(frame: Rect(x: 9_000, y: 0, width: 50, height: 50))), select: false)
            var places: [Double] = []
            for name in ["zoom", "timer", "minimap", "foldPens"] {
                places.append(try await screen.control(name).frame.midX)
            }
            await screen.close()
            return places
        }

        @Test func everyControlOverTheCanvasChangesSides() async throws {
            defer { forget() }
            let right = try await places(.right)
            let left = try await places(.left)
            for (away, other) in zip(right, left) { #expect(away < other) }
        }

        @Test func theSettingsAreKept() async throws {
            defer { forget() }
            let screen = try await Screen { _, _ in
                Form { TouchSettingsRows(fingerDraws: .constant(false)) }.formStyle(.grouped)
                    .defaultAppStorage(defaults)
            }
            for name in ["oneFingerScrolls", "tapsUndo", "pencilDraws"] {
                try await screen.expect(name, shows: "1")
                try await screen.control(name).press()
                try await screen.expect(name, shows: "0")
                #expect(defaults.object(forKey: name) as? Bool == false)
            }
            await screen.close()
        }

        @Test func aNoteSaysWhatWasUndone() async throws {
            let screen = try await Screen { UndoNoteView(model: $0, controller: $1, shownFor: .seconds(600)) }
            let controller = try #require(screen.model.controller)
            screen.model.viewSize = CGSize(width: 320, height: 1_600)
            for (x, text) in [(10.0, "Undo Add Sticky Note"), (9_000, "Undo Add Sticky Note (Out of View)")] {
                screen.editor.insert(.sticky(Sticky(frame: Rect(x: x, y: 0, width: 50, height: 50))))
                tapWithTwoFingers(controller)
                #expect(screen.editor.board.items.isEmpty)
                try await screen.expect("undoNote", shows: text)
            }
            await screen.close()
        }

        @Test func aNoteGoesByItself() async throws {
            let screen = try await Screen { UndoNoteView(model: $0, controller: $1, shownFor: .zero) }
            let controller = try #require(screen.model.controller)
            tapWithTwoFingers(controller)
            #expect(controller.undoNote?.text == "Nothing to Undo")
            let deadline = ContinuousClock.now + .seconds(30)
            while controller.undoNote != nil, ContinuousClock.now < deadline {
                // nosemgrep: acyl-test-no-sleep
                try await Task.sleep(for: .milliseconds(5))
            }
            #expect(controller.undoNote == nil)
            await screen.close()
        }

        private func tapWithTwoFingers(_ controller: CanvasController) {
            let settings = TouchSettings(pencilDraws: true, fingerDraws: false, oneFingerScrolls: true, tapsUndo: true)
            for (phase, time) in [(TouchGuard.Phase.down, 1.0), (.up, 1.1)] {
                let fingers = [1, 2].map { id in
                    TouchGuard.Touch(
                        id: id, kind: .finger, phase: phase, place: Point(x: Double(id) * 100, y: 500), time: time,
                        radius: 15)
                }
                _ = controller.touch(fingers, settings: settings)
            }
        }
    }
#endif
