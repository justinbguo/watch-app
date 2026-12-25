import Foundation

struct InviteGateState: Codable, Hashable {
    var inviteCode: String
    var acceptedInviteeIDs: [UUID]
    var requiredCount: Int
    var redeemedFriendCodes: [String]

    static let defaultRequiredCount = 3

    init(
        inviteCode: String,
        acceptedInviteeIDs: [UUID] = [],
        requiredCount: Int = InviteGateState.defaultRequiredCount,
        redeemedFriendCodes: [String] = []
    ) {
        self.inviteCode = inviteCode
        self.acceptedInviteeIDs = acceptedInviteeIDs
        self.requiredCount = requiredCount
        self.redeemedFriendCodes = redeemedFriendCodes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        inviteCode = try container.decode(String.self, forKey: .inviteCode)
        acceptedInviteeIDs = try container.decodeIfPresent([UUID].self, forKey: .acceptedInviteeIDs) ?? []
        requiredCount = try container.decodeIfPresent(Int.self, forKey: .requiredCount) ?? InviteGateState.defaultRequiredCount
        redeemedFriendCodes = try container.decodeIfPresent([String].self, forKey: .redeemedFriendCodes) ?? []
    }

    enum CodingKeys: String, CodingKey {
        case inviteCode
        case acceptedInviteeIDs
        case requiredCount
        case redeemedFriendCodes
    }

    var acceptedCount: Int { acceptedInviteeIDs.count }

    var isUnlocked: Bool { acceptedCount >= requiredCount }

    var progressLabel: String {
        "\(acceptedCount) of \(requiredCount) friends joined"
    }

    /// Records an accepted invite. Redeeming the same invitee twice is a no-op.
    @discardableResult
    mutating func redeem(inviteeID: UUID) -> Bool {
        if acceptedInviteeIDs.contains(inviteeID) {
            return false
        }
        acceptedInviteeIDs.append(inviteeID)
        return true
    }

    mutating func setAcceptedCount(_ count: Int, inviteeIDs: [UUID]) {
        let clamped = min(max(count, 0), requiredCount)
        acceptedInviteeIDs = Array(inviteeIDs.prefix(clamped))
    }

    static func normalizedCode(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "watchapp://invite/", with: "")
    }

    static func inviteeID(forFriendCode code: String) -> UUID {
        let normalized = normalizedCode(code)
        var bytes = Array(normalized.utf8)
        if bytes.isEmpty {
            bytes = [0]
        }
        while bytes.count < 16 {
            bytes.append(UInt8(bytes.count % 251))
        }
        let slice = Array(bytes.prefix(16))
        return UUID(uuid: (
            slice[0], slice[1], slice[2], slice[3],
            slice[4], slice[5], slice[6], slice[7],
            slice[8], slice[9], slice[10], slice[11],
            slice[12], slice[13], slice[14], slice[15]
        ))
    }
}

enum InviteRedeemError: Error, Equatable {
    case emptyCode
    case ownCode
    case alreadyRedeemed
}

/// Collector Pass Tray copy and pyramid slot math.
enum CollectorPassTray {
    static let title = "Unlock the Feed"
    static let subtitle = "Invite 3 collector friends to join TimeBox."
    static let unlockedTitle = "Feed unlocked"
    static let unlockedSubtitle = "All three friends joined. Enjoy the takes."
    /// Long enough to see the last slot fill before the tray closes itself.
    static let unlockedHold: Duration = .milliseconds(1_200)
    static let yourCodeLabel = "Your code"
    static let copyTitle = "Copy"
    static let copiedTitle = "Copied"
    static let shareTitle = "Share invite"
    static let redeemTitle = "Redeem a friend's code"
}

/// Invite slots fill apex-first: Friend 1, then Friend 2, then Friend 3.
/// The tray draws them as a pyramid: Friend 2 left, Friend 1 center, Friend 3 right.
enum CollectorPassSlot: Int, CaseIterable, Identifiable, Hashable {
    case friend1 = 1
    case friend2 = 2
    case friend3 = 3

    var id: Int { rawValue }

    var label: String { "Friend \(rawValue)" }

    var accessibilityID: String { "feed-slot-\(rawValue)" }

    var isApex: Bool { self == .friend1 }

    /// Left-to-right visual order.
    static let pyramidDisplayOrder: [CollectorPassSlot] = [.friend2, .friend1, .friend3]

    /// Joined slots fill the apex first, then the left flank, then the right flank.
    static let fillOrder: [CollectorPassSlot] = [.friend1, .friend2, .friend3]

    func isJoined(joinedCount: Int) -> Bool {
        let filled = min(max(joinedCount, 0), Self.fillOrder.count)
        return Self.fillOrder.prefix(filled).contains(self)
    }

    static func joinedSlots(joinedCount: Int) -> [CollectorPassSlot] {
        let filled = min(max(joinedCount, 0), fillOrder.count)
        return Array(fillOrder.prefix(filled))
    }
}
