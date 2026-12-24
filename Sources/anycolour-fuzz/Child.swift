import Foundation

/// How a case went wrong.
struct Failure: Sendable {
    /// The number the worker called the case by.
    var name: UInt64
    /// What it said, down to the place it crashed at.
    var complaint: String

    /// The same for two cases that probably have one cause.
    var signature: String { Self.signature(of: complaint) }

    static func signature(of complaint: String) -> String {
        complaint.replacing(/“[^”]*”/, with: "").replacing(/-?[0-9]+(\.[0-9]+)?(e[-+]?[0-9]+)?/, with: "#")
            .prefix { $0 != ":" }.prefix(160).description
    }
}

/// One process that runs cases.
struct Child: Sendable {
    /// What a process did before it ended.
    struct Outcome: Sendable {
        var finished = 0
        var failures: [Failure] = []
        /// The case that ended the process early.
        var fatal: Failure?
        /// Lines that are nothing but a number.
        var numbers: [Int] = []
        /// Which of the numbers belong to a part that could be left out.
        var parts: [Range<Int>] = []
        var seconds = 0.0
        /// What a shrinker last tried, and the last case that still failed.
        var tried: [Int] = []
        var best: [Int]?
    }

    /// Without a word for this long, the process is stuck in a way it cannot notice itself.
    private static let patience = Duration.seconds(120)

    static func run(_ arguments: [String]) async throws -> Outcome {
        let process = Process()
        process.executableURL = Bundle.main.executableURL
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging(
            ["SWIFT_DETERMINISTIC_HASHING": "1"]) { $1 }
        let pipe = Pipe()
        (process.standardOutput, process.standardError) = (pipe, pipe)
        // Not `waitUntilExit`, which waits for ever on a thread that has no run loop of its own.
        let (ended, ending) = AsyncStream<Void>.makeStream()
        process.terminationHandler = { _ in ending.finish() }
        let start = ContinuousClock.now
        try process.run()
        let id = process.processIdentifier
        var listener = Listener()
        var killer = Self.killer(of: id)
        for await line in Self.lines(from: pipe) {
            killer.cancel()
            killer = Self.killer(of: id)
            listener.hear(line)
        }
        killer.cancel()
        for await _ in ended {}
        var outcome = listener.outcome
        outcome.seconds = (ContinuousClock.now - start) / .seconds(1)
        if let running = listener.running {
            outcome.finished += 1
            outcome.fatal = Failure(name: running, complaint: Self.complaint(listener.last, process))
        }
        return outcome
    }

    /// Read on a thread of its own: `FileHandle.bytes` reads one file at a time, and has others wait for it.
    private static func lines(from pipe: Pipe) -> AsyncStream<String> {
        let (stream, continuation) = AsyncStream<String>.makeStream()
        Thread.detachNewThread {
            var rest = Data()
            while case let more = pipe.fileHandleForReading.availableData, !more.isEmpty {
                rest += more
                while let end = rest.firstIndex(of: UInt8(ascii: "\n")) {
                    continuation.yield(String(bytes: rest[..<end], encoding: .utf8) ?? "")
                    rest = Data(rest[(end + 1)...])
                }
            }
            continuation.finish()
        }
        return stream
    }

    private static func killer(of process: Int32) -> Task<Void, Never> {
        Task {
            try? await Task.sleep(for: patience)
            if !Task.isCancelled { kill(process, SIGKILL) }
        }
    }

    /// The reason, and the innermost function of this app that was running.
    private static func complaint(_ lines: [String], _ process: Process) -> String {
        let reason =
            lines.first { $0.hasPrefix("# ") }.map { String($0.dropFirst(2)) }
            ?? lines.first { $0.contains("Fatal error") }.map {
                "crash, \($0.split(separator: "Fatal error: ").last ?? "")"
            }
            ?? "crash with \(process.terminationStatus)"
        // `4   program   0x00000001000 symbol + 12`
        let symbols = lines.compactMap { line -> String? in
            let words = line.split(separator: " ")
            return words.count > 3 && words[2].hasPrefix("0x") ? String(words[3]) : nil
        }
        let place = symbols.first {
            $0.contains("AnyColourCore") || $0.contains("AnyColourCanvas") || $0.contains("AnyColourUI")
        }
        return "\(reason.prefix { $0 != ":" }) in \(place ?? symbols.dropFirst(3).first ?? "?"): \(reason)"
    }
}

/// Makes sense of what a worker says; see `Worker` and `Shrinker`.
private struct Listener {
    var outcome = Child.Outcome()
    /// The case that has begun but not ended.
    var running: UInt64?
    /// What was said since, that is not for us.
    var last: [String] = []
    private var open: [Int] = []

    mutating func hear(_ line: String) {
        let words = line.split(separator: " ", maxSplits: 2)
        let numbers = line.split(separator: " ").compactMap { Int($0) }
        switch words.first {
        case "?": (running, last, outcome.tried) = (0, [], numbers)
        case "*": outcome.best = numbers
        case ">": (running, last) = (UInt64(words.last ?? ""), [])
        case "=": (running, outcome.finished) = (nil, outcome.finished + 1)
        case "!":
            guard let name = running else { return }
            outcome.failures.append(Failure(name: name, complaint: words.last.map(String.init) ?? ""))
            (running, outcome.finished) = (nil, outcome.finished + 1)
        case "(", ")": bound(numbers.first ?? 0, isEnd: words.first == ")")
        default: if let number = Int(line) { outcome.numbers.append(number) } else { last.append(line) }
        }
    }

    private mutating func bound(_ at: Int, isEnd: Bool) {
        if !isEnd {
            open.append(at)
        } else if let start = open.popLast() {
            outcome.parts.append(start..<max(start, at))
        }
    }
}
