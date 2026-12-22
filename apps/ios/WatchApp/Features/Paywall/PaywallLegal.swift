import SwiftUI

/// Collector-facing paywall copy. Wear logging is gone; keep value, cost, and
/// market tracking as the only collection nouns.
enum PaywallCopy {
    static let title = "Keep the full collection in view"
    static let subtitle = "Track value, cost, and the market in one private collection."
    static let startTrialPrefix = "Start"
    static let restorePurchases = "Restore Purchases"
    static let terms = "Terms"
    static let privacy = "Privacy"
    static let footerSeparator = "·"

    static let valueBullets = [
        "Private portfolio value over time.",
        "Monthly and Annual both hold 10 watches.",
        "Collection value stays private by default."
    ]

    static var allVisibleStrings: [String] {
        [
            title,
            subtitle,
            restorePurchases,
            terms,
            privacy
        ] + valueBullets
    }

    static func featureGateCopy(planName: String, watchLimit: Int?) -> String {
        if let watchLimit {
            return "\(planName) holds \(watchLimit) watches. Upgrade to add another watch to your collection."
        }
        return "Upgrade to keep adding watches to your collection."
    }

    static func goalCopy(
        favoriteBrand: String?,
        collectorGoal: String?,
        yearlyCollectTarget: String?,
        primaryFrustration: String?
    ) -> String? {
        if let brand = favoriteBrand, !brand.isEmpty {
            return "Built around \(brand)."
        }
        if let goal = collectorGoal, !goal.isEmpty {
            return "Built around what you told us: \(goal.lowercased())."
        }
        if let target = yearlyCollectTarget, !target.isEmpty {
            return "You set a goal of \(target) this year."
        }
        if let frustration = primaryFrustration, !frustration.isEmpty {
            return "Built around what you told us: \(frustration.lowercased())."
        }
        return nil
    }

    static func billingDisclosure(
        trialDays: Int,
        isMonthly: Bool,
        monthlyDisplay: String,
        annualDisplay: String
    ) -> String {
        if isMonthly {
            return "\(trialDays)-day free trial, then \(monthlyDisplay). Auto-renews until cancelled."
        }
        return "\(trialDays)-day free trial, then \(annualDisplay) (\(monthlyDisplay)). Auto-renews until cancelled."
    }

    static func startTrialTitle(trialDays: Int) -> String {
        "\(startTrialPrefix) \(trialDays)-day free trial"
    }

    static var mentionsWearHistory: Bool {
        let goalStrings = [
            goalCopy(favoriteBrand: "Rolex", collectorGoal: nil, yearlyCollectTarget: nil, primaryFrustration: nil),
            goalCopy(favoriteBrand: nil, collectorGoal: nil, yearlyCollectTarget: "2 watches", primaryFrustration: nil)
        ].compactMap { $0 }
        return (allVisibleStrings + goalStrings).contains { $0.localizedCaseInsensitiveContains("wear history") }
    }
}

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
            return "TimeBox is a local-first collection tool. Value estimates are not offers to buy or sell. Subscriptions renew until cancelled in Apple ID settings."
        case .privacy:
            return "Collection value stays private by default. Photos and notes remain on this device until a live account is connected. You can delete local data from Profile."
        }
    }
}

struct PaywallLegalDocumentSheet: View {
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss
    let document: PaywallLegalDocument

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack {
                Text(document.title)
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: "paywall-legal-close") {
                    WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
                }
            }
            Text(document.body)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PaywallLegalLinks: View {
    @Binding var legalDocument: PaywallLegalDocument?

    var body: some View {
        HStack(spacing: AppTheme.Space.md) {
            Button(PaywallCopy.terms) { legalDocument = .terms }
                .accessibilityIdentifier("paywall-terms")
            Button(PaywallCopy.privacy) { legalDocument = .privacy }
                .accessibilityIdentifier("paywall-privacy")
        }
        .font(AppTheme.Typography.caption)
        .foregroundStyle(AppTheme.Color.textSecondary)
        .frame(minHeight: AppTheme.TapTarget.minimum)
    }
}

struct PaywallFooterLinks: View {
    @Binding var legalDocument: PaywallLegalDocument?
    var onRestore: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.Space.xs) {
            footerButton(PaywallCopy.restorePurchases, accessibilityID: "paywall-restore", action: onRestore)
            footerDot
            footerButton(PaywallCopy.terms, accessibilityID: "paywall-terms") {
                legalDocument = .terms
            }
            footerDot
            footerButton(PaywallCopy.privacy, accessibilityID: "paywall-privacy") {
                legalDocument = .privacy
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: AppTheme.TapTarget.minimum)
    }

    private var footerDot: some View {
        Text(PaywallCopy.footerSeparator)
            .font(AppTheme.Typography.paywallFooter)
            .foregroundStyle(AppTheme.Color.textTertiary)
            .accessibilityHidden(true)
    }

    private func footerButton(_ title: String, accessibilityID: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppTheme.Typography.paywallFooter)
                .foregroundStyle(AppTheme.Color.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .accessibilityIdentifier(accessibilityID)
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
                            .tracking(AppTheme.Tracking.headline)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .layoutPriority(2)
                        if offer == .listPrice, let badge = pricing.saveBadgeCopy {
                            savePill(badge)
                                .layoutPriority(1)
                                .accessibilityIdentifier("\(accessibilityID)-save")
                        }
                        if offer == .rescue {
                            savePill("Save \(PricingCatalog.rescueDiscountPercent)%")
                        }
                    }
                    Text(priced.billedDisplay)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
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
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityIdentifier("\(accessibilityID)-monthly")
                }
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppTheme.Color.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(minHeight: 72)
            .frame(maxWidth: .infinity, alignment: .leading)
            .paywallPlanSurface(isSelected: isSelected, isAnchor: pricing.plan == .standardMonthly && offer == .listPrice)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    private var priced: PricingCatalog.OfferPricing {
        pricing.offerPricing(offer)
    }

    private func savePill(_ title: String) -> some View {
        Text(title)
            .font(AppTheme.Typography.captionEmphasis)
            .foregroundStyle(AppTheme.Color.buttonLabel)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.vertical, 4)
            .background {
                SoftEnamelFill(kind: .emerald, shape: .capsule, isPressed: false)
            }
    }
}

struct PaywallWatchHero: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            AppTheme.Color.accent.opacity(0.28),
                            AppTheme.Color.emerald.opacity(0.12),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 16,
                        endRadius: 150
                    )
                )
                .frame(width: 280, height: 220)
                .accessibilityHidden(true)

            HStack(spacing: -AppTheme.Layout.paywallHeroOverlap) {
                WatchArtworkView(
                    sample: SampleWatchCatalog.omegaSpeedmaster,
                    size: AppTheme.Layout.paywallHeroFlank,
                    presentation: .plain
                )
                .rotationEffect(.degrees(-14))
                .offset(y: 10)
                WatchArtworkView(
                    sample: SampleWatchCatalog.rolexSubmariner,
                    size: AppTheme.Layout.paywallHeroCenter,
                    presentation: .plain
                )
                .offset(y: -8)
                .zIndex(1)
                WatchArtworkView(
                    sample: SampleWatchCatalog.cartierSantos,
                    size: AppTheme.Layout.paywallHeroFlank,
                    presentation: .plain
                )
                .rotationEffect(.degrees(14))
                .offset(y: 10)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppTheme.Space.xs)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "paywall-hero-watches")
        }
        .accessibilityHidden(true)
    }
}
