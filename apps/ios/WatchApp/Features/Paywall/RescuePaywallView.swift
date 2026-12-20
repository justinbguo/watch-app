import SwiftUI

struct RescuePaywallView: View {
    let placement: PaywallPlacement
    @Binding var selectedPlan: EntitlementState.Plan
    @Binding var legalDocument: PaywallLegalDocument?
    var onClaim: () -> Void
    var onContinueFree: () -> Void
    var onRestore: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                HStack {
                    Spacer()
                    Button("Close") { onContinueFree() }
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("rescue-close")
                }

                PaywallWatchHero()

                Text("Save \(PricingCatalog.rescueDiscountPercent)%")
                    .font(AppTheme.Typography.captionEmphasis)
                    .foregroundStyle(AppTheme.Color.buttonLabel)
                    .padding(.horizontal, AppTheme.Space.sm)
                    .padding(.vertical, AppTheme.Space.xs)
                    .background(AppTheme.Color.buttonFill)
                    .clipShape(Capsule())
                    .accessibilityIdentifier("rescue-save-badge")

                Text("Keep the first year for less")
                    .font(AppTheme.Typography.display)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("rescue-title")

                Text("A one-time \(PricingCatalog.rescueDiscountPercent)% offer if you want the full collection without paying the regular yearly rate.")
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if placement == .featureGate {
                    Text("You can also continue on Free, which holds 3 watches.")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }

                ForEach(PricingCatalog.paidPlans, id: \.plan) { pricing in
                    PaywallPlanCard(
                        pricing: pricing,
                        offer: .rescue,
                        isSelected: selectedPlan == pricing.plan,
                        accessibilityID: pricing.plan == .standardAnnual ? "rescue-standard" : "rescue-premium"
                    ) {
                        selectedPlan = pricing.plan
                    }
                }

                rescuePriceSummary

                PrimaryButton(title: claimCTA, accessibilityID: "rescue-claim") {
                    onClaim()
                }

                Text(billingDisclosure)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("rescue-billing-disclosure")

                SecondaryButton(title: "Continue free", accessibilityID: "rescue-continue-free") {
                    onContinueFree()
                }

                TextLinkButton(title: "Restore Purchases", accessibilityID: "rescue-restore") {
                    onRestore()
                }
                .frame(maxWidth: .infinity)

                Text("Payment is charged to your Apple ID. The first year uses the rescue rate, then the plan renews at the regular yearly price until cancelled.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                PaywallLegalLinks(legalDocument: $legalDocument)
            }
            .padding(AppTheme.Space.lg)
            .padding(.bottom, AppTheme.Space.lg)
        }
        .watchScreenBackground()
    }

    private var selectedPricing: PricingCatalog.PlanPricing {
        PricingCatalog.pricing(for: selectedPlan) ?? PricingCatalog.standard
    }

    private var claimCTA: String {
        selectedPlan == .premiumAnnual ? "Claim Premium offer" : "Claim Standard offer"
    }

    private var billingDisclosure: String {
        let pricing = selectedPricing
        return "First year \(pricing.rescue.annualDisplay) (\(pricing.rescue.monthlyDisplay)), then \(pricing.list.annualDisplay). Auto-renews until cancelled."
    }

    private var rescuePriceSummary: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
                Text(selectedPricing.list.monthlyDisplay)
                    .font(AppTheme.Typography.title3)
                    .foregroundStyle(AppTheme.Color.textTertiary)
                    .strikethrough()
                    .accessibilityIdentifier("rescue-regular-monthly")
                Text(selectedPricing.rescue.monthlyDisplay)
                    .font(AppTheme.Typography.moneyLarge)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .monospacedDigit()
                    .tracking(AppTheme.Tracking.hero)
                    .accessibilityIdentifier("rescue-discount-monthly")
            }
            Text(selectedPricing.rescue.billedAnnuallyDisplay)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .accessibilityIdentifier("rescue-annual-disclosure")
            Text("Save \(selectedPricing.rescueSavingsDisplay) this year")
                .font(AppTheme.Typography.captionEmphasis)
                .foregroundStyle(AppTheme.Color.accent)
        }
        .accessibilityIdentifier("rescue-price-summary")
    }
}
