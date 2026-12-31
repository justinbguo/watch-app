import CryptoKit
import UIKit

/// Generated watch pictures, kept on disk by look. One look never changes, so entries never go stale.
/// Not in Caches: iOS can empty that, and the link to a private picture expires after 7 days.
final class WatchPictureStore: @unchecked Sendable {
    static let shared = WatchPictureStore()

    static let maxBytes = 10 * 1_024 * 1_024

    private let directory: URL
    private let session: URLSession
    private let memory = NSCache<NSString, UIImage>()

    init(
        directory: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WatchPictures", isDirectory: true),
        session: URLSession = .shared
    ) {
        self.directory = directory
        self.session = session
    }

    /// Reads memory, then disk. Synchronous, because the share poster renders in one pass.
    func cached(_ key: String) -> UIImage? {
        if let image = memory.object(forKey: key as NSString) { return image }
        guard let data = try? Data(contentsOf: file(for: key)), let image = PhotoCache.image(from: data) else { return nil }
        memory.setObject(image, forKey: key as NSString)
        return image
    }

    func load(key: String, url: String) async -> UIImage? {
        if let image = cached(key) { return image }
        guard let url = URL(string: url), Self.isAllowed(url),
              let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? false else { return nil }
        return store(data, key: key)
    }

    @discardableResult
    func store(_ data: Data, key: String) -> UIImage? {
        guard data.count <= Self.maxBytes, let image = PhotoCache.image(from: data) else { return nil }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: file(for: key), options: .atomic)
        memory.setObject(image, forKey: key as NSString)
        return image
    }

    func removeAll() {
        memory.removeAllObjects()
        try? FileManager.default.removeItem(at: directory)
    }

    /// Plain HTTP is only for a local Supabase.
    static func isAllowed(_ url: URL) -> Bool {
        url.scheme == "https" || (url.scheme == "http" && ["127.0.0.1", "localhost"].contains(url.host ?? ""))
    }

    /// Hashed, because a key from the server must not choose a path.
    private func file(for key: String) -> URL {
        let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name)
    }
}
