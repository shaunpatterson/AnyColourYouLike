import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Saying when checklist lines are due: those in hand, or the one whose box was asked about.
struct DueItems: MenuContent {
    let controller: CanvasController
    let boxes: [CheckBox]

    private static let week = 7

    private var due: Shared<DueDate?> { Shared(controller.dues(of: boxes)) }

    var entries: [MenuEntry] {
        let today = DueDate(.now, hasTime: false, in: .current)
        MenuSection("Due Date") {
            choice("Due Today", today)
            choice("Due Tomorrow", today.adding(days: 1))
            choice("Due in a Week", today.adding(days: Self.week))
            MenuCommand("Choose Due Date…") { controller.askForDue(of: boxes) }
                .accessibilityIdentifier("chooseDueDate")
            MenuCommand("Remove Due Date") { controller.setDue(nil, of: boxes) }
                .disabled(due == .absent || due == .one(nil))
        }
        .disabled(boxes.isEmpty)
    }

    private func choice(_ title: String, _ day: DueDate) -> MenuCommand {
        MenuCommand(title) { controller.setDue(day, of: boxes) }.ticked(due.value??.wholeDay == day)
    }
}

/// The menu of one checklist box on the canvas.
struct CheckBoxItems: MenuContent {
    let controller: CanvasController
    let box: CheckBox

    var entries: [MenuEntry] {
        let isTicked = controller.editor.item(box.item)?.content.richText?.line(box.line).checked == true
        MenuCommand(isTicked ? "Uncheck" : "Check") { controller.editor.toggleCheck(line: box.line, of: box.item) }
            .named("Check or Uncheck")
        DueItems(controller: controller, boxes: [box])
    }
}

/// Asks for a day, and perhaps a time.
struct DueDateSheet: View {
    let controller: CanvasController
    let request: DueRequest
    @State private var date: Date
    @State private var hasTime: Bool
    @Environment(\.dismiss) private var dismiss

    init(controller: CanvasController, request: DueRequest) {
        (self.controller, self.request) = (controller, request)
        let known = controller.dues(of: request.boxes).compactMap(\.self).first
        let day = known ?? DueDate(.now, hasTime: false, in: .current)
        _hasTime = State(initialValue: day.minute != nil)
        // The time offered first is when a reminder for the whole day would come.
        let start =
            day.minute == nil
            ? DueDate(year: day.year, month: day.month, day: day.day, minute: Reminder.morning) ?? day : day
        _date = State(initialValue: start.date(in: .current))
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Day", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("dueDay")
                Toggle("Time", isOn: $hasTime).accessibilityIdentifier("dueHasTime")
                if hasTime {
                    DatePicker("At", selection: $date, displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("dueTime")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Due Date")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        controller.setDue(DueDate(date, hasTime: hasTime, in: .current), of: request.boxes)
                        dismiss()
                    }
                    .accessibilityIdentifier("dueDone")
                }
            }
        }
        .sheetSize(width: 340, height: 400)
    }
}
