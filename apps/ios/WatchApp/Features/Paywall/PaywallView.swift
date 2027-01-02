import SwiftUI

struct PaywallView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let placement: PaywallPlacement
    var onFinished: () -> Void

    @State private var selectedPlan: EntitlementState.Plan = .standardAnnual
    @State private var legalDocument: PaywallLegalDocument?
    @State private var showingRescue = false
    @State private var rescueOfferedThisSession = false
    @State private var frontWatch = 0
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var purchaseError: String?

    var body: some View {
        ZStack {
            AppTheme.WatchStage.edge.ignoresSafeArea()
            if showingRescue {
                RescuePaywallView(
                    legalDocument: $legalDocument,
                    onClaim: claimRescue,
                    onClose: finishFree,
                    onRestore: restore,
                    isClaiming: isPurchasing,
                    claimError: purchaseError
                )
            } else {
                primaryPaywall
                    .background(AppTheme.Color.canvas.ignoresSafeArea())
                    .zIndex(1)
                    // The page drops away and leaves the dark stage the gift lands on.
                    .transition(.asymmetric(
                        insertion: .identity,
                        removal: reduceMotion
                            ? .opacity
                            : .scale(scale: 0.8, anchor: .bottom).combined(with: .move(edge: .bottom)).combined(with: .opacity)
                    ))
            }
        }
        .customPopup(
            item: $legalDocument,
            style: .card,
            accessibilityID: "paywall-legal-popup",
            closeAccessibilityID: "paywall-legal-popup-close",
            showsCloseButton: false
        ) { document in
            PaywallLegalDocumentSheet(document: document)
        }
        .onAppear {
            // `presentPaywall` records every other placement.
            if placement == .onboardingEnd {
                appState.track("paywall_viewed", properties: ["placement": placement.rawValue])
            }
        }
    }

    private var primaryPaywall: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                Text(title)
                    .font(AppTheme.Typography.paywallHeadline)
                    .tracking(AppTheme.Tracking.paywallHeadline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall-title")
                    .padding(.trailing, AppTheme.TapTarget.minimum)
                if placement == .scanPrice, let context = appState.scanPaywallContext {
                    scanContext(context)
                } else {
                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        Text(placement == .featureGate ? featureGateCopy : PaywallCopy.valueLine)
                            .font(AppTheme.Typography.feedMeta)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        WatchFan(watches: fanWatches, front: $frontWatch, reach: 2)
                            .frame(height: 82)
                            .accessibilityLabel("Watches")
                    }
                }
                PaywallPlanPicker(selection: $selectedPlan)
                PaywallTimeline(
                    steps: timeline(for: PricingCatalog.annual),
                    sizing: [timeline(for: PricingCatalog.annual), timeline(for: PricingCatalog.annual, offer: .rescue)]
                )
                .opacity(selectedPlan == .standardAnnual ? 1 : 0)
                .accessibilityHidden(selectedPlan != .standardAnnual)
                if typeSize.isAccessibilitySize { billingAndLegal }
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)
            .padding(.bottom, AppTheme.Space.md)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(AppTheme.Color.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.canvas, bottomPadding: AppTheme.Space.xs) {
                PrimaryButton(
                    title: PaywallCopy.primaryCTATitle(plan: selectedPlan, trialDays: EntitlementState.trialLengthDays),
                    accessibilityID: "paywall-start-trial",
                    isEnabled: !isRestoring,
                    isLoading: isPurchasing,
                    loadingTitle: "Completing purchase…"
                ) {
                    Task { await startPurchase() }
                }
                if !typeSize.isAccessibilitySize { billingAndLegal }
            }
            .environment(\.primaryButtonKind, .emerald)
        }
        .overlay(alignment: .topTrailing) {
            CloseIconButton(accessibilityID: "paywall-close", action: presentRescueOrFinish)
                .padding(.trailing, AppTheme.Space.md)
                .padding(.top, AppTheme.Space.sm)
        }
    }

    private var billingAndLegal: some View {
        VStack(spacing: 0) {
            SteadyText(
                purchaseError ?? disclosure(for: selectedPricing),
                sizing: PricingCatalog.paidPlans.map(disclosure(for:))
            )
            .font(AppTheme.Typography.paywallFooter)
            .foregroundStyle(purchaseError == nil ? AppTheme.Color.textSecondary : AppTheme.Color.negative)
            .multilineTextAlignment(.center)
            .padding(.top, AppTheme.Space.xs)
            .accessibilityIdentifier(purchaseError == nil ? "paywall-billing-disclosure" : "paywall-purchase-error")
            PaywallFooterLinks(legalDocument: $legalDocument, onRestore: restore)
        }
    }

    private func scanContext(_ context: ScanPaywallContext) -> some View {
        let watch = context.identification
        return HStack(spacing: AppTheme.Space.lg) {
            WatchArtworkView(
                brand: watch.brand,
                reference: watch.referenceNumber,
                slug: watch.catalogID,
                picture: watch.scan.map { appState.picture(for: $0) },
                ownPhoto: context.photoData,
                size: 112,
                ownPhotoSize: 92,
                presentation: .plain
            )
            .frame(width: 86, height: 112)
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                Text(WatchNameFormatting.displayTitle(brand: watch.brand, model: watch.model))
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Text("Compare listings and see a current asking-price range.")
                    .font(AppTheme.Typography.feedMeta)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .lineSpacing(3)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("paywall-scan-watch")
    }

    private var selectedPricing: PricingCatalog.PlanPricing {
        PricingCatalog.pricing(for: selectedPlan) ?? PricingCatalog.annual
    }

    private func timeline(for pricing: PricingCatalog.PlanPricing, offer: EntitlementState.Offer = .listPrice) -> [PaywallCopy.TimelineStep] {
        let priced = pricing.offerPricing(offer)
        return PaywallCopy.timeline(
            trialDays: EntitlementState.trialLengthDays,
            billedDisplay: pricing.period == .monthly ? priced.monthlyDisplay : priced.annualDisplay
        )
    }

    private func disclosure(for pricing: PricingCatalog.PlanPricing) -> String {
        PaywallCopy.billingDisclosure(
            trialDays: EntitlementState.trialLengthDays,
            period: pricing.period,
            monthlyDisplay: pricing.list.monthlyDisplay,
            annualDisplay: pricing.list.annualDisplay
        )
    }

    private var title: String {
        if placement == .scanPrice { return "What’s it worth?" }
        let answers = appState.onboarding.answers
        return PaywallCopy.title(goal: answers.watchIntent == .want ? .nextGrail : answers.goal)
    }

    /// The favorite brand's watch in front of four other icons.
    private var fanWatches: [SampleWatchReference] {
        let icons = [
            SampleWatchCatalog.rolexSubmariner, SampleWatchCatalog.omegaSpeedmaster, SampleWatchCatalog.cartierSantos,
            SampleWatchCatalog.patekNautilus, SampleWatchCatalog.tudorBlackBay58
        ]
        guard let favorite = appState.onboarding.answers.favoriteSample else { return icons }
        return [favorite] + icons.filter { $0.id != favorite.id }.prefix(4)
    }

    private var featureGateCopy: String {
        PaywallCopy.featureGateCopy(
            planName: appState.entitlementState.plan.displayName,
            watchLimit: appState.entitlementState.watchLimit
        )
    }

    private func presentRescueOrFinish() {
        if placement == .scanPrice {
            finishFree()
            return
        }
        if PaywallFlow.destinationAfterPrimaryClose(rescueOfferedThisSession: rescueOfferedThisSession) == .free {
            finishFree()
            return
        }
        rescueOfferedThisSession = true
        withAnimation(reduceMotion ? AppTheme.Motion.quick : .easeIn(duration: 0.42)) { showingRescue = true }
        selectedPlan = .standardAnnual
        appState.track(
            "rescue_paywall_viewed",
            properties: [
                "placement": placement.rawValue,
                "plan": EntitlementState.Plan.standardAnnual.rawValue
            ]
        )
    }

    private func claimRescue() {
        Task { await claimRescuePurchase() }
    }

    private func startPurchase() async {
        guard !isPurchasing, !isRestoring else { return }
        isPurchasing = true
        purchaseError = nil
        let succeeded = await appState.purchase(plan: selectedPlan, offer: .listPrice)
        isPurchasing = false
        if succeeded {
            onFinished()
        } else {
            purchaseError = appState.lastPurchaseError
        }
    }

    private func claimRescuePurchase() async {
        guard !isPurchasing, !isRestoring else { return }
        isPurchasing = true
        purchaseError = nil
        let succeeded = await appState.purchase(plan: .standardAnnual, offer: .rescue)
        isPurchasing = false
        if succeeded {
            onFinished()
        } else {
            purchaseError = appState.lastPurchaseError
        }
    }

    private func finishFree() {
        if showingRescue {
            appState.track(
                "rescue_offer_declined",
                properties: ["placement": placement.rawValue]
            )
        }
        // Closing the paywall never drops a plan the collector already has.
        if appState.entitlementState.plan == .free {
            appState.continueFree()
        }
        onFinished()
    }

    private func restore() {
        Task { await restorePurchases() }
    }

    private func restorePurchases() async {
        guard !isPurchasing, !isRestoring else { return }
        isRestoring = true
        purchaseError = nil
        let succeeded = await appState.restorePurchasesFromStore()
        isRestoring = false
        if succeeded {
            onFinished()
        } else {
            purchaseError = appState.lastPurchaseError
        }
    }
}
