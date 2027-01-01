import Foundation

/// Finds the storage area the app and its widget share.
///
/// xtool renames identifiers when it signs: `com.example` becomes
/// `XTL-TEAMID.com.example`, and the app group is renamed the same way.
enum AppGroup {
    static func identifier(forBundleID bundleID: String) -> String {
        let base = "com.soupoftheday.k7m4q2"
        guard let prefix = bundleID.split(separator: ".").first, prefix.hasPrefix("XTL-") else {
            return "group.\(base)"
        }
        return "group.\(prefix).\(base)"
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: identifier(forBundleID: Bundle.main.bundleIdentifier ?? "")
        )
    }
}

struct SavedTask: Codable, Equatable {
    var title: String
    var savedAt: Date
}

struct TaskStore {
    let fileURL: URL
    /// False when the widget cannot see what the app saves.
    let isShared: Bool

    init(directory: URL, isShared: Bool) {
        fileURL = directory.appendingPathComponent("task.json")
        self.isShared = isShared
    }

    static func current() -> TaskStore {
        if let shared = AppGroup.containerURL {
            return TaskStore(directory: shared, isShared: true)
        }
        return TaskStore(directory: .documentsDirectory, isShared: false)
    }

    func load() throws -> SavedTask? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return try JSONDecoder().decode(SavedTask.self, from: Data(contentsOf: fileURL))
    }

    func save(_ task: SavedTask) throws {
        // The widget also needs to read this while the phone is locked.
        try JSONEncoder().encode(task).write(
            to: fileURL,
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }
}
