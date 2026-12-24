#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct VaultAppTests {
        @Test func lockingAsksForAPasswordAndThenTheOwnerOpensTheBoard() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            #expect(try office.holds("salary", in: office.root))
            let cancelled = try await office.asking { await model.lock(id) }
            #expect(model.vault.request?.purpose == .encrypt && model.vault.request?.title == "Payroll")
            model.vault.cancel()
            await cancelled.value
            #expect(model.openInfo?.locked == nil && model.error == nil)

            let locking = try await office.asking { await model.lock(id) }
            await model.vault.submit("short")
            #expect(model.vault.problem?.contains("8 characters") == true && model.vault.request != nil)
            await model.vault.submit(vaultPassword)
            await locking.value
            #expect(model.vault.request == nil && model.error == nil)
            #expect(model.openInfo?.encrypted == true)
            #expect(try !office.holds("salary", in: office.root) && !office.holds("figures", in: office.root))

            // Still on screen, so it can be worked on.
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 9, y: 0, width: 80, height: 80), text: "bonus")))
            let board = model.editor?.board
            // Whatever the library happens to be showing.
            model.query = "something else"
            await model.refresh()
            await model.closeIfLocked()
            #expect(model.editor == nil && model.error == nil)
            #expect(try !office.holds("bonus", in: office.root))
            model.query = ""

            office.keys.set(refuses: true)
            await model.open(id)
            #expect(model.editor == nil && model.vault.request == nil && model.error == nil)
            office.keys.set(refuses: false)
            await model.open(id)
            #expect(model.editor?.board == board)
            let info = try #require(model.openInfo)
            #expect(await model.thumbnail(for: info) == nil)
        }

        @Test func thePasswordOpensTheBoardWhenTheDeviceHasLostItsKey() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            try await model.encryptForTest(id)
            let key = office.keys[id]
            await model.close()
            // Lost, and then one left from an earlier lock.
            for stale in [nil, Data(repeating: 7, count: 32)] {
                office.keys[id] = stale
                let opening = try await office.asking { await model.open(id) }
                #expect(model.vault.request?.purpose == .open)
                await model.vault.submit("wrong horse")
                #expect(model.vault.problem == VaultError.wrongPassword.errorDescription && model.editor == nil)
                await model.vault.submit(vaultPassword)
                await opening.value
                #expect(model.editor?.board.items.count == 2)
                #expect(office.keys[id] == key, "Face ID works again")
                await model.close()
            }
        }

        @Test func aDeviceThatCannotKeepKeysAsksForThePassword() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            office.keys.fill()
            try await model.encryptForTest(id)
            await model.close()
            let opening = try await office.asking { await model.open(id) }
            model.vault.cancel()
            await opening.value
            #expect(model.editor == nil && model.error == nil)
            let again = try await office.asking { await model.open(id) }
            await model.vault.submit(vaultPassword)
            await again.value
            #expect(model.editor?.board.id == id && model.error == nil)
        }

        @Test func damageIsExplainedRatherThanBlamedOnThePassword() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            try await model.encryptForTest(id)
            await model.close()
            let manifest = model.library.packageURL(for: id).appending(path: "manifest.json.sealed")
            try Data("cut short".utf8).write(to: manifest)
            await model.open(id)
            #expect(model.editor == nil && model.vault.request == nil)
            #expect(model.error == VaultError.damaged.errorDescription)
        }

        @Test func thePasswordCanBeChangedAndTheLockRemoved() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            try await model.encryptForTest(id)
            await model.close()
            let changing = try await office.asking { await model.changePassword(id) }
            #expect(model.vault.request?.purpose == .change)
            let old = office.keys[id]
            await model.vault.submit("battery staple")
            await changing.value
            #expect(office.keys[id] != old)
            await model.open(id)
            #expect(model.editor?.board.items.count == 2, "with the key kept on the device")
            await model.close()
            office.keys[id] = nil
            let opening = try await office.asking { await model.open(id) }
            await model.vault.submit(vaultPassword)
            #expect(model.vault.problem != nil)
            await model.vault.submit("battery staple")
            await opening.value
            #expect(model.openInfo?.id == id)

            office.keys.set(refuses: true)
            await model.removeLock(id)
            #expect(model.openInfo?.encrypted == true)
            office.keys.set(refuses: false)
            await model.removeLock(id)
            #expect(model.openInfo?.locked == nil && model.openInfo?.encrypted == nil && model.error == nil)
            #expect(office.keys[id] == nil)
            #expect(try office.holds("salary", in: office.root))
            let asked = office.keys.asked
            await model.close()
            await model.open(id)
            #expect(model.editor?.board.items.count == 2)
            #expect(office.keys.asked == asked)
        }

        @Test func aBoardLockedTheOldWayIsOfferedEncryptionOnce() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            await model.close()
            try await model.library.setLocked(id, true)
            model.authenticate = { _ in true }
            await model.open(id)
            #expect(model.editor?.board.items.count == 2)
            // Not waited for by whoever opened the board.
            _ = try await office.asking {}
            #expect(model.vault.request?.purpose == .offer)
            model.vault.cancel()
            await model.close()
            await model.open(id)
            #expect(await model.library.info(id)?.encryptionOffered == true)
            #expect(model.vault.request == nil)

            // Nobody else may give it a password.
            await model.close()
            model.authenticate = { _ in false }
            await model.lock(id)
            #expect(model.vault.request == nil)
            model.authenticate = { _ in true }
            let locking = try await office.asking { await model.lock(id) }
            await model.vault.submit(vaultPassword)
            await locking.value
            #expect(await model.library.info(id)?.encrypted == true)
            #expect(try !office.holds("salary", in: office.root))
        }
    }
#endif
