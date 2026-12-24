import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

@MainActor
struct StartHereTests {
    private func launched(_ root: URL, _ defaults: UserDefaults) throws -> AppModel {
        let model = try AppModel(root: root)
        model.noteLaunch(in: defaults)
        return model
    }

    @Test func somebodyNewStartsWithFewToolsAndKeepsThemUntilTheyChoose() async throws {
        let name = "start-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let root = temporaryRoot()
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: root)
        }
        let first = try launched(root, defaults)
        #expect(!defaults.bool(forKey: ToolSettings.showsAllKey))
        await first.newBoard()
        await first.close()
        _ = try launched(root, defaults)
        #expect(!defaults.bool(forKey: ToolSettings.showsAllKey), "tools do not appear by themselves")
        defaults.removeObject(forKey: ToolSettings.showsAllKey)
        _ = try launched(root, defaults)
        #expect(defaults.bool(forKey: ToolSettings.showsAllKey), "whoever had boards before keeps every tool")
    }

    @Test func startHereMakesABoardThatIsThereNextTime() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.startHere()
        #expect(model.controller?.isStarting == true && model.boards.map(\.title) == ["Start Here"])
        #expect(model.editor?.canUndo == false, "undo must not take the tasks away")
        await model.close()
        let again = try AppModel(root: root)
        await again.refresh()
        await again.open(try #require(again.boards.first?.id))
        #expect(again.editor?.board.items.count == 4)
        await again.close()
    }
}
