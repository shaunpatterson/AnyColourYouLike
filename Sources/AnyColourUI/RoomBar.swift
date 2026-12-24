import AnyColourCore
import SwiftUI

/// Says what Make Room is about to move, and does it without dragging.
struct RoomBar: View {
    let model: AppModel
    let controller: CanvasController

    private static let width = 420.0
    private static let corner = 16.0

    var body: some View {
        if controller.tool == .room {
            VStack(spacing: 8) {
                status
                HStack(spacing: HitTarget.spacing) {
                    buttons
                    Spacer()
                    Button {
                        controller.tool = .select
                    } label: {
                        Text("Done").hitTarget()
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("roomDone")
                }
            }
            .padding(12)
            .frame(maxWidth: Self.width)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.corner))
            .padding(.horizontal, 8)
            .padding(.bottom, 16)
            .accessibilityElement(children: .contain)
            .onAppear {
                controller.placeRoomLine(in: model.visibleRect)
                say("Make Room. \(controller.roomWords). \(controller.roomNeighbor)")
            }
        }
    }

    private var status: some View {
        Text(controller.roomStop?.words ?? controller.roomWords)
            .font(.callout)
            .monospacedDigit()
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Line")
            .accessibilityValue("\(controller.roomWords). \(controller.roomNeighbor)")
            .accessibilityHint("Adjust to move the line to the next thing or the one before.")
            .accessibilityAdjustableAction { direction in
                controller.stepRoomLine(forward: direction == .increment)
                model.revealSelection()
            }
            .accessibilityIdentifier("roomStatus")
    }

    private var buttons: some View {
        Group {
            way("Move Down", "arrow.down.to.line", .down)
            way("Move Right", "arrow.right.to.line", .right)
            Divider().frame(height: 20)
            Group {
                step("Less Room", "minus", closing: true)
                step("More Room", "plus", closing: false)
            }
            .disabled(controller.roomPlan?.isEmpty != false)
        }
        .buttonStyle(IconButtonStyle())
    }

    private func way(_ title: String, _ icon: String, _ way: RoomLine.Way) -> some View {
        let isChosen = controller.roomLine?.way == way
        return Button(title, systemImage: icon) {
            controller.turnRoomLine(way)
            say(controller.roomWords)
        }
        .buttonStyle(IconButtonStyle(selected: isChosen))
        .help(title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier(way == .down ? "roomDown" : "roomRight")
    }

    private func step(_ title: String, _ icon: String, closing: Bool) -> some View {
        Button(title, systemImage: icon) {
            controller.makeRoom(closing: closing)
            say(controller.roomStop?.words ?? (closing ? "Moved closer" : "Moved apart"))
        }
        .buttonRepeatBehavior(.enabled)
        .help(title)
        .accessibilityIdentifier(closing ? "roomLess" : "roomMore")
    }

    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }
}

private extension RoomPlan.Stop {
    var words: String {
        switch self {
        case .touching: "Stopped before things would touch."
        case .pageEdge: "Stopped at the edge of the page."
        }
    }
}

@MainActor
private extension CanvasController {
    /// What will move, and what will not.
    var roomWords: String {
        guard let line = roomLine, let plan = roomPlan else { return "Drag from where you want room" }
        let side = line.way == .down ? "below the line" : "to the right of the line"
        let place = line.page == nil ? side : "\(side) on this page"
        let count = plan.boxes.count
        let moving =
            count == 0 ? "Nothing to move \(place)" : "\(count) \(count == 1 ? "thing moves" : "things move"), \(place)"
        let locked = plan.lockedBoxes.count
        return locked == 0 ? moving : "\(moving); \(locked) locked \(locked == 1 ? "stays" : "stay")"
    }

    /// What is next to the line, for those who cannot see it. Nothing a cover hides.
    var roomNeighbor: String {
        guard !isDragging, let item = roomPlan?.nearest.flatMap(editor.item) else { return "" }
        let words = hiding(item) == .nothing ? item.text.prefix(60).trimmingCharacters(in: .whitespacesAndNewlines) : ""
        return "Next to the line: \([item.kindName, words].filter { !$0.isEmpty }.joined(separator: ", "))"
    }
}
