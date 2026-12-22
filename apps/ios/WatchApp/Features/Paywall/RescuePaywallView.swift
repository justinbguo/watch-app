import SwiftUI

struct RescuePaywallView: View {
    let placement: PaywallPlacement
    @Binding var legalDocument: PaywallLegalDocument?
    var onClaim: () -> Void
    var onContinueFree: () -> Void
    var onRestore: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CloseIconButton(accessibilityID: "rescue-close") {
                    onContinueFree()
                }
            }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.sm)
            .padding(.bottom, AppTheme.Space.xs)
            .background(AppTheme.Color.canvas)

            ScrollView {
                VStack(alignment: .center, spacing: AppTheme.Space.md) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 0.86, green: 0.74, blue: 0.42).opacity(0.42),
                                        AppTheme.Color.accent.opacity(0.22),
                                        Color.clear
                                    ],
                                    center: .center,
                                    startRadius: 12,
                                    endRadius: 150
                                )
                            )
                            .frame(width: 260, height: 260)
                        Image("rescue-gift-3d")
                            .renderingMode(.original)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 188, height: 188)
                            .accessibilityIdentifier("rescue-gift")
                            .accessibilityHidden(true)
                    }
                    .padding(.top, AppTheme.Space.xs)

                    Text("\(PricingCatalog.rescueDiscountPercent)% off")
                        .font(AppTheme.Typography.captionEmphasis)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.buttonLabel)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, AppTheme.Space.md)
                        .padding(.vertical, AppTheme.Space.xs)
                        .background {
                            SoftEnamelFill(kind: .emerald, shape: .capsule, isPressed: false)
                        }
                        .accessibilityIdentifier("rescue-save-badge")

                    Text("A welcome gift for your collection")
                        .font(AppTheme.Typography.display)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("rescue-title")

                    VStack(spacing: AppTheme.Space.xxs) {
                        Text(PricingCatalog.annual.rescue.monthlyDisplay)
                            .font(AppTheme.Typography.moneyLarge)
                            .tracking(AppTheme.Tracking.hero)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .accessibilityIdentifier("rescue-annual-monthly")
                        Text("Billed annually at \(PricingCatalog.annual.rescue.annualDisplay)")
                            .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .accessibilityIdentifier("rescue-annual")
                        Text(PricingCatalog.annual.list.annualDisplay)
                            .font(AppTheme.Typography.mono(size: 14, weight: .medium))
                            .tracking(AppTheme.Tracking.numeric)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                            .strikethrough()
                    }

                    if placement == .featureGate {
                        Text("You can also continue on Free, which holds 3 watches.")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        rescueValueRow(icon: StyleAIconName.collectionWatch, title: "Hold 10 watches on Annual")
                        rescueValueRow(icon: StyleAIconName.priceChart, title: "Keep private value history")
                        rescueValueRow(icon: StyleAIconName.scannerCamera, title: "Scan and confirm references")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, AppTheme.Space.xs)

                    PrimaryButton(title: "Claim 35% off", accessibilityID: "rescue-claim") {
                        onClaim()
                    }

                    Text(billingDisclosure)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("rescue-billing-disclosure")

                    SecondaryButton(title: "Continue free", accessibilityID: "rescue-continue-free") {
                        onContinueFree()
                    }

                    TextLinkButton(title: "Restore Purchases", accessibilityID: "rescue-restore") {
                        onRestore()
                    }

                    Text("Payment is charged to your Apple ID. The first year uses the rescue rate, then Annual renews at the regular yearly price until cancelled.")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    PaywallLegalLinks(legalDocument: $legalDocument)
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.top, AppTheme.Space.sm)
                .padding(.bottom, AppTheme.Space.lg)
            }
            .scrollIndicators(.hidden)
        }
        .watchScreenBackground()
    }

    private var billingDisclosure: String {
        let pricing = PricingCatalog.annual
        return "First year \(pricing.rescue.annualDisplay) (\(pricing.rescue.monthlyDisplay)), then \(pricing.list.annualDisplay). Auto-renews until cancelled."
    }

    private func rescueValueRow(icon: String, title: String) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            StyleAIcon(name: icon, size: 36)
            Text(title)
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .tactileCard()
    }
}
