import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// A sheet of paper to write on. Emptying `strokes` clears it.
struct WritingPad: View {
    @Binding var strokes: [Stroke]
    /// Ruled lines to write on; one for a phrase, more for free writing.
    var rules = 1

    var body: some View {
        PadCanvas(strokes: $strokes)
            .background {
                VStack(spacing: 0) {
                    ForEach(0..<rules, id: \.self) { _ in
                        Spacer()
                        Divider()
                    }
                    Spacer().frame(height: 36)
                }
            }
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).stroke(.separator) }
            .accessibilityElement()
            .accessibilityLabel("Writing area")
            .accessibilityValue(strokes.isEmpty ? "Empty" : "\(strokes.count) strokes")
            .accessibilityIdentifier("writingPad")
    }
}

#if canImport(UIKit)
    import PencilKit

    private struct PadCanvas: UIViewRepresentable {
        @Binding var strokes: [Stroke]

        func makeUIView(context: Context) -> PKCanvasView {
            let view = PKCanvasView()
            view.drawingPolicy = .anyInput
            view.tool = PKInkingTool(.pen, color: .black, width: 4)
            view.backgroundColor = .clear
            view.isOpaque = false
            view.isScrollEnabled = false
            view.delegate = context.coordinator
            return view
        }

        func updateUIView(_ view: PKCanvasView, context: Context) {
            context.coordinator.pad = self
            if strokes.isEmpty, !view.drawing.strokes.isEmpty { view.drawing = PKDrawing() }
        }

        func makeCoordinator() -> Coordinator { Coordinator(self) }

        final class Coordinator: NSObject, PKCanvasViewDelegate {
            var pad: PadCanvas
            init(_ pad: PadCanvas) { self.pad = pad }

            func canvasViewDrawingDidChange(_ view: PKCanvasView) {
                let drawn = view.drawing.strokes
                if drawn.count != pad.strokes.count { pad.strokes = drawn.map(Stroke.init) }
            }
        }
    }
#else
    /// Writing with a mouse or trackpad, enough to try the gym on a Mac.
    private struct PadCanvas: View {
        private static let width = 4.0
        @Binding var strokes: [Stroke]
        @State private var current: [CGPoint] = []

        var body: some View {
            Canvas { context, _ in
                for path in strokes.map({ $0.points.map { CGPoint(x: $0.x, y: $0.y) } }) + [current] {
                    context.stroke(
                        Path { $0.addLines(path) }, with: .color(.primary),
                        style: StrokeStyle(lineWidth: Self.width, lineCap: .round, lineJoin: .round))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { current.append($0.location) }
                    .onEnded { _ in
                        strokes.append(Self.stroke(current))
                        current = []
                    })
        }

        private static func stroke(_ path: [CGPoint]) -> Stroke {
            Stroke(
                inkType: "com.apple.ink.pen", color: .black, createdAt: Date.now.timeIntervalSince1970, randomSeed: 1,
                points: path.enumerated().map { index, p in
                    StrokePoint(
                        x: p.x, y: p.y, timeOffset: Double(index) / 60, width: width, height: width, opacity: 1,
                        force: 1, azimuth: 0, altitude: .pi / 2, secondaryScale: 1, threshold: 0)
                })
        }
    }
#endif
