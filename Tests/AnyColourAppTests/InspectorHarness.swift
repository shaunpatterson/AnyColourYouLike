#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// A control as assistive technology sees it. SwiftUI's own nodes answer the accessibility methods
    /// without declaring the protocol, so they are asked by name.
    @MainActor
    struct Control {
        let node: NSObject

        private func ask(_ key: String) -> Any? {
            node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil
        }

        var children: [Self] {
            // A list describes its rows, but not what is in them.
            let own = (node as? NSTableView)?.subviews ?? ask("accessibilityChildren") as? [Any] ?? []
            return own.compactMap { $0 as? NSObject }.map(Self.init)
        }
        var names: [String?] { [ask("accessibilityIdentifier") as? String, ask("accessibilityLabel") as? String] }
        var value: String { ask("accessibilityValue").map { "\($0)" } ?? "" }
        var frame: CGRect { (ask("accessibilityFrame") as? NSValue)?.rectValue ?? .zero }
        var isSelected: Bool { ask("isAccessibilitySelected") as? Bool ?? false }
        var isEnabled: Bool { ask("isAccessibilityEnabled") as? Bool ?? true }

        /// The control itself or the first one in it with this identifier or label.
        func find(_ name: String) -> Self? {
            names.contains(name) ? self : children.lazy.compactMap { $0.find(name) }.first
        }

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

    /// SwiftUI describes its controls only once assistive technology has asked for them.
    @MainActor
    func askForControls() {
        NSApplication.shared.perform(
            NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: kCFBooleanTrue,
            with: "AXEnhancedUserInterface")
    }

    /// Presses the real controls, found the way VoiceOver finds them.
    @MainActor
    final class Screen {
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
            askForControls()
        }

        func close() async {
            await model.close()
            window.close()
            try? FileManager.default.removeItem(at: root)
        }

        func shows(_ name: String) -> Bool {
            window.contentView.flatMap { Control(node: $0).find(name) } != nil
        }

        /// What is open over the window.
        var sheet: NSWindow? { window.attachedSheet }

        func control(_ name: String) async throws -> Control { try await control(name) { window } }

        func sheetControl(_ name: String) async throws -> Control { try await control(name) { window.attachedSheet } }

        private func control(_ name: String, in place: () -> NSWindow?) async throws -> Control {
            let deadline = ContinuousClock.now + patience
            while true {
                if let view = place()?.contentView, let found = Control(node: view).find(name) { return found }
                try #require(ContinuousClock.now < deadline, "no \(name) on screen")
                // Not a fixed wait: SwiftUI has no "view appeared" callback, so poll, with a deadline.
                // nosemgrep: acyl-test-no-sleep
                try await Task.sleep(for: .milliseconds(5))
            }
        }

        /// Waits until a control shows `value`.
        func expect(_ identifier: String, shows value: String) async throws {
            let deadline = ContinuousClock.now + patience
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
#endif
