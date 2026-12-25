import SwiftUI

/// Collector-facing paywall copy. The paid plans add 7 watch slots and nothing else,
/// so every line here sells the room for more watches.
enum PaywallCopy {
    static let defaultTitle = "Room for the whole collection"
    static let startTrialPrefix = "Start"
    static let restorePurchases = "Restore Purchases"
    static let terms = "Terms"
    static let privacy = "Privacy"
    static let footerSeparator = "·"

    static let valueBullets = [
        "Hold 10 watches instead of 3",
        "Know what all of them are worth before you sell or trade"
    ]

    static func title(goal: CollectorGoal?) -> String {
        switch goal {
        case .trackValue: return "Know what every watch is worth"
        case .fairPrice: return "Know the value of every watch you buy"
        case .nextGrail: return "Make room for the next grail"
        case .boxAndPapers: return "Keep papers for every watch you own"
        case nil: return defaultTitle
        }
    }

    static func readyLine(name: String?, model: String, intent: WatchIntent) -> String {
        let saved = "\(model) is in your \(intent == .own ? "Collection" : "Wishlist")."
        guard let first = name?.split(separator: " ").first else { return "Your \(saved)" }
        return "\(first), your \(saved)"
    }

    struct TimelineStep: Identifiable, Equatable {
        var day: String
        var detail: String
        var symbolName: String

        var id: String { day }
    }

    /// Real dates, so the collector sees when the reminder and the first charge land.
    static func timeline(trialDays: Int, billedDisplay: String, now: Date = Date()) -> [TimelineStep] {
        let calendar = Calendar.current
        let billed = calendar.date(byAdding: .day, value: trialDays, to: now) ?? now
        let reminder = TrialReminder.fireDate(trialEndsAt: billed) ?? billed
        return [
            TimelineStep(day: "Today", detail: "All 10 slots open. You pay nothing.", symbolName: "lock.open"),
            TimelineStep(
                day: TrialReminder.shortDate(reminder),
                detail: "We remind you, if you allow notifications.",
                symbolName: "bell"
            ),
            TimelineStep(
                day: TrialReminder.shortDate(billed),
                detail: "\(billedDisplay) starts unless you cancel.",
                symbolName: "creditcard"
            )
        ]
    }

    static func featureGateCopy(planName: String, watchLimit: Int?) -> String {
        if let watchLimit {
            return "\(planName) holds \(watchLimit) watches. Upgrade to add another watch to your collection."
        }
        return "Upgrade to keep adding watches to your collection."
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
        .buttonStyle(QuietButtonStyle())
        .accessibilityIdentifier(accessibilityID)
    }
}

struct PaywallPlanCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
            cardLayout {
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
                    // The amount charged. App Review wants it as easy to read as the monthly figure.
                    Text(priced.billedDisplay)
                        .font(AppTheme.Typography.watchRowPrice)
                        .tracking(AppTheme.Tracking.numeric)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("\(accessibilityID)-billed")
                }
                if !isStacked {
                    Spacer(minLength: AppTheme.Space.sm)
                }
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
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.Color.accent)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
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

    /// Prices never shrink or clip, so large text stacks them under the plan name.
    private var isStacked: Bool { dynamicTypeSize >= .xLarge }

    private var cardLayout: AnyLayout {
        isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: AppTheme.Space.sm))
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
                FlatButtonFill(kind: .emerald, shape: .capsule, isPressed: false)
            }
    }
}

/// What happens today, before the charge, and on the day of the charge.
struct PaywallTimeline: View {
    let steps: [PaywallCopy.TimelineStep]

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            ForEach(steps) { step in
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.Space.sm) {
                    Image(systemName: step.symbolName)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.Color.accent)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.day)
                            .font(AppTheme.Typography.watchRowTitle)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                        Text(step.detail)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topLeading) {
            AccessibilityStageMarker(identifier: "paywall-timeline")
        }
    }
}
