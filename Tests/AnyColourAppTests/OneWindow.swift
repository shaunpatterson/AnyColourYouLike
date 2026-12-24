#if canImport(AppKit)
    import Testing

    /// Lets tests with a window take turns, whichever suites they are in. There is one keyboard, and a window that
    /// opens takes it from the one being typed into.
    struct OneWindow: TestTrait, SuiteTrait, TestScoping {
        /// For each test, not once for the suite.
        var isRecursive: Bool { true }

        func scopeProvider(for _: Test, testCase: Test.Case?) -> Self? { testCase == nil ? nil : self }

        func provideScope(
            for _: Test, testCase _: Test.Case?, performing test: @Sendable () async throws -> Void
        ) async throws {
            await Turns.shared.take()
            do { try await test() } catch {
                await Turns.shared.pass()
                throw error
            }
            await Turns.shared.pass()
        }
    }

    extension Trait where Self == OneWindow {
        /// One at a time with all others that have a window.
        static var oneWindow: Self { Self() }
    }

    private actor Turns {
        static let shared = Turns()
        private var isTaken = false
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func take() async {
            guard isTaken else {
                isTaken = true
                return
            }
            await withCheckedContinuation { waiting.append($0) }
        }

        /// The turn goes straight to whoever waited longest.
        func pass() {
            if waiting.isEmpty { isTaken = false } else { waiting.removeFirst().resume() }
        }
    }
#endif
