import Foundation
import Synchronization

/// Ends this process when a case takes too long or too much memory, and says where it was when that happened or when
/// it crashed.
enum Guard {
    /// Processor time, as the machine may be busy with other things.
    private static let secondsLimit = 5.0
    /// For a case that waits for something that never comes.
    private static let patience = 60.0
    /// In megabytes, for one case. The largest picture that is ever exported takes up to 1,200 to draw.
    static let memoryLimit = 2_000.0
    private static let tick = 0.05

    private struct Start {
        var processor: Double
        var clock: Double
        var memory: Double
    }

    private static let current = Mutex<Start?>(nil)

    /// Straight to the file, as whatever is in a buffer is lost in a crash.
    static func say(_ line: String) {
        let bytes = Array("\(line)\n".utf8)
        _ = write(STDOUT_FILENO, bytes, bytes.count)
    }

    static func caseBegins() {
        let start = Start(processor: processorTime, clock: now, memory: footprint)
        current.withLock { $0 = start }
    }

    static func caseEnds() { current.withLock { $0 = nil } }

    static func start() {
        // Lists drawn from sets and dictionaries come out the same every time only with this set.
        if getenv("SWIFT_DETERMINISTIC_HASHING") == nil {
            setenv("SWIFT_DETERMINISTIC_HASHING", "1", 1)
            var words = CommandLine.arguments.map { strdup($0) } + [nil]
            execv(Bundle.main.executablePath ?? CommandLine.arguments[0], &words)
        }
        let size = 1 << 17
        var stack = stack_t(ss_sp: malloc(size), ss_size: size, ss_flags: 0)
        // A stack that has overflowed has no room to say so.
        sigaltstack(&stack, nil)
        for name in [SIGTRAP, SIGILL, SIGSEGV, SIGBUS, SIGABRT, SIGFPE, SIGUSR1] {
            var action = sigaction()
            action.__sigaction_u.__sa_handler = { signal in
                var frames = [UnsafeMutableRawPointer?](repeating: nil, count: 60)
                let count = backtrace(&frames, 60)
                backtrace_symbols_fd(&frames, count, STDOUT_FILENO)
                _exit(signal == SIGUSR1 ? EX_TEMPFAIL : EX_SOFTWARE)
            }
            action.sa_flags = SA_ONSTACK
            sigaction(name, &action, nil)
        }
        // Only a name for the thread, which lives as long as the process.
        nonisolated(unsafe) let main = pthread_self()
        Thread.detachNewThread {
            while true {
                Thread.sleep(forTimeInterval: tick)
                if let complaint {
                    say("# \(complaint)")
                    pthread_kill(main, SIGUSR1)
                    Thread.sleep(forTimeInterval: 1)
                    _exit(EX_TEMPFAIL)
                }
            }
        }
    }

    private static var complaint: String? {
        guard let start = current.withLock({ $0 }) else { return nil }
        if processorTime - start.processor > secondsLimit { return "hang: more than \(Int(secondsLimit)) seconds" }
        if now - start.clock > patience { return "hang: waits for something that does not come" }
        return footprint - start.memory > memoryLimit ? "memory: more than \(Int(memoryLimit)) MB" : nil
    }

    private static var now: Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

    private static var processorTime: Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ time: timeval) -> Double { Double(time.tv_sec) + Double(time.tv_usec) / 1e6 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }

    /// In megabytes.
    static var footprint: Double {
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
            }
        }
        return result == 0 ? Double(usage.ri_phys_footprint) / 1_048_576 : 0
    }
}
