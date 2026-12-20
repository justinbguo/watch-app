import SwiftUI
import PhotosUI

struct AddFirstWatchView: View {
    var onSample: (SampleWatchReference) -> Void
    var onPhoto: (Data) -> Void
    var onManual: () -> Void

    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Space.lg) {
                VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                    Text("Add your first watch")
                        .font(Tokens.Typography.title)
                        .foregroundStyle(Tokens.Color.textPrimary)
                        .accessibilityIdentifier("add-watch-title")
                    Text("Use a photo, tap a sample, or enter the reference yourself.")
                        .font(Tokens.Typography.body)
                        .foregroundStyle(Tokens.Color.textSecondary)
                }

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    HStack {
                        Image(systemName: "photo")
                        Text("Choose a photo")
                            .font(Tokens.Typography.headline)
                        Spacer()
                    }
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .padding(.horizontal, Tokens.Space.md)
                    .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.button)
                    .background(Tokens.Color.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                    )
                }
                .accessibilityIdentifier("choose-photo")

                OverlineLabel(text: "Sample watches")

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Tokens.Space.sm) {
                    ForEach(SampleWatchCatalog.onboardingSamples) { sample in
                        Button {
                            Haptics.selection()
                            onSample(sample)
                        } label: {
                            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                                WatchArtworkView(sample: sample, size: 72)
                                    .frame(maxWidth: .infinity)
                                Text(sample.brand)
                                    .font(Tokens.Typography.caption)
                                    .foregroundStyle(Tokens.Color.textSecondary)
                                Text(sample.model)
                                    .font(Tokens.Typography.headline)
                                    .foregroundStyle(Tokens.Color.textPrimary)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)
                                Text(sample.referenceNumber)
                                    .font(Tokens.Typography.caption.monospacedDigit())
                                    .foregroundStyle(Tokens.Color.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .padding(Tokens.Space.sm)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Tokens.Color.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                                    .stroke(Tokens.Color.stroke, lineWidth: Tokens.Stroke.hairline)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("sample-\(sample.id)")
                        .accessibilityLabel("\(sample.brand) \(sample.model)")
                    }
                }

                TextLinkButton(title: "Enter manually", accessibilityID: "enter-manually", action: onManual)
                    .frame(maxWidth: .infinity)
            }
            .padding(Tokens.Space.lg)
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
}
