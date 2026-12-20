import SwiftUI
import PhotosUI

struct AddFirstWatchView: View {
    var onSample: (SampleWatchReference) -> Void
    var onPhoto: (Data) -> Void
    var onManual: () -> Void

    @State private var pickerItem: PhotosPickerItem?

    private let columns = [
        GridItem(.flexible(), spacing: AppTheme.Space.sm),
        GridItem(.flexible(), spacing: AppTheme.Space.sm)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    Text("Add your first watch")
                        .font(AppTheme.Typography.title)
                        .tracking(AppTheme.Tracking.headline)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                        .accessibilityIdentifier("add-watch-title")
                    Text("Use a photo, tap a sample, or enter the reference yourself.")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                }

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    HStack {
                        Image(systemName: "photo")
                        Text("Choose a photo")
                            .font(AppTheme.Typography.headline)
                        Spacer()
                    }
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .padding(.horizontal, AppTheme.Space.md)
                    .frame(maxWidth: .infinity, minHeight: AppTheme.TapTarget.button)
                    .background(AppTheme.Color.surface)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.sm, style: .continuous))
                }
                .accessibilityIdentifier("choose-photo")

                Text("Sample watches")
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.headline)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityIdentifier("sample-watches-title")

                LazyVGrid(columns: columns, spacing: AppTheme.Space.sm) {
                    ForEach(SampleWatchCatalog.onboardingSamples) { sample in
                        Button {
                            Haptics.selection()
                            onSample(sample)
                        } label: {
                            sampleTile(sample)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("sample-\(sample.id)")
                        .accessibilityLabel("\(sample.brand) \(sample.model)")
                    }
                }

                TextLinkButton(title: "Enter manually", accessibilityID: "enter-manually", action: onManual)
                    .frame(maxWidth: .infinity)
            }
            .padding(AppTheme.Space.lg)
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run { onPhoto(data) }
                }
            }
        }
    }

    private func sampleTile(_ sample: SampleWatchReference) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            WatchArtworkView(sample: sample, size: AppTheme.Layout.sampleWatchImageSlot, presentation: .plain)
                .frame(maxWidth: .infinity)
                .frame(height: AppTheme.Layout.sampleWatchImageSlot)

            Text(sample.brand)
                .font(AppTheme.Typography.headline)
                .tracking(AppTheme.Tracking.headline)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)

            Text(WatchNameFormatting.displayModel(brand: sample.brand, model: sample.model))
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)

            Text(sample.referenceNumber)
                .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                .monospacedDigit()
                .tracking(AppTheme.Tracking.numeric)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(AppTheme.Space.sm)
        .frame(maxWidth: .infinity, minHeight: AppTheme.Layout.sampleWatchCardHeight, maxHeight: AppTheme.Layout.sampleWatchCardHeight, alignment: .topLeading)
        .background(AppTheme.Color.surface)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous))
    }
}
