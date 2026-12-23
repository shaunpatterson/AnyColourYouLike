import Testing

func waits() async throws {
    // ruleid: acyl-test-no-sleep
    try await Task.sleep(for: .seconds(1))
}
