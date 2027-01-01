import SwiftUI

struct PaywallView: View {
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
                    .background { WatchDetailStage().ignoresSafeArea() }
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
        OnboardingStagePage(stageMinimum: 88, footerPadding: AppTheme.Space.xs) {
            VStack(spacing: AppTheme.Space.sm) {
                OnboardingStageHeader(
                    title: title,
                    subtitle: placement == .featureGate ? featureGateCopy : PaywallCopy.valueLine,
                    titleID: "paywall-title",
                    titleFont: AppTheme.Typography.paywallHeadline,
                    titleTracking: AppTheme.Tracking.paywallHeadline
                )
                .padding(.leading, AppTheme.Space.lg)
                // Clears the close button.
                .padding(.trailing, AppTheme.TapTarget.minimum + AppTheme.Space.md)
                WatchFan(watches: fanWatches, front: $frontWatch, reach: 2)
                    .frame(minHeight: 64, maxHeight: 96)
                    .accessibilityLabel("Watches")
            }
        } sheet: {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                // Plan cards stay above the trial timeline so Monthly and Lifetime
                // remain fully visible above the sticky CTA on short phones.
                PaywallPlanPicker(selection: $selectedPlan)
                if selectedPlan == .standardAnnual {
                    PaywallTimeline(
                        steps: timeline(for: selectedPricing),
                        sizing: [timeline(for: PricingCatalog.annual), timeline(for: PricingCatalog.annual, offer: .rescue)]
                    )
                    // Keeps the one-line captions clear of the sticky trial CTA on short phones.
                    .padding(.bottom, AppTheme.Space.md)
                }
            }
        } footer: {
            PrimaryButton(
                title: PaywallCopy.primaryCTATitle(plan: selectedPlan, trialDays: EntitlementState.trialLengthDays),
                accessibilityID: "paywall-start-trial",
                isEnabled: !isRestoring,
                isLoading: isPurchasing
            ) {
                Task { await startPurchase() }
            }
            SteadyText(
                purchaseError ?? disclosure(for: selectedPricing),
                sizing: PricingCatalog.paidPlans.map(disclosure(for:))
            )
                .font(AppTheme.Typography.paywallFooter)
                .foregroundStyle(purchaseError == nil ? AppTheme.Color.textSecondary : AppTheme.WatchStage.destructive)
                .multilineTextAlignment(.center)
                .padding(.top, AppTheme.Space.xs)
                .accessibilityIdentifier(purchaseError == nil ? "paywall-billing-disclosure" : "paywall-purchase-error")
            PaywallFooterLinks(legalDocument: $legalDocument, onRestore: restore)
        }
        .overlay(alignment: .topTrailing) {
            CloseIconButton(accessibilityID: "paywall-close", action: presentRescueOrFinish)
                .environment(\.colorScheme, .dark)
                .padding(.trailing, AppTheme.Space.md)
        }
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
