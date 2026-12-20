import Foundation

struct AppSnapshot {
    var profile: Profile
    var watches: [Watch]
    var valuations: [WatchValuation]
    var wishlist: [WishlistItem]
    var feedPosts: [FeedPost]
    var entitlement: Entitlement
    var entitlementState: EntitlementState
    var inviteGate: InviteGateState
    var onboarding: OnboardingState
    var acceptedInviteCount: Int
    var events: [AnalyticsEvent]
}

/// Thin boundary around database, auth, and storage.
/// Swap the local store for a live Supabase client without rewriting feature views.
protocol SupabaseService: AnyObject {
    func loadSnapshot() -> AppSnapshot
    func track(_ event: AnalyticsEvent)
    func persistOnboarding(_ onboarding: OnboardingState, profile: Profile)
    func identifyWatch(sampleID: String?, photoData: Data?) async -> WatchIdentificationResult
    func savePhoto(_ data: Data, watchID: UUID) throws -> String
    func addWatch(_ draft: WatchDraft) throws -> Watch
    func updateWatch(_ watch: Watch) throws
    func deleteWatch(id: UUID) throws
    func startTrial(plan: EntitlementState.Plan)
    func continueFree()
    func restorePurchases() -> EntitlementState
    func redeemInvite(inviteeID: UUID) -> InviteGateState
    func markNotificationPromptShown()
    func seedDemoCollection()
    func resetForTesting()
}

final class StubSupabaseService: SupabaseService {
    private var store = LocalStore.fresh()

    func loadSnapshot() -> AppSnapshot {
        snapshot(from: store)
    }

    func track(_ event: AnalyticsEvent) {
        store.events.append(event)
    }

    func persistOnboarding(_ onboarding: OnboardingState, profile: Profile) {
        store.onboarding = onboarding
        store.profile = profile
    }

    func identifyWatch(sampleID: String?, photoData: Data?) async -> WatchIdentificationResult {
        PlaceholderWatchIdentifier.identify(sampleID: sampleID, photoData: photoData)
    }

    func savePhoto(_ data: Data, watchID: UUID) throws -> String {
        "memory://\(watchID.uuidString)"
    }

    func addWatch(_ draft: WatchDraft) throws -> Watch {
        guard store.entitlementState.canAddWatch(currentCount: store.watches.count) else {
            throw LocalStoreError.watchLimitReached
        }
        let watch = makeWatch(from: draft, ownerID: store.profile.id)
        store.watches.insert(watch, at: 0)
        store.valuations.append(contentsOf: valuations(for: watch, draft: draft))
        return watch
    }

    func updateWatch(_ watch: Watch) throws {
        guard let index = store.watches.firstIndex(where: { $0.id == watch.id }) else {
            throw LocalStoreError.watchNotFound
        }
        store.watches[index] = watch
    }

    func deleteWatch(id: UUID) throws {
        store.watches.removeAll { $0.id == id }
        store.valuations.removeAll { $0.watchID == id }
    }

    func startTrial(plan: EntitlementState.Plan) {
        store.entitlementState.startTrial(plan: plan)
    }

    func continueFree() {
        store.entitlementState.continueFree()
    }

    func restorePurchases() -> EntitlementState {
        store.entitlementState.restorePurchases()
        return store.entitlementState
    }

    func redeemInvite(inviteeID: UUID) -> InviteGateState {
        store.inviteGate.redeem(inviteeID: inviteeID)
        if store.inviteGate.isUnlocked {
            store.profile.feedUnlockedAt = Date()
        }
        return store.inviteGate
    }

    func markNotificationPromptShown() {
        store.onboarding.notificationPromptShown = true
    }

    func seedDemoCollection() {
        store = LocalStore.fresh()
        store.onboarding.completed = true
        store.onboarding.currentStep = .done
        store.onboarding.usedDemoCollection = true
        store.onboarding.notificationPromptShown = true
        for reference in [SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.omegaSpeedmaster] {
            let result = reference.identification(confidence: reference.sampleConfidence)
            let draft = WatchDraft(
                brand: result.brand,
                model: result.model,
                reference: result.referenceNumber,
                costCents: result.estimatedMarketValueCents - 40_000,
                identificationStatus: .identified,
                identificationConfidence: result.confidence,
                artworkStyle: result.artworkStyle,
                photoPath: nil,
                estimatedMarketValueCents: result.estimatedMarketValueCents,
                historicalSeries: result.historicalSeries
            )
            _ = try? addWatch(draft)
        }
    }

    func resetForTesting() {
        store = LocalStore.fresh()
    }
}

func snapshot(from store: LocalStore) -> AppSnapshot {
    AppSnapshot(
        profile: store.profile,
        watches: store.watches,
        valuations: store.valuations,
        wishlist: store.wishlist,
        feedPosts: store.feedPosts,
        entitlement: store.entitlementState.asEntitlement(userID: store.profile.id),
        entitlementState: store.entitlementState,
        inviteGate: store.inviteGate,
        onboarding: store.onboarding,
        acceptedInviteCount: store.inviteGate.acceptedCount,
        events: store.events
    )
}

func makeWatch(from draft: WatchDraft, ownerID: UUID) -> Watch {
    let now = Date()
    return Watch(
        id: UUID(),
        userID: ownerID,
        brand: draft.brand,
        model: draft.model,
        reference: draft.reference,
        costCents: draft.costCents,
        currencyCode: CurrencyMath.usd,
        monthBought: now,
        hasBox: nil,
        hasPapers: nil,
        condition: nil,
        personalNotes: nil,
        photoPaths: draft.photoPath.map { [$0] } ?? [],
        artworkStyle: draft.artworkStyle,
        identificationStatus: draft.identificationStatus,
        identificationConfidence: draft.identificationConfidence,
        createdAt: now,
        updatedAt: now
    )
}

func valuations(for watch: Watch, draft: WatchDraft) -> [WatchValuation] {
    let now = Date()
    if draft.historicalSeries.isEmpty {
        return [
            WatchValuation(
                id: UUID(),
                watchID: watch.id,
                valuedAt: now,
                estimatedValueCents: draft.estimatedMarketValueCents,
                currency: CurrencyMath.usd,
                source: "sample",
                isSample: true,
                createdAt: now
            )
        ]
    }
    return draft.historicalSeries.map { point in
        WatchValuation(
            id: UUID(),
            watchID: watch.id,
            valuedAt: point.date,
            estimatedValueCents: point.valueCents,
            currency: CurrencyMath.usd,
            source: "sample",
            isSample: true,
            createdAt: now
        )
    }
}
