import SwiftUI

/// Shared frame for a question step: headline at the top, scrolling content, pinned footer.
struct OnboardingStepPage<Content: View, Footer: View>: View {
    let title: String
    var subtitle: String?
    var titleID: String
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    Text(title)
                        .font(AppTheme.Typography.stepTitle)
                        .tracking(AppTheme.Tracking.title)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(titleID)
                    if let subtitle {
                        Text(subtitle)
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.lg)
            .padding(.bottom, AppTheme.Space.md)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.canvas) { footer }
        }
    }
}

/// Opaque dock, so scrolled content never shows below the button.
struct OnboardingFooter<Content: View>: View {
    var background: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: AppTheme.Space.xxs) { content }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, AppTheme.Space.xs)
            .frame(maxWidth: .infinity)
            .background(background.ignoresSafeArea(edges: .bottom))
    }
}

/// Watch on the green stage over a rounded sheet. Welcome and the value screen share it.
struct OnboardingStagePage<Stage: View, Sheet: View, Footer: View>: View {
    @ViewBuilder var stage: Stage
    @ViewBuilder var sheet: Sheet
    @ViewBuilder var footer: Footer

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    stage
                        .frame(
                            minHeight: AppTheme.Layout.onboardingStageWatchMinimum,
                            maxHeight: .infinity
                        )
                        .padding(.vertical, AppTheme.Space.md)
                    sheet
                        .padding(.horizontal, AppTheme.Space.lg)
                        .padding(.top, AppTheme.Space.lg)
                        .padding(.bottom, AppTheme.Space.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            UnevenRoundedRectangle(
                                topLeadingRadius: AppTheme.WatchStage.sheetRadius,
                                topTrailingRadius: AppTheme.WatchStage.sheetRadius,
                                style: .continuous
                            )
                            .fill(AppTheme.Color.surface)
                        }
                }
                .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.surface) { footer }
        }
    }
}

/// Catalog render, or the maker's logo when the catalog has no render for that watch.
struct CatalogWatchArtwork: View {
    let sample: SampleWatchReference
    var size: CGFloat

    var body: some View {
        if WatchCatalog.bundledArtworkID(for: sample) != nil {
            WatchArtworkView(sample: sample, size: size, presentation: .plain)
        } else if let logo = WatchmakerBrand.logoAssetName(forWatchBrand: sample.brand) {
            BrandLogoView(assetName: logo, size: size * 0.6)
                .frame(width: size, height: size)
        }
    }
}

/// First-week steps. Finished rows stay visible so progress reads at a glance.
struct SetupChecklistCard: View {
    let checklist: SetupChecklist

    var body: some View {
        VStack(spacing: 0) {
            ForEach(checklist.items) { item in
                HStack(spacing: AppTheme.Space.sm) {
                    Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(item.isDone ? AppTheme.Color.accent : AppTheme.Color.textTertiary)
                        .accessibilityHidden(true)
                    Text(item.title)
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(item.isDone ? AppTheme.Color.textSecondary : AppTheme.Color.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, AppTheme.Space.md)
                .frame(minHeight: AppTheme.TapTarget.button)
                .accessibilityElement(children: .combine)
                .accessibilityValue(item.isDone ? "Done" : "To do")
                .accessibilityIdentifier("setup-\(item.step.rawValue)")
                if item.id != checklist.items.last?.id {
                    HairlineDivider().padding(.leading, AppTheme.Space.md + 34)
                }
            }
        }
        .tactileCard()
    }
}

/// Collection keeps one next step on screen instead of the whole list.
struct SetupNextStepCard: View {
    let checklist: SetupChecklist
    let next: SetupChecklist.Item
    var onOpen: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button {
                Haptics.lightImpact()
                onOpen()
            } label: {
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text(next.title)
                            .font(AppTheme.Typography.watchRowTitle)
                            .tracking(AppTheme.Tracking.tight)
                            .foregroundStyle(AppTheme.Color.textPrimary)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Text("\(checklist.doneCount) of \(checklist.items.count) done")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                    HStack(spacing: AppTheme.Space.xxs) {
                        ForEach(0..<checklist.items.count, id: \.self) { index in
                            Capsule()
                                .fill(index < checklist.doneCount ? AppTheme.Color.accent : AppTheme.Color.stroke)
                                .frame(height: 4)
                        }
                    }
                }
                .padding(.leading, AppTheme.Space.md)
                .padding(.vertical, AppTheme.Space.sm)
                .contentShape(Rectangle())
            }
            .buttonStyle(TactileButtonStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Next step: \(next.title)")
            .accessibilityValue("\(checklist.doneCount) of \(checklist.items.count) done")
            .accessibilityIdentifier("collection-setup")

            CloseIconButton(
                accessibilityID: "collection-setup-dismiss",
                accessibilityLabel: "Hide next steps",
                foreground: AppTheme.Color.textSecondary,
                action: onDismiss
            )
        }
        .watchInputField(cornerRadius: AppTheme.Radius.md)
    }
}
