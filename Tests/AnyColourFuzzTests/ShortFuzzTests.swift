import AnyColourFuzzing
import Testing

/// The first few cases of every target, the same each time. `make fuzz` runs new ones for as long as wanted.
@MainActor
@Suite struct ShortFuzzTests {
    @Test(arguments: FuzzTarget.all.map(\.name))
    func madeUpInputBreaksNothing(name: String) async throws {
        let target = try #require(FuzzTarget.named(name))
        for seed in 0..<UInt64(target.shortRun) {
            do { try await target(Choices(seed: seed)) } catch {
                Issue.record("\(error). To see it again: make fuzz TARGET=\(name) SEED=\(seed)")
            }
        }
    }
}
