#if canImport(UIKit)
    import AnyColourCanvas
    import AnyColourCore
    import PencilKit
    import UIKit

    /// The system's pen palette, kept in step with the pens of the board: what is chosen in one shows in the other.
    @MainActor
    final class PenPalette: NSObject, PKToolPickerObserver {
        /// Pens and the ruler only: PencilKit's eraser and lasso would have nothing to act on.
        private let picker = PKToolPicker(
            toolItems: PenKind.allCases.map { PKToolPickerInkingItem(type: PKInk.InkType($0)) } + [
                PKToolPickerRulerItem()
            ])
        private let ink: PKCanvasView
        /// What the palette shows, as far as it has been told or has said.
        private var shown: PenSet?
        /// Told when the person picks or sets a pen in the palette.
        var onChange: (PenSet) -> Void = { _ in }

        init(ink: PKCanvasView) {
            self.ink = ink
            super.init()
            picker.colorUserInterfaceStyle = .light
            picker.addObserver(ink)
            picker.addObserver(self)
        }

        func setVisible(_ visible: Bool) { picker.setVisible(visible, forFirstResponder: ink) }

        /// Makes the pen in hand that of `pens`.
        func show(_ pens: PenSet) {
            guard pens != shown, let kind = pens.kind else { return }
            shown = pens
            let type = PKInk.InkType(kind)
            var color = pens.current.color
            color.a *= pens.current.opacity
            let widths = type.validWidthRange
            let width = min(max(pens.current.width, widths.lowerBound), widths.upperBound)
            let tool = PKInkingTool(type, color: UIColor(cgColor: color.cgColor), width: width)
            // `selectedToolItem` changes which pen is chosen but not its colour or width. The property it replaced
            // does both, and is set by name because naming it is a warning, which here is an error.
            picker.setValue(tool, forKey: "selectedTool")
            ink.tool = tool
        }

        func toolPickerSelectedToolItemDidChange(_ picker: PKToolPicker) {
            guard let tool = (picker.selectedToolItem as? PKToolPickerInkingItem)?.inkingTool,
                let kind = PenKind(rawValue: tool.inkType.rawValue)
            else { return }
            var next = shown ?? PenSet()
            next.inkType = kind.rawValue
            var color = RGBA(tool.color)
            let opacity = color.a
            color.a = 1
            next.current = Pen(color: color, width: tool.width, opacity: opacity)
            guard next != shown else { return }
            shown = next
            onChange(next)
        }
    }

    extension PKInk.InkType {
        init(_ kind: PenKind) { self = Self(rawValue: kind.rawValue) ?? .pen }
    }

    private extension RGBA {
        /// As it looks on a light canvas, which is how strokes are stored.
        init(_ color: UIColor) {
            let light = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            // PencilKit's own conversion, so that a favourite and the strokes it draws agree to the last digit.
            self = Stroke(PKStroke(ink: PKInk(.pen, color: light), path: PKStrokePath())).color
        }
    }
#endif
