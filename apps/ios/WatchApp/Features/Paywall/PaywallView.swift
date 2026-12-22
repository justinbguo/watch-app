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
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                HStack {
                    Spacer()
                    CloseIconButton(accessibilityID: "paywall-close") {
                        presentRescueOrFinish()
                    }
                }

                PaywallWatchHero()

                Text("Keep the full collection in view")
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall-title")

                if placement == .featureGate {
                    Text(featureGateCopy)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("paywall-limit-context")
                }

                if let goalCopy {
                    Text(goalCopy)
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("paywall-goal-copy")
                }

                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    ForEach(valueBullets, id: \.self) { bullet in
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
                .accessibilityIdentifier("paywall-value-bullets")

                Text("Start with a \(EntitlementState.trialLengthDays)-day free trial. We will remind you before it ends. Cancel anytime.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)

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

                PrimaryButton(title: "Start \(EntitlementState.trialLengthDays)-day free trial", accessibilityID: "paywall-start-trial") {
                    appState.startTrial(plan: selectedPlan, offer: .listPrice)
                    onFinished()
                }

                Text(billingDisclosure)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall-billing-disclosure")

                TextLinkButton(title: "Restore Purchases", accessibilityID: "paywall-restore") {
                    restore()
                }
                .frame(maxWidth: .infinity)

                Text("Payment is charged to your Apple ID. Subscriptions auto-renew until cancelled.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)

                PaywallLegalLinks(legalDocument: $legalDocument)
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.lg)
        }
        .scrollIndicators(.hidden)
    }

    private var selectedPricing: PricingCatalog.PlanPricing {
        PricingCatalog.pricing(for: selectedPlan) ?? PricingCatalog.annual
    }

    private var billingDisclosure: String {
        let priced = selectedPricing.list
        if selectedPricing.period == .monthly {
            return "\(EntitlementState.trialLengthDays)-day free trial, then \(priced.monthlyDisplay). Auto-renews until cancelled."
        }
        return "\(EntitlementState.trialLengthDays)-day free trial, then \(priced.annualDisplay) (\(priced.monthlyDisplay)). Auto-renews until cancelled."
    }

    private var featureGateCopy: String {
        let plan = appState.entitlementState.plan.displayName
        if let limit = appState.entitlementState.watchLimit {
            return "\(plan) holds \(limit) watches. Upgrade to add another watch to your collection."
        }
        return "Upgrade to keep adding watches to your collection."
    }

    private var goalCopy: String? {
        if let brand = appState.onboarding.answers.resolvedFavoriteBrand, !brand.isEmpty {
            return "Built around \(brand). Keep value, cost, and wear history together as the collection grows."
        }
        if let goal = appState.onboarding.answers.collectorGoal, !goal.isEmpty {
            return "Built around what you told us: \(goal.lowercased())."
        }
        if let target = appState.onboarding.answers.yearlyCollectTarget, !target.isEmpty {
            return "You set a goal of \(target) this year. Keep value, cost, and wear history together as the collection grows."
        }
        if let frustration = appState.onboarding.answers.primaryFrustration, !frustration.isEmpty {
            return "Built around what you told us: \(frustration.lowercased())."
        }
        return nil
    }

    private var valueBullets: [String] {
        [
            "Private portfolio value over time.",
            "Monthly and Annual both hold 10 watches.",
            "Collection value stays private by default."
        ]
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
