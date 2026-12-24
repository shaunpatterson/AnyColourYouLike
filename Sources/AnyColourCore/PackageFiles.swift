import CryptoKit
import Foundation

/// The files of a board package as they are at one moment. Pictures, ink and versions never change once written,
/// so it is enough to know which there are; the few files beside them are replaced when the board is saved.
struct PackageFiles: Sendable {
    /// The board's files are no longer what they were a moment ago, as when it is encrypted or deleted.
    struct Changed: Error {}

    static let folders = ["objects", "versions"]

    let package: URL
    /// Files that change, by name, with what is in them now.
    var head: [String: Data] = [:]
    /// Files that do not, as paths within the package.
    var parts: [String] = []

    /// What there is in `package`, but for links, half-written files and anything else that is not a board's.
    init(in package: URL) throws {
        self.package = package
        for name in try Self.files(in: package) {
            head[name] = try Data(contentsOf: package.appending(path: name))
        }
        for folder in Self.folders {
            let url = package.appending(path: folder)
            guard Self.type(url) == .typeDirectory else { continue }
            parts += try Self.files(in: url).map { "\(folder)/\($0)" }
        }
    }

    /// Copies everything to a new folder.
    func copy(to target: URL, progress: (Double) -> Void) throws {
        for folder in Self.folders where folder == Self.folders[0] || parts.contains(where: { $0.hasPrefix(folder) }) {
            try FileManager.default.createDirectory(
                at: target.appending(path: folder), withIntermediateDirectories: true)
        }
        for (name, data) in head {
            try DurableFile.replace(target.appending(path: name), with: data, flush: F_BARRIERFSYNC)
        }
        for (index, part) in parts.enumerated() {
            try Task.checkCancellation()
            let source = package.appending(path: part)
            do { try FileManager.default.copyItem(at: source, to: target.appending(path: part)) } catch {
                throw Self.type(source) == nil ? Changed() : error
            }
            progress(Double(index + 1) / Double(parts.count))
        }
    }

    private static func files(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { isPlain($0) && type(folder.appending(path: $0)) == .typeRegular }.sorted()
    }

    /// What is at `url` itself, rather than what a link there leads to.
    static func type(_ url: URL) -> FileAttributeType? {
        try? FileManager.default.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType
    }

    /// Letters, digits, dots and dashes: every name the app gives a file, and none that leads anywhere else.
    private static func isPlain(_ name: some StringProtocol) -> Bool {
        !name.isEmpty && name.first != "." && !name.hasSuffix(".tmp") && name.utf8.count < 200
            && name.utf8.allSatisfy { byte in
                switch byte {
                case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
                    UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "."), UInt8(ascii: "-"):
                    true
                default: false
                }
            }
    }

    /// Whether a path that was read from a file stays in the package it is meant for.
    static func isSafe(_ path: String) -> Bool {
        let steps = path.split(separator: "/", omittingEmptySubsequences: false)
        return steps.allSatisfy(isPlain) && (steps.count == 1 || steps.count == 2 && folders.contains(String(steps[0])))
    }

    /// The checksum of a file, which may be larger than fits in memory.
    static func checksum(of url: URL) throws -> String {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var hash = SHA256()
        while let part = try file.read(upToCount: 1 << 20), !part.isEmpty { hash.update(data: part) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

extension BoardStore {
    /// The board's files between one save and the next.
    func files(in package: URL, history: Bool) throws -> PackageFiles {
        var files = try PackageFiles(in: package)
        guard !history else { return files }
        let needed = Set(Self.objects(usedBy: try readManifest()).map { "objects/\($0)" })
        files.parts = files.parts.filter(needed.contains)
        return files
    }
}
