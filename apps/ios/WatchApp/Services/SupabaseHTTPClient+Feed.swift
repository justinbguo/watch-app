import Foundation

protocol FeedSyncRemote: Sendable {
    func fetchInviteGate() async throws -> RemoteInviteGate
    func redeemInviteCode(_ code: String) async throws -> RemoteInviteRedemption
    func fetchFeed(section: String, limit: Int) async throws -> [RemoteFeedPost]
    func fetchComments(postIDs: [UUID]) async throws -> [RemoteFeedComment]
    func insertFeedPost(_ post: FeedPost, photoPath: String?) async throws -> FeedPost
    func updateFeedPost(_ post: FeedPost, photoPath: String?) async throws
    func deleteFeedPost(id: UUID) async throws
    func setPostLike(postID: UUID, liked: Bool) async throws
    func insertComment(_ comment: FeedComment) async throws
    func deleteComment(id: UUID) async throws
    func setCommentLike(commentID: UUID, liked: Bool) async throws
    func insertReport(_ report: ContentReport) async throws
    func insertBlock(_ block: BlockedUser) async throws
    func deleteBlock(blockedID: UUID) async throws
    func fetchBlocks() async throws -> [UserBlock]
    func setFollowing(followeeID: UUID, following: Bool) async throws
    func fetchFollowing() async throws -> [Follow]
    func logWear(watchID: UUID, wornOn: Date, note: String?, photoPath: String?) async throws -> UUID
    func postWearToFeed(wearLogID: UUID) async throws -> FeedPost
    func uploadFeedPhoto(_ photo: PreparedFeedPhoto) async throws -> String
    func downloadFeedPhoto(path: String) async throws -> Data
}

extension SupabaseHTTPClient: FeedSyncRemote {
    func fetchInviteGate() async throws -> RemoteInviteGate {
        try await rpc("get_invite_gate", params: EmptyParams())
    }

    func redeemInviteCode(_ code: String) async throws -> RemoteInviteRedemption {
        try await rpc("redeem_invite_code", params: ["p_code": code])
    }

    func fetchFeed(section: String, limit: Int) async throws -> [RemoteFeedPost] {
        struct Params: Encodable {
            let p_section: String
            let p_limit: Int
        }
        return try await rpc("get_feed", params: Params(p_section: section, p_limit: limit))
    }

    func fetchComments(postIDs: [UUID]) async throws -> [RemoteFeedComment] {
        guard !postIDs.isEmpty else { return [] }
        struct Params: Encodable { let p_post_ids: [String] }
        return try await rpc(
            "get_feed_comments",
            params: Params(p_post_ids: postIDs.map { $0.uuidString.lowercased() })
        )
    }

    func insertFeedPost(_ post: FeedPost, photoPath: String?) async throws -> FeedPost {
        var write = FeedPostWrite(post: post, photoPath: photoPath, includeID: true)
        write.author_id = try requireUserID().uuidString.lowercased()
        let rows: [RemoteFeedPostRow] = try await restJSON(
            "/rest/v1/feed_posts",
            method: "POST",
            body: try JSONEncoder.supabase.encode(write),
            prefer: "return=representation"
        )
        return rows.first?.asFeedPost(fallback: post) ?? post
    }

    func updateFeedPost(_ post: FeedPost, photoPath: String?) async throws {
        _ = try await sendRaw(
            path: "/rest/v1/feed_posts?id=eq.\(post.id.uuidString.lowercased())",
            method: "PATCH",
            body: try JSONEncoder.supabase.encode(FeedPostWrite(post: post, photoPath: photoPath, includeID: false)),
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: ["Prefer": "return=minimal"]
        )
    }

