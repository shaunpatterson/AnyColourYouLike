import Foundation

/// The shapes people have made themselves. Their names are in the index of each device, and what they are made of is
/// with the pictures and files. One that was deleted anywhere is deleted everywhere, however late other copies are.
extension LibrarySync {
    /// Takes in what other devices have added, renamed and deleted. Trouble with shapes does not stop the boards.
    func mergeShapes(from others: [Other], in folder: SyncFolder) async {
        for var theirs in others.compactMap(\.index.shapes) {
            do {
                var late: Set<String> = []
                for file in await library.shapes.missing(from: theirs).sorted()
                where try await !fetchShape(file, from: folder) { late.insert(file) }
                // Without what has yet to arrive. The next sync looks for it again.
                theirs.leaveOut(late)
                try await library.shapes.join(theirs)
            } catch {
                note("My Shapes could not be brought up to date: \(error.localizedDescription)")
            }
        }
    }

    private func fetchShape(_ file: String, from folder: SyncFolder) async throws -> Bool {
        guard case .data(let data) = try await folder.read("\(Self.assets)/\(file).bin") else {
            report.waiting += 1
            return false
        }
        do { try await library.shapes.keep(data, as: file) } catch let failure as SyncFile.Failure {
            note(unreadable: failure)
            return false
        }
        return true
    }

    /// Puts what the shapes are made of in the folder. Returns the list for others to read, or `nil` if there is none.
    func sendShapes(to folder: SyncFolder, assets: Listing) async throws -> ShapeCatalog? {
        var catalog = await library.shapes.catalog
        var lost: Set<String> = []
        for file in catalog.files.sorted() {
            if let size = await library.shapes.size(of: file), Self.has(assets, "\(file).bin", of: size) { continue }
            if let data = try? await library.shapes.data(of: file) {
                try await folder.write(data, to: "\(Self.assets)/\(file).bin")
            } else {
                lost.insert(file)
            }
        }
        for shape in catalog.shapes where lost.contains(shape.file) {
            note("“\(shape.name)” in My Shapes is damaged, so it was not synced.")
        }
        catalog.leaveOut(lost)
        return catalog.entries.isEmpty ? nil : catalog
    }
}
