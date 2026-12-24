#if canImport(AppKit)
    import AppKit
    import Testing

    /// Presses keys the way a keyboard does: whoever has the focus gets them, and nothing is clicked.
    @MainActor
    struct Keyboard {
        let window: NSWindow

        private static let codes: [NSEvent.SpecialKey: UInt16] = [
            .carriageReturn: 36, .leftArrow: 123, .rightArrow: 124, .downArrow: 125, .upArrow: 126, .delete: 51,
        ]

        /// Where the letters are.
        private static let letterCodes: [String: UInt16] = ["f": 3, "l": 37, "m": 46, "n": 45, "o": 31, "z": 6]

        private func event(_ characters: String, _ flags: NSEvent.ModifierFlags, code: UInt16) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                    characters: characters,
                    charactersIgnoringModifiers: flags.contains(.shift) ? characters.uppercased() : characters,
                    isARepeat: false, keyCode: code))
        }

        func press(_ key: NSEvent.SpecialKey) throws {
            let isArrow = [.leftArrow, .rightArrow, .upArrow, .downArrow].contains(key)
            window.sendEvent(
                try event(
                    String(key.unicodeScalar), isArrow ? [.numericPad, .function] : [], code: Self.codes[key] ?? 0))
        }

        func escape() throws { window.sendEvent(try event("\u{1B}", [], code: 53)) }

        func type(_ words: String) throws {
            for letter in words { window.sendEvent(try event(String(letter), [], code: 0)) }
        }

        /// Command with a letter, which the window offers to its controls. One that has just become possible answers
        /// once SwiftUI has caught up.
        func shortcut(_ letter: String, _ flags: NSEvent.ModifierFlags) async throws {
            let code = try #require(Self.letterCodes[letter])
            try await offer(event(letter, flags.union(.command), code: code), as: "Command-\(letter)")
        }

        func shortcut(_ arrow: NSEvent.SpecialKey, _ flags: NSEvent.ModifierFlags) async throws {
            try await offer(
                event(
                    String(arrow.unicodeScalar), flags.union([.command, .numericPad, .function]),
                    code: Self.codes[arrow] ?? 0), as: "Command with an arrow")
        }

        private func offer(_ event: NSEvent, as name: String) async throws {
            try await eventually("something answers to \(name)") { window.performKeyEquivalent(with: event) }
        }
    }
#endif
