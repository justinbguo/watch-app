import SwiftUI

struct RescuePaywallView: View {
    let placement: PaywallPlacement
    @Binding var legalDocument: PaywallLegalDocument?
    var onClaim: () -> Void
    var onContinueFree: () -> Void
    var onRestore: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.md) {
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
                    .font(AppTheme.Typography.title)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("rescue-title")

                Text("A one-time \(PricingCatalog.rescueDiscountPercent)% offer on Annual if you want the full collection without paying the regular yearly rate.")
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if placement == .featureGate {
                    Text("You can also continue on Free, which holds 3 watches.")
                        .font(AppTheme.Typography.callout)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }

                PaywallPlanCard(
                    pricing: PricingCatalog.annual,
                    offer: .rescue,
                    isSelected: true,
                    accessibilityID: "rescue-annual"
                ) {}

                PrimaryButton(title: "Claim Annual offer", accessibilityID: "rescue-claim") {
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

                Text("Payment is charged to your Apple ID. The first year uses the rescue rate, then Annual renews at the regular yearly price until cancelled.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                PaywallLegalLinks(legalDocument: $legalDocument)
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.lg)
        }
        .watchScreenBackground()
    }

    private var billingDisclosure: String {
        let pricing = PricingCatalog.annual
        return "First year \(pricing.rescue.annualDisplay) (\(pricing.rescue.monthlyDisplay)), then \(pricing.list.annualDisplay). Auto-renews until cancelled."
    }
}
