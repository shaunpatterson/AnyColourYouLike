import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

struct LibraryExportTests: Sendable {
    private var files: FileManager { .default }

    /// A library with a board in every kind of place.
    private func library(in folder: ExportFolder) async throws -> Library {
        let library = try Library(root: folder.file("Library"))
        let work = try await library.createFolder(name: "Work")
        for (title, place) in [("Plan", nil), ("Plan", nil), ("a/b: c?", work.id)] as [(String, UUID?)] {
            var board = try await library.create(title: title, folder: place)
            board.items = [box(0, 0, .red, title), ink(scrawl(0, 100))]
            try await library.save(board)
            try await library.snapshot(board.id, label: "old")
        }
        try files.createDirectory(at: folder.file("Chosen"), withIntermediateDirectories: false)
        return library
    }

    private func export(
        _ library: Library, to folder: ExportFolder, progress: @escaping ProgressReport = { _ in }
    ) async throws -> LibraryExport.Report {
        try await LibraryExport(library) { board, _ in BoardExport(board) }.run(
            into: folder.file("Chosen"), progress: progress)
    }

    @Test func everyBoardBecomesAPDFAndAPackageInTheLibrarysFolders() async throws {
        let folder = try ExportFolder()
        let library = try await library(in: folder)
        _ = try await library.create(title: "Empty")
        let gone = try await library.create(title: "Deleted").id
        try await library.delete(gone)
        let secret = try await library.create(title: "Diary").id
        try await library.setLocked(secret, true)
        let broken = try await library.create(title: "Broken").id
        try Data("{".utf8).write(to: library.packageURL(for: broken).appending(path: "manifest.json"))

        let report = try await export(library, to: folder)
        #expect(report.exported == 4 && report.notes.isEmpty)
        #expect(Set(report.leftOut.map { "\($0.title) \($0.reason)" }) == ["Diary locked", "Broken damaged"])
        let made = try files.subpathsOfDirectory(atPath: report.folder.path)
            .filter { !$0.contains(".anycolour/") && $0.contains(".") }.sorted()
        #expect(
            made == [
                "Empty.anycolour", "Plan 2.anycolour", "Plan 2.pdf", "Plan.anycolour", "Plan.pdf",
                "Work/a-b- c-.anycolour", "Work/a-b- c-.pdf",
            ])
        // The package opens as the same board, and does not carry what was erased from it.
        let package = report.folder.appending(path: "Work/a-b- c-.anycolour")
        let copy = try await library.importPackage(at: package, folder: nil)
        #expect(copy.title == "a/b: c?" && copy.items.count == 2)
        #expect(!files.fileExists(atPath: package.appending(path: "versions").path))
        #expect(CGPDFDocument(report.folder.appending(path: "Plan.pdf") as CFURL)?.numberOfPages == 1)

        // Another export goes beside the first, not over it.
        #expect(try await export(library, to: folder).folder != report.folder)
    }

    @Test func cancellingLeavesOnlyWholeFiles() async throws {
        let folder = try ExportFolder()
        let library = try await library(in: folder)
        await #expect(throws: CancellationError.self) {
            // In a task of its own, as a test that cancels itself counts for nothing.
            _ = try await Task {
                try await export(library, to: folder) { fraction in
                    if fraction > 0.5 { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }.value
        }
        let made = try #require(try files.contentsOfDirectory(atPath: folder.file("Chosen").path).first)
        let top = folder.file("Chosen/\(made)")
        let names = try files.subpathsOfDirectory(atPath: top.path)
        #expect(!names.contains { $0.hasSuffix(".tmp") })
        #expect(names.contains("Work/a-b- c-.pdf") && !names.contains("Plan 2.pdf"))
        for name in names where name.hasSuffix(".anycolour") {
            #expect(try await BoardStore(url: top.appending(path: name)).load().items.count == 2)
        }
        for name in names where name.hasSuffix(".pdf") {
            #expect(CGPDFDocument(top.appending(path: name) as CFURL)?.numberOfPages == 1)
        }
    }

    @Test func aFolderThatCannotBeWrittenToIsReported() async throws {
        let folder = try ExportFolder()
        let library = try await library(in: folder)
        chmod(folder.file("Chosen").path, 0o555)
        await #expect(throws: WriteError.notAllowed) { _ = try await export(library, to: folder) }
        try files.removeItem(at: folder.file("Chosen"))
        await #expect(throws: WriteError.unavailable) { _ = try await export(library, to: folder) }
    }
}
