import SwiftUI

enum PaywallLegalDocument: String, Identifiable {
    case terms
    case privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .terms: return "Terms"
        case .privacy: return "Privacy"
        }
    }

    var body: String {
        switch self {
        case .terms:
            return "Watch App is a local-first collection tool. Value estimates are not offers to buy or sell. Subscriptions renew until cancelled in Apple ID settings."
        case .privacy:
            return "Collection value stays private by default. Photos and notes remain on this device until a live account is connected. You can delete local data from Profile."
        }
    }
}

struct PaywallLegalDocumentSheet: View {
    @Environment(\.dismiss) private var dismiss
    let document: PaywallLegalDocument

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(document.body)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(AppTheme.Space.lg)
            }
            .watchScreenBackground()
            .navigationTitle(document.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("paywall-legal-close")
                }
            }
        }
    }
}

struct PaywallLegalLinks: View {
    @Binding var legalDocument: PaywallLegalDocument?

    var body: some View {
        HStack(spacing: AppTheme.Space.md) {
            Button("Terms") { legalDocument = .terms }
                .accessibilityIdentifier("paywall-terms")
            Button("Privacy") { legalDocument = .privacy }
                .accessibilityIdentifier("paywall-privacy")
        }
        .font(AppTheme.Typography.caption)
        .foregroundStyle(AppTheme.Color.textSecondary)
        .frame(minHeight: AppTheme.TapTarget.minimum)
    }
}

struct PaywallPlanCard: View {
    let pricing: PricingCatalog.PlanPricing
    let offer: EntitlementState.Offer
    let isSelected: Bool
    var accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(alignment: .center, spacing: AppTheme.Space.sm) {
                VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text(pricing.displayName)
                            .font(AppTheme.Typography.headline)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        if offer == .listPrice, let badge = pricing.saveBadgeCopy {
                            Text(badge)
                                .font(AppTheme.Typography.captionEmphasis)
                                .foregroundStyle(AppTheme.Color.buttonLabel)
                                .padding(.horizontal, AppTheme.Space.xs)
                                .padding(.vertical, 3)
                                .background(AppTheme.Color.buttonFill)
                                .clipShape(Capsule())
                                .accessibilityIdentifier("\(accessibilityID)-save")
                        }
                        if offer == .rescue {
                            Text("Save \(PricingCatalog.rescueDiscountPercent)%")
                                .font(AppTheme.Typography.captionEmphasis)
                                .foregroundStyle(AppTheme.Color.buttonLabel)
                                .padding(.horizontal, AppTheme.Space.xs)
                                .padding(.vertical, 3)
                                .background(AppTheme.Color.buttonFill)
                                .clipShape(Capsule())
                        }
                    }
                    Text(priced.billedDisplay)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("\(accessibilityID)-billed")
                }
                Spacer(minLength: AppTheme.Space.sm)
                VStack(alignment: .trailing, spacing: AppTheme.Space.xxs) {
                    if offer == .rescue {
                        Text(pricing.list.monthlyDisplay)
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textTertiary)
                            .strikethrough()
                    }
                    Text(priced.monthlyDisplay)
                        .font(AppTheme.Typography.moneyPaywall)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .monospacedDigit()
                        .tracking(AppTheme.Tracking.numeric)
                        .accessibilityIdentifier("\(accessibilityID)-monthly")
                }
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(minHeight: 72)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.Color.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                    .stroke(
                        isSelected ? AppTheme.Color.accent : AppTheme.Color.hairline,
                        lineWidth: isSelected ? 2 : AppTheme.Stroke.hairline
                    )
            )
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    private var priced: PricingCatalog.OfferPricing {
        pricing.offerPricing(offer)
    }

}

struct PaywallWatchHero: View {
    var body: some View {
        HStack(spacing: -22) {
            WatchArtworkView(sample: SampleWatchCatalog.omegaSpeedmaster, size: 72, presentation: .plain)
                .rotationEffect(.degrees(-8))
            WatchArtworkView(sample: SampleWatchCatalog.rolexSubmariner, size: 92, presentation: .plain)
                .zIndex(1)
            WatchArtworkView(sample: SampleWatchCatalog.cartierSantos, size: 72, presentation: .plain)
                .rotationEffect(.degrees(8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppTheme.Space.xs)
        .accessibilityIdentifier("paywall-hero-watches")
        .accessibilityHidden(true)
    }
}
