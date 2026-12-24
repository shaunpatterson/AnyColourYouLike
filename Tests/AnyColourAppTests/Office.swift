#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// An app with a keychain in memory and one board, holding a note and a picture.
    @MainActor
    final class Office {
        let root = temporaryRoot()
        let model: AppModel
        let keys: MemoryKeys
        let id: UUID

        init() async throws {
            model = try AppModel(root: root)
            keys = model.useMemoryKeys()
            await model.newBoard()
            id = try #require(model.editor?.board.id)
            model.editor?.rename("Payroll")
            let frame = Rect(x: 0, y: 0, width: 80, height: 80)
            model.editor?.insert(.sticky(Sticky(frame: frame, text: "salary")))
            await model.attachFile(Data("figures".utf8), named: "figures.dat")
            await model.flush()
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        /// Does something that asks for a password, and waits for the sheet.
        func asking(_ work: @escaping @MainActor () async -> Void) async throws -> Task<Void, Never> {
            let task = Task { await work() }
            let deadline = ContinuousClock.now + .seconds(5)
            while model.vault.request == nil {
                try #require(ContinuousClock.now < deadline, "nothing asked for a password")
                await Task.yield()
            }
            return task
        }

        func holds(_ text: String, in folder: URL) throws -> Bool {
            let names = FileManager.default.enumerator(atPath: folder.path)
            for case let name as String in try #require(names) {
                let data = try? Data(contentsOf: folder.appending(path: name))
                if data?.contains(Data(text.utf8)) == true { return true }
            }
            return false
        }
    }
#endif
