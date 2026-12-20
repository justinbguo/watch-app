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
