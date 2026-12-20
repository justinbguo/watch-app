import Foundation

final class LocalWatchAppService: SupabaseService {
    private let directory: URL
    private let fileURL: URL
    private let photosDirectory: URL
    private var store: LocalStore
    private let logger: EventLogger
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(directory: URL? = nil, resetOnLaunch: Bool = false) {
        let resolved = directory ?? LocalWatchAppService.defaultDirectory()
        self.directory = resolved
        self.fileURL = resolved.appendingPathComponent("store.json")
        self.photosDirectory = resolved.appendingPathComponent("photos", isDirectory: true)
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        try? FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)

        if resetOnLaunch {
            Self.wipe(directory: resolved)
            try? FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        }

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? decoder.decode(LocalStore.self, from: data) {
            self.store = decoded
        } else {
            self.store = .fresh()
        }

        self.logger = EventLogger(events: store.events) { _ in }
        persist()
    }

    static func defaultDirectory() -> URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return root.appendingPathComponent("WatchApp", isDirectory: true)
    }

    static func makeForLaunch() -> LocalWatchAppService {
        let service = LocalWatchAppService(resetOnLaunch: LaunchConfiguration.isUITestMode)
        if LaunchConfiguration.skipOnboarding {
            var snapshot = service.loadSnapshot()
            snapshot.onboarding.completed = true
            snapshot.onboarding.currentStep = .done
            snapshot.onboarding.notificationPromptShown = true
            service.persistOnboarding(snapshot.onboarding, profile: snapshot.profile)
        }
        return service
    }

    func loadSnapshot() -> AppSnapshot {
        snapshot(from: store)
    }

    func track(_ event: AnalyticsEvent) {
        var stamped = event
        if stamped.userID == nil {
            stamped.userID = store.profile.id
        }
        logger.track(stamped)
        store.events = logger.events
        persist()
    }

    func persistOnboarding(_ onboarding: OnboardingState, profile: Profile) {
        store.onboarding = onboarding
        store.profile = profile
        persist()
    }

    func identifyWatch(sampleID: String?, photoData: Data?) async -> WatchIdentificationResult {
        try? await Task.sleep(nanoseconds: LaunchConfiguration.identificationDelayNanoseconds)
        let result = PlaceholderWatchIdentifier.identify(sampleID: sampleID, photoData: photoData)
        track(
            AnalyticsEvent(
                name: "watch_identified",
                properties: [
                    "brand": result.brand,
                    "reference": result.referenceNumber,
                    "confidence": String(format: "%.2f", result.confidence),
                    "source": sampleID == nil ? "photo" : "sample"
                ]
            )
        )
        track(
            AnalyticsEvent(
                name: "ai_call",
                properties: [
                    "model": "placeholder",
                    "cost_cents": "0"
                ]
            )
        )
        return result
    }

    func savePhoto(_ data: Data, watchID: UUID) throws -> String {
        let filename = "\(watchID.uuidString).jpg"
        let url = photosDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return filename
    }

    func addWatch(_ draft: WatchDraft) throws -> Watch {
        guard store.entitlementState.canAddWatch(currentCount: store.watches.count) else {
            throw LocalStoreError.watchLimitReached
        }
        var resolved = draft
        let watchID = UUID()
        if let path = draft.photoPath, path.hasPrefix("pending:") {
            // Photo already saved under a caller-chosen name.
            resolved.photoPath = String(path.dropFirst("pending:".count))
        }
        var watch = makeWatch(from: resolved, ownerID: store.profile.id)
        watch.id = watchID
        store.watches.insert(watch, at: 0)
        store.valuations.append(contentsOf: valuations(for: watch, draft: resolved))
        persist()
        track(
            AnalyticsEvent(
                name: "watch_added",
                properties: [
                    "brand": watch.brand ?? "",
                    "status": watch.identificationStatus.rawValue
                ]
            )
        )
        track(AnalyticsEvent(name: "core_action", properties: ["action": "watch_added"]))
        return watch
    }

    func updateWatch(_ watch: Watch) throws {
        guard let index = store.watches.firstIndex(where: { $0.id == watch.id }) else {
            throw LocalStoreError.watchNotFound
        }
        var updated = watch
        updated.updatedAt = Date()
        store.watches[index] = updated
        persist()
    }

    func deleteWatch(id: UUID) throws {
        store.watches.removeAll { $0.id == id }
        store.valuations.removeAll { $0.watchID == id }
        persist()
    }

    func startTrial(plan: EntitlementState.Plan) {
        store.entitlementState.startTrial(plan: plan)
        persist()
        track(
            AnalyticsEvent(
                name: "trial_started",
                properties: ["plan": plan.rawValue]
            )
        )
    }

    func continueFree() {
        store.entitlementState.continueFree()
        persist()
    }

    func restorePurchases() -> EntitlementState {
        store.entitlementState.restorePurchases()
        persist()
        return store.entitlementState
    }

    func redeemInvite(inviteeID: UUID) -> InviteGateState {
        let inserted = store.inviteGate.redeem(inviteeID: inviteeID)
        if store.inviteGate.isUnlocked {
            store.profile.feedUnlockedAt = store.profile.feedUnlockedAt ?? Date()
        }
        persist()
        if inserted {
            track(
                AnalyticsEvent(
                    name: "referral_sent",
                    properties: ["accepted_count": "\(store.inviteGate.acceptedCount)"]
                )
            )
            if store.inviteGate.isUnlocked {
                track(AnalyticsEvent(name: "feed_unlocked"))
            }
        }
        return store.inviteGate
    }

    func markNotificationPromptShown() {
        store.onboarding.notificationPromptShown = true
        persist()
    }

    func seedDemoCollection() {
        store.watches = []
        store.valuations = []
        store.onboarding.completed = true
        store.onboarding.currentStep = .done
        store.onboarding.usedDemoCollection = true
        store.onboarding.notificationPromptShown = true
        persist()
        for reference in [SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.omegaSpeedmaster, SampleWatchCatalog.tudorBlackBay58] {
            let result = reference.identification(confidence: reference.sampleConfidence)
            let draft = WatchDraft(
                brand: result.brand,
                model: result.model,
                reference: result.referenceNumber,
                costCents: max(0, result.estimatedMarketValueCents - 35_000),
                identificationStatus: .identified,
                identificationConfidence: result.confidence,
                artworkStyle: result.artworkStyle,
                photoPath: nil,
                estimatedMarketValueCents: result.estimatedMarketValueCents,
                historicalSeries: result.historicalSeries
            )
            _ = try? addWatch(draft)
        }
        track(AnalyticsEvent(name: "onboarding_completed", properties: ["path": "demo"]))
    }

    func resetForTesting() {
        Self.wipe(directory: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        store = .fresh()
        logger.replace([])
        persist()
    }

    private func persist() {
        store.events = logger.events.isEmpty ? store.events : logger.events
        logger.replace(store.events)
        do {
            let data = try encoder.encode(store)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            #if DEBUG
            print("persist failed \(error)")
            #endif
        }
    }

    private static func wipe(directory: URL) {
        try? FileManager.default.removeItem(at: directory)
    }
}
