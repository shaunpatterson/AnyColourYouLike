#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// How long to wait for something that should happen at once. Long, because the machine may be busy with
    /// other builds; a healthy run never waits it out.
    let patience = Duration.seconds(30)

    /// Waits for something that then stays so. What may be over before it is noticed cannot be waited for this way.
    @MainActor
    func eventually(_ what: String, _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + patience
        while !condition() {
            try #require(ContinuousClock.now < deadline, "timed out waiting until \(what)")
            // Not a fixed wait: SwiftUI has no "view appeared" callback, so poll, with a deadline.
            // nosemgrep: acyl-test-no-sleep
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    extension NSWindow {
        /// A window for a test to put something in and close again.
        static func forTest(_ width: Double, _ height: Double, _ style: StyleMask) -> NSWindow {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: style, backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            // The animation of closing holds one of the system's threads until the display has shown it. When
            // that never came, 80 closed windows left none to draw ink with.
            window.animationBehavior = .none
            return window
        }
    }

    /// The whole app in a real window, driven with real mouse and key events.
    @MainActor
    final class Harness {
        let model: AppModel
        let window: NSWindow

        init(root: URL) throws {
            askForControls()
            model = try AppModel(root: root)
            window = .forTest(1_200, 800, [.titled])
            // Tests check colours, and a Mac may turn dark at sunset.
            window.appearance = NSAppearance(named: .aqua)
            window.contentView = NSHostingView(rootView: RootView(model: model))
            window.makeKeyAndOrderFront(nil)
        }

        func canvas() async throws -> CanvasNSView {
            func find(_ view: NSView) -> CanvasNSView? {
                (view as? CanvasNSView) ?? view.subviews.lazy.compactMap(find).first
            }
            try await until("the canvas is on screen") {
                window.contentView.flatMap(find).map { $0.bounds.width > 200 } ?? false
            }
            return try #require(window.contentView.flatMap(find))
        }

        func until(_ what: String, _ condition: () -> Bool) async throws { try await eventually(what, condition) }

        /// Presses at the first point, drags through the rest and releases. Canvas coordinates.
        func drag(_ points: [(Double, Double)], clicks: Int) async throws {
            let view = try await canvas()
            func send(_ type: NSEvent.EventType, _ p: (Double, Double)) throws {
                let location = view.convert(NSPoint(x: p.0, y: p.1), to: nil)
                let event = try #require(
                    NSEvent.mouseEvent(
                        with: type, location: location, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: clicks, pressure: 1))
                window.sendEvent(event)
            }
            try send(.leftMouseDown, points[0])
            for p in points.dropFirst() { try send(.leftMouseDragged, p) }
            try send(.leftMouseUp, points[points.count - 1])
        }

        /// Sends one mouse event, so a test can look at the screen in the middle of a drag.
        func mouse(_ type: NSEvent.EventType, _ x: Double, _ y: Double) async throws {
            let view = try await canvas()
            let event = try #require(
                NSEvent.mouseEvent(
                    with: type, location: view.convert(NSPoint(x: x, y: y), to: nil), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            window.sendEvent(event)
        }

        func press(_ key: NSEvent.SpecialKey, _ flags: NSEvent.ModifierFlags) async throws {
            let characters = String(key.unicodeScalar)
            let event = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: 0))
            try await canvas().keyDown(with: event)
        }

        /// Colour of the canvas as drawn on screen.
        func pixel(_ x: Double, _ y: Double) async throws -> NSColor {
            let view = try await canvas()
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let scale = Double(bitmap.pixelsWide) / view.bounds.width
            return try #require(bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB))
        }

        func close() async {
            await model.close()
            window.close()
        }
    }

    /// A board as the PDF an export makes of it.
    func pdfData(_ board: Board, images: sending Artwork) async throws -> Data {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try await BoardExport(board, images: images).pdf(to: url) { _ in }
        return try Data(contentsOf: url)
    }

    /// What exporting the open board writes.
    @MainActor
    func exported(_ model: AppModel, _ format: ExportFormat, of scope: ExportScope) async throws -> Data {
        let file = try #require(await model.export(format, of: scope))
        defer { file.discard() }
        return try Data(contentsOf: file.url)
    }

    func temporaryRoot() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "e2e-\(UUID().uuidString)")
    }
#endif
