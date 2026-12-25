#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Testing
    import WebKit

    @testable import AnyColourCanvas

    /// A web page of a board in a browser, away from the network.
    @MainActor
    final class OpenPage: NSObject, WKNavigationDelegate {
        /// The page itself has a header, so the board is a little lower than the window is high.
        static let size = CGSize(width: 900, height: 600)

        let view: WKWebView
        private let folder: ExportFolder
        private var arrival: CheckedContinuation<Void, any Error>?

        convenience init(_ board: Board) async throws {
            try await self.init(BoardExport(board), clips: [:], runsScripts: true)
        }

        convenience init(_ export: BoardExport, files: [String: Data]) async throws {
            try await self.init(export, files: files, clips: [:], runsScripts: true)
        }

        convenience init(_ export: BoardExport, clips: [String: WebClip], runsScripts: Bool) async throws {
            try await self.init(export, files: [:], clips: clips, runsScripts: runsScripts)
        }

        private init(
            _ export: BoardExport, files: [String: Data], clips: [String: WebClip], runsScripts: Bool
        ) async throws {
            folder = try ExportFolder()
            let settings = WKWebViewConfiguration()
            settings.websiteDataStore = .nonPersistent()
            settings.defaultWebpagePreferences.allowsContentJavaScript = runsScripts
            view = WKWebView(frame: CGRect(origin: .zero, size: Self.size), configuration: settings)
            // Tests check colors, and a Mac may turn dark at sunset.
            view.appearance = NSAppearance(named: .aqua)
            super.init()
            view.navigationDelegate = self
            let file = folder.file("page.html")
            _ = try await export.webPage(to: file, files: files, clips: clips) { _ in }
            try await withCheckedThrowingContinuation { arrival in
                self.arrival = arrival
                view.loadFileURL(file, allowingReadAccessTo: file)
            }
        }

        func webView(_: WKWebView, didFinish _: WKNavigation?) {
            arrival?.resume()
            arrival = nil
        }

        func webView(_: WKWebView, didFail _: WKNavigation?, withError error: any Error) {
            arrival?.resume(throwing: error)
            arrival = nil
        }

        /// What a piece of script in the page returns, as JSON.
        func ask(_ script: String) async throws -> String {
            let answer = try await view.callAsyncJavaScript(
                """
                const get = (id) => document.getElementById(id);
                return JSON.stringify(await (async () => { \(script) })());
                """, contentWorld: .page)
            return answer as? String ?? "nothing"
        }

        func numbers(_ script: String) async throws -> [Double] {
            try JSONDecoder().decode([Double].self, from: Data(try await ask(script).utf8))
        }

        /// The part of the window that shows the board.
        func picture() async throws -> Raster {
            let box = try await numbers(
                "const b = document.querySelector('main').getBoundingClientRect(); return [b.x, b.y, b.width, b.height]"
            )
            let wanted = WKSnapshotConfiguration()
            wanted.rect = CGRect(x: box[0], y: box[1], width: box[2], height: box[3])
            let image = try await view.takeSnapshot(configuration: wanted)
            return try Raster(try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        }

        /// How much of the board the window shows, and at which zoom.
        func zoom() async throws -> Double {
            try await numbers(
                "const b = get('board'); return [parseFloat(b.style.width) / b.viewBox.baseVal.width]"
            )[0]
        }
    }

    extension Raster {
        /// What the app draws of a board in the middle of a window, as a page does.
        @MainActor
        static func fitted(_ board: Board, like other: Raster, dark: Bool) throws -> Raster {
            try fitted(board, [:], like: other, dark: dark)
        }

        @MainActor
        static func fitted(_ board: Board, _ images: Artwork, like other: Raster, dark: Bool) throws -> Raster {
            let area = try #require(Exporter.contentRect(board))
            let zoom = min(Double(other.width) / area.width, Double(other.height) / area.height)
            let (width, height) = (Double(other.width) / zoom, Double(other.height) / zoom)
            let shown = Rect(x: area.midX - width / 2, y: area.midY - height / 2, width: width, height: height)
            var renderer = BoardRenderer(images: images, scale: zoom, dark: dark)
            renderer.shadowUnit = CGSize(width: zoom, height: -zoom)
            return try Raster(width: other.width, height: other.height) { context in
                context.translateBy(x: 0, y: Double(other.height))
                context.scaleBy(x: zoom, y: -zoom)
                context.translateBy(x: -shown.x, y: -shown.y)
                renderer.draw(board, visible: shown, in: context)
                renderer.drawTitles(board, in: context)
            }
        }
    }
#endif
