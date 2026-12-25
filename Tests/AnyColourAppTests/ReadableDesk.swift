#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import PDFKit
    import Testing

    @testable import AnyColourUI

    /// An app that keeps readable copies in a folder.
    @MainActor
    final class ReadableDesk {
        let base = FileManager.default.temporaryDirectory.appending(path: "readable-\(UUID().uuidString)")
        private(set) var model: AppModel
        var readable: ReadableSession { model.readable }
        var folder: URL { base.appending(path: "Vault") }
        /// Everything in the folder, hidden files too.
        var names: [String] { get throws { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() } }

        init() throws {
            model = try AppModel(root: base.appending(path: "App"))
            model.readable.pace = ReadablePace(settling: .zero, quiet: .zero)
            _ = model.useMemoryKeys()
            model.authenticate = { _ in true }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        deinit {
            chmod(base.appending(path: "Vault").path, 0o755)
            try? FileManager.default.removeItem(at: base)
        }

        func relaunch() throws {
            model = try AppModel(root: base.appending(path: "App"))
            model.readable.pace = ReadablePace(settling: .zero, quiet: .zero)
        }

        /// Makes a board with one note, and closes it.
        @discardableResult
        func board(_ title: String) async throws -> UUID { try await board(title, saying: "hello") }

        @discardableResult
        func board(_ title: String, saying text: String) async throws -> UUID {
            await model.newBoard()
            let id = try #require(model.openID)
            model.editor?.rename(title)
            write(text)
            await close()
            return id
        }

        func write(_ text: String) {
            let place = Double(model.editor?.board.items.count ?? 0) * 200
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: place, y: 0, width: 160, height: 160), text: text)))
        }

        func change(_ id: UUID, adding text: String) async {
            await model.open(id)
            write(text)
            await close()
        }

        func close() async {
            await model.close()
            await settle()
        }

        /// Waits for the copies that are on their way.
        func settle() async { await readable.scheduled?.value }

        func leave() async {
            readable.note(isAway: true)
            await model.flush()
            await readable.leave()
        }

        func url(_ name: String) -> URL { folder.appending(path: name) }
        func data(_ name: String) throws -> Data { try Data(contentsOf: url(name)) }

        /// What a file says, whatever its format.
        func words(_ name: String) throws -> String {
            let data = try data(name)
            if name.hasSuffix(".pdf") { return try #require(PDFDocument(data: data)?.string) }
            return try #require(String(data: data, encoding: .utf8))
        }
    }
#endif
