import Foundation

/// Why there is no new copy of the library in a folder. Remembered, so that it is still said after a relaunch.
public enum CopyTrouble: Codable, Equatable, Sendable {
    case unplugged, offline, full, notAllowed, missing, unreliable
    /// Boards that could not be read were left out.
    case damaged(Int)
    case other(String)

    public init(_ error: any Error, in place: FolderPlace) {
        switch error as? SyncError == .folderUnavailable ? .unavailable : WriteError(error) {
        case .full: self = .full
        case .notAllowed: self = .notAllowed
        case .offline: self = .offline
        case .unreliable: self = .unreliable
        case .other(let words): self = .other(words)
        case .unavailable:
            self =
                switch place {
                case .drive: .unplugged
                case .server: .offline
                case .device, .service, .unknown: .missing
                }
        }
    }

    /// Ends a sentence such as "No backup for 9 days: …".
    public var cause: String {
        switch self {
        case .unplugged: "the drive is not connected"
        case .offline: "the folder cannot be reached over the network"
        case .full: "there is no space left"
        case .notAllowed: "the folder may no longer be used"
        case .missing: "the folder cannot be opened"
        case .unreliable: "the copy could not be read back"
        case .damaged(1): "1 board is damaged"
        case .damaged(let boards): "\(boards) boards are damaged"
        case .other: "something went wrong"
        }
    }

    public var advice: String {
        switch self {
        case .unplugged: "Connect the drive, then try again."
        case .offline: "Check the network connection, then try again."
        case .full: "Make room there, or choose another folder."
        case .notAllowed: "Choose the folder again to allow it, or choose another."
        case .missing: "It may have been moved, renamed or deleted. Choose it again, or choose another."
        case .unreliable: "The disk may be failing. Choose another folder."
        case .damaged: "Every other board was copied, but the backup does not count as a whole one."
        case .other(let words): words
        }
    }
}
