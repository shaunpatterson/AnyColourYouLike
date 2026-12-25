#if os(macOS)
    import Foundation
    import Testing

    /// A real disk with very little room.
    struct SmallDisk {
        let url: URL
        private static let fillers = 20

        var temporaryFiles: [String] {
            get throws { try FileManager.default.contentsOfDirectory(atPath: url.path).filter { $0.hasSuffix(".tmp") } }
        }

        init(_ kind: String, in folder: URL) throws {
            url = folder.appending(path: "Disk")
            let image = folder.appending(path: "disk.dmg").path
            try Self.run(["create", "-size", "4m", "-fs", kind, "-volname", "Small", "-quiet", image])
            try Self.run(["attach", image, "-mountpoint", url.path, "-nobrowse", "-quiet"])
        }

        private func filler(_ number: Int) -> URL { url.appending(path: "filler \(number)") }

        func eject() { try? Self.run(["detach", url.path, "-force", "-quiet"]) }

        /// Leaves no room for even a small file. Some disks keep a little back from each file that grows.
        func fill() {
            for number in 0..<Self.fillers {
                let file = Darwin.open(filler(number).path, O_WRONLY | O_CREAT, 0o644)
                guard file >= 0 else { return }
                defer { close(file) }
                for size in [1 << 16, 1 << 12, 512] {
                    let block = [UInt8](repeating: 1, count: size)
                    while write(file, block, size) == size {}
                }
                fsync(file)
            }
        }

        func empty() {
            for number in 0..<Self.fillers { try? FileManager.default.removeItem(at: filler(number)) }
        }

        private static func run(_ arguments: [String]) throws {
            let process = Process()
            process.executableURL = URL(filePath: "/usr/bin/hdiutil")
            process.arguments = arguments
            try process.run()
            process.waitUntilExit()
            try #require(process.terminationStatus == 0)
        }
    }
#endif
