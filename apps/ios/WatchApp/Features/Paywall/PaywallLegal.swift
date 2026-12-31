import SwiftUI

/// Collector-facing paywall copy. Lead with live prices; unlimited watches are a bonus.
enum PaywallCopy {
    static let defaultTitle = "Room for the whole collection"
    static let startTrialPrefix = "Start"
    static let restorePurchases = "Restore Purchases"
    static let terms = "Terms"
    static let privacy = "Privacy"
    static let footerSeparator = "·"

    static let valueLine = "See live prices for every watch you own. Unlimited watches are included."

    static func title(goal: CollectorGoal?) -> String {
        switch goal {
        case .trackValue: return "Know what every watch is worth"
        case .fairPrice: return "Know the value of every watch you buy"
        case .nextGrail: return "Make room for the next grail"
        case .sellRight: return "Know your price before you sell"
        case .community: return "Show collectors the whole box"
        case .insurance: return "A record of every watch you own"
        case .boxAndPapers: return "Keep papers for every watch you own"
        case nil: return defaultTitle
        }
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
            TimelineStep(day: "Today", detail: "No watch limit. You pay nothing.", symbolName: "lock.open"),
            TimelineStep(
                day: TrialReminder.shortDate(reminder),
                detail: "A reminder, if you allow it.",
                symbolName: "bell"
            ),
            TimelineStep(
                day: TrialReminder.shortDate(billed),
                detail: "\(billedDisplay) unless you cancel.",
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
        period: PricingCatalog.BillingPeriod,
        monthlyDisplay: String,
        annualDisplay: String
    ) -> String {
        switch period {
        case .monthly:
            return "\(monthlyDisplay). Auto-renews until cancelled."
        case .annual:
            return "\(trialDays)-day free trial, then \(annualDisplay) (\(monthlyDisplay)). Auto-renews until cancelled."
        case .lifetime:
            return "\(annualDisplay) once. Does not auto-renew."
        }
    }

    static func primaryCTATitle(plan: EntitlementState.Plan, trialDays: Int) -> String {
        switch plan {
        case .lifetime:
            return "Unlock Lifetime"
        case .standardMonthly:
            return "Continue with Monthly"
        default:
            return startTrialTitle(trialDays: trialDays)
        }
    }

    static func rescueDisclosure(pricing: PricingCatalog.PlanPricing, trialDays: Int) -> String {
        "\(trialDays)-day free trial, then \(pricing.rescue.annualDisplay) for the first year and \(pricing.list.annualDisplay) after. Auto-renews until cancelled."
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

/// Annual is the visual focus. Monthly stays a quiet anchor, and Lifetime sits beside it.
struct PaywallPlanPicker: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var selection: EntitlementState.Plan

    var body: some View {
        VStack(spacing: AppTheme.Space.sm) {
            planCard(PricingCatalog.annual, accessibilityID: "paywall-annual")
            let layout = dynamicTypeSize >= .xLarge
                ? AnyLayout(VStackLayout(spacing: AppTheme.Space.md))
                : AnyLayout(HStackLayout(spacing: AppTheme.Space.sm))
            layout {
                planCard(PricingCatalog.monthly, accessibilityID: "paywall-monthly", quiet: true)
                planCard(PricingCatalog.lifetime, accessibilityID: "paywall-lifetime")
            }
        }
        // Room for the badge that sits on the top edge.
        .padding(.top, AppTheme.Space.xs)
    }

    private func planCard(
        _ pricing: PricingCatalog.PlanPricing,
        accessibilityID: String,
        quiet: Bool = false
    ) -> some View {
        PaywallPlanCard(
            pricing: pricing,
            isSelected: selection == pricing.plan,
            accessibilityID: accessibilityID,
            quiet: quiet
        ) {
            selection = pricing.plan
        }
    }
}

private struct PaywallPlanCard: View {
    let pricing: PricingCatalog.PlanPricing
    let isSelected: Bool
    var accessibilityID: String
    var quiet: Bool = false
    var action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                HStack {
                    Text(pricing.displayName)
                        .font(AppTheme.Typography.headline)
                        .tracking(AppTheme.Tracking.headline)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(isSelected ? AppTheme.Color.accent : AppTheme.Color.textTertiary)
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                }
                Text(pricing.period == .lifetime ? pricing.list.annualDisplay : pricing.list.monthlyDisplay)
                    .font(quiet ? AppTheme.Typography.headline : AppTheme.Typography.moneyPaywall)
                    .tracking(AppTheme.Tracking.numeric)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("\(accessibilityID)-monthly")
                // The amount charged. App Review wants it as easy to read as the monthly figure.
                Text(pricing.list.billedDisplay)
                    .font(AppTheme.Typography.mono(size: 13, weight: .semibold))
                    .tracking(AppTheme.Tracking.numeric)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("\(accessibilityID)-billed")
            }
            .foregroundStyle(AppTheme.Color.textPrimary)
            .padding(.horizontal, AppTheme.Space.sm)
            .padding(.top, AppTheme.Space.lg)
            .padding(.bottom, AppTheme.Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? AppTheme.Color.accentMuted : AppTheme.Color.canvas, in: shape)
            .overlay {
                if isSelected { shape.strokeBorder(AppTheme.Color.accent, lineWidth: 2) }
            }
            .overlay(alignment: .top) {
                if let badge = pricing.saveBadgeCopy {
                    Text(badge)
                        .font(AppTheme.Typography.captionEmphasis)
                        .foregroundStyle(AppTheme.Color.buttonLabel)
                        .fixedSize()
                        .padding(.horizontal, AppTheme.Space.sm)
                        .padding(.vertical, 4)
                        .background { FlatButtonFill(kind: .emerald, shape: .capsule, isPressed: false) }
                        .offset(y: -13)
                        .accessibilityIdentifier("\(accessibilityID)-save")
                }
            }
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityIdentifier(accessibilityID)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}

/// Text that keeps the height of its longest version, so the page holds still when the words change.
struct SteadyText: View {
    let text: String
    let sizing: [String]

