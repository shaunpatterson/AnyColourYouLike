#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// The menus of the app as its menu bar has them.
    private struct AllMenus: View {
        let board: BoardContext

        var body: some View {
            ForEach(CommandPlace.allCases, id: \.self) { MenuEntries(entries: $0.entries(board)) }
            ToolFinderItem(panels: board.panels, isLinking: board.controller.typing?.canLink == true)
        }
    }

    /// The app with a menu bar, and with choices of keys that are nobody's.
    @MainActor
    final class KeyDesk {
        let app: Harness
        let board: BoardContext
        let editor: Editor
        let defaults: UserDefaults
        private let suite = "keys-\(UUID().uuidString)"
        private let root = temporaryRoot()
        private let (oldStore, oldMenu) = (KeyStore.shared, NSApplication.shared.mainMenu)
        private let menu: NSMenu

        /// A board with one note, which is selected.
        init() async throws {
            defaults = try #require(UserDefaults(suiteName: suite))
            KeyStore.shared = KeyStore(defaults: defaults)
            app = try Harness(root: root)
            await app.model.newBoard()
            let controller = try #require(app.model.controller)
            editor = controller.editor
            editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "note")))
            board = BoardContext(
                model: app.model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
            menu = NSHostingMenu(rootView: AllMenus(board: board))
            let bar = NSMenu()
            bar.addItem(withTitle: "Menus", action: nil, keyEquivalent: "").submenu = menu
            NSApplication.shared.mainMenu = bar
            let canvas = try await app.canvas()
            try await app.until("the canvas has the keys") { app.window.firstResponder === canvas }
        }

        func close() async {
            await app.close()
            NSApplication.shared.mainMenu = oldMenu
            KeyStore.shared = oldStore
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }

        /// Chooses a key in the list of shortcuts, and returns why it was refused.
        func give(_ key: Keystroke, to name: String) throws -> KeyRefusal? {
            let session = try choosing(name)
            session.press([key])
            session.stop()
            return session.refusal
        }

        /// The list of shortcuts with one command chosen.
        func choosing(_ name: String) throws -> KeysSession {
            let session = KeysSession(board: board)
            session.choose(try #require(session.groups.flatMap(\.rows).first { $0.id == name }, "no \(name)"))
            return session
        }

        /// The key the menu shows beside a command, if that is in it.
        func shown(_ title: String) -> String? {
            func find(in menu: NSMenu) -> NSMenuItem? {
                menu.items.lazy.compactMap { item in item.title == title ? item : item.submenu.flatMap(find) }.first
            }
            menu.update()
            return find(in: menu)?.keyEquivalent
        }

        func press(_ key: String, _ flags: NSEvent.ModifierFlags) throws {
            try NSApplication.shared.press(key, flags, in: app.window)
        }

        var count: Int { editor.board.items.count }
    }

    extension NSApplication {
        /// Presses a key as a keyboard does, which the menu bar hears too. Finds the key on whatever layout is in use.
        func press(_ key: String, _ flags: NSEvent.ModifierFlags, in window: NSWindow) throws {
            func event(_ code: UInt16) -> NSEvent? {
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                    characters: key, charactersIgnoringModifiers: flags.contains(.shift) ? key.uppercased() : key,
                    isARepeat: false, keyCode: code)
            }
            let command = flags.intersection(.command)
            let found = (0..<51).lazy.compactMap(event).first { $0.characters(byApplyingModifiers: command) == key }
            sendEvent(try #require(found ?? event(0)))
        }
    }
#endif
