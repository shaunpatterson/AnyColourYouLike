#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// A control as assistive technology sees it. SwiftUI's own nodes answer the accessibility methods
    /// without declaring the protocol, so they are asked by name.
    @MainActor
    private struct Control {
        let node: NSObject

        private func ask(_ key: String) -> Any? {
            node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil
        }

        var children: [Self] {
            (ask("accessibilityChildren") as? [Any] ?? []).compactMap { $0 as? NSObject }.map(Self.init)
        }
        var names: [String?] { [ask("accessibilityIdentifier") as? String, ask("accessibilityLabel") as? String] }
        var value: String { ask("accessibilityValue").map { "\($0)" } ?? "" }
        var frame: CGRect { (ask("accessibilityFrame") as? NSValue)?.rectValue ?? .zero }
        var isSelected: Bool { ask("isAccessibilitySelected") as? Bool ?? false }
        var isEnabled: Bool { ask("isAccessibilityEnabled") as? Bool ?? true }

        /// The AppKit view behind the node, when there is one.
        ///
        /// Its action is sent directly. AppKit's own accessibility press flashes the control and reads the
        /// event queue meanwhile, after which any event from the window server ends the test process.
        private var native: NSControl? { node as? NSControl ?? (node as? NSCell)?.controlView as? NSControl }

        func press() {
            if let toggle = native as? NSSwitch {
                toggle.state = toggle.state == .on ? .off : .on
                toggle.sendAction(toggle.action, to: toggle.target)
            } else {
                node.perform(#selector((any NSAccessibilityProtocol).accessibilityPerformPress))
            }
        }

        /// Presses one half of a stepper.
        func step(up: Bool) throws {
            let stepper = try #require(native as? NSStepper)
            stepper.doubleValue += up ? stepper.increment : -stepper.increment
            stepper.sendAction(stepper.action, to: stepper.target)
        }
    }

    /// Presses the real controls, found the way VoiceOver finds them.
    @MainActor
    private final class Screen {
        let model: AppModel
        let editor: Editor
        private let root = temporaryRoot()
        private let window: NSWindow

        init<Content: View>(_ content: (AppModel, CanvasController) -> Content) async throws {
            model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            editor = controller.editor
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 1_600), styleMask: [.titled],
                backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: content(model, controller))
            window.makeKeyAndOrderFront(nil)
            // SwiftUI describes its controls only once assistive technology has asked for them.
            NSApplication.shared.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: kCFBooleanTrue,
                with: "AXEnhancedUserInterface")
        }

        func close() async {
            await model.close()
            window.close()
            try? FileManager.default.removeItem(at: root)
        }

        private func find(_ name: String, under control: Control) -> Control? {
            control.names.contains(name)
                ? control : control.children.lazy.compactMap { self.find(name, under: $0) }.first
        }

        func control(_ name: String) async throws -> Control {
            let deadline = ContinuousClock.now + .seconds(5)
            while true {
                if let view = window.contentView, let found = find(name, under: Control(node: view)) { return found }
                try #require(ContinuousClock.now < deadline, "no \(name) on screen")
                // Not a fixed wait: SwiftUI has no "view appeared" callback, so poll, with a deadline.
                // nosemgrep: acyl-test-no-sleep
                try await Task.sleep(for: .milliseconds(5))
            }
        }

        /// Waits until a control shows `value`.
        func expect(_ identifier: String, shows value: String) async throws {
            let deadline = ContinuousClock.now + .seconds(5)
            func shown() async throws -> String {
                try await control(identifier).value
            }
            while try await shown() != value, ContinuousClock.now < deadline {
                // nosemgrep: acyl-test-no-sleep
                try await Task.sleep(for: .milliseconds(5))
            }
            #expect(try await shown() == value, "\(identifier)")
        }
    }

    @MainActor @Suite(.serialized)
    struct InspectorWindowTests {
        private func inspector() async throws -> Screen {
            try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
        }

        private func note(_ x: Double, bold: Bool = false, color: RGBA = .yellow) -> Item.Content {
            .sticky(
                Sticky(
                    frame: Rect(x: x, y: 0, width: 50, height: 50), text: "n", color: color,
                    textStyle: TextStyle(bold: bold)))
        }

        @Test func lineControlsShowAndChangeEverySelectedLine() async throws {
            let screen = try await inspector()
            let editor = screen.editor
            for (y, width) in [(0.0, 2.0), (90, 2)] {
                editor.insert(
                    .connector(
                        Connector(
                            start: .init(point: Point(x: 0, y: y)),
                            end: .init(point: Point(x: 90, y: y), arrow: y == 0),
                            lineWidth: width)))
            }
            editor.selectAll()
            func lines() -> [Connector] { SelectionValues(editor.selectedItems).lines }

            try await screen.expect("endArrow", shows: "0")
            try await screen.control("endArrow").press()
            #expect(lines().map(\.end.arrow) == [true, true], "a mixed switch turns everything on")
            try await screen.expect("endArrow", shows: "1")
            try await screen.control("endArrow").press()
            #expect(lines().map(\.end.arrow) == [false, false])

            try await screen.expect("lineThickness", shows: "2 pt")
            try await screen.control("lineThickness").step(up: true)
            #expect(lines().map(\.lineWidth) == [3, 3])
            try await screen.expect("lineThickness", shows: "3 pt")
            await screen.close()
        }

        @Test func tableControlsShowTheSizeAndKeepOneRow() async throws {
            let screen = try await inspector()
            let id = screen.editor.insert(
                .table(Table(frame: Rect(x: 0, y: 0, width: 100, height: 100), rows: 2, columns: 3)))
            func table() -> AnyColourCore.Table? {
                if case .table(let table) = screen.editor.item(id)?.content { table } else { nil }
            }
            try await screen.control("headerRow").press()
            #expect(table()?.header == true)
            try await screen.expect("tableRows", shows: "2")
            try await screen.control("tableRows").step(up: false)
            try await screen.expect("tableRows", shows: "1")
            try await screen.control("tableRows").step(up: false)
            #expect(table()?.rows == 1 && table()?.columns == 3)
            try await screen.control("tableColumns").step(up: true)
            #expect(table()?.columns == 4 && table()?.header == true)
            await screen.close()
        }

        @Test func openingTheInspectorOnAMixedSelectionChangesNothing() async throws {
            let screen = try await inspector()
            let editor = screen.editor
            editor.insert(note(0, bold: true))
            editor.setOpacity(0.5)
            editor.insert(note(100, color: .red))
            editor.selectAll()
            let before = editor.board
            try await screen.expect("textSize", shows: "17 pt")
            #expect(editor.board == before)
            #expect(try await !screen.control("Fill Color-Red").isSelected)
            try await screen.control("Fill Color-Red").press()
            #expect(SelectionValues(editor.selectedItems).fill == .one(.red))
            #expect(SelectionValues(editor.selectedItems).opacity == .mixed, "opacity was left alone")
            #expect(try await screen.control("Fill Color-Red").isSelected)
            await screen.close()
        }

        @Test func aLockedItemCannotBeRestyledButCanBeUnlocked() async throws {
            let screen = try await inspector()
            screen.editor.insert(note(0))
            screen.editor.setLocked(true)
            #expect(try await !screen.control("Fill Color-Red").isEnabled)
            try await screen.control("unlock").press()
            #expect(screen.editor.selectedItems.allSatisfy { !$0.locked })
            await screen.close()
        }
    }

    @MainActor @Suite(.serialized)
    struct ToolStripWindowTests {
        /// The window is 320 points wide, so most tools are in menus.
        @Test func theStripFoldsAndSaysWhichToolIsChosen() async throws {
            let screen = try await Screen { model, controller in
                ToolStrip(
                    board: BoardContext(
                        model: model, controller: controller, assistant: AssistantSession(),
                        panels: BoardPanels()))
            }
            let controller = try #require(screen.model.controller)
            controller.editingItem = screen.editor.insert(.text(TextBox(frame: Rect(x: 0, y: 0, width: 9, height: 9))))
            try await screen.control("tool-Draw").press()
            #expect(controller.tool == .pen && controller.editingItem == nil, "choosing a tool ends typing")
            #expect(try await screen.control("tool-Draw").isSelected)
            #expect(try await !screen.control("tool-Select").isSelected)
            let frame = try await screen.control("tool-Draw").frame
            #expect(frame.width >= HitTarget.side && frame.height >= HitTarget.side)
            _ = try await screen.control("tool-more")
            await screen.close()
        }
    }
#endif
