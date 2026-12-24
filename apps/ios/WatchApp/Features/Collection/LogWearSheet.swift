import SwiftUI

/// Compact pop-up that logs today's wear: pick a watch, add an optional
/// description, and opt in to a Feed post.
struct LogWearSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var systemDismiss
    @Environment(\.watchPresentedDismiss) private var presentedDismiss

    let watches: [Watch]

    @State private var selectedWatchID: UUID?
    @State private var note = ""
    @State private var prefilledNote = ""
    @State private var postsToFeed = false
    @State private var errorMessage: String?
    @FocusState private var isNoteFocused: Bool

    init(watches: [Watch]) {
        self.watches = watches
        _selectedWatchID = State(initialValue: watches.count == 1 ? watches.first?.id : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            header
            watchPicker
            noteField
            feedOptIn

            if let errorMessage {
                Text(errorMessage)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.negative)
                    .fixedSize(horizontal: false, vertical: true)
            }

            PrimaryButton(
                title: isUpdatingToday ? "Update today's wear" : "Log Wear",
                accessibilityID: "log-wear-save",
                isEnabled: selectedWatch != nil,
                action: save
            )
        }
        .padding(.top, AppTheme.Space.sm)
        .onAppear(perform: loadTodaysNote)
        .onChange(of: selectedWatchID) { _, _ in loadTodaysNote() }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            Text("Which watch are you wearing?")
                .font(AppTheme.Typography.title3)
                .tracking(AppTheme.Tracking.title)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("log-wear-title")
            Spacer(minLength: 0)
            CloseIconButton(accessibilityID: "log-wear-close", action: close)
        }
    }

    private var watchPicker: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                    ForEach(watches) { watch in
                        LogWearWatchTile(
                            watch: watch,
                            isSelected: selectedWatchID == watch.id,
                            wornToday: appState.wearToday(for: watch.id) != nil
                        ) {
                            selectedWatchID = watch.id
                        }
                        .id(watch.id)
                    }
                }
                .padding(.horizontal, AppTheme.Space.md)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -AppTheme.Space.md)
            .onChange(of: selectedWatchID) { _, id in
                withAnimation(AppTheme.Motion.snappy) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            Text("Description")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
            TextField("Optional", text: $note, axis: .vertical)
                .font(AppTheme.Typography.body)
                .foregroundStyle(AppTheme.Color.textPrimary)
                .lineLimit(2...4)
                .focused($isNoteFocused)
                .accessibilityLabel("Description, optional")
                .accessibilityIdentifier("log-wear-note")
                .padding(AppTheme.Space.sm)
                .watchInputField()
                .contentShape(Rectangle())
                .onTapGesture { isNoteFocused = true }
        }
    }

    private var feedOptIn: some View {
        Button {
            Haptics.selection()
            postsToFeed.toggle()
        } label: {
            HStack(spacing: AppTheme.Space.sm) {
                CheckboxMark(isChecked: postsToFeed)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Post to Feed")
                        .font(AppTheme.Typography.body)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    if !appState.isFeedUnlocked {
                        Text("Unlock the Feed to share your wears.")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: AppTheme.TapTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(SoftEnamelTextButtonStyle())
        .disabled(!appState.isFeedUnlocked)
        .opacity(appState.isFeedUnlocked ? 1 : 0.6)
        .animation(AppTheme.Motion.quick, value: postsToFeed)
        .accessibilityIdentifier("log-wear-post")
        .accessibilityValue(postsToFeed ? "Checked" : "Not checked")
    }

    private var selectedWatch: Watch? {
        watches.first { $0.id == selectedWatchID }
    }

    private var isUpdatingToday: Bool {
        selectedWatchID.flatMap(appState.wearToday(for:)) != nil
    }

    /// Saving replaces today's note, so start from what is already there.
    /// Text the collector typed survives a change of watch.
    private func loadTodaysNote() {
        guard note == prefilledNote else { return }
        prefilledNote = selectedWatchID.flatMap(appState.wearToday(for:))?.note ?? ""
        note = prefilledNote
    }

    private func save() {
        guard let selectedWatch else { return }
        do {
            try appState.logWearToday(watch: selectedWatch, note: note, postsToFeed: postsToFeed)
            Haptics.success()
            close()
        } catch LocalStoreError.watchNotFound {
            errorMessage = "That watch is no longer in your collection. Pick another one."
        } catch {
            errorMessage = "Your wear is logged, but the Feed post did not go through. Try again."
        }
    }

    private func close() {
        WatchPresentedDismiss.close(presented: presentedDismiss, system: systemDismiss)
    }
}

private struct LogWearWatchTile: View {
    let watch: Watch
    var isSelected: Bool
    var wornToday: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                StudioWatchTile(shape: .square) {
                    WatchArtworkView(
                        watch: watch,
                        size: AppTheme.Layout.collectionThreeColumnArtwork,
                        presentation: .studio
                    )
                }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(AppTheme.Color.buttonLabel, AppTheme.Color.accent)
                        .padding(AppTheme.Space.xs)
                        .opacity(isSelected ? 1 : 0)
                        .scaleEffect(isSelected ? 1 : 0.95)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(WatchNameFormatting.displayModel(brand: watch.brand, model: watch.model))
                        .font(AppTheme.Typography.editorialCardTitle)
                        .tracking(AppTheme.Tracking.tight)
                        .foregroundStyle(AppTheme.Color.textPrimary)
                    Text(wornToday ? "Worn today" : (watch.brand ?? ""))
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(wornToday ? AppTheme.Color.accent : AppTheme.Color.textSecondary)
                }
                .lineLimit(1)
                .truncationMode(.tail)
            }
            .frame(width: AppTheme.Layout.logWearTileWidth)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileButtonStyle())
        .animation(AppTheme.Motion.snappy, value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wornToday ? "\(watch.displayName), worn today" : watch.displayName)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("log-wear-watch-\(watch.brand ?? "watch")")
    }
}
