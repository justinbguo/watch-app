import Foundation

extension SupabaseHTTPClient: CloudSyncRemote {
    private static let pageSize = 500

    /// PostgREST truncates at `max_rows` without an error, and a missing row reads as a deletion.
    /// Pages continue until one comes back empty.
    func fetchAll(_ table: String) async throws -> [SyncRow] {
        var rows: [SyncRow] = []
        var cursor = ""
        while true {
            let page = try await rest(
                "/rest/v1/\(table)?select=*&order=id.asc&limit=\(Self.pageSize)\(cursor)",
                method: "GET"
            )
            guard let last = page.last?["id"]?.string else { return rows }
            rows += page
            cursor = "&id=gt.\(last)"
        }
    }

    func fetchOne(_ table: String, key: String, id: UUID) async throws -> SyncRow? {
        try await rest("/rest/v1/\(table)?select=*&\(key)=eq.\(id.uuidString.lowercased())", method: "GET").first
    }

    func insert(_ table: String, rows: [SyncRow], ignoringDuplicates: Bool) async throws -> [SyncRow] {
        try await rest(
            "/rest/v1/\(table)",
            method: "POST",
            body: try JSONEncoder().encode(rows),
            prefer: ignoringDuplicates ? "return=minimal,resolution=ignore-duplicates" : "return=representation"
        )
    }

    func update(
        _ table: String,
        key: String,
        id: UUID,
        version: String,
        changes: SyncRow
    ) async throws -> SyncRow? {
        try await rest(
            "/rest/v1/\(table)?\(Self.match(key: key, id: id, version: version))",
            method: "PATCH",
            body: try JSONEncoder().encode(changes),
            prefer: "return=representation"
        ).first
    }

    func delete(_ table: String, id: UUID, version: String) async throws -> Bool {
        let deleted = try await rest(
            "/rest/v1/\(table)?\(Self.match(key: "id", id: id, version: version))",
            method: "DELETE",
            prefer: "return=representation"
        )
        return !deleted.isEmpty
    }

    func reorderWishlist(_ ids: [UUID]) async throws {
        let body = try JSONEncoder().encode(["p_item_ids": ids.map { $0.uuidString.lowercased() }])
        _ = try await rest("/rest/v1/rpc/reorder_wishlist", method: "POST", body: body)
    }

    func uploadPhoto(_ data: Data, bucket: String, path: String) async throws {
        _ = try await sendRaw(
            path: "/storage/v1/object/\(bucket)/\(path)",
            method: "POST",
            body: data,
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: ["Content-Type": "image/jpeg", "x-upsert": "true"]
        )
    }

    func downloadPhoto(bucket: String, path: String) async throws -> Data {
        try await sendRaw(
            path: "/storage/v1/object/authenticated/\(bucket)/\(path)",
            method: "GET",
            body: nil,
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func removePhoto(bucket: String, path: String) async throws {
        _ = try await sendRaw(
            path: "/storage/v1/object/\(bucket)/\(path)",
            method: "DELETE",
            body: nil,
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    private func rest(
        _ path: String,
        method: String,
        body: Data? = nil,
        prefer: String? = nil
    ) async throws -> [SyncRow] {
        let data = try await sendRaw(
            path: path,
            method: method,
            body: body,
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: prefer.map { ["Prefer": $0] } ?? [:]
        )
        return data.isEmpty ? [] : try JSONDecoder().decode([SyncRow].self, from: data)
    }

    /// `updated_at` holds a `+`, which a query string reads as a space unless it is escaped.
    private static func match(key: String, id: UUID, version: String) -> String {
        let escaped = version.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? version
        return "\(key)=eq.\(id.uuidString.lowercased())&updated_at=eq.\(escaped)"
    }
}
