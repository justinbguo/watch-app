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
                        .tracking(AppTheme.Tracking.stepTitle)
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
    var bottomPadding: CGFloat = AppTheme.Space.lg
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: AppTheme.Space.xxs) { content }
            .padding(.horizontal, AppTheme.Space.lg)
            .padding(.top, AppTheme.Space.xs)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity)
            .background(background.ignoresSafeArea(edges: .bottom))
    }
}

/// Green stage over a rounded sheet, for pages with fields or prices to compare.
struct OnboardingStagePage<Stage: View, Sheet: View, Footer: View>: View {
    var stageMinimum: CGFloat = AppTheme.Layout.onboardingStageWatchMinimum
    var footerPadding: CGFloat = AppTheme.Space.lg
    @ViewBuilder var stage: Stage
    @ViewBuilder var sheet: Sheet
    @ViewBuilder var footer: Footer

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    stage
                        .frame(
                            minHeight: stageMinimum,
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
            OnboardingFooter(background: AppTheme.Color.surface, bottomPadding: footerPadding) { footer }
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

/// Watch on the green stage, scaled to the space the sheet leaves.
struct StageWatch: View {
    let sample: SampleWatchReference
    var maxHeight: CGFloat = AppTheme.Layout.onboardingStageWatch

    var body: some View {
        Color.clear
            .frame(maxHeight: maxHeight)
            .overlay {
                GeometryReader { proxy in
                    CatalogWatchArtwork(sample: sample, size: proxy.size.height)
                        .frame(maxWidth: .infinity)
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 14)
                        .environment(\.colorScheme, .dark)
                }
            }
    }
}

/// Headline and one line of copy at the top of the green stage.
struct OnboardingStageHeader: View {
    let title: String
    var subtitle: String?
    let titleID: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text(title)
                .font(AppTheme.Typography.stepTitle)
                .tracking(AppTheme.Tracking.stepTitle)
                .foregroundStyle(AppTheme.WatchStage.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(titleID)
            if let subtitle {
                Text(subtitle)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.WatchStage.ink.opacity(0.8))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A green page: headline at the top, one visual in the middle, and the button at the bottom.
struct OnboardingShowcasePage<Stage: View, Footer: View>: View {
    let title: String
    var subtitle: String?
    let titleID: String
    @ViewBuilder var stage: Stage
    @ViewBuilder var footer: Footer

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppTheme.Space.lg) {
                    OnboardingStageHeader(title: title, subtitle: subtitle, titleID: titleID)
                        .padding(.horizontal, AppTheme.Space.lg)
                    stage
                        .frame(minHeight: AppTheme.Layout.onboardingStageWatchMinimum, maxHeight: .infinity)
                }
                .padding(.vertical, AppTheme.Space.lg)
                .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // The stage gradient has reached this color by the time it gets to the button.
            OnboardingFooter(background: AppTheme.WatchStage.edge) { footer }
        }
    }
}

struct OnboardingOption: Identifiable {
    let id: String
    let title: String
    var symbolName: String?
    /// How much of a small dial is filled, for answers on a scale.
    var dialFraction: Double?
}

/// One-tap answers. Rows arrive one after another the first time a question shows.
struct OnboardingOptionList: View {
    let options: [OnboardingOption]
    let selectedID: String?
    let idPrefix: String
    var onSelect: (String) -> Void

    var body: some View {
        VStack(spacing: AppTheme.Space.sm) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                row(option).staggeredEntrance(index)
            }
        }
    }

    private func row(_ option: OnboardingOption) -> some View {
        let isSelected = selectedID == option.id
        return Button {
            Haptics.mediumImpact()
            onSelect(option.id)
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                if let symbolName = option.symbolName {
                    Image(systemName: symbolName)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(AppTheme.Color.accent)
                        .frame(width: 28)
                        .accessibilityHidden(true)
                }
                if let fraction = option.dialFraction { OptionDial(fraction: fraction) }
                Text(option.title)
                    .font(AppTheme.Typography.body)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(isSelected ? AppTheme.Color.accentMuted : Color.clear)
            .tactileOption(isSelected: isSelected)
        }
        .buttonStyle(TactileButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("\(idPrefix)-\(option.id)")
    }
}

private struct OptionDial: View {
    let fraction: Double

    var body: some View {
        ZStack {
            Circle().stroke(AppTheme.Color.accentMuted, lineWidth: 4)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(AppTheme.Color.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Capsule()
                .fill(AppTheme.Color.accent)
                .frame(width: 2.5, height: 8)
                .offset(y: -4)
                .rotationEffect(.degrees(fraction * 360))
        }
        .frame(width: 26, height: 26)
        .padding(.trailing, AppTheme.Space.xxs)
        .accessibilityHidden(true)
    }
}

private struct StaggeredEntrance: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private var isStill: Bool { reduceMotion || LaunchConfiguration.isUITestMode }

    func body(content: Content) -> some View {
        content
            .opacity(isShown || isStill ? 1 : 0)
            .offset(y: isShown || isStill ? 0 : 18)
            .onAppear {
                withAnimation(AppTheme.Motion.reveal.delay(Double(index) * 0.05)) { isShown = true }
            }
    }
}

extension View {
    /// First-run moments only. Taps work while the rows settle.
    func staggeredEntrance(_ index: Int) -> some View { modifier(StaggeredEntrance(index: index)) }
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
