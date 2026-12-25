import AnyColourCore
import SwiftUI

/// Asks how far apart the two points on a picture really are.
struct PictureScaleBar: View {
    let model: AppModel
    let controller: CanvasController

    var body: some View {
        // Another picture starts afresh.
        if model.presenting == nil, controller.scalePoints != nil, let marking = controller.scaling {
            PictureScaleFields(controller: controller).id(marking.item)
        }
    }
}

private struct PictureScaleFields: View {
    let controller: CanvasController
    /// `nil` until something is typed; meanwhile the field follows the scale that the picture has.
    @State private var typed: String?
    @State private var chosen: BoardScale.Unit?
    @Environment(\.horizontalSizeClass) private var sizeClass

    private static let units = BoardScale.Unit.allCases.filter { $0 != .points }
    private static let corner = 16.0
    #if os(iOS)
        private static let width = 700.0
    #else
        private static let width = 480.0
    #endif

    private var unit: BoardScale.Unit {
        chosen ?? controller.markedUnit ?? (Locale.current.measurementSystem == .us ? .feet : .meters)
    }

    private var words: String { typed ?? controller.markedText(in: unit) }

    /// What Done would set.
    private var answer: (meters: Double, unit: BoardScale.Unit)? {
        // Not what is written, which has been rounded.
        if typed == nil { return controller.markedLength.map { ($0, unit) } }
        guard let read = BoardScale.meters(words, in: unit), controller.canFinishScaling(meters: read.meters)
        else { return nil }
        return read
    }

    var body: some View {
        Group {
            if GeometryBar.edge == .top, sizeClass == .regular {
                HStack(spacing: 2 * HitTarget.spacing) {
                    status
                    distance
                    buttons
                }
            } else {
                VStack(spacing: 8) {
                    status
                    HStack(spacing: 2 * HitTarget.spacing) {
                        distance
                        buttons
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: Self.width)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.corner))
        .padding(.horizontal, 8)
        .padding(GeometryBar.edge == .top ? .top : .bottom, GeometryBar.edge == .top ? 8 : 16)
        .accessibilityElement(children: .contain)
        .onAppear { say("Set the scale. Move the two points to places whose distance you know.") }
    }

    private var status: some View {
        Text("Drag the points to two places, and type how far apart they really are.")
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
            .accessibilityLabel("Two points on the picture")
            .accessibilityHint("Use the actions to move them.")
            .accessibilityActions {
                ForEach(ScaleMarking.Mark.allCases, id: \.self) { mark in
                    let name = mark == .first ? "First" : "Second"
                    Button("Move \(name) Point Left") { move(mark, -1, 0) }
                    Button("Move \(name) Point Right") { move(mark, 1, 0) }
                    Button("Move \(name) Point Up") { move(mark, 0, -1) }
                    Button("Move \(name) Point Down") { move(mark, 0, 1) }
                }
            }
            .accessibilityIdentifier("scaleStatus")
    }

    private var distance: some View {
        HStack(spacing: HitTarget.spacing) {
            TextField("Distance", text: Binding(get: { words }, set: { if $0 != words { typed = $0 } }))
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .autocorrectionDisabled()
                .frame(minWidth: 80, maxWidth: 140, minHeight: HitTarget.side)
                .onSubmit(finish)
                .accessibilityLabel("Real distance between the points")
                .accessibilityIdentifier("scaleDistance")
            Picker("Unit", selection: Binding(get: { answer?.unit ?? unit }, set: choose)) {
                ForEach(Self.units, id: \.self) { Text($0.symbol).tag($0).accessibilityLabel($0.rawValue) }
            }
            .labelsHidden()
            .fixedSize()
            .frame(minHeight: HitTarget.side)
            .accessibilityLabel("Unit")
            .accessibilityIdentifier("scaleUnit")
        }
    }

    private var buttons: some View {
        HStack(spacing: 2 * HitTarget.spacing) {
            Button {
                controller.cancelScaling()
            } label: {
                Text("Cancel").hitTarget()
            }
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("scaleCancel")
            Button(action: finish) { Text("Done").bold().hitTarget() }
                .disabled(answer == nil)
                .accessibilityIdentifier("scaleDone")
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    /// A unit that was typed gives way to the one chosen.
    private func choose(_ next: BoardScale.Unit) {
        chosen = next
        typed = typed.map { String($0.prefix { !$0.isLetter && !"'′\"″”’".contains($0) }) }
    }

    private func finish() {
        guard let answer else { return }
        if typed == nil, chosen == nil {
            // Nothing was said that the picture does not say already.
            controller.cancelScaling()
            return
        }
        controller.finishScaling(meters: answer.meters, unit: answer.unit)
        say("Scale set")
    }

    /// A step that looks the same at any zoom.
    private func move(_ mark: ScaleMarking.Mark, _ x: Double, _ y: Double) {
        let step = CanvasElement.step / controller.viewport.zoom
        controller.moveScalePoint(mark, by: Point(x: x * step, y: y * step))
    }

    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }
}