    init(_ text: String, sizing: [String]) {
        self.text = text
        self.sizing = sizing
    }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(Array(sizing.enumerated()), id: \.offset) { _, option in
                Text(option).hidden().accessibilityHidden(true)
            }
            Text(text)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// What happens today, before the charge, and on the day of the charge, joined by a line.
struct PaywallTimeline: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let steps: [PaywallCopy.TimelineStep]
    /// The steps for every plan, so switching plans never changes the height.
    var sizing: [[PaywallCopy.TimelineStep]] = []

    private var isStacked: Bool { dynamicTypeSize >= .xLarge }

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        layout {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let mark = Image(systemName: step.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(index == 0 ? AppTheme.Color.buttonLabel : AppTheme.Color.accent)
                    .frame(width: 24, height: 24)
                    .background(index == 0 ? AppTheme.Color.buttonFill : AppTheme.Color.accentMuted, in: Circle())
                    .accessibilityHidden(true)
                Group {
                    if isStacked {
                        HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                            mark
                            words(step, index, alignment: .leading)
                        }
                    } else {
                        VStack(spacing: AppTheme.Space.xxs) {
                            mark
                                .frame(maxWidth: .infinity)
                                .background { connector(index) }
                            words(step, index, alignment: .center)
                                .padding(.horizontal, AppTheme.Space.xxs)
                        }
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

    /// Runs behind the marks from the first to the last.
    private func connector(_ index: Int) -> some View {
        HStack(spacing: 0) {
            Rectangle().opacity(index == 0 ? 0 : 1)
            Rectangle().opacity(index == steps.count - 1 ? 0 : 1)
        }
        .foregroundStyle(AppTheme.Color.accentMuted)
        .frame(height: 3)
    }

    private func words(_ step: PaywallCopy.TimelineStep, _ index: Int, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(step.day)
                .font(AppTheme.Typography.watchRowTitle)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
            SteadyText(step.detail, sizing: sizing.map { $0[index].detail })
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
    }
}
