import Foundation

private let clock = ContinuousClock()

private func milliseconds(_ duration: Duration) -> Double { duration / .milliseconds(1) }

@MainActor
func seconds(_ body: () async throws -> Void) async rethrows -> Double {
    let start = clock.now
    try await body()
    return milliseconds(clock.now - start) / 1_000
}

/// The usual time of each step since this was last emptied, in milliseconds.
@MainActor var medians: [String: Double] = [:]

/// Repeats a step and reports how long it took, in milliseconds.
@MainActor
func measure(_ name: String, atMost limit: Int, _ step: (Int) async throws -> Void) async rethrows {
    let patience = Duration.seconds(4)
    var times: [Double] = []
    let start = clock.now
    // The first few steps of a drag pay for things the rest reuse, and are what people feel as a hitch.
    while times.count < limit, times.isEmpty || clock.now - start < patience {
        let before = clock.now
        try await step(times.count)
        times.append(milliseconds(clock.now - before))
    }
    let sorted = times.sorted()
    medians[name] = sorted[sorted.count / 2]
    let label = name.padding(toLength: 34, withPad: " ", startingAt: 0)
    print(
        "  " + label
            + String(
                format: "median %9.2f   95%% %9.2f   first %9.2f   (%d)", sorted[sorted.count / 2],
                sorted[min(sorted.count - 1, sorted.count * 95 / 100)], times[0], times.count))
}

func footprintMB() -> Double {
    var info = task_vm_info_data_t()
    var size = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { words in
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), words, &size)
        }
    }
    return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : .nan
}
