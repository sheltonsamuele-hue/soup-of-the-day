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

enum StoreProblem: LocalizedError {
    case newerVersion

    var errorDescription: String? { "This was saved by a newer version of the app. Update the app first." }
}

/// The one file everything is saved in. A backup is a copy of it.
struct KitchenStore {
    let directory: URL
    /// False when the widget cannot see what the app saves.
    let isShared: Bool

    var fileURL: URL { directory.appendingPathComponent("kitchen.json") }

    static func current() -> KitchenStore {
        if let shared = AppGroup.containerURL {
            return KitchenStore(directory: shared, isShared: true)
        }
        return KitchenStore(directory: .documentsDirectory, isShared: false)
    }

    static func decode(_ data: Data) throws -> Kitchen {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try decoder.decode(Kitchen.self, from: data)
    }

    static func encode(_ kitchen: Kitchen) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(kitchen)
    }

    /// Nil when nothing has been saved yet.
    func load() throws -> Kitchen? {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            return try Self.decode(Data(contentsOf: fileURL))
        }
        return installTestTask()
    }

    func save(_ kitchen: Kitchen) throws {
        // The widget also needs to read this while the phone is locked.
        try Self.encode(kitchen).write(
            to: fileURL,
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }

    /// Keeps a copy of the current file before something replaces it.
    func setAside(now: Date = .now) throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let name = "kitchen-before-\(Int(now.timeIntervalSince1970 * 1000)).json"
        try FileManager.default.copyItem(at: fileURL, to: directory.appendingPathComponent(name))
    }

    /// Brings over the one task the install test saved.
    private func installTestTask() -> Kitchen? {
        struct SavedTask: Decodable {
            let title: String
            let savedAt: Date
        }
        guard let data = try? Data(contentsOf: directory.appendingPathComponent("task.json")),
              let old = try? JSONDecoder().decode(SavedTask.self, from: data) else { return nil }
        var kitchen = Kitchen()
        kitchen.tasks = [SoupTask(title: old.title, made: old.savedAt)]
        return kitchen
    }
}
