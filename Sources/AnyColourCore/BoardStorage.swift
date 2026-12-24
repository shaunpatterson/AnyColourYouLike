import Foundation

/// What the files of a board are for.
public enum StoragePart: CaseIterable, Sendable {
    case video, sound, pictures, pdfs, files
    /// Ink, and everything that is stored with the list of what is on the board, such as words and shapes.
    case drawing
    /// Earlier versions, what only they still use, and what was undone since the board was opened.
    case versions
}

/// A picture, video or other file that is on a board.
public struct StoredFile: Identifiable, Sendable {
    public let asset: String
    public let part: StoragePart
    public let bytes: Int
    /// What shows it, back to front.
    public let items: [Item]
    /// Whether a cover lies over any of these.
    public let isCovered: Bool
    /// Where it is in the package.
    let location: String

    public var id: String { asset }

    /// Every way it is shown, or `nil` if it is not only there as a picture.
    public var pictures: [Picture]? {
        let shown = items.compactMap { item -> Picture? in
            if case .picture(let picture) = item.content, picture.page == nil { picture } else { nil }
        }
        return shown.count == items.count ? shown : nil
    }

    /// What the file is called on the board; a picture has no name.
    public var names: [String] {
        items.compactMap { item in if case .file(let card) = item.content { card.name } else { nil } }
    }
}

/// What takes the space on a board.
public struct BoardStorage: Sendable {
    /// Every file in the package counts towards one of them.
    public private(set) var parts: [StoragePart: Int] = [:]
    /// What is on the board, largest first. A file that is there twice is counted once.
    public private(set) var files: [StoredFile] = []

    public var total: Int { parts.values.reduce(0, +) }

    mutating func add(_ bytes: Int, to part: StoragePart) {
        if bytes > 0 { parts[part, default: 0] += bytes }
    }

    mutating func add(_ file: StoredFile) {
        add(file.bytes, to: file.part)
        files.append(file)
    }

    mutating func sort() { files.sort { ($0.bytes, $0.asset) > ($1.bytes, $1.asset) } }
}

/// An earlier version of a board, and what it needs.
struct KeptVersion: Sendable {
    let path: String
    let date: Date
    let label: String?
    let bytes: Int
    /// Where the files it needs are; `nil` when it cannot be read.
    let needs: Set<String>?
}

/// What could be saved on a board, without having to try it.
public struct StorageSurvey: Sendable {
    public let storage: BoardStorage
    /// Bytes in each file, by where it is in the package.
    let sizes: [String: Int]
    /// Where the files are that the board needs as it is now.
    let used: Set<String>
    let versions: [KeptVersion]

    /// The versions that would go, by the names people gave them; `nil` for one without.
    public func versions(before cutoff: Date) -> [String?] { versions.filter { $0.date < cutoff }.map(\.label) }

    /// How many versions would stay that need any of these files, or cannot say what they need.
    public func holders(of assets: Set<String>, removingBefore cutoff: Date?) -> Int {
        let places = Set(storage.files.lazy.filter { assets.contains($0.asset) }.map(\.location))
        return staying(cutoff).count { $0.needs?.isDisjoint(with: places) != true }
    }

    /// Bytes freed by giving files their `newSizes` and removing the versions from before `cutoff`.
    ///
    /// A file that a remaining version needs stays as it is, because its smaller copy would only come on top.
    /// Neither does anything else go while there is a version that cannot say what it needs.
    public func saving(newSizes: [String: Int], removingBefore cutoff: Date?) -> Int {
        let stay = staying(cutoff)
        var saved = versions.reduce(0) { $0 + $1.bytes } - stay.reduce(0) { $0 + $1.bytes }
        guard stay.allSatisfy({ $0.needs != nil }) else { return saved }
        let needed = stay.reduce(into: Set<String>()) { $0.formUnion($1.needs ?? []) }
        let before = versions.reduce(into: Set<String>()) { $0.formUnion($1.needs ?? []) }
        for place in before.subtracting(needed).subtracting(used) { saved += sizes[place] ?? 0 }
        for file in storage.files where !needed.contains(file.location) {
            if let size = newSizes[file.asset] { saved += max(0, file.bytes - size) }
        }
        return saved
    }

    private func staying(_ cutoff: Date?) -> [KeptVersion] {
        guard let cutoff else { return versions }
        return versions.filter { $0.date >= cutoff }
    }
}

extension BoardFiles {
    /// Bytes in every file of the package, by where it is. Reads none of them.
    func sizes() throws -> [String: Int] {
        var sizes: [String: Int] = [:]
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        for folder in ["", Self.objects, Self.versions] {
            let url = folder.isEmpty ? package : package.appending(path: folder)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            for file in try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(keys)) {
                // Gone again since, as half-written files are.
                guard let found = try? file.resourceValues(forKeys: keys), found.isRegularFile == true else { continue }
                sizes[folder.isEmpty ? file.lastPathComponent : "\(folder)/\(file.lastPathComponent)"] = found.fileSize
            }
        }
        return sizes
    }
}

extension BoardStore {
    var size: Int { get throws { try files.sizes().values.reduce(0, +) } }

    func storage(kind: (String) -> StoragePart) throws -> BoardStorage {
        try split(files.sizes(), among: readManifest(), kind: kind)
    }

    func survey(kind: (String) -> StoragePart) throws -> StorageSurvey {
        let sizes = try files.sizes()
        let manifest = try readManifest()
        return StorageSurvey(
            storage: try split(sizes, among: manifest, kind: kind), sizes: sizes,
            used: try Set(Self.objects(usedBy: manifest).map(files.location)),
            versions: try keptVersions())
    }

    private func split(
        _ sizes: [String: Int], among manifest: Manifest, kind: (String) -> StoragePart
    ) throws -> BoardStorage {
        var left = sizes
        var result = BoardStorage()
        for chunk in manifest.items.compactMap(\.ink) {
            result.add(left.removeValue(forKey: try files.location(Self.chunkPath(chunk))) ?? 0, to: .drawing)
        }
        var board = Board(title: "")
        board.items = manifest.items.compactMap { entry in
            entry.content.map {
                Item(id: entry.id, content: $0, rotation: entry.rotation ?? 0, meta: entry.meta ?? ItemMeta())
            }
        }
        let open = board.hasCovers ? Set(board.withoutCovered.items.map(\.id)) : nil
        for (asset, items) in Dictionary(grouping: board.items, by: \.content.asset) {
            guard let place = try asset.map({ try files.location(Self.assetPath($0)) }), let asset,
                let bytes = left.removeValue(forKey: place)
            else { continue }
            let isCovered = open.map { open in items.contains { !open.contains($0.id) } } ?? false
            result.add(
                StoredFile(
                    asset: asset, part: Self.part(of: items, kind: kind), bytes: bytes, items: items,
                    isCovered: isCovered, location: place))
        }
        for (place, bytes) in left { result.add(bytes, to: place.contains("/") ? .versions : .drawing) }
        result.sort()
        return result
    }

    private static func part(of items: [Item], kind: (String) -> StoragePart) -> StoragePart {
        for item in items {
            switch item.content {
            case .file(let card): return kind(card.name)
            case .picture(let picture) where picture.page != nil: return .pdfs
            default: continue
            }
        }
        return .pictures
    }
}
