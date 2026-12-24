#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// What people are told when a board may be less safe than they think.
    @MainActor
    struct VaultWarningTests {
        private func lock(_ office: Office) async throws {
            let locking = try await office.asking { await office.model.lock(office.id) }
            await office.model.vault.submit(vaultPassword)
            await locking.value
            #expect(office.model.openInfo?.encrypted == true)
        }

        private func folder(of office: Office) throws -> URL {
            let folder = office.root.appending(path: "Shared")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder
        }

        @Test func aCopyThatAnotherDeviceStillHasInTheSyncFolder() async throws {
            let office = try await Office()
            let folder = try folder(of: office)
            await office.model.syncing.choose(folder)
            let mac = try AppModel(root: office.root.appending(path: "mac"))
            await mac.syncing.choose(folder)
            try await lock(office)
            #expect(try office.holds("figures", in: folder))
            #expect(office.model.error?.contains("sync folder") == true)

            await mac.syncing.syncNow()
            await office.model.syncing.syncNow()
            #expect(try !office.holds("figures", in: folder))
            #expect(office.model.syncing.exposed.isEmpty)
        }

        @Test func aFolderThatCannotAllBeRead() async throws {
            let office = try await Office()
            let folder = try folder(of: office)
            await office.model.syncing.choose(folder)
            let other = folder.appending(path: "AnyColourSync/devices/\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
            try Data("damaged".utf8).write(to: other.appending(path: "index"))
            try await lock(office)
            #expect(office.model.error?.contains("sync folder") == true)
        }

        @Test func aFolderNoLongerSynced() async throws {
            let office = try await Office()
            let folder = try folder(of: office)
            await office.model.syncing.choose(folder)
            office.model.syncing.stop()
            try await lock(office)
            #expect(try office.holds("figures", in: folder))
            #expect(office.model.error?.contains("Sync is off") == true)
        }

        @Test func anEncryptedBoardThatHasBecomeReadable() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            await model.flush()
            let package = model.library.packageURL(for: id)
            let readable = office.root.appending(path: "before")
            try FileManager.default.copyItem(at: package, to: readable)
            try await model.encryptForTest(id)
            await model.close()
            #expect(try AppModel(root: office.root).error == nil)

            try FileManager.default.removeItem(at: package)
            try FileManager.default.moveItem(at: readable, to: package)
            let next = try AppModel(root: office.root)
            #expect(next.error?.contains("Payroll") == true)
            let info = try #require(await next.library.info(id))
            #expect(info.locked == true && info.encrypted == nil && info.encryptionOffered == nil)
            #expect(try AppModel(root: office.root).error == nil, "said once")
        }
    }
#endif
