import Foundation

struct InviteGateState: Codable, Hashable {
    var inviteCode: String
    var acceptedInviteeIDs: [UUID]
    var requiredCount: Int

    static let defaultRequiredCount = 3

    init(
        inviteCode: String,
        acceptedInviteeIDs: [UUID] = [],
        requiredCount: Int = InviteGateState.defaultRequiredCount
    ) {
        self.inviteCode = inviteCode
        self.acceptedInviteeIDs = acceptedInviteeIDs
        self.requiredCount = requiredCount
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
}
