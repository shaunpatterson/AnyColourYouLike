#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    private extension BoardStore {
        /// Keeps the store busy, as reading a long video does.
        func wait(for signal: DispatchSemaphore) { signal.wait() }
    }

    /// Going to another app, or closing a board, in the middle of something.
    @MainActor
    struct VaultLeavingTests {
        private func isShut(_ office: Office) async -> Bool {
            await office.model.library.key(of: office.id) == nil && office.model.editor == nil
        }

        @Test func aPasswordCannotBeChangedByWhoeverPicksUpTheDeviceNext() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            try await model.encryptForTest(id)
            await model.close()
            let changing = try await office.asking { await model.changePassword(id) }
            await model.closeIfLocked()
            #expect(model.vault.request == nil)
            model.vault.cancel()
            await changing.value
            #expect(await isShut(office))
        }

        @Test func theOfferToEncryptGoesWhenTheAppIsLeft() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            await model.close()
            try await model.library.setLocked(id, true)
            model.authenticate = { _ in true }
            await model.open(id)
            _ = try await office.asking {}
            await model.closeIfLocked()
            #expect(model.vault.request == nil && model.editor == nil)
            await model.vault.submit("somebody else's")
            #expect(await model.library.info(id)?.encrypted == nil)
        }

        @Test func aBoardBeingOpenedDoesNotAppearOnceTheAppIsLeft() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            try await model.encryptForTest(id)
            await model.close()
            office.keys[id] = nil
            let opening = try await office.asking { await model.open(id) }
            // At once, up to where it waits for the encryption: it could be done before anybody looks.
            let submitting = Task.immediate { await model.vault.submit(vaultPassword) }
            #expect(model.vault.isWorking)
            await model.closeIfLocked()
            await submitting.value
            await opening.value
            #expect(await isShut(office))
        }

        @Test func anImportedBoardStaysShutOnceTheAppIsLeft() async throws {
            let (office, other) = (try await Office(), try await Office())
            try await office.model.encryptForTest(office.id)
            let sent = try #require(await office.model.copyForSharing())
            let model = other.model
            await model.close()
            let importing = try await other.asking { await model.importBoard(from: sent) }
            // At once, up to where it waits for the encryption: it could be done before anybody looks.
            let submitting = Task.immediate { await model.vault.submit(vaultPassword) }
            #expect(model.vault.isWorking)
            await model.closeIfLocked()
            await submitting.value
            await importing.value
            #expect(model.editor == nil && model.error == nil && model.boards.count == 2)
            let made = try #require(model.boards.first { $0.encrypted == true })
            #expect(await model.library.key(of: made.id) == nil)
            await model.open(made.id)
            #expect(model.editor?.board.items.count == 2)
        }

        @Test func aPreviewStillBeingReadIsNotWrittenOnceTheBoardIsClosed() async throws {
            let office = try await Office()
            let model = office.model
            try await model.encryptForTest(office.id)
            let card = try #require(
                model.editor?.board.items.lazy.compactMap { item -> FileCard? in
                    if case .file(let card) = item.content { card } else { nil }
                }.first)
            let store = await model.library.store(for: office.id)
            let signal = DispatchSemaphore(value: 0)
            let busy = Task.detached { await store.wait(for: signal) }
            let reading = Task.immediate { await model.previewURL(for: card) }
            let closing = Task { await model.close() }
            try await eventually("the board is closed") { model.editor == nil }
            signal.signal()
            await busy.value
            await closing.value
            #expect(await reading.value == nil && model.error == nil)
            let left = FileManager.default.enumerator(atPath: model.scratch.folder.path)?.allObjects ?? []
            #expect(!left.contains { "\($0)".hasSuffix("figures.dat") })
        }

        @Test func aCopyThatWasNotSentGoesWhenTheBoardIsLocked() async throws {
            let office = try await Office()
            let model = office.model
            let first = try #require(await model.copyForSharing())
            #expect(try office.holds("salary", in: first))
            try await model.encryptForTest(office.id)
            #expect(!FileManager.default.fileExists(atPath: first.path))
            #expect(try !office.holds("salary", in: model.scratch.folder))
        }
    }
#endif
