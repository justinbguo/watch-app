import PhotosUI
import SwiftUI

/// A watch name first, ownership details next. Everything here works offline.
struct ManualWatchEntryView: View {
    @Binding var brand: String
    @Binding var model: String
    @Binding var reference: String
    @Binding var photoData: Data?
    @Binding var selection: SampleWatchReference?
    var onBack: () -> Void
    var onClose: () -> Void
    var onContinue: () -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var focused: Field?
    @State private var showsReference = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var showsPhotoPicker = false
    @State private var photoTask: Task<Void, Never>?
    @State private var loadingPhoto = false
    @State private var photoError: String?

    private enum Field: Hashable { case brand, model, reference }

    private var selected: SampleWatchReference? {
        ManualWatchEntry.selection(selection, matchesBrand: brand, model: model, reference: reference)
    }

    private var suggestions: [SampleWatchReference] {
        ManualWatchEntry.suggestions(brand: brand, model: model, reference: reference)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.lg) {
                    VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                        Text("Add by hand")
                            .font(AppTheme.Typography.display)
                            .accessibilityAddTraits(.isHeader)
                        Text("Start with the name on the dial. The rest can come later.")
                            .font(AppTheme.Typography.callout)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    photoRow
                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        field("Brand", placeholder: "e.g. Omega", text: $brand, focus: .brand, id: "field-brand")
                        if focused == .brand || (brand.isEmpty && model.isEmpty) {
                            brandSuggestions
                        }
                        field("Model or watch name", placeholder: "e.g. Speedmaster", text: $model, focus: .model, id: "field-model")
                        if showsReference || !reference.isEmpty {
                            field("Reference · Optional", placeholder: "e.g. 310.30.42.50.01.001", text: $reference, focus: .reference, id: "field-reference")
                            Text("Usually on the caseback or papers. It’s different from the serial number.")
                                .font(AppTheme.Typography.caption)
                                .foregroundStyle(AppTheme.Color.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Button {
                                Haptics.selection()
                                showsReference = true
                                focused = .reference
                            } label: {
                                Label("Add a reference", systemImage: "plus")
                                    .font(AppTheme.Typography.callout)
                                    .frame(minHeight: AppTheme.TapTarget.minimum)
                            }
                            .buttonStyle(QuietButtonStyle())
                            .foregroundStyle(AppTheme.Color.accent)
                            .accessibilityIdentifier("manual-add-reference")
                        }
                    }
                    catalogSuggestions
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.top, AppTheme.Space.sm)
                .padding(.bottom, AppTheme.Space.lg)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focused) { _, field in
                if let field { proxy.scrollTo(field, anchor: .center) }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                if let focused { proxy.scrollTo(focused, anchor: .center) }
            }
        }
        .mask { Rectangle().ignoresSafeArea(edges: .bottom) }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                CircularIconButton(systemImage: "chevron.left", accessibilityID: "manual-back", accessibilityLabel: "Back to camera", action: onBack)
                Spacer()
                CloseIconButton(accessibilityID: "add-watch-close", action: onClose)
            }
            .padding(.horizontal, AppTheme.Space.md)
            .background(AppTheme.Color.canvas)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter(background: AppTheme.Color.canvas, bottomPadding: AppTheme.Space.md) {
                VStack(spacing: AppTheme.Space.xs) {
                    Text("1 of 2 · Watch details")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                        .accessibilityIdentifier("manual-progress")
                    PrimaryButton(title: "Continue", accessibilityID: "manual-continue",
                                  isEnabled: ManualWatchEntry.canContinue(brand: brand, model: model),
                                  isLoading: loadingPhoto, loadingTitle: "Preparing photo…") {
                        focused = nil
                        onContinue()
                    }
                }
            }
        }
        .background(AppTheme.Color.canvas.ignoresSafeArea())
        .foregroundStyle(AppTheme.Color.textPrimary)
        .environment(\.primaryButtonKind, .emerald)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
            }
        }
        .task(id: pickerItem) {
            guard let pickerItem else { return }
            loadingPhoto = true
            photoError = nil
            guard let data = try? await pickerItem.loadTransferable(type: Data.self), !Task.isCancelled else {
                if !Task.isCancelled { photoError = "This photo couldn’t be opened. Choose another photo." }
                loadingPhoto = false
                return
            }
            await loadPhoto(data)
        }
        .photosPicker(isPresented: $showsPhotoPicker, selection: $pickerItem, matching: .images)
        .onDisappear { photoTask?.cancel() }
        .background(alignment: .topLeading) { AccessibilityStageMarker(identifier: "manual-watch-entry") }
    }

    private func field(_ title: String, placeholder: String, text: Binding<String>, focus: Field, id: String) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Text(title)
                .font(AppTheme.Typography.caption)
                .foregroundStyle(AppTheme.Color.textSecondary)
            TextField(placeholder, text: text)
                .font(focus == .reference ? AppTheme.Typography.mono(size: 16, weight: .medium) : AppTheme.Typography.body)
                .textInputAutocapitalization(focus == .reference ? .characters : .words)
                .autocorrectionDisabled()
                .focused($focused, equals: focus)
                .submitLabel(focus == .brand ? .next : .done)
                .onSubmit { focused = focus == .brand ? .model : nil }
                .accessibilityLabel(title)
                .accessibilityIdentifier(id)
        }
        .padding(AppTheme.Space.md)
        .watchInputField(cornerRadius: AppTheme.Radius.md)
        .contentShape(Rectangle())
        .onTapGesture { focused = focus }
        .id(focus)
    }

    private var brandSuggestions: some View {
        ScrollView(.horizontal) {
            HStack(spacing: AppTheme.Space.xs) {
                ForEach(ManualWatchEntry.brands(matching: brand), id: \.self) { name in
                    Button {
                        brand = name
                        focused = .model
                        Haptics.selection()
                        appState.track("manual_watch_brand_selected")
                    } label: {
                        Text(name)
                            .font(AppTheme.Typography.callout)
                            .padding(.horizontal, AppTheme.Space.sm)
                            .frame(minHeight: AppTheme.TapTarget.minimum)
                            .background(AppTheme.Color.surface, in: Capsule())
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityIdentifier("manual-brand-\(name)")
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var catalogSuggestions: some View {
        if let selected {
            HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                Image(systemName: "checkmark").foregroundStyle(AppTheme.Color.accent)
                Text("Details filled in. You can still change anything above.")
                    .font(AppTheme.Typography.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("manual-catalog-selected")
            .accessibilityValue(selected.displayName)
        } else if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                Text("Suggestions")
                    .font(AppTheme.Typography.headline)
                    .accessibilityAddTraits(.isHeader)
                ForEach(suggestions) { sample in
                    Button { choose(sample) } label: {
                        HStack(spacing: AppTheme.Space.sm) {
                            if !typeSize.isAccessibilitySize {
                                WatchArtworkView(brand: sample.brand, reference: sample.referenceNumber, slug: sample.id,
                                                 picture: sample.picture, size: 52, presentation: .plain)
                            }
                            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                                Text(WatchNameFormatting.displayTitle(brand: sample.brand, model: sample.model))
                                    .font(AppTheme.Typography.callout)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !sample.referenceNumber.isEmpty {
                                    Text(sample.referenceNumber)
                                        .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                                        .foregroundStyle(AppTheme.Color.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.left")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(AppTheme.Color.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(QuietButtonStyle())
                    .accessibilityIdentifier("manual-suggestion-\(sample.id)")
                }
                Text("Or keep the name you entered.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
        } else if ManualWatchEntry.canContinue(brand: brand, model: model) {
            Text("Not in the catalog? Your watch still belongs here. Continue with the name you entered.")
                .font(AppTheme.Typography.callout)
                .foregroundStyle(AppTheme.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("manual-custom-note")
        }
    }

    private var photoRow: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Button(action: choosePhoto) {
                HStack(spacing: AppTheme.Space.md) {
                    Group {
                        if let photoData, let image = PhotoCache.image(from: photoData) {
                            Image(uiImage: image).resizable().scaledToFit()
                        } else if let selected {
                            WatchArtworkView(brand: selected.brand, reference: selected.referenceNumber,
                                             slug: selected.id, picture: selected.picture, size: 80, presentation: .plain)
                        } else {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 28, weight: .light))
                                .foregroundStyle(AppTheme.Color.textSecondary)
                        }
                    }
                    .frame(width: 88, height: 96)
                    .background(AppTheme.Color.surface, in: RoundedRectangle(cornerRadius: AppTheme.Radius.md))
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                        Text(loadingPhoto ? "Preparing photo…" : photoData == nil ? "Add a photo" : "Change photo")
                            .font(AppTheme.Typography.headline)
                        Text("Optional")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(QuietButtonStyle())
            .disabled(loadingPhoto)
            .accessibilityIdentifier("manual-photo")
            if photoData != nil {
                TextLinkButton(title: "Remove photo", tint: AppTheme.Color.textSecondary, accessibilityID: "manual-photo-remove") {
                    photoData = nil
                    pickerItem = nil
                    appState.track("manual_watch_photo_removed")
                }
            }
            if let photoError { TrayError(message: photoError, accessibilityID: "manual-photo-error") }
        }
    }

    private func choose(_ sample: SampleWatchReference) {
        brand = sample.brand
        model = sample.model
        reference = sample.referenceNumber
        selection = sample
        showsReference = !reference.isEmpty
        focused = nil
        Haptics.selection()
        appState.track("manual_watch_suggestion_selected", properties: ["catalog_id": sample.id])
    }

    private func choosePhoto() {
        Haptics.lightImpact()
        focused = nil
        #if DEBUG
        if LaunchConfiguration.isUITestMode, LaunchConfiguration.arguments.contains("-UITestPhotoAdjustment"),
           let data = ScanFixture(name: .sure).photo {
            photoTask = Task { await loadPhoto(data) }
            return
        }
        #endif
        pickerItem = nil
        showsPhotoPicker = true
    }

    private func loadPhoto(_ data: Data) async {
        loadingPhoto = true
        photoError = nil
        defer { loadingPhoto = false }
        guard data.count <= 20 * 1_024 * 1_024 else {
            photoError = "Choose a photo smaller than 20 MB."
            return
        }
        guard let prepared = await WatchPhotoPreparer.prepare(data, reticle: nil, preservesCrop: true), !Task.isCancelled else {
            if !Task.isCancelled { photoError = "This photo couldn’t be opened. Choose another photo." }
            return
        }
        photoData = prepared.jpeg
        appState.track("manual_watch_photo_added")
    }
}
