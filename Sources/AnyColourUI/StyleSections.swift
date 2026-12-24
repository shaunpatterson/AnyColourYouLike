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
                editor.setLineStyle { ($0.route, $0.bend) = (route, nil) }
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