    func deleteFeedPost(id: UUID) async throws {
        _ = try await sendRaw(
            path: "/rest/v1/feed_posts?id=eq.\(id.uuidString.lowercased())",
            method: "DELETE",
            body: nil,
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func setPostLike(postID: UUID, liked: Bool) async throws {
        if liked {
            let userID = try requireUserID()
            _ = try await sendRaw(
                path: "/rest/v1/feed_post_likes",
                method: "POST",
                body: try JSONEncoder.supabase.encode([
                    "post_id": postID.uuidString.lowercased(),
                    "user_id": userID.uuidString.lowercased()
                ]),
                requiresAuth: true,
                allowRefreshRetry: true,
                headers: ["Prefer": "resolution=ignore-duplicates,return=minimal"]
            )
        } else {
            _ = try await sendRaw(
                path: "/rest/v1/feed_post_likes?post_id=eq.\(postID.uuidString.lowercased())",
                method: "DELETE",
                body: nil,
                requiresAuth: true,
                allowRefreshRetry: true
            )
        }
    }

    func insertComment(_ comment: FeedComment) async throws {
        struct Body: Encodable {
            let id: String
            let post_id: String
            let parent_id: String?
            let author_id: String
            let body: String
        }
        let userID = try requireUserID()
        _ = try await sendRaw(
            path: "/rest/v1/feed_comments",
            method: "POST",
            body: try JSONEncoder.supabase.encode(Body(
                id: comment.id.uuidString.lowercased(),
                post_id: comment.postID.uuidString.lowercased(),
                parent_id: comment.parentID?.uuidString.lowercased(),
                author_id: userID.uuidString.lowercased(),
                body: comment.body
            )),
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: ["Prefer": "return=minimal"]
        )
    }

    func deleteComment(id: UUID) async throws {
        _ = try await sendRaw(
            path: "/rest/v1/feed_comments?id=eq.\(id.uuidString.lowercased())",
            method: "DELETE",
            body: nil,
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func setCommentLike(commentID: UUID, liked: Bool) async throws {
        if liked {
            let userID = try requireUserID()
            _ = try await sendRaw(
                path: "/rest/v1/feed_comment_likes",
                method: "POST",
                body: try JSONEncoder.supabase.encode([
                    "comment_id": commentID.uuidString.lowercased(),
                    "user_id": userID.uuidString.lowercased()
                ]),
                requiresAuth: true,
                allowRefreshRetry: true,
                headers: ["Prefer": "resolution=ignore-duplicates,return=minimal"]
            )
        } else {
            _ = try await sendRaw(
                path: "/rest/v1/feed_comment_likes?comment_id=eq.\(commentID.uuidString.lowercased())",
                method: "DELETE",
                body: nil,
                requiresAuth: true,
                allowRefreshRetry: true
            )
        }
    }

    func insertReport(_ report: ContentReport) async throws {
        struct Body: Encodable {
            let id: String
            let reporter_id: String
            let target_type: String
            let target_id: String
            let reason: String
            let details: String?
        }
        let userID = try requireUserID()
        _ = try await sendRaw(
            path: "/rest/v1/content_reports",
            method: "POST",
            body: try JSONEncoder.supabase.encode(Body(
                id: report.id.uuidString.lowercased(),
                reporter_id: userID.uuidString.lowercased(),
                target_type: report.targetType.rawValue,
                target_id: report.targetID.uuidString.lowercased(),
                reason: report.reason,
                details: report.details
            )),
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: ["Prefer": "return=minimal"]
        )
    }

    func insertBlock(_ block: BlockedUser) async throws {
        let userID = try requireUserID()
        _ = try await sendRaw(
            path: "/rest/v1/user_blocks",
            method: "POST",
            body: try JSONEncoder.supabase.encode([
                "blocker_id": userID.uuidString.lowercased(),
                "blocked_id": block.blockedID.uuidString.lowercased()
            ]),
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: ["Prefer": "resolution=ignore-duplicates,return=minimal"]
        )
    }

    func deleteBlock(blockedID: UUID) async throws {
        _ = try await sendRaw(
            path: "/rest/v1/user_blocks?blocked_id=eq.\(blockedID.uuidString.lowercased())",
            method: "DELETE",
            body: nil,
            requiresAuth: true,
            allowRefreshRetry: true
        )
    }

    func fetchBlocks() async throws -> [UserBlock] {
        try await restJSON("/rest/v1/user_blocks?select=blocker_id,blocked_id,created_at", method: "GET")
    }

    func setFollowing(followeeID: UUID, following: Bool) async throws {
        if following {
            let userID = try requireUserID()
            _ = try await sendRaw(
                path: "/rest/v1/follows",
                method: "POST",
                body: try JSONEncoder.supabase.encode([
                    "follower_id": userID.uuidString.lowercased(),
                    "followee_id": followeeID.uuidString.lowercased()
                ]),
                requiresAuth: true,
                allowRefreshRetry: true,
                headers: ["Prefer": "resolution=ignore-duplicates,return=minimal"]
            )
        } else {
            _ = try await sendRaw(
                path: "/rest/v1/follows?followee_id=eq.\(followeeID.uuidString.lowercased())",
                method: "DELETE",
                body: nil,
                requiresAuth: true,
                allowRefreshRetry: true
            )
        }
    }

    func fetchFollowing() async throws -> [Follow] {
        try await restJSON("/rest/v1/follows?select=follower_id,followee_id,created_at", method: "GET")
    }

    func logWear(watchID: UUID, wornOn: Date, note: String?, photoPath: String?) async throws -> UUID {
        struct Params: Encodable {
            let p_watch_id: String
            let p_worn_on: String
            let p_note: String?
            let p_photo_path: String?
        }
        struct Row: Decodable { let id: UUID }
        let day = ISO8601DateFormatter()
        day.formatOptions = [.withFullDate]
        let row: Row = try await rpc(
            "log_wear",
            params: Params(
                p_watch_id: watchID.uuidString.lowercased(),
                p_worn_on: day.string(from: wornOn),
                p_note: note,
                p_photo_path: photoPath
            )
        )
        return row.id
    }

    func postWearToFeed(wearLogID: UUID) async throws -> FeedPost {
        struct Params: Encodable { let p_wear_log_id: String }
        let row: RemoteFeedPostRow = try await rpc(
            "post_wear_to_feed",
            params: Params(p_wear_log_id: wearLogID.uuidString.lowercased())
        )
        return row.asFeedPost(fallback: nil)
    }

    func uploadFeedPhoto(_ photo: PreparedFeedPhoto) async throws -> String {
        let grant = try await createUploadURL(
            bucket: FeedMedia.bucket,
            contentType: photo.contentType,
            byteSize: photo.byteSize
        )
        try await uploadToSignedURL(grant, data: photo.data)
        return grant.path
    }

    func downloadFeedPhoto(path: String) async throws -> Data {
        try await downloadPhoto(bucket: FeedMedia.bucket, path: path)
    }

    private func uploadToSignedURL(_ grant: SignedUploadGrant, data: Data) async throws {
        guard let url = URL(string: grant.signedURL) else {
            throw SupabaseBackendError(statusCode: 0, code: "invalid_url", message: "Signed upload URL is invalid.", requestID: nil)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.httpBody = data
        request.setValue(grant.contentType, forHTTPHeaderField: "Content-Type")
        request.setValue(configuration.anonKey, forHTTPHeaderField: "apikey")
        if let token = currentSession()?.accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (body, response) = try await urlSession().data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw SupabaseBackendError(
                statusCode: status,
                code: "upload_failed",
                message: String(data: body, encoding: .utf8) ?? "Photo upload failed.",
                requestID: nil
            )
        }
    }

    private func requireUserID() throws -> UUID {
        guard let userID = currentSession()?.userID else {
            throw SupabaseBackendError(
                statusCode: 401,
                code: "unauthorized",
                message: "No active Supabase session.",
                requestID: nil
            )
        }
        return userID
    }

    private func restJSON<Output: Decodable>(
        _ path: String,
        method: String,
        body: Data? = nil,
        prefer: String? = nil
    ) async throws -> Output {
        let data = try await sendRaw(
            path: path,
            method: method,
            body: body,
            requiresAuth: true,
            allowRefreshRetry: true,
            headers: prefer.map { ["Prefer": $0] } ?? [:]
        )
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = SupabaseHTTPClient.parseISO8601(raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO-8601 date: \(raw)")
        }
        return try decoder.decode(Output.self, from: data)
    }
}

private struct EmptyParams: Encodable {}

private struct FeedPostWrite: Encodable {
    var id: String?
    var author_id: String?
    var watch_id: String?
    var wishlist_item_id: String?
    var watch_name: String?
    var artwork_style: String?
    var photo_path: String?
    var rating_tenths: Int?
    var description: String?

    init(post: FeedPost, photoPath: String?, includeID: Bool) {
        if includeID { id = post.id.uuidString.lowercased() }
        watch_id = post.watchID?.uuidString.lowercased()
        wishlist_item_id = post.wishlistItemID?.uuidString.lowercased()
        watch_name = post.watchName
        artwork_style = post.artworkStyle?.rawValue
        photo_path = photoPath
        rating_tenths = post.ratingTenths
        description = post.description
    }
}

private struct RemoteFeedPostRow: Decodable {
    var id: UUID
    var author_id: UUID
    var watch_id: UUID?
    var wishlist_item_id: UUID?
    var image_url: String?
    var photo_path: String?
    var rating: Int?
    var rating_tenths: Int?
    var description: String?
    var watch_name: String?
    var artwork_style: String?
    var like_count: Int?
    var created_at: Date
    var updated_at: Date

    func asFeedPost(fallback: FeedPost?) -> FeedPost {
        FeedPost(
            id: id,
            authorID: author_id,
            watchID: watch_id,
            wishlistItemID: wishlist_item_id,
            imageURL: image_url,
            rating: rating,
            description: description,
            createdAt: created_at,
            updatedAt: updated_at,
            authorDisplayName: fallback?.authorDisplayName,
            authorHandle: fallback?.authorHandle,
            watchName: watch_name ?? fallback?.watchName,
            artworkStyle: artwork_style.flatMap(WatchArtworkStyle.init(rawValue:)) ?? fallback?.artworkStyle,
            photoPath: photo_path ?? fallback?.photoPath,
            ratingTenths: rating_tenths ?? fallback?.ratingTenths,
            likeCount: like_count ?? fallback?.likeCount ?? 0,
            likedByMe: fallback?.likedByMe ?? false
        )
    }
}

private extension JSONEncoder {
    static let supabase: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}
