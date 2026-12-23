import AnyColourCore
import Foundation
import SwiftUI

/// Colour, outline and opacity of whatever in the selection has them.
struct StyleSection: View {
    let model: AppModel
    let editor: Editor
    let values: SelectionValues

    var body: some View {
        Section("Style") {
            if values.fill != .absent { ColorSwatches("Fill Color", values.fill) { editor.setColor($0) } }
            if !values.shapes.isEmpty { shapeControls }
            ValueSlider(
                title: "Opacity", text: values.opacity.value.map(ValueSlider.percent) ?? "Mixed",
                value: Binding(get: { values.opacity.value ?? 1 }, set: { editor.setOpacity($0) }), range: 0.1...1
            ) { editing in
                if editing { editor.beginTransaction() } else { editor.endTransaction() }
            }
            Button("Copy Style") { editor.copyStyle() }
            Button("Paste Style") { editor.pasteStyle() }
            Button("Set as Default Style") { model.rememberStyle() }
        }
    }

    @ViewBuilder private var shapeControls: some View {
        let outline = values.shape(\.stroke)
        ColorSwatches("Outline Color", outline) { editor.setStrokeColor($0) }
        Button("No Outline") { editor.setStrokeColor(nil) }.disabled(outline == .one(nil))
        DashPicker(title: "Outline Style", state: values.shape { $0.dash == .solid ? nil : $0.dash }) { dash in
            editor.setShapeStyle { $0.dash = dash }
        }
        SharedToggle("Shadow", values.shape { $0.shadow == true }) { on in
            editor.setShapeStyle { $0.shadow = on ? true : nil }
        }
        .accessibilityIdentifier("shadow")
    }
}

/// Solid is stored as nothing.
private struct DashPicker: View {
    let title: String
    let state: Shared<LineDash?>
    let set: (LineDash?) -> Void

    var body: some View {
        SharedPicker(title, state, options: [nil, .dashed, .dotted]) {
            ($0 ?? .solid).rawValue.capitalized
        } set: {
            set($0)
        }
    }
}

struct TextSection: View {
    let editor: Editor
    let values: SelectionValues

    private static let sizes = 9.0...96.0
    private static let sizeStep = 2.0
    private static let fonts = ["Helvetica Neue", "Avenir Next", "Georgia", "Times New Roman", "Menlo", "Noteworthy"]

    var body: some View {
        Section("Text") {
            SharedPicker("Font", values.text(\.font), options: [nil] + Self.fonts) {
                $0 ?? "System"
            } set: { font in
                editor.setTextStyle { $0.font = font }
            }
            SharedStepper("Size", values.text(\.size), in: Self.sizes, unit: " pt") { direction in
                editor.setTextStyle {
                    $0.size = min(
                        Self.sizes.upperBound, max(Self.sizes.lowerBound, $0.size + direction * Self.sizeStep))
                }
            }
            .accessibilityIdentifier("textSize")
            TextStyleToggles(editor: editor, values: values)
            ColorSwatches("Text Color", values.text(\.color)) { color in editor.setTextStyle { $0.color = color } }
            SharedPicker("Alignment", values.text(\.alignment), options: TextStyle.Alignment.allCases) {
                $0.rawValue.capitalized
            } set: { alignment in
                editor.setTextStyle { $0.alignment = alignment }
            }
            SharedPicker("List", values.text(\.list), options: TextStyle.List.allCases) {
                $0.rawValue.capitalized
            } set: { list in
                editor.setTextStyle { $0.list = list }
            }
        }
    }
}

/// Bold, italic and underline, in the inspector and in the Format menu.
struct TextStyleToggles: View {
    let editor: Editor
    let values: SelectionValues

    var body: some View {
        SharedToggle("Bold", values.text(\.bold)) { on in editor.setTextStyle { $0.bold = on } }
            .keyboardShortcut("b")
        SharedToggle("Italic", values.text(\.italic)) { on in editor.setTextStyle { $0.italic = on } }
            .keyboardShortcut("i")
        SharedToggle("Underline", values.text { $0.underline == true }) { on in
            editor.setTextStyle { $0.underline = on ? true : nil }
        }
        .keyboardShortcut("u")
    }
}

/// Route, ends, thickness and dashes of the selected lines.
struct LineSection: View {
    let editor: Editor
    let values: SelectionValues

    private static let widths = 1.0...20.0

    var body: some View {
        Section("Line") {
            SharedPicker("Route", values.line(\.route), options: Connector.Route.allCases) {
                $0.rawValue.capitalized
            } set: { route in
                editor.setLineStyle { $0.route = route }
            }
            SharedToggle("Start Arrow", values.line(\.start.arrow)) { on in editor.setLineStyle { $0.start.arrow = on }
            }
            .accessibilityIdentifier("startArrow")
            SharedToggle("End Arrow", values.line(\.end.arrow)) { on in editor.setLineStyle { $0.end.arrow = on } }
                .accessibilityIdentifier("endArrow")
            SharedStepper("Thickness", values.line(\.lineWidth), in: Self.widths, unit: " pt") { direction in
                editor.setLineStyle {
                    $0.lineWidth = min(Self.widths.upperBound, max(Self.widths.lowerBound, $0.lineWidth + direction))
                }
            }
            .accessibilityIdentifier("lineThickness")
            DashPicker(title: "Line Style", state: values.line { $0.dash == .solid ? nil : $0.dash }) { dash in
                editor.setLineStyle { $0.dash = dash }
            }
        }
    }
}

struct TableSection: View {
    let editor: Editor
    let id: UUID
    let table: AnyColourCore.Table

    /// Past this a table is no longer readable on a board, and each step grows every row.
    private static let sizes = 1.0...100.0

    var body: some View {
        Section("Table") {
            SharedToggle("Header Row", .one(table.header == true)) { on in change { $0.header = on ? true : nil } }
                .accessibilityIdentifier("headerRow")
            SharedStepper("Rows", .one(Double(table.rows)), in: Self.sizes, unit: "") { step in
                change { $0.resize(rows: $0.rows + Int(step), columns: $0.columns) }
            }
            .accessibilityIdentifier("tableRows")
            SharedStepper("Columns", .one(Double(table.columns)), in: Self.sizes, unit: "") { step in
                change { $0.resize(rows: $0.rows, columns: $0.columns + Int(step)) }
            }
            .accessibilityIdentifier("tableColumns")
        }
    }

    private func change(_ body: (inout AnyColourCore.Table) -> Void) {
        editor.update(id) { content in
            guard case .table(var next) = content else { return }
            body(&next)
            content = .table(next)
        }
    }
}
