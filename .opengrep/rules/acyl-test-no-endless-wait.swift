import Testing

@MainActor
func waits(_ session: Session) async throws {
    // ruleid: acyl-test-no-endless-wait
    while !session.isWorking { await Task.yield() }
    // ok: acyl-test-no-endless-wait
    while !session.isWorking, ContinuousClock.now < deadline { try await step() }
    // ok: acyl-test-no-endless-wait
    try await eventually("it is done") { session.isDone }
}
