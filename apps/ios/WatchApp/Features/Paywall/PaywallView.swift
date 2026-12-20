import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var appState: AppState
    let placement: PaywallPlacement
    var onFinished: () -> Void

    @State private var selectedPlan: EntitlementState.Plan = .standardAnnual

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.lg) {
                HStack {
                    OverlineLabel(text: "Membership")
                    Spacer()
                    Button("Close") { continueFree() }
                        .font(Tokens.Typography.callout)
                        .foregroundStyle(Tokens.Color.textSecondary)
                        .accessibilityIdentifier("paywall-close")
                }

                Text("Keep the full collection in view")
                    .font(Tokens.Typography.display)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall-title")

                if placement == .featureGate {
                    Text(featureGateCopy)
                        .font(Tokens.Typography.body)
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .accessibilityIdentifier("paywall-limit-context")
                }

                Text("Start with a \(EntitlementState.trialLengthDays)-day free trial. We will remind you before it ends. Cancel anytime.")
                    .font(Tokens.Typography.body)
                    .foregroundStyle(Tokens.Color.textSecondary)

                planCard(
                    plan: .standardAnnual,
                    title: "Standard",
                    detail: "Up to 10 watches",
                    price: "$120 / year",
                    footnote: "About $10 a month · 7-day free trial"
                )

                planCard(
                    plan: .premiumAnnual,
                    title: "Premium",
                    detail: "For 10+ watches, unlimited",
                    price: "$360 / year",
                    footnote: "About $30 a month · 7-day free trial"
                )

                PrimaryButton(title: trialCTA, accessibilityID: "paywall-start-trial") {
                    appState.startTrial(plan: selectedPlan)
                    onFinished()
                }

                SecondaryButton(title: "Continue Free", accessibilityID: "paywall-continue-free") {
                    continueFree()
                }

                TextLinkButton(title: "Restore Purchases", accessibilityID: "paywall-restore") {
                    appState.restorePurchases()
                    onFinished()
                }
                .frame(maxWidth: .infinity)

                Text("Payment is charged to your Apple ID. Subscriptions auto-renew until cancelled. Trial length is a placeholder until the product decision is locked.")
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)

                HStack(spacing: Tokens.Space.md) {
                    Text("Terms")
                    Text("Privacy")
                }
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textSecondary)
            }
            .padding(Tokens.Space.lg)
        }
        .watchScreenBackground()
        .onAppear {
            if placement != .onboardingEnd {
                appState.track("paywall_viewed", properties: ["placement": placement.rawValue])
            }
        }
    }

    private var trialCTA: String {
        selectedPlan == .premiumAnnual ? "Start Premium trial" : "Start Standard trial"
    }

    private var featureGateCopy: String {
        let plan = appState.entitlementState.plan.displayName
        if let limit = appState.entitlementState.watchLimit {
            return "\(plan) holds \(limit) watches. Upgrade to add another watch to your collection."
        }
        return "Upgrade to keep adding watches to your collection."
    }

    private func continueFree() {
        appState.continueFree()
        onFinished()
    }

    private func planCard(
        plan: EntitlementState.Plan,
        title: String,
        detail: String,
        price: String,
        footnote: String
    ) -> some View {
        Button {
            selectedPlan = plan
        } label: {
            Card {
                VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                    HStack {
                        Text(title)
                            .font(Tokens.Typography.title3)
                            .foregroundStyle(Tokens.Color.textPrimary)
                        Spacer()
                        Text(price)
                            .font(Tokens.Typography.headline.monospacedDigit())
                            .foregroundStyle(Tokens.Color.textPrimary)
                    }
                    Text(detail)
                        .font(Tokens.Typography.callout)
                        .foregroundStyle(Tokens.Color.textSecondary)
                    Text(footnote)
                        .font(Tokens.Typography.caption)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                    .stroke(
                        selectedPlan == plan ? Tokens.Color.textPrimary : Color.clear,
                        lineWidth: selectedPlan == plan ? 1.5 : 0
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(plan == .standardAnnual ? "paywall-standard" : "paywall-premium")
    }
}
