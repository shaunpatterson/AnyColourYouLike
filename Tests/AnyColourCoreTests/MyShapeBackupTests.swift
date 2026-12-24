import Foundation
import Testing

@testable import AnyColourCore

@Suite struct MyShapeBackupTests {
    private let files = FileManager.default

    @discardableResult
    private func restore(_ backup: Backup, in fixture: BackupFixture) async throws -> LibraryBackup.RestoreReport {
        try await fixture.engine.restore(backup, boards: [], withShapes: true) { _ in }
    }

    @Test func shapesComeBackInTheSameAndInAnotherLibrary() async throws {
        let (old, new) = (try BackupFixture(), try BackupFixture())
        try await old.library.shapes.add(valve().contents, named: "Gate valve")
        let shapes = try await old.library.keep("Pump", "Tank")
        let backup = try await old.backUp()
        #expect(backup.isComplete && backup.shapes == shapes)
        #expect(try await restore(backup, in: new).shapes == 3)
        #expect(await new.library.shapes.shapes == shapes)
        for shape in shapes {
            #expect(try await new.library.shapes.contents(of: shape) == old.library.shapes.contents(of: shape))
        }

        // One was deleted since, one renamed, and one is new.
        try await old.library.shapes.delete(shapes[1].id)
        try await old.library.shapes.rename(shapes[2].id, to: "Big Tank")
        try await old.library.keep("Zipper")
        #expect(try await restore(backup, in: old).shapes == 1)
        #expect(await old.library.shapeNames() == ["Big Tank", "Gate valve", "Pump", "Zipper"])
        #expect(try await restore(backup, in: old).shapes == 0, "and not twice")
        let untouched = try await old.engine.restore(backup, boards: []) { _ in }
        #expect(untouched.shapes == 0 && untouched.damaged.isEmpty)
    }

    @Test func damageIsNamedOnBothWays() async throws {
        let fixture = try BackupFixture()
        let shapes = try await fixture.library.keep("Pump", "Tank")
        let kept = fixture.base.appending(path: "Library/Shapes/\(shapes[0].file).json")
        let good = try Data(contentsOf: kept)
        try Data("spoilt".utf8).write(to: kept)
        let gap = try await fixture.backUp()
        #expect(gap.leftOut == [LeftOutBoard(title: "Pump", reason: .damaged)] && !gap.isComplete)
        #expect(gap.shapes.map(\.name) == ["Tank"])

        try good.write(to: kept)
        let whole = try await fixture.backUp()
        try Data("spoilt".utf8).write(to: whole.url.appending(path: "Shapes/\(shapes[1].file).json"))
        let empty = try BackupFixture()
        let report = try await restore(whole, in: empty)
        #expect(report.shapes == 1 && report.damaged == ["Tank"])
        #expect(await empty.library.shapeNames() == ["Pump"])
    }

    @Test func oldBackupsAreDeletedWithTheirShapesAndNothingElse() async throws {
        let fixture = try BackupFixture()
        let victim = fixture.base.appending(path: "victim.json")
        try Data("mine".utf8).write(to: victim)
        try await fixture.library.keep("Pump")
        fixture.options.keep = 1
        try await fixture.backUp()
        #expect(try await fixture.backUp().shapes.count == 1)
        #expect(try fixture.names().count == 1)

        // A folder replaced by a link, and a record that names files elsewhere.
        let linked = try #require(try await fixture.backups().first).url
        let elsewhere = fixture.base.appending(path: "Elsewhere")
        try files.moveItem(at: linked.appending(path: "Shapes"), to: elsewhere)
        try files.createSymbolicLink(at: linked.appending(path: "Shapes"), withDestinationURL: elsewhere)
        let record = linked.appending(path: "backup.json")
        let text = try #require(String(bytes: try Data(contentsOf: record), encoding: .utf8))
        let escape = #""shapes":{"\#(UUID().uuidString)":{"name":"a","file":"../../../victim"},"#
        try Data(text.replacingOccurrences(of: #""shapes":{"#, with: escape).utf8).write(to: record)
        #expect(try await fixture.backups().first?.shapes.map(\.name) == ["Pump"])
        try await fixture.backUp()
        #expect(files.fileExists(atPath: victim.path))
        #expect(try files.contentsOfDirectory(atPath: elsewhere.path).count == 1)
    }
}
