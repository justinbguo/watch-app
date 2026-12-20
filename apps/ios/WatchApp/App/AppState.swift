import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var profile: Profile
    @Published var watches: [Watch]
    @Published var valuations: [WatchValuation]
    @Published var wishlist: [WishlistItem]
    @Published var feedPosts: [FeedPost]
    @Published var entitlement: Entitlement
    @Published var entitlementState: EntitlementState
    @Published var inviteGate: InviteGateState
    @Published var onboarding: OnboardingState
    @Published var acceptedInviteCount: Int
    @Published var events: [AnalyticsEvent]
    @Published var paywallPlacement: PaywallPlacement?
    @Published var showNotificationPrompt = false

    let service: SupabaseService

    init(service: SupabaseService) {
        self.service = service
        let snapshot = service.loadSnapshot()
        self.profile = snapshot.profile
        self.watches = snapshot.watches
        self.valuations = snapshot.valuations
        self.wishlist = snapshot.wishlist
        self.feedPosts = snapshot.feedPosts
        self.entitlement = snapshot.entitlement
        self.entitlementState = snapshot.entitlementState
        self.inviteGate = snapshot.inviteGate
        self.onboarding = snapshot.onboarding
        self.acceptedInviteCount = snapshot.acceptedInviteCount
        self.events = snapshot.events
        service.track(AnalyticsEvent(name: "app_opened"))
        refresh()
    }

    var isFeedUnlocked: Bool {
        profile.feedUnlockedAt != nil || inviteGate.isUnlocked
    }

    var collectionValueCents: Int {
        watches.reduce(0) { partial, watch in
            partial + (latestValuation(for: watch.id)?.estimatedValueCents ?? 0)
        }
    }

    var costBasisCents: Int {
        watches.reduce(0) { $0 + ($1.costCents ?? 0) }
    }

    var profitAndLossCents: Int {
        CurrencyMath.gainLossCents(valueCents: collectionValueCents, costCents: costBasisCents)
    }

    var canAddWatch: Bool {
        entitlementState.canAddWatch(currentCount: watches.count)
    }

    var shouldShowOnboarding: Bool {
        !onboarding.completed
    }

    func latestValuation(for watchID: UUID) -> WatchValuation? {
        valuations
            .filter { $0.watchID == watchID }
            .max(by: { $0.valuedAt < $1.valuedAt })
    }

    func series(for watchID: UUID) -> [WatchValuation] {
        valuations
            .filter { $0.watchID == watchID }
            .sorted { $0.valuedAt < $1.valuedAt }
    }

    func refresh() {
        let snapshot = service.loadSnapshot()
        profile = snapshot.profile
        watches = snapshot.watches
        valuations = snapshot.valuations
        wishlist = snapshot.wishlist
        feedPosts = snapshot.feedPosts
        entitlement = snapshot.entitlement
        entitlementState = snapshot.entitlementState
        inviteGate = snapshot.inviteGate
        onboarding = snapshot.onboarding
        acceptedInviteCount = snapshot.acceptedInviteCount
        events = snapshot.events
    }

    func track(_ name: String, properties: [String: String] = [:]) {
        service.track(AnalyticsEvent(name: name, properties: properties))
        refresh()
    }

    func saveOnboarding() {
        service.persistOnboarding(onboarding, profile: profile)
        refresh()
    }

    func recordOnboardingStep(_ step: OnboardingState.Step) {
        onboarding.currentStep = step
        saveOnboarding()
        track("onboarding_step", properties: ["step": step.rawValue])
    }

    func applyAnswers(watchCount: String?, priceRange: String?, makers: [String]) {
        profile.onboardingWatchCount = watchCount
        profile.favoriteMakers = makers
        if let priceRange, let match = OnboardingAnswers.priceRanges.first(where: { $0.label == priceRange }) {
            profile.preferredPriceMinCents = match.minCents
            profile.preferredPriceMaxCents = match.maxCents
        }
        onboarding.watchCountAnswer = watchCount
        onboarding.priceRangeAnswer = priceRange
        onboarding.favoriteMakers = makers
        saveOnboarding()
    }

    func identify(sampleID: String?, photoData: Data?) async -> WatchIdentificationResult {
        await service.identifyWatch(sampleID: sampleID, photoData: photoData)
    }

    func savePhoto(_ data: Data, watchID: UUID) throws -> String {
        try service.savePhoto(data, watchID: watchID)
    }

    @discardableResult
    func addWatch(_ draft: WatchDraft) throws -> Watch {
        let watch = try service.addWatch(draft)
        refresh()
        return watch
    }

    func updateWatch(_ watch: Watch) throws {
        try service.updateWatch(watch)
        refresh()
    }

    func deleteWatch(id: UUID) throws {
        try service.deleteWatch(id: id)
        refresh()
    }

    func completeOnboarding(path: String) {
        onboarding.completed = true
        onboarding.currentStep = .done
        saveOnboarding()
        track("onboarding_completed", properties: ["path": path])
        if watches.count >= 1 && !onboarding.notificationPromptShown {
            showNotificationPrompt = true
        }
    }

    func exploreDemoCollection() {
        service.seedDemoCollection()
        refresh()
        track("onboarding_completed", properties: ["path": "demo"])
    }

    func startTrial(plan: EntitlementState.Plan) {
        service.startTrial(plan: plan)
        refresh()
    }

    func continueFree() {
        service.continueFree()
        refresh()
    }

    func restorePurchases() {
        _ = service.restorePurchases()
        refresh()
    }

    func dismissNotificationPrompt() {
        showNotificationPrompt = false
        service.markNotificationPromptShown()
        refresh()
    }

    func requestNotifications() {
        showNotificationPrompt = false
        service.markNotificationPromptShown()
        refresh()
        track("notification_prompt", properties: ["action": "enable"])
    }

    func addWishlistSample() {
        wishlist.insert(WishlistItem.sampleRecommendation(ownerID: profile.id), at: 0)
        track("wishlist_added", properties: ["source": "sample"])
    }

    func presentPaywall(_ placement: PaywallPlacement) {
        paywallPlacement = placement
        track("paywall_viewed", properties: ["placement": placement.rawValue])
    }
}

enum PaywallPlacement: String, Identifiable {
    case onboardingEnd = "onboarding_end"
    case featureGate = "feature_gate"
    case settingsUpgrade = "settings_upgrade"

    var id: String { rawValue }
}
