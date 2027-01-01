import Foundation

/// One JSON file in Application Support. Prayers are private, so the file is
/// encrypted while the phone is locked.
struct FileStore<Value: Codable> {
    let url: URL

    init(name: String, folder: URL = .applicationSupportDirectory) {
        url = folder.appending(path: "\(name).json")
    }

    func load() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            // Keep the unreadable file instead of letting the next save overwrite it.
            let backup = url.appendingPathExtension("unreadable")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: url, to: backup)
            return nil
        }
    }

    @discardableResult
    func save(_ value: Value) -> Bool {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: url, options: [.atomic, .completeFileProtection])
            return true
        } catch {
            return false
        }
    }

    func delete() { try? FileManager.default.removeItem(at: url) }
}
