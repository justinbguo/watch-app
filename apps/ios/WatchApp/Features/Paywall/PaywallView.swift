import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var appState: AppState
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
            if placement != .onboardingEnd {
                appState.track("paywall_viewed", properties: ["placement": placement.rawValue])
            }
        }
        .animation(AppTheme.Motion.editorial, value: showingRescue)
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
            .padding(.top, AppTheme.Space.md)
            .padding(.bottom, AppTheme.Space.xs)

            ScrollView {
                VStack(alignment: .center, spacing: AppTheme.Space.sm) {
                    PaywallWatchHero()

                    Text(PaywallCopy.title)
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("paywall-title")

                    Text(PaywallCopy.subtitle)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("paywall-subtitle")

                    if placement == .featureGate {
                        Text(featureGateCopy)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("paywall-limit-context")
                    }

                    if let goalCopy {
                        Text(goalCopy)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("paywall-goal-copy")
                    }

                    VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                        ForEach(PaywallCopy.valueBullets, id: \.self) { bullet in
                            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                                Image(systemName: "checkmark")
                                    .font(AppTheme.Typography.captionEmphasis)
                                    .foregroundStyle(AppTheme.Color.accent)
                                    .padding(.top, 3)
                                Text(bullet)
                                    .font(AppTheme.Typography.callout)
                                    .foregroundStyle(AppTheme.Color.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("paywall-value-bullets")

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
                .padding(.horizontal, AppTheme.Space.md)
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
                    .foregroundStyle(AppTheme.Color.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall-billing-disclosure")

                PaywallFooterLinks(legalDocument: $legalDocument, onRestore: restore)
            }
            .padding(.horizontal, AppTheme.Space.md)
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

    private var featureGateCopy: String {
        PaywallCopy.featureGateCopy(
            planName: appState.entitlementState.plan.displayName,
            watchLimit: appState.entitlementState.watchLimit
        )
    }

    private var goalCopy: String? {
        PaywallCopy.goalCopy(
            favoriteBrand: appState.onboarding.answers.resolvedFavoriteBrand,
            collectorGoal: appState.onboarding.answers.collectorGoal,
            yearlyCollectTarget: appState.onboarding.answers.yearlyCollectTarget,
            primaryFrustration: appState.onboarding.answers.primaryFrustration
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
        appState.continueFree()
        onFinished()
    }

    private func restore() {
        appState.restorePurchases()
        onFinished()
    }
}
