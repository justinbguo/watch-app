import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var profile: Profile
    @Published var watches: [Watch]
    @Published var valuations: [WatchValuation]
    @Published var wishlist: [WishlistItem]
    @Published var wearLogs: [WearLogEntry]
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
        self.wearLogs = snapshot.wearLogs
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

    var portfolioTotals: PortfolioTotals {
        PortfolioAggregator.totals(watches: watches, valuations: valuations)
    }

    var collectionValueCents: Int {
        portfolioTotals.valueCents
    }

    var costBasisCents: Int {
        portfolioTotals.costCents
    }

    var profitAndLossCents: Int {
        portfolioTotals.gainLossCents
    }

    var profitAndLossTenthsOfPercent: Int? {
        portfolioTotals.gainLossTenthsOfPercent
    }

    var canAddWatch: Bool {
        entitlementState.canAddWatch(currentCount: watches.count)
    }

    var shouldShowOnboarding: Bool {
        !onboarding.completed
    }

    func latestValuation(for watchID: UUID) -> WatchValuation? {
        PortfolioAggregator.latestValuation(for: watchID, in: valuations)
    }

    func series(for watchID: UUID) -> [WatchValuation] {
        PortfolioAggregator.series(for: watchID, in: valuations)
    }

    func portfolioSeries(range: PortfolioRange, now: Date = Date()) -> [PortfolioPoint] {
        PortfolioAggregator.portfolioSeries(
            watches: watches,
            valuations: valuations,
            range: range,
            now: now
        )
    }

    func wearLogs(for watchID: UUID) -> [WearLogEntry] {
        wearLogs
            .filter { $0.watchID == watchID }
            .sorted { $0.wornOn > $1.wornOn }
    }

    func photoData(for path: String) -> Data? {
        service.photoData(path: path)
    }

    func refresh() {
        let snapshot = service.loadSnapshot()
        profile = snapshot.profile
        watches = snapshot.watches
        valuations = snapshot.valuations
        wishlist = snapshot.wishlist
        wearLogs = snapshot.wearLogs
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

    @discardableResult
    func logWearToday(watchID: UUID) throws -> WearLogEntry {
        let entry = try service.logWear(watchID: watchID, on: Date())
        refresh()
        return entry
    }

    @discardableResult
    func addWishlistItem(_ draft: WishlistDraft) throws -> WishlistItem {
        let item = try service.addWishlistItem(draft)
        refresh()
        return item
    }

    func updateWishlistItem(_ item: WishlistItem) throws {
        try service.updateWishlistItem(item)
        refresh()
    }

    func deleteWishlistItem(id: UUID) throws {
        try service.deleteWishlistItem(id: id)
        refresh()
    }

    func reorderWishlist(ids: [UUID]) throws {
        try service.reorderWishlist(ids: ids)
        refresh()
    }

    @discardableResult
    func moveWishlistItemToCollection(id: UUID, confirmation: MoveToCollectionDraft) throws -> Watch {
        let watch = try service.moveWishlistItemToCollection(id: id, confirmation: confirmation)
        refresh()
        return watch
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
        let sample = WishlistItem.sampleRecommendation(ownerID: profile.id)
        let draft = WishlistDraft(
            brand: sample.brand ?? "Grand Seiko",
            model: sample.model ?? "Snowflake",
            reference: sample.reference ?? "SBGA211",
            estimatedPriceCents: sample.estimatedPriceCents,
            notes: sample.notes,
            artworkStyle: sample.artworkStyle,
            catalogID: SampleWatchCatalog.grandSeikoSnowflake.id
        )
        _ = try? addWishlistItem(draft)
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
