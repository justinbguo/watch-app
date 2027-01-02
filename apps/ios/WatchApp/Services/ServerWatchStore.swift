import Foundation

/// One row of `browse_watch_models`.
struct ServerModel: Codable, Hashable, Sendable {
    var id: String
    var brand: String
    var name: String
    /// Built-in watches this model covers.
    var catalogIDs: [String]
    var pictureKey: String?
    var picturePath: String?
    var valueCents: Int?

    enum CodingKeys: String, CodingKey {
        case id, brand, name
        case catalogIDs = "catalog_ids"
        case pictureKey = "picture_key"
        case picturePath = "picture_path"
        case valueCents = "value_cents"
    }
}

/// Every watch model the server knows, kept on disk so browse works offline.
actor ServerWatchStore {
    static let pageSize = 1_000
    static let maxAge: TimeInterval = 10 * 60

    private let baseURL: URL
    private let file: URL
    private let fetch: @Sendable (_ offset: Int, _ limit: Int) async throws -> [ServerModel]
    private var refreshedAt: Date?

    init(
        baseURL: URL,
        file: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ServerWatches.json"),
        fetch: @escaping @Sendable (_ offset: Int, _ limit: Int) async throws -> [ServerModel]
    ) {
        self.baseURL = baseURL
        self.file = file
        self.fetch = fetch
    }

    func saved() -> [SampleWatchReference]? {
        guard let data = try? Data(contentsOf: file),
              let models = try? JSONDecoder().decode([ServerModel].self, from: data) else { return nil }
        return Self.watches(from: models, baseURL: baseURL)
    }

    /// `nil` when the list is fresh or the server cannot be reached. The old list stays in both cases.
    func refreshIfOld(now: Date = Date()) async -> [SampleWatchReference]? {
        if let refreshedAt, now.timeIntervalSince(refreshedAt) < Self.maxAge { return nil }
        let previous = refreshedAt
        // Set before the wait, so two screens that open together send one request.
        refreshedAt = now
        do {
            var models: [ServerModel] = []
            while true {
                let page = try await fetch(models.count, Self.pageSize)
                models += page
                if page.count < Self.pageSize { break }
            }
            guard !models.isEmpty else { return nil }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(models).write(to: file, options: .atomic)
            return Self.watches(from: models, baseURL: baseURL)
        } catch {
            refreshedAt = previous
            return nil
        }
    }

    /// Leaves out models a built-in watch already covers. Models with a picture come first, then by name.
    static func watches(from models: [ServerModel], baseURL: URL) -> [SampleWatchReference] {
        let builtIn = Set(WatchCatalog.references.map(\.id))
        return models
            .filter { builtIn.isDisjoint(with: $0.catalogIDs) && !builtIn.contains($0.id) }
            .sorted {
                let pictures = ($0.picturePath != nil, $1.picturePath != nil)
                if pictures.0 != pictures.1 { return pictures.0 }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
            .map { model in
                SampleWatchReference(
                    id: model.id,
                    brand: model.brand,
                    model: model.name,
                    referenceNumber: "",
                    estimatedMarketValueCents: model.valueCents,
                    artworkStyle: .generic,
                    sampleConfidence: 0.9,
                    photoConfidence: 0.9,
                    movement: "",
                    caseSize: "",
                    isBuiltIn: false,
                    picture: picture(of: model, baseURL: baseURL)
                )
            }
    }

    private static func picture(of model: ServerModel, baseURL: URL) -> WatchPicture? {
        guard let key = model.pictureKey, let path = model.picturePath else { return nil }
        let url = baseURL.appendingPathComponent("storage/v1/object/public/watch-artwork").appendingPathComponent(path)
        return WatchPicture(key: key, url: url.absoluteString, modelID: model.id)
    }
}

extension SupabaseHTTPClient {
    func browseModels(offset: Int, limit: Int) async throws -> [ServerModel] {
        try await rpc("browse_watch_models?order=id&offset=\(offset)&limit=\(limit)", params: [String: String]())
    }
}
