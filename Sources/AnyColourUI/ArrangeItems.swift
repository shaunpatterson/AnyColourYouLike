import AnyColourCore
import SwiftUI

/// Order, alignment, grouping and rotation, in the inspector and in the Arrange menu.
struct ArrangeItems: View {
    let editor: Editor

    var body: some View {
        let items = editor.selectedItems
        Section {
            Button("Bring to Front") { editor.bringToFront() }.accessibilityIdentifier("toFront")
            Button("Bring Forward") { editor.bringForward() }.keyboardShortcut("]")
            Button("Send Backward") { editor.sendBackward() }.keyboardShortcut("[")
            Button("Send to Back") { editor.sendToBack() }.accessibilityIdentifier("toBack")
        }
        .disabled(items.isEmpty)
        Section {
            Menu("Align") {
                Button("Left") { editor.align(.left) }
                Button("Center") { editor.align(.centerX) }
                Button("Right") { editor.align(.right) }
                Button("Top") { editor.align(.top) }
                Button("Middle") { editor.align(.centerY) }
                Button("Bottom") { editor.align(.bottom) }
            }
            Button("Distribute Horizontally") { editor.distribute(.horizontal) }.disabled(items.count < 3)
            Button("Distribute Vertically") { editor.distribute(.vertical) }.disabled(items.count < 3)
            Button("Match Size") { editor.matchSize() }
        }
        .disabled(items.count < 2)
        TidyItems(editor: editor)
        Section {
            Button("Group") { editor.group() }.keyboardShortcut("g").disabled(items.count < 2)
            Button("Ungroup") { editor.ungroup() }.keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(!items.contains { $0.group != nil })
            Button("Lock") { editor.setLocked(true) }.accessibilityIdentifier("lock")
                .disabled(items.allSatisfy(\.locked))
            Button("Unlock") { editor.setLocked(false) }.accessibilityIdentifier("unlock")
                .disabled(!items.contains(where: \.locked))
        }
        // Frames stay upright.
        Section {
            Button("Flip Horizontal") { editor.flip(.horizontal) }.accessibilityIdentifier("flipHorizontal")
            Button("Flip Vertical") { editor.flip(.vertical) }
            Button("Rotate Left") { editor.rotate(by: -.pi / 12) }.accessibilityIdentifier("rotateLeft")
            Button("Rotate Right") { editor.rotate(by: .pi / 12) }.accessibilityIdentifier("rotateRight")
            Button("Reset Rotation") { editor.resetRotation() }.disabled(!items.contains { $0.rotation != 0 })
        }
        .disabled(items.allSatisfy(\.isContainer))
    }
}
