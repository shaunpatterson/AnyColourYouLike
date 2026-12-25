import AnyColourCore
import SwiftUI

/// Says how the geometry tool on the canvas is set, and sets it without dragging.
struct GeometryBar: View {
    let model: AppModel
    let controller: CanvasController
    @Environment(\.horizontalSizeClass) private var sizeClass

    #if os(iOS)
        /// The pens are at the bottom.
        static let edge = VerticalAlignment.top
        private static let width = 640.0
        /// What the bar takes at the top of the canvas.
        static let topRoom = 84.0
    #else
        static let edge = VerticalAlignment.bottom
        private static let width = 460.0
        static let topRoom = 0.0
    #endif
    private static let corner = 16.0
    private static let fieldWidth = 170.0

    private var shown: GeometryTool? {
        // Other bars go in the same place.
        model.presenting == nil && controller.tool != .room && controller.neatening == nil
            && !controller.isPickingWords ? controller.geometry : nil
    }

    var body: some View {
        if let tool = shown {
            Group {
                if Self.edge == .top, sizeClass == .regular {
                    HStack(spacing: 2 * HitTarget.spacing) {
                        status(tool)
                        fields(tool)
                        done(tool)
                    }
                } else {
                    VStack(spacing: 8) {
                        HStack(spacing: HitTarget.spacing) {
                            status(tool)
                            done(tool)
                        }
                        HStack(spacing: 2 * HitTarget.spacing) {
                            fields(tool)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: Self.width)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.corner))
            .padding(.horizontal, 8)
            .padding(Self.edge == .top ? .top : .bottom, Self.edge == .top ? 8 : 16)
            .accessibilityElement(children: .contain)
            .onAppear { say("\(tool.kind.title), \(words(tool))") }
        }
    }

    private func done(_ tool: GeometryTool) -> some View {
        Button {
            controller.toggleGeometry(tool.kind, in: nil)
        } label: {
            Text("Done").hitTarget()
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
        .accessibilityHint("Puts it away. What you have drawn stays.")
        .accessibilityIdentifier("geometryDone")
    }

    private func status(_ tool: GeometryTool) -> some View {
        Text(tool.kind.title)
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
            .accessibilityValue(words(tool))
            .accessibilityHint("Adjust to change it by one step.")
            .accessibilityAdjustableAction { controller.stepGeometry(up: $0 == .increment) }
            .accessibilityAction(named: "Move Up") { move(0, -1) }
            .accessibilityAction(named: "Move Down") { move(0, 1) }
            .accessibilityAction(named: "Move Left") { move(-1, 0) }
            .accessibilityAction(named: "Move Right") { move(1, 0) }
            .accessibilityIdentifier("geometryStatus")
    }

    @ViewBuilder
    private func fields(_ tool: GeometryTool) -> some View {
        switch tool.kind {
        case .setSquare45, .setSquare60: turn(tool)
        case .protractor:
            AngleField(angle: tool.arm) { controller.setGeometryAngle($0) }
                .frame(maxWidth: Self.fieldWidth, minHeight: HitTarget.side)
            turn(tool)
        case .compass:
            LengthField(title: "Radius", length: tool.radius, scale: controller.measuringScale) {
                controller.setCompassRadius($0)
            }
            .frame(maxWidth: Self.fieldWidth, minHeight: HitTarget.side)
            Button {
                controller.drawCircle()
                say("Circle drawn")
            } label: {
                Label("Draw Circle", systemImage: "circle").hitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("geometryCircle")
        }
    }

    private func turn(_ tool: GeometryTool) -> some View {
        AngleField(title: "Turned", angle: tool.turned) { controller.setGeometryTurn($0) }
            .frame(maxWidth: Self.fieldWidth, minHeight: HitTarget.side)
    }

    private func words(_ tool: GeometryTool) -> String {
        func degrees(_ angle: Double) -> String {
            "\(angle.formatted(.number.precision(.fractionLength(0...1)))) degrees"
        }
        return switch tool.kind {
        case .setSquare45, .setSquare60: "turned \(degrees(tool.turned))"
        case .protractor: "angle \(degrees(tool.arm)), turned \(degrees(tool.turned))"
        case .compass: "radius \(controller.measuringScale.text(tool.radius))"
        }
    }

    /// A step that looks the same at any zoom.
    private func move(_ x: Double, _ y: Double) {
        let step = CanvasElement.step / controller.viewport.zoom
        controller.moveGeometry(by: Point(x: x * step, y: y * step))
    }

    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }
}
