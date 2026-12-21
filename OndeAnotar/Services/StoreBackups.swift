import Foundation

/// The files that make up one SwiftData store: the database, its write-ahead log and
/// shared memory, and the folder where large attachments (spreadsheets) are kept.
enum StoreFiles {
    static func urls(of store: URL) -> [URL] {
        let folder = store.deletingLastPathComponent()
        let name = store.lastPathComponent
        let base = store.deletingPathExtension().lastPathComponent
        return [
            store,
            folder.appending(path: name + "-wal"),
            folder.appending(path: name + "-shm"),
            folder.appending(path: ".\(base)_SUPPORT", directoryHint: .isDirectory),
        ].filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }

    /// Copies every file of the store at `store` next to `destination`, under its name.
    static func copy(storeAt store: URL, to destination: URL) throws {
        let fileManager = FileManager.default
        let sourceBase = store.deletingPathExtension().lastPathComponent
        let targetBase = destination.deletingPathExtension().lastPathComponent
        for file in urls(of: store) {
            let name = file.lastPathComponent
                .replacingOccurrences(of: store.lastPathComponent, with: destination.lastPathComponent)
                .replacingOccurrences(of: ".\(sourceBase)_SUPPORT", with: ".\(targetBase)_SUPPORT")
            let target = destination.deletingLastPathComponent().appending(path: name)
            if fileManager.fileExists(atPath: target.path(percentEncoded: false)) { try fileManager.removeItem(at: target) }
            try fileManager.copyItem(at: file, to: target)
        }
    }
}

/// Automatic copies of Marina's data. Before a new build opens the store for the first
/// time (and might migrate it), the store files are copied to
/// `Application Support/Cópias automáticas/<date> antes da build <N>/`. The newest
/// `keep` copies are kept. Nothing here ever changes or deletes the store itself.
enum StoreBackups {
    static let lastBuildKey = "storeBackups.lastOpenedBuild"
    static let keep = 10

    static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Cópias automáticas", directoryHint: .isDirectory)
    }

    static var currentBuild: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    /// Copies `stores` when `build` differs from the last build that opened them.
    /// Returns the folder of the new copy, or `nil` when no copy was needed.
    @discardableResult
    static func backUpIfBuildChanged(
        stores: [URL],
        build: String = currentBuild,
        into folder: URL = folder,
        defaults: UserDefaults = AppDefaults.store,
        now: Date = .now
    ) throws -> URL? {
        guard defaults.string(forKey: lastBuildKey) != build else { return nil }
        let existing = stores.filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        guard !existing.isEmpty else {
            defaults.set(build, forKey: lastBuildKey)
            return nil
        }

        let destination = try backUp(stores: existing, label: "antes da build \(build)", into: folder, now: now)
        defaults.set(build, forKey: lastBuildKey)
        return destination
    }

    /// Copies `stores` now into `<date> <label>` and keeps the newest `keep` copies.
    /// Used before each new build and before the store is opened with iCloud for the first time.
    @discardableResult
    static func backUp(stores: [URL], label: String, into folder: URL = folder, now: Date = .now) throws -> URL? {
        let existing = stores.filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        guard !existing.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH'h'mm'm'ss"
        let destination = folder.appending(path: "\(formatter.string(from: now)) \(label)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        for store in existing {
            try StoreFiles.copy(storeAt: store, to: destination.appending(path: store.lastPathComponent))
        }
        try prune(folder, keeping: keep)
        return destination
    }

    /// Deletes the oldest copies beyond `count`. Folder names start with the date, so
    /// sorting by name sorts by age.
    static func prune(_ folder: URL, keeping count: Int) throws {
        let copies = try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in copies.dropFirst(count) { try FileManager.default.removeItem(at: old) }
    }
}
