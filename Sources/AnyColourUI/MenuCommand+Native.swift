import SwiftUI

// The same menus where only the system's own will do: on a part of the canvas, which is not a view.

#if canImport(AppKit)
    import AppKit

    @MainActor
    extension NSMenu {
        static func menu(_ entries: [MenuEntry]) -> NSMenu {
            let menu = NSMenu()
            menu.autoenablesItems = false
            menu.add(entries, isEnabled: true)
            return menu
        }

        private func add(_ entries: [MenuEntry], isEnabled: Bool) {
            for entry in entries {
                switch entry {
                case .command(let command): add(command, isEnabled: isEnabled)
                case .menu(let menu):
                    let item = addItem(withTitle: menu.title, action: nil, keyEquivalent: "")
                    item.submenu = .menu(menu.entries())
                    item.isEnabled = isEnabled && menu.isEnabled
                case .section(let section):
                    if !items.isEmpty { addItem(.separator()) }
                    if !section.title.isEmpty { addItem(.sectionHeader(title: section.title)) }
                    add(section.entries, isEnabled: isEnabled && section.isEnabled)
                case .note(let text): addItem(withTitle: text, action: nil, keyEquivalent: "").isEnabled = false
                }
            }
        }

        private func add(_ command: MenuCommand, isEnabled: Bool) {
            let action = MenuAction(command.run)
            let item = addItem(withTitle: command.title, action: #selector(MenuAction.run), keyEquivalent: "")
            // The item does not keep its target.
            (item.target, item.representedObject) = (action, action)
            item.isEnabled = isEnabled && command.isEnabled
            item.state = command.state?.value == true ? .on : command.state == .mixed ? .mixed : .off
        }
    }

    @MainActor
    private final class MenuAction: NSObject {
        private let body: () -> Void

        init(_ body: @escaping () -> Void) { self.body = body }

        @objc
        func run() { body() }
    }
#else
    import UIKit

    @MainActor
    extension UIMenu {
        static func menu(_ entries: [MenuEntry]) -> UIMenu { UIMenu(children: elements(entries, isEnabled: true)) }

        private static func elements(_ entries: [MenuEntry], isEnabled: Bool) -> [UIMenuElement] {
            entries.map { entry in
                switch entry {
                case .command(let command): action(command, isEnabled: isEnabled)
                case .menu(let menu):
                    UIMenu(
                        title: menu.title,
                        children: elements(menu.entries(), isEnabled: isEnabled && menu.isEnabled))
                case .section(let section):
                    UIMenu(
                        title: section.title, options: .displayInline,
                        children: elements(section.entries, isEnabled: isEnabled && section.isEnabled))
                case .note(let text): UIAction(title: text, attributes: .disabled) { _ in }
                }
            }
        }

        private static func action(_ command: MenuCommand, isEnabled: Bool) -> UIAction {
            var attributes: UIMenuElement.Attributes = isEnabled && command.isEnabled ? [] : .disabled
            if command.role == .destructive { attributes.insert(.destructive) }
            let state: UIMenuElement.State =
                command.state?.value == true ? .on : command.state == .mixed ? .mixed : .off
            return UIAction(
                title: command.title, image: command.icon.flatMap(UIImage.init(systemName:)), attributes: attributes,
                state: state
            ) { _ in command.run() }
        }
    }
#endif
