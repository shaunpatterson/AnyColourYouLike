import Foundation

/// What the app notes about a folder outside of it. It is only true on this device: an iPad set up from this one's own
/// backup is another library, and must not take this one's files there for its own.
package enum DeviceFile {
    package static func write(_ value: some Encodable, to file: URL) throws {
        var directory = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        try DurableFile.replace(file, with: JSONEncoder().encode(value), flush: F_BARRIERFSYNC)
    }
}
