import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let placement: PaywallPlacement
    var onFinished: () -> Void

    @State private var selectedPlan: EntitlementState.Plan = .standardAnnual
    @State private var legalDocument: PaywallLegalDocument?
    @State private var showingRescue = false
    @State private var rescueOfferedThisSession = false

    var body: some View {
        Group {
            if showingRescue {
                RescuePaywallView(
                    placement: placement,
                    legalDocument: $legalDocument,
                    onClaim: claimRescue,
                    onContinueFree: finishFree,
                    onRestore: restore
                )
            } else {
                primaryPaywall
            }
        }
        .watchScreenBackground()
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
        .animation(AppTheme.Motion.resolved(AppTheme.Motion.editorial, reduceMotion: reduceMotion), value: showingRescue)
    }

    private var primaryPaywall: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CloseIconButton(accessibilityID: "paywall-close") {
                    presentRescueOrFinish()
                }
            }
            .padding(.horizontal, AppTheme.Space.md)

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    if placement == .onboardingEnd, let ready = readyLine {
                        Text(ready)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("paywall-ready")
                    }
                    HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                        Text(title)
                            .font(AppTheme.Typography.stepTitle)
                            .tracking(AppTheme.Tracking.title)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("paywall-title")
                        if !dynamicTypeSize.isAccessibilitySize {
                            watchArtwork
                        }
                    }

                    if placement == .featureGate {
                        Text(featureGateCopy)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("paywall-limit-context")
                    }

                    VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                        ForEach(PaywallCopy.valueBullets, id: \.self) { bullet in
                            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(AppTheme.Color.accent)
                                    .frame(width: 20)
                                    .accessibilityHidden(true)
                                Text(bullet)
                                    .font(AppTheme.Typography.callout)
                                    .foregroundStyle(AppTheme.Color.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .background(alignment: .topLeading) {
                        AccessibilityStageMarker(identifier: "paywall-value-bullets")
                    }

                    PaywallTimeline(steps: PaywallCopy.timeline(
                        trialDays: EntitlementState.trialLengthDays,
                        billedDisplay: selectedPricing.period == .monthly
                            ? selectedPricing.list.monthlyDisplay
                            : selectedPricing.list.annualDisplay
                    ))

                    ForEach(PricingCatalog.paidPlans, id: \.plan) { pricing in
                        PaywallPlanCard(
                            pricing: pricing,
                            offer: .listPrice,
                            isSelected: selectedPlan == pricing.plan,
                            accessibilityID: pricing.plan == .standardAnnual ? "paywall-annual" : "paywall-monthly"
                        ) {
                            selectedPlan = pricing.plan
                        }
                    }
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.bottom, AppTheme.Space.md)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: AppTheme.Space.xs) {
                PrimaryButton(
                    title: PaywallCopy.startTrialTitle(trialDays: EntitlementState.trialLengthDays),
                    accessibilityID: "paywall-start-trial"
                ) {
                    appState.startTrial(plan: selectedPlan, offer: .listPrice)
                    onFinished()
                }

                Text(billingDisclosure)
                    .font(AppTheme.Typography.paywallFooter)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall-billing-disclosure")

                PaywallFooterLinks(legalDocument: $legalDocument, onRestore: restore)
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.md)
        }
        .scrollIndicators(.hidden)
    }

    private var selectedPricing: PricingCatalog.PlanPricing {
        PricingCatalog.pricing(for: selectedPlan) ?? PricingCatalog.annual
    }

    private var billingDisclosure: String {
        let priced = selectedPricing.list
        return PaywallCopy.billingDisclosure(
            trialDays: EntitlementState.trialLengthDays,
            isMonthly: selectedPricing.period == .monthly,
            monthlyDisplay: priced.monthlyDisplay,
            annualDisplay: priced.annualDisplay
        )
    }

    private var title: String {
        let answers = appState.onboarding.answers
        return PaywallCopy.title(goal: answers.watchIntent == .want ? .nextGrail : answers.goal)
    }

    private var readyLine: String? {
        let answers = appState.onboarding.answers
        return answers.firstWatch.map {
            PaywallCopy.readyLine(name: answers.name, model: $0.model, intent: answers.watchIntent)
        }
    }

    /// The collector's own watch when there is one.
    @ViewBuilder
    private var watchArtwork: some View {
        let size = AppTheme.Layout.paywallWatch
        if let sample = appState.onboarding.answers.firstWatch {
            CatalogWatchArtwork(sample: sample, size: size)
        } else if let watch = appState.watches.first {
            WatchArtworkView(watch: watch, size: size, presentation: .plain)
        } else {
            CatalogWatchArtwork(sample: SampleWatchCatalog.rolexSubmariner, size: size)
        }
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
        showingRescue = true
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
        appState.startTrial(plan: .standardAnnual, offer: .rescue)
        onFinished()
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
        appState.restorePurchases()
        onFinished()
    }
}
