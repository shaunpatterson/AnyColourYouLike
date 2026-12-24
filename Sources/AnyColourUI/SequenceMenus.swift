import AnyColourCore
import SwiftUI

/// What the arrow of a message looks like, and what it does to the bars.
struct SequenceArrowMenu: View {
    let message: SequenceDiagram.Message
    let set: (SequenceDiagram.Message) -> Void

    var body: some View {
        Menu {
            Picker("Line", selection: binding(\.isDashed)) {
                Text("Message, solid").tag(false)
                Text("Reply, dashed").tag(true)
            }
            .pickerStyle(.inline)
            Picker("Ends In", selection: binding(\.tip)) {
                Text("Arrow").tag(SequenceDiagram.Message.Tip.filled)
                Text("Open Arrow, does not wait").tag(SequenceDiagram.Message.Tip.open)
                Text("Cross, gets lost").tag(SequenceDiagram.Message.Tip.cross)
                Text("Nothing").tag(SequenceDiagram.Message.Tip.bare)
            }
            .pickerStyle(.inline)
            Toggle("Both Ways", isOn: twoWay)
            Picker("Who Is Busy", selection: binding(\.bar)) {
                Text("No Change").tag(SequenceDiagram.Message.Bar.unchanged)
                Text("Receiver Begins Work").tag(SequenceDiagram.Message.Bar.begins)
                Text("Sender Ends Work").tag(SequenceDiagram.Message.Bar.ends)
            }
            .pickerStyle(.inline)
        } label: {
            Text(verbatim: " ").frame(width: 40, height: HitTarget.side).contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .frame(width: 40)
        // Over the menu: on a Mac its label shows nothing but words and symbols.
        .overlay { SequenceArrowPicture(message: message).allowsHitTesting(false) }
        .accessibilityLabel("Arrow")
        .accessibilityValue(message.isDashed ? "Reply, dashed" : "Message, solid")
    }

    private func binding<T>(_ path: WritableKeyPath<SequenceDiagram.Message, T>) -> Binding<T> {
        Binding {
            message[keyPath: path]
        } set: { value in
            var next = message
            next[keyPath: path] = value
            if next.tip != .filled { next.isTwoWay = false }
            set(next)
        }
    }

    /// Only the usual arrow goes both ways.
    private var twoWay: Binding<Bool> {
        Binding {
            message.isTwoWay
        } set: { on in
            var next = message
            next.isTwoWay = on
            if on { next.tip = .filled }
            set(next)
        }
    }
}

/// A small picture of an arrow.
struct SequenceArrowPicture: View {
    let message: SequenceDiagram.Message

    var body: some View {
        Canvas { context, size in
            let (middle, end) = (size.height / 2, size.width - 1)
            var line = Path()
            line.move(to: CGPoint(x: 1, y: middle))
            line.addLine(to: CGPoint(x: end, y: middle))
            let style = StrokeStyle(lineWidth: 2, dash: message.isDashed ? [5, 3] : [])
            context.stroke(line, with: .foreground, style: style)
            func head(at x: Double, _ way: Double) {
                var path = Path()
                switch message.tip {
                case .filled, .open:
                    path.move(to: CGPoint(x: x - way * 7, y: middle - 5))
                    path.addLine(to: CGPoint(x: x, y: middle))
                    path.addLine(to: CGPoint(x: x - way * 7, y: middle + 5))
                case .cross:
                    path.move(to: CGPoint(x: x - 11, y: middle - 4))
                    path.addLine(to: CGPoint(x: x - 3, y: middle + 4))
                    path.move(to: CGPoint(x: x - 11, y: middle + 4))
                    path.addLine(to: CGPoint(x: x - 3, y: middle - 4))
                case .bare: return
                }
                if message.tip == .filled { context.fill(path, with: .foreground) }
                context.stroke(path, with: .foreground, lineWidth: 1.5)
            }
            head(at: end, 1)
            if message.isTwoWay { head(at: 1, -1) }
        }
        .frame(width: 30, height: 14)
    }
}

/// Where a note goes.
struct SequenceNoteMenu: View {
    let session: SequenceSession
    let note: SequenceDiagram.Note
    let set: (SequenceDiagram.Note) -> Void

    var body: some View {
        Menu {
            Picker("Place", selection: side) {
                Text("Over").tag(SequenceDiagram.Note.Side.over)
                Text("Left Of").tag(SequenceDiagram.Note.Side.left)
                Text("Right Of").tag(SequenceDiagram.Note.Side.right)
            }
            .pickerStyle(.inline)
            Picker("Who", selection: person(0)) { people }.pickerStyle(.inline)
            if note.side == .over {
                Picker("Up To", selection: person(1)) { people }.pickerStyle(.menu)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "note.text").accessibilityHidden(true)
                Text(place).lineLimit(1)
            }
            .frame(minHeight: HitTarget.side)
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Note")
        .accessibilityValue(place)
    }

    private var people: some View { ForEach(session.diagram.participants) { Text($0.title).tag($0.id) } }

    private var place: String {
        let names = note.of.map { session.diagram.name(of: $0) }.formatted(.list(type: .and))
        return switch note.side {
        case .over: "Over \(names)"
        case .left: "Left of \(names)"
        case .right: "Right of \(names)"
        }
    }

    private var side: Binding<SequenceDiagram.Note.Side> {
        Binding {
            note.side
        } set: { side in
            var next = note
            next.side = side
            if side != .over { next.of = Array(note.of.prefix(1)) }
            set(next)
        }
    }

    /// The first or the last of those it is over. The same twice is one.
    private func person(_ place: Int) -> Binding<String> {
        Binding {
            (place == 0 ? note.of.first : note.of.last) ?? ""
        } set: { id in
            var ends = [note.of.first ?? id, note.of.last ?? id]
            ends[place] = id
            // One alone moves as one.
            if place == 0, note.of.count < 2 { ends[1] = id }
            var next = note
            next.of = ends[0] == ends[1] ? [ends[0]] : ends
            set(next)
        }
    }
}
