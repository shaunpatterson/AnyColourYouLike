import AnyColourCore
import SwiftUI

/// Order, alignment, grouping and rotation, in the inspector and in the Arrange menu.
struct ArrangeItems: MenuContent {
    let editor: Editor

    var entries: [MenuEntry] {
        let items = editor.selectedItems
        MenuSection {
            MenuCommand("Bring to Front") { editor.bringToFront() }.accessibilityIdentifier("toFront")
            MenuCommand("Bring Forward") { editor.bringForward() }.keyboardShortcut("]")
            MenuCommand("Send Backward") { editor.sendBackward() }.keyboardShortcut("[")
            MenuCommand("Send to Back") { editor.sendToBack() }.accessibilityIdentifier("toBack")
        }
        .disabled(items.isEmpty)
        MenuSection {
            SubMenu("Align") {
                MenuCommand("Left") { editor.align(.left) }
                MenuCommand("Center") { editor.align(.centerX) }
                MenuCommand("Right") { editor.align(.right) }
                MenuCommand("Top") { editor.align(.top) }
                MenuCommand("Middle") { editor.align(.centerY) }
                MenuCommand("Bottom") { editor.align(.bottom) }
            }
            MenuCommand("Distribute Horizontally") { editor.distribute(.horizontal) }.disabled(items.count < 3)
            MenuCommand("Distribute Vertically") { editor.distribute(.vertical) }.disabled(items.count < 3)
            MenuCommand("Match Size") { editor.matchSize() }
        }
        .disabled(items.count < 2)
        TidyItems(editor: editor)
        MenuSection {
            MenuCommand("Group") { editor.group() }.keyboardShortcut("g").disabled(items.count < 2)
            MenuCommand("Ungroup") { editor.ungroup() }.keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(!items.contains { $0.group != nil })
            MenuCommand("Lock") { editor.setLocked(true) }.accessibilityIdentifier("lock")
                .disabled(items.allSatisfy(\.locked))
            MenuCommand("Unlock") { editor.setLocked(false) }.accessibilityIdentifier("unlock")
                .disabled(!items.contains(where: \.locked))
        }
        MenuSection {
            MenuCommand("Attach to Note") { editor.attachToNote() }.accessibilityIdentifier("attachToNote")
                .accessibilityHint("The selected drawing will go wherever the selected note goes.")
                .disabled(!editor.canAttachToNote)
            MenuCommand("Detach from Note") { editor.detachFromNote() }.accessibilityIdentifier("detachFromNote")
                .accessibilityHint("The writing on the note will stay when the note is moved.")
                .disabled(!editor.canDetachFromNote)
        }
        // Frames stay upright.
        MenuSection {
            MenuCommand("Flip Horizontal") { editor.flip(.horizontal) }.accessibilityIdentifier("flipHorizontal")
            MenuCommand("Flip Vertical") { editor.flip(.vertical) }
            MenuCommand("Rotate Left") { editor.rotate(by: -.pi / 12) }.accessibilityIdentifier("rotateLeft")
            MenuCommand("Rotate Right") { editor.rotate(by: .pi / 12) }.accessibilityIdentifier("rotateRight")
            MenuCommand("Reset Rotation") { editor.resetRotation() }.disabled(!items.contains { $0.rotation != 0 })
        }
        .disabled(items.allSatisfy(\.isContainer))
    }
}
