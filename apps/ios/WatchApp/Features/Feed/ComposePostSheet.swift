import PhotosUI
import SwiftUI
import UIKit

struct ComposePostSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss

    @State private var selectedWatchID: UUID?
    @State private var caption = ""
    @State private var ratingTenths = 80
    @State private var pickerItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Space.md) {
                    Text("Post a wrist shot")
                        .font(Tokens.Typography.title)
                        .tracking(Tokens.Tracking.title)
                        .foregroundStyle(Tokens.Color.textPrimary)

                    WristShotArtworkView(
                        style: selectedWatch?.artworkStyle ?? .generic,
                        photoData: photoData,
                        watchName: selectedWatch?.displayName,
                        brand: selectedWatch?.brand,
                        model: selectedWatch?.model,
                        reference: selectedWatch?.reference,
                        height: 200
                    )

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text(photoData == nil ? "Attach a photo" : "Change photo")
                            .font(Tokens.Typography.headline)
                            .foregroundStyle(Tokens.Color.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.button)
                            .tactileCard(cornerRadius: Tokens.Radius.sm)
                    }
                    .accessibilityIdentifier("feed-compose-photo")

                    VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                        HStack {
                            Text("Rating")
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                            Spacer()
                            Text(FeedRating.label(tenths: ratingTenths))
                                .font(Tokens.Typography.headline.monospacedDigit())
                                .accessibilityIdentifier("feed-compose-rating-value")
                        }
                        Slider(
                            value: ratingBinding,
                            in: 0...10,
                            step: 0.1
                        )
                        .accessibilityIdentifier("feed-compose-rating")
                        .accessibilityValue(FeedRating.label(tenths: ratingTenths))
                    }

                    VStack(alignment: .leading, spacing: Tokens.Space.xxs) {
                        Text("Caption")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                        TextEditor(text: $caption)
                            .font(Tokens.Typography.body)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 96)
                            .padding(Tokens.Space.xs)
                            .watchInputField()
                            .accessibilityIdentifier("feed-compose-caption")
                    }

                    if appState.watches.isEmpty {
                        Text("Add a watch to your collection, or attach a photo.")
                            .font(Tokens.Typography.callout)
                            .foregroundStyle(Tokens.Color.textSecondary)
                    } else {
                        Text("From your collection")
                            .font(Tokens.Typography.caption)
                            .foregroundStyle(Tokens.Color.textSecondary)
                        ForEach(appState.watches) { watch in
                            Button {
                                Haptics.selection()
                                selectedWatchID = watch.id
                            } label: {
                                HStack(spacing: Tokens.Space.sm) {
                                    WatchArtworkView(watch: watch, size: AppTheme.Layout.watchRowArtwork, presentation: .plain)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(watch.displayName)
                                            .font(Tokens.Typography.headline)
                                            .foregroundStyle(Tokens.Color.textPrimary)
                                        Text(watch.reference ?? "")
                                            .font(Tokens.Typography.mono(size: 12, weight: .medium))
                                            .monospacedDigit()
                                            .tracking(Tokens.Tracking.numeric)
                                            .foregroundStyle(Tokens.Color.textSecondary)
                                    }
                                    Spacer()
                                    if selectedWatchID == watch.id {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(Tokens.Color.textPrimary)
                                    }
                                }
                                .padding(.vertical, Tokens.Space.xs)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("feed-compose-watch-\(watch.displayName)")
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(Tokens.Typography.callout)
                            .foregroundStyle(Tokens.Color.negative)
                    }
                }
                .padding(Tokens.Space.lg)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PrimaryButton(title: "Publish", accessibilityID: "feed-compose-publish") {
                    publish()
                }
                .padding(.horizontal, Tokens.Space.lg)
                .padding(.top, Tokens.Space.sm)
                .padding(.bottom, Tokens.Space.md)
                .background(Tokens.Color.canvas)
            }
            .watchScreenBackground()
            .navigationTitle("Compose")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseIconButton(accessibilityID: "feed-compose-close") { close() }
                }
            }
            .onAppear {
                if selectedWatchID == nil {
                    selectedWatchID = appState.watches.first?.id
                }
            }
            .onChange(of: pickerItem) { _, newValue in
                Task { await loadPhoto(newValue) }
            }
        }
    }

    private var selectedWatch: Watch? {
        appState.watches.first { $0.id == selectedWatchID }
    }

    private var ratingBinding: Binding<Double> {
        Binding(
            get: { FeedRating.score(fromTenths: ratingTenths) },
            set: { ratingTenths = FeedRating.tenths(fromScore: $0) }
        )
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        if let data = try? await item.loadTransferable(type: Data.self) {
            photoData = data
        }
    }

    private func publish() {
        let watch = selectedWatch
        let draft = FeedPostDraft(
            watchID: watch?.id,
            watchName: watch?.displayName,
            artworkStyle: watch?.artworkStyle ?? .generic,
            photoData: photoData,
            caption: caption,
            ratingTenths: ratingTenths
        )
        do {
            _ = try appState.createFeedPost(draft)
            close()
        } catch LocalStoreError.invalidFeedPost {
            errorMessage = "Write a caption before publishing."
        } catch LocalStoreError.invalidRating {
            errorMessage = "Rating must stay between 0.0 and 10.0."
        } catch {
            errorMessage = "Could not publish that take."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}
