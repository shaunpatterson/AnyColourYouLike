import Foundation

/// Where a folder is, as far as the system lets on.
public enum FolderPlace: String, Codable, Sendable {
    /// On this device, so what happens to the device happens to the folder.
    case device
    case drive, server
    /// A copy that a service such as iCloud Drive keeps in step. When it does cannot be seen.
    case service
    case unknown

    public init(of url: URL) {
        let keys: Set<URLResourceKey> = [.volumeIsLocalKey, .volumeIsInternalKey, .isUbiquitousItemKey]
        let values = try? url.resourceValues(forKeys: keys)
        self.init(
            path: url.resolvingSymlinksInPath().path, isSynced: values?.isUbiquitousItem ?? false,
            isLocal: values?.volumeIsLocal, isInternal: values?.volumeIsInternal)
    }

    init(path: String, isSynced: Bool, isLocal: Bool?, isInternal: Bool?) {
        func passes(_ folder: String) -> Bool { path.contains("/\(folder)/") }
        self =
            if isSynced || passes("Mobile Documents") || passes("CloudStorage") {
                .service
            } else if isLocal == false || passes("com.apple.filesystems.smbclientd") {
                .server
            } else if isInternal == false || passes("LiveFiles") {
                .drive
            } else if isInternal == nil || passes("File Provider Storage") {
                // On an iPad, both On My iPad and other apps' services are kept there.
                .unknown
            } else {
                .device
            }
    }
}
