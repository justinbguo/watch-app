import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var appState: AppState
    let placement: PaywallPlacement
    var onFinished: () -> Void

    @State private var selectedPlan: EntitlementState.Plan = .standardAnnual
    @State private var legalDocument: LegalDocument?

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

                Text("Payment is charged to your Apple ID. Subscriptions auto-renew until cancelled.")
                    .font(Tokens.Typography.caption)
                    .foregroundStyle(Tokens.Color.textSecondary)

                HStack(spacing: Tokens.Space.md) {
                    Button("Terms") { legalDocument = .terms }
                        .accessibilityIdentifier("paywall-terms")
                    Button("Privacy") { legalDocument = .privacy }
                        .accessibilityIdentifier("paywall-privacy")
                }
                .font(Tokens.Typography.caption)
                .foregroundStyle(Tokens.Color.textSecondary)
                .frame(minHeight: Tokens.TapTarget.minimum)
            }
            .padding(Tokens.Space.lg)
            .padding(.bottom, Tokens.Space.lg)
        }
        .watchScreenBackground()
        .sheet(item: $legalDocument) { document in
            LegalDocumentSheet(document: document)
        }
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
            Haptics.selection()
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
                        selectedPlan == plan ? Tokens.Color.accent : Color.clear,
                        lineWidth: selectedPlan == plan ? 1.5 : 0
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(plan == .standardAnnual ? "paywall-standard" : "paywall-premium")
    }
}

private enum LegalDocument: String, Identifiable {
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
            return "Watch App is a local-first collection tool. Sample values are estimates, not offers to buy or sell. Subscriptions renew until cancelled in Apple ID settings."
        case .privacy:
            return "Collection value stays private by default. Photos and notes remain on this device until a live account is connected. You can delete local data from Profile."
        }
    }
}

private struct LegalDocumentSheet: View {
    @Environment(\.dismiss) private var dismiss
    let document: LegalDocument

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(document.body)
                    .font(Tokens.Typography.body)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Tokens.Space.lg)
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
